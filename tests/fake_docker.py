#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 Hsin-Hsien Lee
"""A tiny stand-in for the docker CLI, enough for kahlali-update.sh and release-container.sh tests.

State lives in $FAKE_DOCKER_STATE (JSON): images {id: {...}}, tags {ref: id}, containers {id: {...}},
volumes dir $FAKE_DOCKER_STATE.d/volumes/<name>. Every call is appended to $FAKE_DOCKER_STATE.log.
An image whose label fake.boot is "0" never reaches boot_completed (to test the health check).
"""
import hashlib, json, os, re, sys, time

ST = os.environ["FAKE_DOCKER_STATE"]
VOLS = ST + ".d/volumes"


def load():
    with open(ST) as f: return json.load(f)


def save(s):
    with open(ST + ".tmp", "w") as f: json.dump(s, f, indent=1)
    os.replace(ST + ".tmp", ST)


def die(msg, code=1):
    sys.stderr.write("Error: " + msg + "\n"); sys.exit(code)


def resolve_image(s, ref):
    if ref in s["images"]: return ref
    if ref in s["tags"]: return s["tags"][ref]
    if "@" in ref:
        for i, im in s["images"].items():
            if ref in im.get("RepoDigests", []): return i
    if ":" not in ref.split("/")[-1] and ref + ":latest" in s["tags"]: return s["tags"][ref + ":latest"]
    return None


def find_container(s, ref):
    for cid, c in s["containers"].items():
        if cid == ref or c["Name"] == "/" + ref or cid.startswith(ref) and len(ref) >= 12: return cid
    return None


def image_json(s, iid):
    im = s["images"][iid]
    return {"Id": iid, "RepoTags": [t for t, v in s["tags"].items() if v == iid], "RepoDigests": im.get("RepoDigests", []),
            "Architecture": im.get("Architecture", "arm64"), "Created": "2026-11-16T00:00:00Z",
            "Config": {"Env": im.get("Env"), "Cmd": im.get("Cmd"), "Entrypoint": im.get("Entrypoint", ["/init"]),
                       "Labels": im.get("Labels") or {}},
            "RootFS": {"Type": "layers", "Layers": im["Layers"]}}


def render(tpl, obj):
    def get(path):
        v = obj
        for p in path.strip(".").split("."):
            if p == "": continue
            v = v.get(p) if isinstance(v, dict) else None
        return v

    def one(m):
        e = m.group(1).strip()
        mi = re.match(r'index (\S+) "([^"]+)"', e)
        if mi:
            d = get(mi.group(1)) or {}
            v = d.get(mi.group(2))
            return "<no value>" if v is None else str(v)
        mj = re.match(r'join (\S+) "([^"]*)"', e)
        if mj: return mj.group(2).join(get(mj.group(1)) or [])
        mr = re.match(r"range (\S+)", e)
        if mr: return "\n".join(get(mr.group(1)) or []) + ("\n" if get(mr.group(1)) else "")
        if e in ("println .", "end"): return ""
        if e.startswith("json "): return json.dumps(get(e[5:]))
        v = get(e)
        return "" if v is None else (str(v).lower() if isinstance(v, bool) else str(v))
    return re.sub(r"\{\{(.*?)\}\}", one, tpl)


def fmt_arg(args):
    if args and args[0] in ("-f", "--format"): return args[1], args[2:]
    return None, args


VALUE_FLAGS = {"--name", "--restart", "--cpus", "--cpuset-cpus", "--memory", "--memory-swap", "--shm-size", "--security-opt",
               "--cap-add", "--cap-drop", "--device", "--device-cgroup-rule", "--add-host", "--tmpfs", "--sysctl", "--network",
               "--ip", "--ip6", "--hostname", "-p", "--mount", "-e", "--label", "--entrypoint", "-v", "--ulimit"}


def create(s, args):
    o = {"env": [], "ports": {}, "mounts": [], "labels": {}, "secopt": [], "ulimits": []}
    i = 0
    name = None
    while i < len(args) and args[i].startswith("-"):
        a = args[i]
        if a in VALUE_FLAGS:
            v = args[i + 1]; i += 2
            if a == "--name": name = v
            elif a == "-e": o["env"].append(v)
            elif a == "--label": k, _, val = v.partition("="); o["labels"][k] = val
            elif a == "--security-opt": o["secopt"].append(v)
            elif a == "--restart": o["restart"] = v
            elif a == "--ulimit":
                n, _, lim = v.partition("="); soft, _, hard = lim.partition(":")
                o["ulimits"].append({"Name": n, "Soft": int(soft), "Hard": int(hard or soft)})
            elif a == "--cpus": o["cpus"] = float(v)
            elif a == "-p":
                parts = v.split(":")
                port = parts[-1] + ("" if "/" in parts[-1] else "/tcp")
                hip, hp = (parts[0], parts[1]) if len(parts) == 3 else ("", parts[0])
                o["ports"].setdefault(port, []).append({"HostIp": hip, "HostPort": hp})
            elif a in ("--mount", "-v"):
                if a == "-v":
                    src, dst = v.split(":")[:2]; kv = {"type": "bind" if src.startswith("/") else "volume", "src": src, "dst": dst}
                else:
                    kv = dict(x.split("=", 1) if "=" in x else (x, "1") for x in v.split(","))
                o["mounts"].append(kv)
        else:
            o[a] = True; i += 1
    if i >= len(args): die("no image")
    ref, cmd = args[i], args[i + 1:]
    iid = resolve_image(s, ref)
    if not iid: die("No such image: " + ref, 125)
    if name and find_container(s, name): die('Conflict. The container name "/%s" is already in use' % name, 125)
    cid = hashlib.sha256(("%s%s%f" % (name, ref, time.time())).encode()).hexdigest()
    im = s["images"][iid]
    mounts = []
    for m in o["mounts"]:
        if m["type"] == "volume":
            src = os.path.join(VOLS, m["src"], "_data"); os.makedirs(src, exist_ok=True)
            mounts.append({"Type": "volume", "Name": m["src"], "Source": src, "Destination": m["dst"], "RW": "readonly" not in m})
        else:
            mounts.append({"Type": "bind", "Source": m["src"], "Destination": m["dst"], "RW": "readonly" not in m})
    rp = o.get("restart", "no")
    s["containers"][cid] = {
        "Id": cid, "Name": "/" + (name or cid[:12]), "Image": iid,
        "State": {"Status": "created", "Running": False}, "RestartCount": 0,
        "Config": {"Image": ref, "Hostname": cid[:12], "Env": (im.get("Env") or []) + o["env"],
                   "Cmd": cmd or im.get("Cmd"), "Entrypoint": im.get("Entrypoint", ["/init"]),
                   "Labels": dict(im.get("Labels") or {}, **o["labels"])},
        "HostConfig": {"Privileged": bool(o.get("--privileged")), "RestartPolicy": {"Name": rp.split(":")[0], "MaximumRetryCount": 0},
                       "NanoCpus": int(o.get("cpus", 0) * 1e9), "PortBindings": o["ports"], "SecurityOpt": o["secopt"] or None,
                       "NetworkMode": "bridge", "Ulimits": o["ulimits"] or None},
        "Mounts": mounts, "NetworkSettings": {"Networks": {"bridge": {}}},
    }
    save(s)
    print(cid)


def main():
    a = sys.argv[1:]
    with open(ST + ".log", "a") as f: f.write(" ".join(a) + "\n")
    s = load()
    if not a: die("usage")
    cmd, rest = a[0], a[1:]
    if cmd == "info":
        f, _ = fmt_arg(rest); print(render(f, {"Architecture": s.get("arch", "aarch64")})); return
    if cmd in ("container", "image") and rest and rest[0] == "inspect" or cmd == "inspect":
        kind = cmd if cmd != "inspect" else "any"
        f, refs = fmt_arg(rest[1:] if cmd != "inspect" else rest)
        objs = []
        for r in refs:
            cid = find_container(s, r) if kind in ("container", "any") else None
            if cid: objs.append(s["containers"][cid]); continue
            iid = resolve_image(s, r) if kind in ("image", "any") else None
            if iid: objs.append(image_json(s, iid)); continue
            die("No such object: " + r)
        if f: print("\n".join(render(f, o) for o in objs))
        else: print(json.dumps(objs, indent=1))
        return
    if cmd == "create": create(s, rest); return
    if cmd == "run": die("run is not supported by the fake")
    if cmd in ("start", "stop", "rm", "update", "rename", "exec", "tag", "pull", "build", "cp", "rmi"):
        pass
    if cmd == "start":
        cid = find_container(s, rest[-1]) or die("No such container: " + rest[-1])
        s["containers"][cid]["State"] = {"Status": "running", "Running": True}; save(s); print(rest[-1]); return
    if cmd == "stop":
        cid = find_container(s, rest[-1]) or die("No such container: " + rest[-1])
        s["containers"][cid]["State"] = {"Status": "exited", "Running": False}; save(s); print(rest[-1]); return
    if cmd == "rm":
        cid = find_container(s, rest[-1]) or die("No such container: " + rest[-1])
        if s["containers"][cid]["State"]["Running"] and "-f" not in rest: die("container is running")
        del s["containers"][cid]; save(s); print(rest[-1]); return
    if cmd == "rename":
        cid = find_container(s, rest[0]) or die("No such container: " + rest[0])
        if find_container(s, rest[1]): die("name in use")
        s["containers"][cid]["Name"] = "/" + rest[1]; save(s); return
    if cmd == "update":
        cid = find_container(s, rest[-1]) or die("No such container")
        if "--restart" in rest: s["containers"][cid]["HostConfig"]["RestartPolicy"]["Name"] = rest[rest.index("--restart") + 1]
        save(s); print(rest[-1]); return
    if cmd == "exec":
        args = [x for x in rest if not x.startswith("-")]
        cid = find_container(s, args[0]) or die("No such container")
        c = s["containers"][cid]
        if not c["State"]["Running"]: die("container is not running")
        lab = s["images"][c["Image"]].get("Labels") or {}
        if args[1:] == ["/system/bin/getprop", "sys.boot_completed"]: print("1" if lab.get("fake.boot", "1") == "1" else ""); return
        if args[1:] == ["/system/bin/getprop", "ro.cel.os.version"]: print(lab.get("fake.osv", "1.0.0")); return
        die("exec not supported: %s" % args[1:])
    if cmd == "cp":
        args = [x for x in rest if not x.startswith("-") or x == "-"]
        src, dst = args[0], args[1]
        cref, path = src.split(":", 1)
        cid = find_container(s, cref) or die("No such container")
        files = s["images"][s["containers"][cid]["Image"]].get("Files") or {}
        if path not in files: die("Could not find the file %s in container %s" % (path, cref))
        import io, tarfile
        data = files[path].encode("latin-1" if path.endswith(".der") else "utf-8")   # .der: bytes, one char each
        bio = io.BytesIO()
        with tarfile.open(fileobj=bio, mode="w") as t:
            ti = tarfile.TarInfo(os.path.basename(path)); ti.size = len(data); t.addfile(ti, io.BytesIO(data))
        sys.stdout.buffer.write(bio.getvalue()); return
    if cmd == "tag":
        iid = resolve_image(s, rest[0]) or die("No such image")
        s["tags"][rest[1]] = iid; save(s); return
    if cmd == "pull":
        ref = rest[-1]
        for iid, im in s.get("registry", {}).items():
            if ref in im.get("RepoDigests", []):
                s["images"][iid] = im; save(s); print("pulled " + ref); return
        die("manifest unknown: " + ref)
    if cmd == "build":
        # label-only build: FROM <img> + LABEL k=v ...
        tags = [rest[i + 1] for i, x in enumerate(rest) if x == "-t"]
        df = sys.stdin.read().splitlines()
        base = resolve_image(s, df[0].split(None, 1)[1]) or die("no base")
        labels = dict(s["images"][base].get("Labels") or {})
        for l in df[1:]:
            if l.startswith("LABEL "):
                for k, v in re.findall(r'"((?:[^"\\]|\\.)*)"="((?:[^"\\]|\\.)*)"', l[6:]): labels[json.loads('"%s"' % k)] = json.loads('"%s"' % v)
        new = dict(s["images"][base], Labels=labels, RepoDigests=[])
        iid = "sha256:" + hashlib.sha256(json.dumps(new, sort_keys=True).encode()).hexdigest()
        s["images"][iid] = new
        for t in tags: s["tags"][t] = iid
        save(s); print(iid); return
    die("unsupported: " + " ".join(a))


main()
