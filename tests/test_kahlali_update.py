#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 Hsin-Hsien Lee
"""kahlali-update.sh against a fake docker (tests/fake_docker.py) and a fake GitHub Releases list.

Run: python3 -m unittest discover -s tests   (Linux: the script uses GNU tar/du/df/stat; needs ssh-keygen)
Nothing here talks to the network or to a real Docker daemon.
"""
import json, os, platform, re, shutil, subprocess, tempfile, unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(os.path.dirname(HERE), "kahlali-update.sh")
FAKE = os.path.join(HERE, "fake_docker.py")
L1, L2 = "sha256:" + "1" * 64, "sha256:" + "2" * 64
OLD, NEW = "sha256:" + "a" * 64, "sha256:" + "b" * 64
CMD = ["androidboot.example=1", "androidboot.cel.gpu=guest"]
REPO = "ghcr.io/example/kahlali-container"


@unittest.skipUnless(platform.system() == "Linux" and shutil.which("ssh-keygen"), "needs Linux userland and ssh-keygen")
class KahlaliUpdateTest(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.mkdtemp(prefix="kahlali-update-test-")
        self.bin = os.path.join(self.t, "bin"); os.makedirs(self.bin)
        with open(os.path.join(self.bin, "docker"), "w") as f: f.write('#!/bin/sh\nexec python3 "%s" "$@"\n' % FAKE)
        with open(os.path.join(self.bin, "id"), "w") as f:   # pretend to be root (the script refuses otherwise)
            f.write('#!/bin/sh\n[ "$1" = -u ] && { echo 0; exit 0; }\nexec /usr/bin/id "$@"\n')
        for n in ("docker", "id"): os.chmod(os.path.join(self.bin, n), 0o755)
        self.st = os.path.join(self.t, "docker.json")
        self.state = {
            "arch": "aarch64",
            "images": {
                OLD: {"Layers": [L1], "Cmd": CMD, "Labels": {"org.opencontainers.image.version": "1.0.0"}},
                NEW: {"Layers": [L2], "Cmd": CMD, "Labels": {"org.opencontainers.image.version": "1.0.1", "fake.osv": "1.0.1"}},
            },
            "tags": {REPO + ":1.0.0": OLD, REPO + ":1.0.1": NEW},
            "containers": {}, "registry": {},
        }
        self.save()
        self.env = dict(os.environ, PATH=self.bin + ":" + os.environ["PATH"], FAKE_DOCKER_STATE=self.st,
                        CEL_UPDATE_STATE_DIR=os.path.join(self.t, "state"), CEL_UPDATE_SETTLE="0", CEL_UPDATE_POLL="0",
                        CEL_RELEASE_KEYS=os.path.join(self.t, "keys.txt"),
                        CEL_RELEASES_URL="file://" + os.path.join(self.t, "releases.json"))
        # the user's container, created the way the README said before --ulimit nofile was added (2026-11-21)
        self.docker("create", "--name", "kahlali", "--privileged", "--restart", "unless-stopped", "--cpus", "4",
                    "-p", "127.0.0.1:5555:5555", "--mount", "type=volume,src=kahlali-data,dst=/data",
                    "-e", "CEL_ADB_KEYS=QAAAAfakekey user@host", REPO + ":1.0.0")
        self.docker("start", "kahlali")
        self.vol = os.path.join(self.st + ".d", "volumes", "kahlali-data", "_data")
        os.makedirs(os.path.join(self.vol, "misc"), exist_ok=True)
        self.write_data("v1")
        # release signing key (throwaway, this test only)
        self.key = os.path.join(self.t, "relkey")
        subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-C", "test-release", "-f", self.key], check=True)
        with open(self.env["CEL_RELEASE_KEYS"], "w") as f: f.write("# test\n" + open(self.key + ".pub").read())
        self.release("1.0.1", NEW, [L2])

    def tearDown(self):
        shutil.rmtree(self.t, ignore_errors=True)

    # ── helpers ──
    def save(self):
        with open(self.st, "w") as f: json.dump(self.state, f)

    def load(self):
        with open(self.st) as f: return json.load(f)

    def docker(self, *a):
        return subprocess.run(["python3", FAKE] + list(a), env=dict(os.environ, FAKE_DOCKER_STATE=self.st),
                              check=True, capture_output=True, text=True).stdout

    def write_data(self, v):
        with open(os.path.join(self.vol, "misc", "marker"), "w") as f: f.write(v)

    def read_data(self):
        return open(os.path.join(self.vol, "misc", "marker")).read()

    def release(self, ver, image_id, layers, digest=None, sign=True, tamper=False, extra=None, base=None):
        m = {"schema": "cel.release.v1", "name": "kahlali-container", "version": ver, "image": REPO, "image_id": image_id,
             "digest": digest, "platform": "linux/arm64", "rootfs_layers": layers, "security_patch": "2026-09-01",
             "data_version": None}
        m.update(extra or {})
        # base: manifest named kahlali-container-<ver>-a<base>.release.json; None = the older name without a base
        mp = os.path.join(self.t, "kahlali-container-%s%s.release.json" % (ver, "-a%s" % base if base else ""))
        with open(mp, "w") as f: json.dump(m, f)
        if os.path.exists(mp + ".sig"): os.remove(mp + ".sig")
        if sign:
            subprocess.run(["ssh-keygen", "-q", "-Y", "sign", "-f", self.key, "-n", "kahlali-release", mp], check=True,
                           capture_output=True, stdin=subprocess.DEVNULL, timeout=30)
        if tamper:
            m["image_id"] = "sha256:" + "c" * 64
            with open(mp, "w") as f: json.dump(m, f)
        rel = [{"tag_name": "v" + ver, "draft": False, "prerelease": False, "html_url": "https://example.invalid/r/v" + ver,
                "published_at": "2026-11-20T00:00:00Z",
                "body": "<!-- kahlali-release: version=%s security_patch=2026-09-01 -->\nnotes" % ver,
                "assets": [{"name": os.path.basename(mp), "browser_download_url": "file://" + mp},
                           {"name": os.path.basename(mp) + ".sig", "browser_download_url": "file://" + mp + ".sig"}]},
               {"tag_name": "v1.0.0", "draft": False, "prerelease": False, "body": "", "assets": []},
               {"tag_name": "v9.9.9", "draft": True, "prerelease": False, "body": "", "assets": []},
               {"tag_name": "v2.0.0-rc1", "draft": False, "prerelease": True, "body": "", "assets": []}]
        with open(os.path.join(self.t, "releases.json"), "w") as f: json.dump(rel, f)

    def run_update(self, *a, timeout=120):
        return subprocess.run(["bash", SCRIPT] + list(a), env=self.env, capture_output=True, text=True, timeout=timeout)

    def container(self, name):
        s = self.load()
        for c in s["containers"].values():
            if c["Name"] == "/" + name: return c
        return None

    def calls(self):
        p = self.st + ".log"
        return open(p).read().splitlines() if os.path.exists(p) else []

    # ── --check ──
    def test_check_newer(self):
        r = self.run_update("--check")
        self.assertEqual(r.returncode, 10, r.stdout + r.stderr)
        self.assertIn("Installed: 1.0.0", r.stdout)
        self.assertIn("Latest:    1.0.1", r.stdout)
        self.assertNotIn("2.0.0", r.stdout)   # pre-release ignored without --pre
        self.assertNotIn("9.9.9", r.stdout)   # drafts ignored

    def test_check_pre(self):
        r = self.run_update("--check", "--pre")
        self.assertIn("2.0.0-rc1", r.stdout)

    def test_check_up_to_date(self):
        self.release("1.0.0", OLD, [L1])
        r = self.run_update("--check")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("Up to date", r.stdout)

    def test_check_offline_fails_cleanly(self):
        self.env["CEL_RELEASES_URL"] = "file:///nonexistent/releases.json"
        r = self.run_update("--check")
        self.assertEqual(r.returncode, 1)
        self.assertIn("could not read the release list", r.stderr)

    def test_unconfigured_placeholder(self):
        # A copy whose repository is still the placeholder (as in the source tree before export) must stop
        # before any download. The published script has the real repository filled in, so the test runs a
        # rewritten copy instead of the script itself: without CEL_RELEASES_URL the real one would ask GitHub.
        ph = "{" * 2 + "CEL_GITHUB_REPO" + "}" * 2   # spelled out at run time: the export fills the literal one
        src = open(SCRIPT).read()
        cp, n = re.subn(r"(?m)^GITHUB_REPO='[^']*'", "GITHUB_REPO='%s'" % ph, src)
        self.assertEqual(n, 1, "GITHUB_REPO line not found in kahlali-update.sh")
        copy = os.path.join(self.t, "kahlali-update.sh")
        with open(copy, "w") as f: f.write(cp)
        del self.env["CEL_RELEASES_URL"]
        with open(os.path.join(self.bin, "curl"), "w") as f:   # any download attempt fails the test loudly
            f.write('#!/bin/sh\necho "curl called: $*" >&2\nexit 99\n')
        os.chmod(os.path.join(self.bin, "curl"), 0o755)
        r = subprocess.run(["bash", copy, "--check"], env=self.env, capture_output=True, text=True, timeout=60)
        self.assertEqual(r.returncode, 1, r.stdout + r.stderr)
        self.assertIn("not configured", r.stderr)
        self.assertNotIn("curl called", r.stderr)

    # ── names from before the rename (2026-11-26; legacy name, still accepted in 1.1) ──
    def test_legacy_names(self):
        self.docker("rename", "kahlali", "lali")   # legacy name
        for k in ("UPDATE_STATE_DIR", "UPDATE_SETTLE", "UPDATE_POLL", "RELEASE_KEYS", "RELEASES_URL"):
            self.env["LALI_" + k] = self.env.pop("CEL_" + k)   # legacy name
        r = self.run_update("--dry-run")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("using the container named lali", r.stdout)   # legacy name
        self.assertIn("docker stop lali", r.stdout)   # legacy name
        self.assertIn("signature: ok", r.stdout)
        self.assertIn("LALI_RELEASES_URL is an old name", r.stderr)   # legacy name: one-line hint

    # ── --dry-run ──
    def test_dry_run_changes_nothing(self):
        before, n0 = self.load(), len(self.calls())
        r = self.run_update("--dry-run")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("signature: ok", r.stdout)
        self.assertIn("docker stop kahlali", r.stdout)
        self.assertIn("kahlali-pre-1.0.1-<HHMMSS>", r.stdout)   # 跟實際改名一致（帶時間後綴）
        self.assertIn("CEL_ADB_KEYS=…", r.stdout)
        self.assertNotIn("fakekey", r.stdout)
        self.assertEqual(self.load()["containers"], before["containers"])
        self.assertFalse([c for c in self.calls()[n0:] if c.split()[0] in ("stop", "create", "rename", "start", "pull", "tag", "rm", "update")])
        self.assertFalse(os.path.exists(self.env["CEL_UPDATE_STATE_DIR"]))

    # ── signature ──
    def test_unset_key_refuses(self):
        with open(self.env["CEL_RELEASE_KEYS"], "w") as f: f.write("# none yet\nUNSET\n")
        r = self.run_update()
        self.assertEqual(r.returncode, 3, r.stdout + r.stderr)
        self.assertIn("UNSET", r.stderr)
        self.assertEqual(self.container("kahlali")["Image"], OLD)

    def test_bad_signature_refuses(self):
        self.release("1.0.1", NEW, [L2], tamper=True)
        r = self.run_update()
        self.assertEqual(r.returncode, 3, r.stdout + r.stderr)
        self.assertIn("does not verify", r.stderr)
        self.assertEqual(self.container("kahlali")["State"]["Status"], "running")

    def test_wrong_key_refuses(self):
        other = os.path.join(self.t, "other")
        subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", other], check=True)
        with open(self.env["CEL_RELEASE_KEYS"], "w") as f: f.write(open(other + ".pub").read())
        r = self.run_update()
        self.assertEqual(r.returncode, 3, r.stdout + r.stderr)

    def test_missing_sig_refuses(self):
        self.release("1.0.1", NEW, [L2], sign=False)
        r = self.run_update()
        self.assertEqual(r.returncode, 1, r.stdout + r.stderr)   # .sig asset URL exists but the file does not
        self.assertEqual(self.container("kahlali")["Image"], OLD)

    def test_insecure_skip_verify_is_loud(self):
        with open(self.env["CEL_RELEASE_KEYS"], "w") as f: f.write("UNSET\n")
        r = self.run_update("--insecure-skip-verify")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("NOT checked", r.stdout + r.stderr)
        self.assertEqual(self.container("kahlali")["Image"], NEW)

    def test_manifest_layers_must_match_image(self):
        self.release("1.0.1", NEW, ["sha256:" + "9" * 64])
        r = self.run_update()
        self.assertEqual(r.returncode, 3, r.stdout + r.stderr)   # no local image matches, no digest to pull
        self.assertEqual(self.container("kahlali")["Image"], OLD)

    def test_same_layers_other_config_refused(self):
        # an image with the right layers but a different config (e.g. another entrypoint) under the release tag
        s = self.load()
        evil = "sha256:" + "e" * 64
        s["images"][evil] = dict(s["images"].pop(NEW), Entrypoint=["/bin/sh"])
        s["tags"][REPO + ":1.0.1"] = evil
        self.state = s; self.save()
        r = self.run_update()
        self.assertEqual(r.returncode, 3, r.stdout + r.stderr)
        self.assertEqual(self.container("kahlali")["Image"], OLD)

    def test_wrong_platform_refuses(self):
        self.release("1.0.1", NEW, [L2], extra={"platform": "linux/amd64"})
        r = self.run_update()
        self.assertEqual(r.returncode, 3, r.stdout + r.stderr)

    # ── update + rollback ──
    def test_update_then_rollback(self):
        r = self.run_update()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        c = self.container("kahlali")
        self.assertEqual(c["Image"], NEW)
        self.assertEqual(c["State"]["Status"], "running")
        self.assertTrue(c["HostConfig"]["Privileged"])
        self.assertEqual(c["HostConfig"]["RestartPolicy"]["Name"], "unless-stopped")
        self.assertEqual(c["HostConfig"]["NanoCpus"], 4000000000)
        self.assertEqual(c["HostConfig"]["PortBindings"], {"5555/tcp": [{"HostIp": "127.0.0.1", "HostPort": "5555"}]})
        self.assertIn("CEL_ADB_KEYS=QAAAAfakekey user@host", c["Config"]["Env"])
        self.assertEqual(c["Config"]["Cmd"], CMD)
        # no ulimit on the old container -> the new one gets the README default
        self.assertEqual(c["HostConfig"]["Ulimits"], [{"Name": "nofile", "Soft": 32768, "Hard": 32768}])
        self.assertIn("--ulimit nofile=32768:32768", r.stdout)
        self.assertEqual([m["Name"] for m in c["Mounts"]], ["kahlali-data"])
        self.assertEqual(self.read_data(), "v1")
        prev = [x for x in self.load()["containers"].values() if x["Name"].startswith("/kahlali-pre-1.0.1-")]
        self.assertEqual(len(prev), 1)
        self.assertEqual(prev[0]["HostConfig"]["RestartPolicy"]["Name"], "no")
        self.assertEqual(prev[0]["State"]["Status"], "exited")
        sd = os.path.join(self.env["CEL_UPDATE_STATE_DIR"], "kahlali")
        (d,) = os.listdir(sd)
        st = json.load(open(os.path.join(sd, d, "state.json")))
        self.assertEqual(st["status"], "updated")
        self.assertTrue(os.path.exists(os.path.join(sd, d, "data.tar")))
        # the new version writes to /data; rolling back must bring back the data from before the update
        self.write_data("v2")
        lst = self.run_update("--list")
        self.assertIn("1.0.0 -> 1.0.1  updated", lst.stdout)
        r = self.run_update("--rollback")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        c = self.container("kahlali")
        self.assertEqual(c["Image"], OLD)
        self.assertEqual(c["State"]["Status"], "running")
        self.assertEqual(c["HostConfig"]["RestartPolicy"]["Name"], "unless-stopped")
        self.assertEqual(self.read_data(), "v1")
        self.assertEqual(len(self.load()["containers"]), 1)
        r = self.run_update("--rollback")
        self.assertEqual(r.returncode, 3)   # already rolled back

    def test_health_failure_rolls_back(self):
        self.state = self.load()
        self.state["images"][NEW]["Labels"]["fake.boot"] = "0"
        self.save()
        r = self.run_update("--health-timeout", "1")
        self.assertEqual(r.returncode, 4, r.stdout + r.stderr)
        self.assertIn("rolling back", r.stdout)
        c = self.container("kahlali")
        self.assertEqual(c["Image"], OLD)
        self.assertEqual(c["State"]["Status"], "running")
        self.assertEqual(self.read_data(), "v1")

    def test_pull_by_digest(self):
        self.state = self.load()
        dg = "sha256:" + "d" * 64
        img = dict(self.state["images"].pop(NEW), RepoDigests=[REPO + "@" + dg])
        self.state["registry"] = {NEW: img}
        del self.state["tags"][REPO + ":1.0.1"]
        self.save()
        self.release("1.0.1", NEW, [L2], digest=dg)
        r = self.run_update()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("pull " + REPO + "@" + dg, "\n".join(self.calls()))
        self.assertEqual(self.container("kahlali")["Image"], NEW)

    def test_new_manifest_name_and_tag(self):
        # manifest named -a16, image tag from the manifest's "tag" (1.0.1-a16), not its version
        st = self.load(); st["tags"][REPO + ":1.0.1-a16"] = st["tags"].pop(REPO + ":1.0.1"); self.state = st; self.save()
        self.release("1.0.1", NEW, [L2], base="16", extra={"android_base": "16", "tag": "1.0.1-a16"})
        r = self.run_update()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(self.container("kahlali")["Image"], NEW)
        self.assertIn(REPO + ":1.0.1-a16", r.stdout)
        self.assertNotIn(REPO + ":1.0.1", self.load()["tags"])

    def test_other_android_base_refused(self):
        # the installed image has no io.lali.android_base label = Android 16; an Android 17 release is refused
        self.release("1.0.1", NEW, [L2], base="17", extra={"android_base": "17", "tag": "1.0.1-a17"})
        r = self.run_update()
        self.assertNotEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(self.container("kahlali")["Image"], OLD)
        # once the installed image says io.lali.android_base=17, the same Android 17 manifest is accepted
        st = self.load()
        st["images"][OLD]["Labels"]["io.lali.android_base"] = "17"; self.state = st; self.save()
        r = self.run_update("--dry-run")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_not_newer_does_nothing(self):
        self.release("1.0.0", OLD, [L1])
        r = self.run_update()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("nothing to update", r.stdout)

    def test_anonymous_volume_refused(self):
        s = self.load()
        c = [x for x in s["containers"].values() if x["Name"] == "/kahlali"][0]
        c["Mounts"][0]["Name"] = "f" * 64
        self.state = s; self.save()
        r = self.run_update()
        self.assertEqual(r.returncode, 3, r.stdout + r.stderr)
        self.assertIn("anonymous volume", r.stderr)

    def test_custom_cmd_kept(self):
        s = self.load()
        c = [x for x in s["containers"].values() if x["Name"] == "/kahlali"][0]
        c["Config"]["Cmd"] = CMD + ["androidboot.cel.display=1920x1080@30"]
        self.state = s; self.save()
        r = self.run_update()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("own command line", r.stdout)
        self.assertEqual(self.container("kahlali")["Config"]["Cmd"][-1], "androidboot.cel.display=1920x1080@30")

    def test_ulimits_kept(self):
        s = self.load()
        c = [x for x in s["containers"].values() if x["Name"] == "/kahlali"][0]
        c["HostConfig"]["Ulimits"] = [{"Name": "nofile", "Soft": 4096, "Hard": 8192}, {"Name": "core", "Soft": 0, "Hard": 0}]
        self.state = s; self.save()
        r = self.run_update()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertNotIn("no open-file limit", r.stdout)
        self.assertEqual(self.container("kahlali")["HostConfig"]["Ulimits"],
                         [{"Name": "nofile", "Soft": 4096, "Hard": 8192}, {"Name": "core", "Soft": 0, "Hard": 0}])

    def test_needs_root(self):
        os.remove(os.path.join(self.bin, "id"))
        r = self.run_update()
        if os.geteuid() != 0:
            self.assertEqual(r.returncode, 1)
            self.assertIn("needs root", r.stderr)

    def test_needs_root_comes_first(self):
        # without sudo the first message is "needs root", even when the container or its label is the problem
        os.remove(os.path.join(self.bin, "id"))
        if os.geteuid() == 0: self.skipTest("runs as root")
        for args in ((), ("--name", "nope")):
            r = self.run_update(*args)
            self.assertEqual(r.returncode, 1, r.stdout + r.stderr)
            self.assertIn("needs root", r.stderr)
            self.assertNotIn("no container named", r.stderr)
        st = self.load()   # an image without a version label: still "needs root" first
        st["images"][OLD]["Labels"] = {}
        self.state = st; self.save()
        r = self.run_update()
        self.assertEqual(r.returncode, 1, r.stdout + r.stderr)
        self.assertIn("needs root", r.stderr)
        self.assertNotIn("version label", r.stderr)


class UsageTest(unittest.TestCase):
    """-h prints the header comment and nothing after it (runs anywhere bash runs; no docker, no root)."""

    def test_help_is_the_header_only(self):
        r = subprocess.run(["bash", SCRIPT, "-h"], capture_output=True, text=True, timeout=30)
        self.assertEqual(r.returncode, 0, r.stderr)
        lines = r.stdout.rstrip("\n").splitlines()
        self.assertTrue(lines[0].startswith("kahlali-update.sh"), lines[0])
        self.assertIn("the previous version was restored.", lines[-1])   # last line of "Exit codes"
        self.assertNotIn("set -euo pipefail", r.stdout)
        self.assertFalse(any(ln.startswith("#") for ln in lines), "comment markers are stripped")

    def test_unknown_option_prints_usage(self):
        r = subprocess.run(["bash", SCRIPT, "--no-such-option"], capture_output=True, text=True, timeout=30)
        self.assertEqual(r.returncode, 2)
        self.assertNotIn("set -euo pipefail", r.stdout)


if __name__ == "__main__":
    unittest.main()
