#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 Hsin-Hsien Lee
#
# kahlali-update.sh — manual update and roll-back for the Kahlali container (community edition).
#
#   ./kahlali-update.sh --check          is there a newer release? (reads GitHub Releases only; exit 10 = yes)
#   ./kahlali-update.sh --dry-run        verify the release and print every step, change nothing
#   sudo ./kahlali-update.sh             update: verify signature -> pull the new image -> stop the container ->
#                                     back up the data volume -> recreate the container on the same volume ->
#                                     health check (rolls back by itself if the check fails)
#   sudo ./kahlali-update.sh --rollback  put back the previous image together with the data backup taken before
#                                     the last update
#   sudo ./kahlali-update.sh --list      updates recorded on this host (and what --rollback would restore)
#
# Options: --name <container> (default kahlali), --to <version> (default: newest), --keys <file>
#          (default: kahlali-release-keys.txt next to this script), --health-timeout <s> (default 600),
#          --no-auto-rollback, --pre (include pre-releases), --insecure-skip-verify (TESTING ONLY).
#
# What it never does: it does not download or install anything without being run, sends no device data
# (one anonymous GET to GitHub Releases plus the release's own files), and never changes the host
# beyond the container, its image and the backup directory (/var/lib/kahlali-update).
#
# Exit codes: 0 ok / up to date, 10 (--check) a newer release exists, 1 failed, 2 usage,
#             3 refused (signature, version or safety check), 4 updated but the health check failed and
#             the previous version was restored.
set -euo pipefail

VERSION_TOOL=1
SELF_DIR=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
# Hosts set up before the project was renamed (2026-11-26) used older names for the container, the
# variables, the backup directory and the key file; they are still found (legacy names, below). A variable
# set only under its old name works and gets a one-line hint on stderr.
for _v in CONTAINER RELEASES_URL UPDATE_STATE_DIR RELEASE_KEYS UPDATE_POLL UPDATE_SETTLE; do
    _old=LALI_$_v _new=CEL_$_v   # legacy name
    if [ -n "${!_old:-}" ] && [ -z "${!_new:-}" ]; then
        echo "kahlali-update: $_old is an old name and still works; please use $_new instead." >&2
    fi
done
unset _v _old _new
NAME_FROM_ENV=${CEL_CONTAINER:+1}${LALI_CONTAINER:+1}   # legacy name
NAME=${CEL_CONTAINER:-${LALI_CONTAINER:-kahlali}}
GITHUB_REPO='kahlali/kahlali-container'   # owner/repo; filled in when the public repository is exported
RELEASES_URL=${CEL_RELEASES_URL:-${LALI_RELEASES_URL:-"https://api.github.com/repos/$GITHUB_REPO/releases?per_page=30"}}
STATE_ROOT=${CEL_UPDATE_STATE_DIR:-${LALI_UPDATE_STATE_DIR:-}}
if [ -z "$STATE_ROOT" ]; then
    STATE_ROOT=/var/lib/kahlali-update
    if [ ! -e "$STATE_ROOT" ] && [ -d /var/lib/lali-update ]; then STATE_ROOT=/var/lib/lali-update; fi   # legacy name
fi
KEYS=${CEL_RELEASE_KEYS:-${LALI_RELEASE_KEYS:-}}
if [ -z "$KEYS" ]; then
    KEYS=$SELF_DIR/kahlali-release-keys.txt
    if [ ! -e "$KEYS" ] && [ -f "$SELF_DIR/lali-release-keys.txt" ]; then KEYS=$SELF_DIR/lali-release-keys.txt; fi   # legacy name
fi
NAMESPACE=kahlali-release
HEALTH_TIMEOUT=600
ROLLBACK_TIMEOUT=600   # the version we go back to always gets the full time, whatever --health-timeout says
MODE=update TO="" PRE=0 AUTO_ROLLBACK=1 INSECURE=0
DOCKER=${DOCKER:-docker}

# The header comment from line 5 up to the first line that is not a comment (no fixed end line to keep in step).
usage() { awk 'NR >= 5 { if (!/^#/) exit; sub(/^# ?/, ""); print }' "$0"; exit "${1:-2}"; }
die() { echo "kahlali-update: $*" >&2; exit 1; }
refuse() { echo "kahlali-update: refused: $*" >&2; exit 3; }
say() { echo "$*"; }
step() { echo; echo "== $*"; }

while [ $# -gt 0 ]; do
    case "$1" in
        --check) MODE=check ;;
        --dry-run) MODE=dry-run ;;
        --rollback) MODE=rollback ;;
        --list) MODE=list ;;
        --name) NAME=${2:?--name needs a value}; NAME_FROM_ENV=1; shift ;;
        --to) TO=${2:?--to needs a version}; shift ;;
        --keys) KEYS=${2:?--keys needs a file}; shift ;;
        --health-timeout) HEALTH_TIMEOUT=${2:?}; shift ;;
        --no-auto-rollback) AUTO_ROLLBACK=0 ;;
        --pre) PRE=1 ;;
        --insecure-skip-verify) INSECURE=1 ;;
        -h|--help) usage 0 ;;
        *) echo "unknown option: $1" >&2; usage 2 ;;
    esac
    shift
done
case "$NAME" in ''|*[!A-Za-z0-9_.-]*) echo "bad --name: $NAME" >&2; exit 2 ;; esac
case "$HEALTH_TIMEOUT" in ''|*[!0-9]*) echo "bad --health-timeout" >&2; exit 2 ;; esac

for t in python3 curl; do command -v "$t" >/dev/null || die "$t is required"; done
command -v "${DOCKER%% *}" >/dev/null || die "docker is required"
# A container made before the rename is still called lali (legacy name): use it when there is no kahlali.
if [ -z "$NAME_FROM_ENV" ] && ! $DOCKER container inspect "$NAME" >/dev/null 2>&1 \
        && $DOCKER container inspect lali >/dev/null 2>&1; then   # legacy name
    NAME=lali   # legacy name
    say "(using the container named lali, made before the project was renamed; --name selects another)"   # legacy name
fi

# ── JSON and version logic (python3, standard library only) ──────────────────────────────────────
read -r -d '' PYH <<'PYEOF' || true
import json, os, re, shlex, sys

SEMVER = re.compile(r"^v?(\d+)\.(\d+)\.(\d+)(?:-([0-9A-Za-z.-]+))?$")
DATAVER = re.compile(r"^(\d{4})\.(\d{2})\.(\d+)$")
MARK = re.compile(r"<!--\s*kahlali-(release|data):([^>]*)-->")

def vkey(v):
    m = SEMVER.match(v or "")
    if not m: return None
    pre = m.group(4)
    # a pre-release sorts before the release with the same numbers
    return (int(m.group(1)), int(m.group(2)), int(m.group(3)), 0 if pre else 1, pre or "")

def dkey(v):
    m = DATAVER.match(v or "")
    return (int(m.group(1)), int(m.group(2)), int(m.group(3))) if m else None

def marker(body):
    out = {}
    for kind, kv in MARK.findall(body or ""):
        for k, v in re.findall(r"([a-z_]+)=([^\s]+)", kv): out[k] = v
        out["_kind"] = kind
    return out

def out(**kw):
    for k, v in kw.items(): print("%s=%s" % (k, shlex.quote("" if v is None else str(v))))

def mfnames(ver, base, arch="", variant=""):
    # release manifest asset, one per architecture and variant:
    #   kahlali-container-<ver>-a<base>-user-<arch>.release.json (user build)   kahlali-container-<ver>-a<base>-<arch>.release.json (userdebug)
    # arch = Docker architecture of this host (arm64|amd64). The installed image's variant (label io.lali.build_type)
    # picks between the two; without the label the user build comes first (user builds are the published ones).
    # Older single-architecture releases: kahlali-container-<ver>-a<base>.release.json, before that kahlali-container-<ver>.release.json
    # (manifest() still checks that their platform is this host's).
    out = []
    if arch:
        order = {"user": ("user",), "userdebug": ("userdebug",)}.get(variant, ("user", "userdebug"))
        for v in order:
            out.append("kahlali-container-%s-a%s%s-%s.release.json" % (ver, base, "-user" if v == "user" else "", arch))
    out += ["kahlali-container-%s-a%s.release.json" % (ver, base), "kahlali-container-%s.release.json" % ver]
    return out

def mfname(assets, ver, base, arch="", variant=""):
    names = mfnames(ver, base, arch, variant)
    for mf in names:
        if assets.get(mf): return mf
    return names[0]

def latest(path, current, pre, base="16", arch="", variant=""):
    rel = json.load(open(path, encoding="utf-8"))
    if not isinstance(rel, list): raise SystemExit("releases: not a list")
    best = bestd = None
    for r in rel:
        if not isinstance(r, dict) or r.get("draft"): continue
        if r.get("prerelease") and pre != "1": continue
        tag = str(r.get("tag_name", "")); mk = marker(r.get("body", ""))
        assets = {a.get("name"): a.get("browser_download_url") for a in r.get("assets", []) if isinstance(a, dict)}
        k = vkey(tag)
        if k is not None:
            ver = tag[1:] if tag.startswith("v") else tag
            if best is None or k > best[0]:
                best = (k, ver, r, mk, assets)
        if tag.startswith("data-") or mk.get("_kind") == "data" or mk.get("data_version"):
            dv = mk.get("data_version") or (tag[5:] if tag.startswith("data-") else None)
            if dkey(dv) and (bestd is None or dkey(dv) > dkey(bestd[0])): bestd = (dv, r)
    if best:
        k, ver, r, mk, assets = best
        mf = mfname(assets, ver, base, arch, variant)
        newer = vkey(current) is None or k > vkey(current)
        out(LATEST=ver, LATEST_TAG=r.get("tag_name"), LATEST_URL=r.get("html_url"), LATEST_DATE=r.get("published_at"),
            LATEST_NEWER=1 if newer else 0, LATEST_PATCH=mk.get("security_patch"), LATEST_DATA=mk.get("data_version"),
            MANIFEST_URL=assets.get(mf), SIG_URL=assets.get(mf + ".sig"))
    else:
        out(LATEST="", LATEST_NEWER=0)
    if bestd: out(DATA_LATEST=bestd[0], DATA_URL=bestd[1].get("html_url"))
    else: out(DATA_LATEST="")

def pick(path, want, pre, base="16", arch="", variant=""):
    # the release whose tag is <want> (v-prefix optional)
    rel = json.load(open(path, encoding="utf-8"))
    for r in rel:
        if not isinstance(r, dict) or r.get("draft"): continue
        tag = str(r.get("tag_name", ""))
        if tag in (want, "v" + want):
            assets = {a.get("name"): a.get("browser_download_url") for a in r.get("assets", []) if isinstance(a, dict)}
            mf = mfname(assets, want, base, arch, variant)
            out(LATEST=want, LATEST_TAG=tag, LATEST_URL=r.get("html_url"), LATEST_NEWER=1,
                MANIFEST_URL=assets.get(mf), SIG_URL=assets.get(mf + ".sig"))
            return
    raise SystemExit("release %s not found" % want)

HEX = re.compile(r"^sha256:[0-9a-f]{64}$")

def manifest(path, want_version, arch, base="16", variant=""):
    m = json.load(open(path, encoding="utf-8"))
    errs = []
    if m.get("schema") != "cel.release.v1": errs.append("unknown manifest schema %r" % m.get("schema"))
    if m.get("name") != "kahlali-container": errs.append("not a kahlali-container release (%r)" % m.get("name"))
    if m.get("version") != want_version: errs.append("manifest is for %r, not %r" % (m.get("version"), want_version))
    if vkey(m.get("version", "")) is None: errs.append("bad version")
    if m.get("platform") != "linux/" + arch: errs.append("image is for %r, this host is linux/%s" % (m.get("platform"), arch))
    if variant and m.get("build_type") and m["build_type"] != variant:
        errs.append("release is a %s build, the installed image is %s (changing the build variant is not supported by this script)" % (m["build_type"], variant))
    img = m.get("image", "")
    if not re.match(r"^[a-z0-9][a-z0-9._/:-]*$", img) or "@" in img: errs.append("bad image name %r" % img)
    if not HEX.match(m.get("image_id", "")): errs.append("bad image_id")
    if m.get("digest") and not HEX.match(m["digest"]): errs.append("bad digest")
    mb = str(m.get("android_base") or "16")   # manifests without android_base are all Android 16
    if mb != base: errs.append("release is for Android %s, the installed image is Android %s (changing the Android base is not supported by this script)" % (mb, base))
    tag = m.get("tag") or m.get("version", "")
    if not re.match(r"^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$", str(tag)): errs.append("bad tag %r" % tag)
    layers = m.get("rootfs_layers") or []
    if not layers or not all(HEX.match(x) for x in layers): errs.append("bad rootfs_layers")
    if errs:
        print("\n".join(errs), file=sys.stderr); raise SystemExit(3)
    out(M_IMAGE=img, M_VERSION=m["version"], M_TAG=tag, M_IMAGE_ID=m["image_id"], M_DIGEST=m.get("digest") or "",
        M_LAYERS=" ".join(layers), M_PATCH=m.get("security_patch"), M_DATA=m.get("data_version"),
        M_NOTES=m.get("release_notes_url") or "")

def run_args(cpath, old_img_path, new_ref):
    # docker create arguments that rebuild <container> on <new_ref> with the same settings.
    c = json.load(open(cpath))[0]; oi = json.load(open(old_img_path))[0]
    cfg, hc = c["Config"], c["HostConfig"]; icfg = oi.get("Config") or {}
    a = ["--name", c["Name"].lstrip("/")]
    if hc.get("Privileged"): a.append("--privileged")
    rp = hc.get("RestartPolicy") or {}
    if rp.get("Name") and rp["Name"] != "no":
        a += ["--restart", rp["Name"] + (":%d" % rp["MaximumRetryCount"] if rp["Name"] == "on-failure" and rp.get("MaximumRetryCount") else "")]
    if hc.get("NanoCpus"): a += ["--cpus", "%g" % (hc["NanoCpus"] / 1e9)]
    if hc.get("CpusetCpus"): a += ["--cpuset-cpus", hc["CpusetCpus"]]
    if hc.get("Memory"): a += ["--memory", str(hc["Memory"])]
    if hc.get("MemorySwap"): a += ["--memory-swap", str(hc["MemorySwap"])]
    if hc.get("ShmSize") and hc["ShmSize"] != 67108864: a += ["--shm-size", str(hc["ShmSize"])]
    for s in hc.get("SecurityOpt") or []: a += ["--security-opt", s]
    for s in hc.get("CapAdd") or []: a += ["--cap-add", s]
    for s in hc.get("CapDrop") or []: a += ["--cap-drop", s]
    for d in hc.get("Devices") or []:
        a += ["--device", "%s:%s:%s" % (d["PathOnHost"], d["PathInContainer"], d.get("CgroupPermissions") or "rwm")]
    for g in hc.get("DeviceCgroupRules") or []: a += ["--device-cgroup-rule", g]
    for h in hc.get("ExtraHosts") or []: a += ["--add-host", h]
    for k, v in (hc.get("Tmpfs") or {}).items(): a += ["--tmpfs", k + (":" + v if v else "")]
    for k, v in (hc.get("Sysctls") or {}).items(): a += ["--sysctl", "%s=%s" % (k, v)]
    if hc.get("Init"): a.append("--init")
    # ulimits are kept as they were; a container from before --ulimit nofile was in the README gets it now:
    # without it, Android tools started with `docker exec` size fdsan's table from the runtime's huge default and fail
    uls = hc.get("Ulimits") or []
    for u in uls: a += ["--ulimit", "%s=%d:%d" % (u["Name"], u["Soft"], u["Hard"])]
    if not any(u.get("Name") == "nofile" for u in uls):
        a += ["--ulimit", "nofile=32768:32768"]
        print("added-ulimit-nofile", file=sys.stderr)
    nm = hc.get("NetworkMode") or "default"
    if nm not in ("default", "bridge"): a += ["--network", nm]
    nets = (c.get("NetworkSettings") or {}).get("Networks") or {}
    if nm in nets:
        ipam = nets[nm].get("IPAMConfig") or {}
        if ipam.get("IPv4Address"): a += ["--ip", ipam["IPv4Address"]]
        if ipam.get("IPv6Address"): a += ["--ip6", ipam["IPv6Address"]]
    if cfg.get("Hostname") and not c.get("Id", "").startswith(cfg["Hostname"]): a += ["--hostname", cfg["Hostname"]]
    for port, binds in sorted((hc.get("PortBindings") or {}).items()):
        for b in binds or []:
            hip, hp = b.get("HostIp") or "", b.get("HostPort") or ""
            a += ["-p", ("%s:%s:%s" % (hip, hp, port) if hip else ("%s:%s" % (hp, port) if hp else port)).replace("/tcp", "")]
    if hc.get("PublishAllPorts"): a.append("-P")
    for m in c.get("Mounts") or []:
        if m["Type"] == "volume":
            if not m.get("Name") or len(m["Name"]) == 64 and re.match(r"^[0-9a-f]+$", m["Name"]):
                raise SystemExit("mount %s is an anonymous volume: recreate would lose it; use a named volume (-v kahlali-data:/data)" % m["Destination"])
            src = m["Name"]
        elif m["Type"] == "bind": src = m["Source"]
        else: continue   # tmpfs is handled above
        a += ["--mount", "type=%s,src=%s,dst=%s%s" % (m["Type"], src, m["Destination"], "" if m.get("RW", True) else ",readonly")]
    ienv = set(icfg.get("Env") or [])
    for e in cfg.get("Env") or []:
        if e not in ienv: a += ["-e", e]
    ilab = icfg.get("Labels") or {}
    for k, v in sorted((cfg.get("Labels") or {}).items()):
        if ilab.get(k) != v: a += ["--label", "%s=%s" % (k, v)]
    if cfg.get("Entrypoint") != icfg.get("Entrypoint") and cfg.get("Entrypoint"):
        a += ["--entrypoint", cfg["Entrypoint"][0]]
    a.append(new_ref)
    # a command the user set (different from the old image's default) is kept; otherwise the new image's default is used
    if cfg.get("Cmd") and cfg.get("Cmd") != icfg.get("Cmd"):
        a += cfg["Cmd"]
        print("custom-cmd", file=sys.stderr)
    sys.stdout.write("\0".join(a) + "\0")

def data_mount(cpath):
    c = json.load(open(cpath))[0]
    for m in c.get("Mounts") or []:
        if m.get("Destination") == "/data":
            out(DATA_TYPE=m["Type"], DATA_NAME=m.get("Name") or "", DATA_SRC=m.get("Source") or "")
            return
    out(DATA_TYPE="", DATA_NAME="", DATA_SRC="")

def console_port(cpath):
    c = json.load(open(cpath))[0]
    for b in ((c.get("HostConfig") or {}).get("PortBindings") or {}).get("8080/tcp") or []:
        hip = b.get("HostIp") or "127.0.0.1"
        if hip in ("0.0.0.0", "::"): hip = "127.0.0.1"
        out(CONSOLE="%s:%s" % (hip, b.get("HostPort"))); return
    out(CONSOLE="")

def state_set(path, *kv):
    s = json.load(open(path)) if os.path.exists(path) else {}
    for x in kv:
        k, v = x.split("=", 1); s[k] = v
    tmp = path + ".tmp"
    with open(tmp, "w") as f: json.dump(s, f, indent=1, sort_keys=True); f.write("\n")
    os.replace(tmp, path)

def state_get(path, *keys):
    s = json.load(open(path))
    out(**{("S_" + k.upper()): s.get(k, "") for k in keys})

cmd, args = sys.argv[1], sys.argv[2:]
{"latest": latest, "pick": pick, "manifest": manifest, "run-args": run_args, "data-mount": data_mount,
 "console-port": console_port, "state-set": state_set, "state-get": state_get,
 "vercmp": lambda a, b: print((vkey(a) > vkey(b)) - (vkey(a) < vkey(b)))}[cmd](*args)
PYEOF
py() { python3 -I -c "$PYH" "$@"; }
# run a helper that prints KEY=VALUE lines (values shell-quoted) and set them; fails if the helper fails
pyeval() { local o; o=$(py "$@") || return $?; eval "$o"; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

host_arch() {
    case "$($DOCKER info --format '{{.Architecture}}' 2>/dev/null || uname -m)" in
        aarch64|arm64) echo arm64 ;; x86_64|amd64) echo amd64 ;; *) uname -m ;;
    esac
}

# Installed version: the container's image label (set by the release pipeline).
installed() {
    INSTALLED="" INSTALLED_IMAGE="" INSTALLED_BASE=16 INSTALLED_VARIANT=""
    $DOCKER container inspect "$NAME" >"$TMP/c.json" 2>/dev/null || return 1
    INSTALLED_IMAGE=$($DOCKER container inspect -f '{{.Image}}' "$NAME")
    INSTALLED=$($DOCKER image inspect -f '{{index .Config.Labels "org.opencontainers.image.version"}}' "$INSTALLED_IMAGE" 2>/dev/null || true)
    [ "$INSTALLED" = "<no value>" ] && INSTALLED=""
    # Android base (label io.lali.android_base); images without the label are Android 16
    local b; b=$($DOCKER image inspect -f '{{index .Config.Labels "io.lali.android_base"}}' "$INSTALLED_IMAGE" 2>/dev/null || true)
    case "$b" in [0-9][0-9]) INSTALLED_BASE=$b ;; esac
    # build variant (label io.lali.build_type, set by the release pipeline); picks the user or userdebug manifest
    b=$($DOCKER image inspect -f '{{index .Config.Labels "io.lali.build_type"}}' "$INSTALLED_IMAGE" 2>/dev/null || true)
    case "$b" in user|userdebug) INSTALLED_VARIANT=$b ;; esac
    return 0
}

fetch_releases() {
    case "$RELEASES_URL" in *'{{'*) die "the release source is not configured in this copy of the script (CEL_RELEASES_URL)";; esac
    # anonymous: no token, no cookies, nothing about this device beyond what any HTTP client sends
    curl -fsSL --max-time 30 --max-filesize 5000000 -H 'Accept: application/vnd.github+json' \
        -A 'kahlali-update' -o "$TMP/releases.json" "$RELEASES_URL" ||
        die "could not read the release list ($RELEASES_URL); check the network and try again"
}

select_release() {
    local cur=${INSTALLED:-0.0.0}
    local arch; arch=$(host_arch)
    if [ -n "$TO" ]; then pyeval pick "$TMP/releases.json" "$TO" "$PRE" "${INSTALLED_BASE:-16}" "$arch" "${INSTALLED_VARIANT:-}" || die "release $TO not found"
    else pyeval latest "$TMP/releases.json" "$cur" "$PRE" "${INSTALLED_BASE:-16}" "$arch" "${INSTALLED_VARIANT:-}" || die "could not read the release list"; fi
}

# ── signature ─────────────────────────────────────────────────────────────────────────────────────
verify_release() {
    [ -n "${MANIFEST_URL:-}" ] || refuse "release $LATEST has no release manifest for linux/$(host_arch) (kahlali-container-$LATEST-a${INSTALLED_BASE:-16}[-user]-$(host_arch).release.json)"
    curl -fsSL --max-time 60 --max-filesize 1000000 -A 'kahlali-update' -o "$TMP/release.json" "$MANIFEST_URL" ||
        die "could not download the release manifest"
    if [ "$INSECURE" = 1 ]; then
        echo "!! --insecure-skip-verify: the release signature is NOT checked. For testing only;" >&2
        echo "!! never use it on a device that matters." >&2
        SIGNED="skipped (--insecure-skip-verify)"
    else
        [ -n "${SIG_URL:-}" ] || refuse "release $LATEST has no signature (.sig) asset"
        curl -fsSL --max-time 60 --max-filesize 100000 -A 'kahlali-update' -o "$TMP/release.json.sig" "$SIG_URL" ||
            die "could not download the release signature"
        [ -f "$KEYS" ] || refuse "release signing keys file not found: $KEYS"
        : >"$TMP/allowed_signers"
        local n=0 t k
        while read -r t k _; do
            case "$t" in ''|'#'*|UNSET) continue ;; ssh-ed25519|ecdsa-sha2-nistp256|ecdsa-sha2-nistp384|ssh-rsa) ;;
                *) refuse "unrecognised line in $KEYS: $t" ;; esac
            echo "$NAMESPACE namespaces=\"$NAMESPACE\" $t $k" >>"$TMP/allowed_signers"; n=$((n + 1))
        done <"$KEYS"
        [ "$n" -gt 0 ] || refuse "no release signing key is set in $KEYS (UNSET): this copy of the tool cannot verify releases"
        command -v ssh-keygen >/dev/null || die "ssh-keygen (OpenSSH) is required to verify the signature"
        ssh-keygen -Y verify -f "$TMP/allowed_signers" -I "$NAMESPACE" -n "$NAMESPACE" \
            -s "$TMP/release.json.sig" <"$TMP/release.json" >"$TMP/verify.out" 2>&1 ||
            { cat "$TMP/verify.out" >&2; refuse "the release manifest signature does not verify against $KEYS"; }
        SIGNED="ok ($(sed -n 's/.*with \(.*\) key \(SHA256:[^ ]*\).*/\1 \2/p' "$TMP/verify.out" | head -1))"
    fi
    pyeval manifest "$TMP/release.json" "$LATEST" "$(host_arch)" "${INSTALLED_BASE:-16}" "${INSTALLED_VARIANT:-}" || refuse "the release manifest is not valid"
}

# Is local reference $1 exactly the signed image? Its id must be the manifest's image_id (classic image store)
# or its registry digest (containerd image store reports the manifest digest as the id), and its
# filesystem layers must be the ones listed in the manifest.
image_matches() {
    local l id rd
    l=$($DOCKER image inspect -f '{{join .RootFS.Layers " "}}' "$1" 2>/dev/null) || return 1
    [ "$l" = "$M_LAYERS" ] || return 1
    id=$($DOCKER image inspect -f '{{.Id}}' "$1")
    [ "$id" = "$M_IMAGE_ID" ] && return 0
    [ -n "$M_DIGEST" ] || return 1
    [ "$id" = "$M_DIGEST" ] && return 0
    rd=$($DOCKER image inspect -f '{{range .RepoDigests}}{{println .}}{{end}}' "$1")
    printf '%s\n' "$rd" | grep -qxF "$M_IMAGE@$M_DIGEST"
}
local_candidate() {   # prints a local reference whose layers match, if any
    local r
    for r in "$M_IMAGE_ID" "$M_IMAGE:$M_TAG" ${M_DIGEST:+"$M_IMAGE@$M_DIGEST"}; do
        if image_matches "$r"; then echo "$r"; return 0; fi
    done
    return 1
}

need_root() { [ "$(id -u)" = 0 ] || die "$1 needs root (it reads and restores the data volume): run it with sudo"; }

# ── --check ──────────────────────────────────────────────────────────────────────────────────────
do_check() {
    installed || true
    fetch_releases
    select_release
    say "Installed: ${INSTALLED:-unknown}${INSTALLED_IMAGE:+ (container $NAME, image ${INSTALLED_IMAGE:7:12})}"
    if [ -z "$LATEST" ]; then say "Latest:    no release found"; return 0; fi
    say "Latest:    $LATEST${LATEST_DATE:+ (published ${LATEST_DATE%%T*})}${LATEST_URL:+  $LATEST_URL}"
    [ -n "${LATEST_PATCH:-}" ] && say "           Android security patch $LATEST_PATCH"
    [ -n "${LATEST_DATA:-}" ] && say "           AI platform data $LATEST_DATA"
    [ -n "${DATA_LATEST:-}" ] && [ "${DATA_LATEST}" != "${LATEST_DATA:-}" ] &&
        say "AI platform data: $DATA_LATEST is available${DATA_URL:+  $DATA_URL}"
    if [ -z "$INSTALLED" ]; then
        $DOCKER container inspect "$NAME" >/dev/null 2>&1 && say "(cannot tell the installed version: the image has no version label)" ||
            say "(no container named $NAME on this host: --name <container>)"
        return 1
    fi
    if [ "${LATEST_NEWER:-0}" = 1 ]; then
        say "A newer release is available. Read the release notes, then: sudo $0$([ "$NAME" = kahlali ] || echo " --name $NAME")"
        return 10
    fi
    say "Up to date."
}

# ── state ────────────────────────────────────────────────────────────────────────────────────────
last_state() {   # newest state dir for this container
    ls -1d "$STATE_ROOT/$NAME"/*/ 2>/dev/null | sort | tail -1 | sed 's:/$::'
}
log_to() { exec > >(tee -a "$1/log.txt") 2>&1; }

# ── health ───────────────────────────────────────────────────────────────────────────────────────
health() {   # $1 = container; waits for Android boot_completed, then the console answering
    local c=$1 t0 st bc code
    t0=$(date +%s)
    pyeval console-port "$TMP/c.json"
    say "waiting up to ${HEALTH_TIMEOUT}s for Android to finish booting…"
    while :; do
        st=$($DOCKER container inspect -f '{{.State.Status}} {{.RestartCount}}' "$c" 2>/dev/null || echo "missing 0")
        case "$st" in running*) ;; *) say "container state: $st"; return 1 ;; esac
        bc=$($DOCKER exec "$c" /system/bin/getprop sys.boot_completed 2>/dev/null | tr -d '\r\n' || true)
        if [ "$bc" = 1 ]; then break; fi
        if [ $(( $(date +%s) - t0 )) -ge "$HEALTH_TIMEOUT" ]; then say "boot_completed not reached in ${HEALTH_TIMEOUT}s"; return 1; fi
        sleep "${CEL_UPDATE_POLL:-${LALI_UPDATE_POLL:-5}}"
    done
    say "boot_completed after $(( $(date +%s) - t0 ))s"
    if [ -n "$CONSOLE" ]; then
        while :; do
            code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "http://$CONSOLE/" || true)
            [ "$code" = 200 ] && { say "console http://$CONSOLE/ answers 200"; break; }
            if [ $(( $(date +%s) - t0 )) -ge "$HEALTH_TIMEOUT" ]; then say "console http://$CONSOLE/ not answering (last: $code)"; return 1; fi
            sleep 3
        done
    fi
    # stable for a short while (a crash loop would restart the container or drop boot_completed)
    sleep "${CEL_UPDATE_SETTLE:-${LALI_UPDATE_SETTLE:-15}}"
    st=$($DOCKER container inspect -f '{{.State.Status}}' "$c" 2>/dev/null || true)
    bc=$($DOCKER exec "$c" /system/bin/getprop sys.boot_completed 2>/dev/null | tr -d '\r\n' || true)
    [ "$st" = running ] && [ "$bc" = 1 ] || { say "not stable after boot (state=$st boot_completed=$bc)"; return 1; }
    say "Android reports version $($DOCKER exec "$c" /system/bin/getprop ro.cel.os.version 2>/dev/null | tr -d '\r\n' || echo '?')"
}

# ── data volume backup / restore ─────────────────────────────────────────────────────────────────
TAR_OPTS=(--numeric-owner --xattrs --xattrs-include='*' --acls)
safe_data_src() {   # refuse paths that are obviously not a volume
    local s=$1
    case "$s" in ''|/|/home|/root|/var|/var/lib|/etc|/usr|/data) refuse "refusing to touch data path '$s'" ;; esac
    [ -d "$s" ] || refuse "data path $s does not exist"
    [ "$(echo "$s" | tr -cd / | wc -c)" -ge 2 ] || refuse "data path $s is too close to /"
}
backup_data() {   # $1 = src, $2 = state dir
    local need avail
    need=$(du -sx --block-size=1 "$1" | cut -f1)
    avail=$(df --output=avail -B1 "$2" | tail -1 | tr -d ' ')
    [ "$avail" -gt $(( need + need / 20 + 104857600 )) ] ||
        refuse "not enough space for the data backup in $STATE_ROOT: need about $(( need / 1048576 )) MB, have $(( avail / 1048576 )) MB"
    # sockets under /data are recreated by Android at boot; tar skips them (not an error)
    tar "${TAR_OPTS[@]}" --warning=no-file-ignored -C "$1" -cpf "$2/data.tar" .
    (cd "$2" && sha256sum data.tar >data.tar.sha256)
    say "data backup: $2/data.tar ($(( $(stat -c %s "$2/data.tar") / 1048576 )) MB)"
}
restore_data() {   # $1 = src, $2 = state dir
    (cd "$2" && sha256sum -c --quiet data.tar.sha256) || refuse "the data backup in $2 is damaged (sha256 mismatch): not restoring"
    find "$1" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} +
    tar "${TAR_OPTS[@]}" -C "$1" -xpf "$2/data.tar"
    say "data restored from $2/data.tar"
}

# ── update ───────────────────────────────────────────────────────────────────────────────────────
do_update() {
    local dry=$1 dir prev cur_id ref args custom
    [ "$dry" = 1 ] || need_root "updating"   # first: without root nothing below could be finished anyway
    installed || die "no container named $NAME (use --name)"
    [ -n "$INSTALLED" ] || refuse "container $NAME runs an image without a version label (not a Kahlali release image)"
    [ "$(py vercmp "$INSTALLED" "$INSTALLED")" = 0 ] 2>/dev/null || refuse "installed version label '$INSTALLED' is not a version number"
    fetch_releases
    select_release
    [ -n "$LATEST" ] || die "no release found"
    if [ "$(py vercmp "$LATEST" "$INSTALLED")" -le 0 ]; then
        say "Installed $INSTALLED is not older than $LATEST: nothing to update (to go back, use --rollback)."
        return 0
    fi
    step "1. verify release $LATEST"
    verify_release
    say "signature: $SIGNED"
    say "image:     $M_IMAGE:$M_TAG  id ${M_IMAGE_ID:7:12}${M_DIGEST:+  digest ${M_DIGEST:7:12}}"
    [ -n "$M_PATCH" ] && say "security patch $M_PATCH"; [ -n "$M_DATA" ] && say "AI platform data $M_DATA"
    pyeval data-mount "$TMP/c.json"
    [ -n "$DATA_TYPE" ] || refuse "container $NAME has no volume at /data: nothing to keep, recreate it by hand"
    py run-args "$TMP/c.json" <($DOCKER image inspect "$INSTALLED_IMAGE") "$M_IMAGE:$M_TAG" >"$TMP/args" 2>"$TMP/args.err" ||
        { cat "$TMP/args.err" >&2; refuse "cannot reproduce the container settings"; }
    grep -q custom-cmd "$TMP/args.err" && say "note: $NAME has its own command line; it is kept on the new image"
    grep -q added-ulimit-nofile "$TMP/args.err" && say "note: $NAME had no open-file limit; the new container gets --ulimit nofile=32768:32768 (docker exec tools need it)"
    mapfile -d '' args <"$TMP/args"

    if [ "$dry" = 1 ]; then
        step "dry run: nothing below is executed"
        ref=$(local_candidate || true)
        if [ -n "$ref" ]; then say "2. pull: image already on this host ($ref)"
        else say "2. docker pull $M_IMAGE@${M_DIGEST:-<digest missing: cannot pull>}  (then check the layers match the signed manifest)"; fi
        say "3. docker stop $NAME"
        say "4. back up /data ($DATA_TYPE ${DATA_NAME:-$DATA_SRC}) to $STATE_ROOT/$NAME/<time>-$INSTALLED-to-$M_VERSION/data.tar"
        say "5. docker rename $NAME $NAME-pre-$M_VERSION-<HHMMSS>   (kept, stopped, for --rollback)"
        local shown=() x
        for x in "${args[@]}"; do case "$x" in *=*KEY*|CEL_ADB_KEYS=*|*PASSWORD*=*) shown+=("${x%%=*}=…") ;; *) shown+=("$x") ;; esac; done
        say "   docker create $(printf '%q ' "${shown[@]}")"
        say "   docker start $NAME"
        say "6. health check: boot_completed, then the console (timeout ${HEALTH_TIMEOUT}s); on failure, roll back automatically"
        return 0
    fi

    mkdir -p "$STATE_ROOT"
    exec 9>"$STATE_ROOT/.lock"
    flock -n 9 || die "another kahlali-update is running"
    dir="$STATE_ROOT/$NAME/$(date -u +%Y%m%dT%H%M%SZ)-$INSTALLED-to-$M_VERSION"
    mkdir -p "$dir"; chmod 700 "$STATE_ROOT" "$dir"
    log_to "$dir"
    cp "$TMP/release.json" "$dir/"; [ -f "$TMP/release.json.sig" ] && cp "$TMP/release.json.sig" "$dir/"
    cp "$TMP/c.json" "$dir/container.json"
    prev="$NAME-pre-$M_VERSION-$(date -u +%H%M%S)"
    py state-set "$dir/state.json" "status=started" "container=$NAME" "from=$INSTALLED" "to=$M_VERSION" \
        "from_image=$INSTALLED_IMAGE" "to_image=$M_IMAGE:$M_TAG" "prev_container=$prev" \
        "data_type=$DATA_TYPE" "data_name=$DATA_NAME" "data_src=$DATA_SRC" "signature=$SIGNED" \
        "restart_policy=$($DOCKER container inspect -f '{{.HostConfig.RestartPolicy.Name}}' "$NAME")" "tool=$VERSION_TOOL"

    step "2. get image $M_IMAGE:$M_TAG"
    if ref=$(local_candidate); then say "already on this host ($ref)"
    else
        [ -n "$M_DIGEST" ] || refuse "the manifest has no registry digest: cannot pull"
        $DOCKER pull "$M_IMAGE@$M_DIGEST"
        ref="$M_IMAGE@$M_DIGEST"
        image_matches "$ref" || refuse "the pulled image does not have the layers listed in the signed manifest"
    fi
    $DOCKER tag "$ref" "$M_IMAGE:$M_TAG"
    image_matches "$M_IMAGE:$M_TAG" || refuse "tag $M_IMAGE:$M_TAG does not point at the verified image"
    py state-set "$dir/state.json" "status=pulled"

    step "3. stop $NAME"
    $DOCKER stop -t 60 "$NAME" >/dev/null
    step "4. back up the data volume"
    safe_data_src "$DATA_SRC"
    backup_data "$DATA_SRC" "$dir"
    py state-set "$dir/state.json" "status=backed_up"

    step "5. recreate $NAME on $M_IMAGE:$M_TAG with the same volume"
    $DOCKER rename "$NAME" "$prev"
    $DOCKER update --restart no "$prev" >/dev/null
    if ! $DOCKER create "${args[@]}" >/dev/null || ! $DOCKER start "$NAME" >/dev/null; then
        say "could not start the new container: restoring the previous one"
        rollback_from "$dir" failed_start; return 4
    fi
    py state-set "$dir/state.json" "status=recreated"

    step "6. health check"
    if health "$NAME"; then
        py state-set "$dir/state.json" "status=updated" "finished=$(date -u +%FT%TZ)"
        say; say "Updated $NAME: $INSTALLED -> $M_VERSION."
        say "Previous container kept (stopped) as $prev; data backup in $dir."
        say "To go back: sudo $0 --rollback$([ "$NAME" = kahlali ] || echo " --name $NAME")"
        return 0
    fi
    if [ "$AUTO_ROLLBACK" = 1 ]; then
        say "health check failed: rolling back to $INSTALLED"
        rollback_from "$dir" health_failed
        return 4
    fi
    py state-set "$dir/state.json" "status=unhealthy"
    say "health check failed; left as is (--no-auto-rollback). To go back: sudo $0 --rollback --name $NAME"
    return 1
}

# ── rollback ─────────────────────────────────────────────────────────────────────────────────────
rollback_from() {   # $1 = state dir, $2 = reason
    local dir=$1 why=$2
    pyeval state-get "$dir/state.json" status from to prev_container data_src restart_policy from_image || die "cannot read $dir/state.json"
    case "$S_STATUS" in rolled_back*) refuse "$dir was already rolled back" ;; started|pulled) say "update had not stopped $NAME: nothing to restore"; py state-set "$dir/state.json" "status=abandoned"; return 0 ;; esac
    $DOCKER container inspect "$S_PREV_CONTAINER" >/dev/null 2>&1 || refuse "previous container $S_PREV_CONTAINER is gone: cannot roll back automatically"
    [ -f "$dir/data.tar" ] || refuse "no data backup in $dir"
    step "roll back $NAME to $S_FROM (reason: $why)"
    if $DOCKER container inspect "$NAME" >/dev/null 2>&1; then
        local cur
        cur=$($DOCKER container inspect -f '{{.Id}}' "$NAME")
        if [ "$cur" != "$($DOCKER container inspect -f '{{.Id}}' "$S_PREV_CONTAINER")" ]; then
            $DOCKER stop -t 60 "$NAME" >/dev/null 2>&1 || true
            $DOCKER rm "$NAME" >/dev/null
            say "removed the $S_TO container (the image $S_TO stays; docker image rm it if you do not need it)"
        fi
    fi
    $DOCKER stop -t 60 "$S_PREV_CONTAINER" >/dev/null 2>&1 || true
    safe_data_src "$S_DATA_SRC"
    restore_data "$S_DATA_SRC" "$dir"
    $DOCKER rename "$S_PREV_CONTAINER" "$NAME"
    $DOCKER update --restart "${S_RESTART_POLICY:-no}" "$NAME" >/dev/null
    $DOCKER start "$NAME" >/dev/null
    py state-set "$dir/state.json" "status=rolled_back_$why" "rolled_back=$(date -u +%FT%TZ)"
    $DOCKER container inspect "$NAME" >"$TMP/c.json"
    if HEALTH_TIMEOUT=$ROLLBACK_TIMEOUT health "$NAME"; then say "Rolled back: $NAME runs $S_FROM again with the data from before the update."
    else say "Rolled back, but the health check of $S_FROM also failed: check 'docker logs $NAME'"; return 1; fi
}

do_rollback() {
    need_root "--rollback"
    local dir
    dir=$(last_state) || true
    [ -n "$dir" ] || die "no update recorded for $NAME in $STATE_ROOT"
    mkdir -p "$STATE_ROOT"; exec 9>"$STATE_ROOT/.lock"; flock -n 9 || die "another kahlali-update is running"
    log_to "$dir"
    rollback_from "$dir" requested
}

do_list() {
    local d
    for d in $(ls -1d "$STATE_ROOT/$NAME"/*/ 2>/dev/null | sort); do
        pyeval state-get "$d/state.json" status from to prev_container || continue
        printf '%s  %s -> %s  %s  (previous container %s)\n' "$(basename "$d")" "$S_FROM" "$S_TO" "$S_STATUS" "$S_PREV_CONTAINER"
    done
    [ -n "${d:-}" ] || say "no updates recorded for $NAME"
    [ -z "${d:-}" ] || say "--rollback restores the last line."
}

case "$MODE" in
    check) do_check ;;
    dry-run) do_update 1 ;;
    update) do_update 0 ;;
    rollback) do_rollback ;;
    list) do_list ;;
esac
