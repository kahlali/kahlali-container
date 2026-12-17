#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 Hsin-Hsien Lee
"""check_16k_align.py — fail when arm64 native code is not 16 KB page aligned.

A 16 KB-page kernel (some arm64 boards and newer SoCs)
refuses to load an ELF whose PT_LOAD p_align is smaller than the page size:
  dlopen failed: "...so" program alignment (4096) cannot be smaller than system page size (16384)
(bionic linker_phdr.cpp). Android 16's page size compat mode does NOT cover
preinstalled/system apps (ScanPackageUtils: "System, Apex and Platform packages
should be page-agnostic now"), so everything we ship in an image must be aligned.

What is checked (only AArch64 ELF; 32-bit and DSP/Hexagon ELF are skipped):
  * every ELF file (.so, executables) under the given directories
  * every lib/<abi>/*.so entry inside .apk/.jar/.zip files (in memory, compressed or not)
    - PT_LOAD p_align must be >= --min (default 16384)
    - entries stored uncompressed (extractNativeLibs=false) must also start at a
      zip offset that is a multiple of --min, or the linker cannot mmap them
  * ext4 images (*.img) are unpacked with `debugfs rdump` (read-only, no root)
  * .apex/.capex: apex_payload.img (ext4) is unpacked with debugfs and scanned too
    (reported as `<apex>!<path>`); without debugfs they are listed as skipped.

Exemptions: --exempt FILE (default tools/16k-align-exempt.txt next to this script).
One per line: `<glob>  # <reason>` — the glob is matched against the reported path
(relative to the scanned root; APK entries as `<apk>!<entry>`). A line without a
reason is an error. Default: no exemptions.

Exit: 0 = all aligned (or exempt), 1 = violations, 2 = usage / tool error (a path that does not
exist, a bad exemption file, debugfs missing or failing).

  check_16k_align.py out/target/product/generic_arm64/system.img
  check_16k_align.py --json /mnt/kahlali/system
  check_16k_align.py path/to/CelTestApp.apk
"""
import argparse
import fnmatch
import io
import json
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile

EM_AARCH64 = 183
PT_LOAD = 1
ZIP_SUFFIXES = (".apk", ".jar", ".zip")
DEFAULT_EXEMPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "16k-align-exempt.txt")


def elf_min_align(head):
    """Return (min PT_LOAD p_align, kind) for an AArch64 ELF, or None if not one.
    `head` must contain the ELF header and program headers."""
    if len(head) < 64 or head[:4] != b"\x7fELF":
        return None
    if head[4] != 2 or head[5] != 1:   # ELFCLASS64, little endian
        return None
    e_type, e_machine = struct.unpack_from("<HH", head, 16)
    if e_machine != EM_AARCH64 or e_type not in (2, 3):   # ET_EXEC / ET_DYN
        return None
    e_phoff = struct.unpack_from("<Q", head, 32)[0]
    e_phentsize, e_phnum = struct.unpack_from("<HH", head, 54)
    aligns = []
    for i in range(e_phnum):
        off = e_phoff + i * e_phentsize
        if off + 56 > len(head):
            raise ValueError("program headers beyond read window")
        p_type = struct.unpack_from("<I", head, off)[0]
        if p_type == PT_LOAD:
            aligns.append(struct.unpack_from("<Q", head, off + 48)[0])
    if not aligns:
        return None
    return min(aligns), ("shared" if e_type == 3 else "exec")


def read_head(f, n=65536):
    data = f.read(n)
    # only follow program headers of a 64-bit LE AArch64 ELF (others are skipped anyway;
    # some firmware blobs carry an ELF magic with garbage after it)
    if (data[:4] == b"\x7fELF" and len(data) >= 64 and data[4] == 2 and data[5] == 1
            and struct.unpack_from("<H", data, 18)[0] == EM_AARCH64):
        e_phoff = struct.unpack_from("<Q", data, 32)[0]
        e_phentsize, e_phnum = struct.unpack_from("<HH", data, 54)
        need = e_phoff + e_phentsize * e_phnum
        if need > 4 << 20:
            raise ValueError(f"implausible program header table end {need}")
        if need > len(data):
            data += f.read(need - len(data))
    return data


class Scan:
    def __init__(self, min_align, exempt):
        self.min = min_align
        self.exempt = exempt        # [(glob, reason)]
        self.checked = 0
        self.violations = []        # dicts
        self.exempted = []
        self.skipped = []           # apex etc.
        self.used_exempt = set()

    def report(self, path, problem, value):
        for g, reason in self.exempt:
            if fnmatch.fnmatch(path, g):
                self.exempted.append({"path": path, "problem": problem, "value": value, "reason": reason})
                self.used_exempt.add(g)
                return
        self.violations.append({"path": path, "problem": problem, "value": value})

    def elf(self, path, head):
        r = elf_min_align(head)
        if r is None:
            return
        self.checked += 1
        align, _kind = r
        if align < self.min:
            self.report(path, "p_align", align)

    def zip(self, path, fobj):
        try:
            z = zipfile.ZipFile(fobj)
        except zipfile.BadZipFile:
            return
        for info in z.infolist():
            name = info.filename
            if not (name.startswith("lib/") and name.endswith(".so")):
                continue
            with z.open(info) as e:
                head = read_head(e)
            r = elf_min_align(head)
            if r is None:
                continue
            self.checked += 1
            ref = f"{path}!{name}"
            if r[0] < self.min:
                self.report(ref, "p_align", r[0])
            if info.compress_type == zipfile.ZIP_STORED:
                fobj.seek(info.header_offset)
                lh = fobj.read(30)
                n, x = struct.unpack_from("<HH", lh, 26)
                data_off = info.header_offset + 30 + n + x
                if data_off % self.min:
                    self.report(ref, "zip_offset", data_off)

    def file(self, abspath, rel):
        low = rel.lower()
        if low.endswith((".apex", ".capex")):
            self.apex(abspath, rel)
            return
        try:
            with open(abspath, "rb") as f:
                magic = f.read(4)
                f.seek(0)
                if magic == b"\x7fELF":
                    self.elf(rel, read_head(f))
                elif magic == b"PK\x03\x04" and low.endswith(ZIP_SUFFIXES):
                    self.zip(rel, f)
        except (OSError, ValueError) as e:
            self.violations.append({"path": rel, "problem": "unreadable", "value": str(e)})

    def apex(self, abspath, rel):
        if not shutil.which("debugfs"):
            self.skipped.append(rel)
            return
        t = tempfile.mkdtemp(prefix="check16k-apex.")
        try:
            z = zipfile.ZipFile(abspath)
            names = z.namelist()
            if "original_apex" in names:            # .capex wraps the .apex
                z = zipfile.ZipFile(io.BytesIO(z.read("original_apex")))
                names = z.namelist()
            if "apex_payload.img" not in names:
                self.skipped.append(rel)
                return
            img = os.path.join(t, "payload.img")
            with z.open("apex_payload.img") as src, open(img, "wb") as dst:
                shutil.copyfileobj(src, dst)
            if not is_ext4(img):                    # erofs payloads: not handled
                self.skipped.append(rel)
                return
            out = os.path.join(t, "root")
            os.mkdir(out)
            subprocess.run(["debugfs", "-R", f"rdump / {out}", img], check=True,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            for d, dirs, files in os.walk(out):
                for fn in sorted(files):
                    p = os.path.join(d, fn)
                    if os.path.isfile(p) and not os.path.islink(p):
                        self.file(p, f"{rel}!{os.path.relpath(p, out)}")
        except (zipfile.BadZipFile, subprocess.CalledProcessError, OSError):
            self.skipped.append(rel)
        finally:
            shutil.rmtree(t, ignore_errors=True)

    def tree(self, root):
        for d, dirs, files in os.walk(root):
            dirs.sort()
            for fn in sorted(files):
                p = os.path.join(d, fn)
                if os.path.islink(p) or not os.path.isfile(p):
                    continue
                self.file(p, os.path.relpath(p, root))


def tool_error(msg):
    """Usage / tool error: exit 2, so that it is never mistaken for a violation (1)."""
    print(f"{os.path.basename(sys.argv[0])}: {msg}", file=sys.stderr)
    sys.exit(2)


def load_exempt(path):
    out = []
    if not path or not os.path.exists(path):
        return out
    try:
        f = open(path, encoding="utf-8")
    except OSError as e:
        tool_error(f"{path}: cannot read the exemption file: {e.strerror}")
    with f:
        for ln, line in enumerate(f, 1):
            s = line.strip()
            if not s or s.startswith("#"):
                continue
            glob, sep, reason = s.partition("#")
            glob, reason = glob.strip(), reason.strip()
            if not sep or not reason:
                tool_error(f"{path}:{ln}: exemption without a reason: {s!r} (write `<glob>  # <why>`)")
            out.append((glob, reason))
    return out


def is_ext4(path):
    try:
        with open(path, "rb") as f:
            f.seek(1024 + 0x38)
            return f.read(2) == b"\x53\xef"
    except OSError:
        return False


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("paths", nargs="+", help="directory, .img (ext4), .apk/.jar/.zip or ELF")
    ap.add_argument("--min", type=int, default=16384, help="required alignment (default 16384)")
    ap.add_argument("--exempt", default=DEFAULT_EXEMPT, help="exemption list (default: %(default)s)")
    ap.add_argument("--json", action="store_true", help="machine-readable output")
    ap.add_argument("-q", "--quiet", action="store_true", help="print only violations")
    a = ap.parse_args()

    scan = Scan(a.min, load_exempt(a.exempt))
    tmp = []
    try:
        for p in a.paths:
            if os.path.isdir(p):
                scan.tree(p)
            elif os.path.isfile(p) and p.endswith(".img") and is_ext4(p):
                if not shutil.which("debugfs"):
                    tool_error("debugfs (e2fsprogs) is needed to read ext4 images")
                t = tempfile.mkdtemp(prefix="check16k.")
                tmp.append(t)
                if subprocess.run(["debugfs", "-R", f"rdump / {t}", p],
                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode != 0:
                    tool_error(f"{p}: debugfs could not read the image")
                scan.tree(t)
            elif os.path.isfile(p):
                scan.file(p, os.path.basename(p))
            else:
                tool_error(f"{p}: not found")
    finally:
        for t in tmp:
            shutil.rmtree(t, ignore_errors=True)

    unused = [g for g, _ in scan.exempt if g not in scan.used_exempt]
    if a.json:
        print(json.dumps({"min_align": a.min, "checked": scan.checked, "ok": not scan.violations,
                          "violations": scan.violations, "exempted": scan.exempted,
                          "skipped": scan.skipped, "unused_exemptions": unused}, indent=2))
    else:
        for v in scan.violations:
            what = (f"PT_LOAD p_align {v['value']:#x} < {a.min:#x}" if v["problem"] == "p_align" else
                    f"stored at zip offset {v['value']} (not a multiple of {a.min})" if v["problem"] == "zip_offset" else
                    f"unreadable: {v['value']}")
            print(f"FAIL {v['path']}: {what}")
        if not a.quiet:
            for v in scan.exempted:
                print(f"EXEMPT {v['path']}: {v['problem']}={v['value']} — {v['reason']}")
            for g in unused:
                print(f"note: exemption not used (remove it?): {g}")
            if scan.skipped:
                print(f"note: {len(scan.skipped)} APEX file(s) not inspected (no debugfs / not ext4): "
                      + ", ".join(scan.skipped[:5]) + (" ..." if len(scan.skipped) > 5 else ""))
            print(f"16k-align: {scan.checked} arm64 ELF checked, {len(scan.violations)} violation(s), "
                  f"{len(scan.exempted)} exempted")
    return 1 if scan.violations else 0


if __name__ == "__main__":
    sys.exit(main())
