# Kahlali in detail

[繁體中文](details.zh-TW.md) · [Back to the README](../README.md)

This is the full version of the [README](../README.md): the details you need when you try out and evaluate Kahlali.

## About this release

This is an evaluation edition. It lets you try out how Kahlali supervises and locks an app. The Kahlali website calls it the community edition. It cannot show its screen on a connected display, and it is not for commercial use as is. For commercial customization, write to **contact@kahlali.org** ([Working with us](#working-with-us)).

This is the first public release, and it is still a preview, meant for evaluation. It has two parts: a **free image** of the Kahlali community edition (container) for evaluation, and **tools, an SDK, a sample app and a porting kit under open-source licenses**. The image itself is not open source ([License](#license-and-trademarks)). The OS source tree is not part of this release (see [ROADMAP](../ROADMAP.md)). The preview is not hardened for production (see [Security notes](#security-notes)).

Nothing appears on a screen connected to the host. The container's display is virtual and drawn in software. You see it with [scrcpy](https://github.com/Genymobile/scrcpy) from a computer, not on an HDMI or DisplayPort screen connected to the host. This preview fits evaluating Kahlali, and apps that need no screen on the device. It does not fit a product that needs one.

Version numbers are separate. Each repository has its own version number, and so does the image license (version 0.3). The image version, 1.1.0, only numbers the releases of this preview image. It does not mean the image is ready for production.

## When Kahlali is not a fit

- **The device has to be managed by another MDM or Device Owner.** An MDM is a service that manages many devices remotely. Device Owner is the built-in Android role that lets one management app control the whole device. A device has only one Device Owner, and Kahlali already is it, so another one cannot be installed. If that is your case, write to us first ([Working with us](#working-with-us)).
- **Your app has its own watchdog or restarts itself.** That works against Kahlali's supervision. In lock mode, each time Kahlali sees the app's process end, it counts a failure; an app update or a deliberate stop does not count. Repeated failures lead to back-off and cool-down: Kahlali waits longer before each restart, and after too many failures in a row it pauses for a while. Turn your watchdog off before you evaluate. If your app needs a restart, see [how to restart your app](https://github.com/kahlali/kahlali-sdk/blob/main/docs/en/01-concepts.md#the-managed-app).
- **The product needs a screen connected to the device.** This edition has no output to one (see the note above). For an edition for your board, write to us first.
- **The app needs Google services (GMS).** There are none, and none will be added. If you need them, use hardware certified by Google ([Known limitations](#known-limitations)).

## Why Kahlali

The default behaviour of Android assumes a person at the screen. Kahlali is made for field devices that run your apps with no one at the screen. We call an app you hand to Kahlali a managed app. It has to stay in the foreground and be restarted when something goes wrong, unless someone told it to stop.

The standard Android kiosk tools are Device Owner and lock task, and they keep an app on screen. But what happens after a crash or an ANR (when Android decides the app is not responding) is left to a management app you write. From reading the Android source code, we know that an app set as the Home app is opened again by the system after a crash; we have not tested this. What to do about hangs and crashes that keep repeating is still yours to write. Kahlali does this in the system layer, so your app does not have to:

- **The managed app is supervised by the system.** In lock mode, the app is restarted when it crashes, hangs (ANR) or is killed. In this edition the device is locked as soon as the setup wizard is done, to a full-screen web page ([what you see](../README.md#what-you-see-when-the-device-is-locked)). Unlocked, the app is restarted only after a crash or an ANR; being ended by a signal counts as a crash. It is not restarted when someone closes or force-stops it, or when the system ends it to free memory. In both modes there is no crash or ANR dialog. Back-off and cool-down keep it out of a tight restart loop. If someone deliberately stops it, Kahlali respects that and does not bring it back. So do not let your app restart itself ([why](#when-kahlali-is-not-a-fit)).
- **Lock mode is the standard Android lock task, set up in advance.** Upload an APK in the web console and lock it. One switch applies lock task together with a restriction set, a group of device restrictions, and the device shows only that app. Unlock it and you have a regular Android with a home screen again.
- **Supervision and lock behaviour are parameters.** Restart back-off, cool-down, ANR handling and lock-mode restrictions are settings, not code changes. [Default settings](defaults.md) lists the defaults and how to change them.

### How Kahlali differs from a Device Owner you write

Kahlali's Device Owner is part of the system image. It is not an app you install and provision on each device. Most of what it does, you can also write yourself as a Device Owner.

**Three things need system permissions, and Kahlali does them in advance.** We compare with a Device Owner app installed the ordinary way: the system image is not modified, and nothing is granted over adb device by device. If you build your own system image, you can do the same three things. We compared with the Android documentation and source code. The second item, special access, we also tested on [RUBIK Pi 3](https://www.rubikpi.ai/), with a pre-release `-user` image of this edition; that kind of build behaves like a device in production. The test app declared these permissions, and the access was already on as soon as it became the managed app. Each item could be turned off and on again. The settings stayed through locking, unlocking and a container restart. The other two have not yet been checked item by item on a release image of this edition.

- **The supervisor is itself looked after by the system.** The supervisor is the system app **Kahlali Guard**, the name you see in the console and the kill log. It is a persistent system process (`android:persistent`), which only system apps get. A service started by `init` also watches it. A watchdog you write is an ordinary app process and can itself be ended; a foreground service or `setUserControlDisabledPackages` makes that less likely. Your app does not get this protection. On screen it has the same priority as on standard Android, and it can be killed.
- **Special access is granted in advance.** That covers drawing over other apps, ignoring battery optimisation, and all-files access. Kahlali turns on only what your app declares in its manifest; ignoring battery optimisation needs no declaration. The public Device Owner method, `setPermissionGrantState`, covers runtime permissions only. Otherwise this kind of access needs a person in Settings, or adb on each device.
- **Every app that ends is recorded.** The record says which app and why. It merges several system sources and is kept across restarts (**Tools › App kill log**). A Device Owner can read the exit reasons of its own package. For other packages it needs `DUMP` or `READ_LOGS`, which an ordinary app gets only over adb on each device; we worked this out from their protection level and have not tested it. The `-user` image cannot read the kernel log, so kernel out-of-memory kills there are taken from the exit records.

**The rest you can write as a Device Owner too; Kahlali has it assembled.**

| | Writing it yourself | With Kahlali |
|---|---|---|
| Restart the app after a crash or ANR, with back-off and cool-down, and restart the device when that does not help | The Home app or a watchdog (a Device Owner may open screens from the background, according to the Android source code), `DISALLOW_SYSTEM_ERROR_DIALOGS`, `reboot`; back-off and cool-down are yours to write | Assembled, as [parameters](defaults.md); also for an app you did not write |
| A Device Owner on every device | Provision each device, again after a reset; or build your own system image | In the image; set up again by itself after a reset |
| Lock mode and restrictions | `setLockTaskPackages`, `addUserRestriction`, one by one | One switch for both |
| Runtime permissions | `setPermissionPolicy`, `setPermissionGrantState` | Granted when you make the app the managed app |
| Web console, local REST API, activity log | Build a server and a log into your management app | In the image |
| Wi-Fi hotspot; reconnecting Wi-Fi that is connected but passes no traffic | Hotspot: from API 36, according to the Android source code (not tested). Reconnecting: `NetworkCallback` and `setWifiEnabled` | **Not in this edition**: the host manages the network |

One thing is better written in your own app: noticing a hang that the system does not report as an ANR. Kahlali has no heartbeat inside your app, so it does not see that kind of hang. Also, Kahlali is the Device Owner itself, so an MDM that wants that role cannot be installed today ([Known limitations](#known-limitations)).

## What is in this preview

| Part | What it is | License |
|---|---|---|
| **Container image** | The Kahlali system layer on Android 16 open-source code (AOSP), as a container image for arm64 Linux boards (RUBIK Pi 3, [Raspberry Pi 5](https://www.raspberrypi.com/products/raspberry-pi-5/)). x86_64 Linux and macOS can be used to try it on a computer. | Preview binary; see [License](#license-and-trademarks) |
| **Web console** (in the image) | Managed app, lock mode and APK upload, restriction set, app kill log, activity log, accounts, AI platform capability check | Part of the image |
| **This repository** (`kahlali-container`) | Host check, container reference, kernel config fragment and password-reset tool | Apache-2.0 |
| **[Kahlali Porting Kit](https://github.com/kahlali/kahlali-porting-kit)** | Turns a Linux Python app into a managed APK: porting checker, project template, containerised packaging, tutorial | Apache-2.0 |
| **[Kahlali SDK Samples](https://github.com/kahlali/kahlali-sample)** | A small Android app that shows the platform from an app's point of view (camera + on-device detection, network status, self-heal demo), and an embeddable diagnostics page | Apache-2.0 OR MIT |
| **[Kahlali SDK](https://github.com/kahlali/kahlali-sdk)** | API stubs for apps (network status, location capability), local REST client samples | Apache-2.0 OR MIT |

## Requirements

This is what the container preview needs. Numbers come in two kinds: *measured* means we got it from our own runs, and *suggested* is our recommendation, with the reason. Where we have not measured something yet, the table says so.

| | Requirement | Notes |
|---|---|---|
| **Board** | RUBIK Pi 3, 8 GB RAM / 128 GB storage model | This is the model the Quick start is written for; for the same steps in one page from start to finish, see [Try on a RUBIK Pi 3](try-on-rubik.md). For a Raspberry Pi 5, follow [Try on a Raspberry Pi 5](try-on-pi5.md) instead. |
| **Host OS** | The official RUBIK Pi 3 Ubuntu 24.04 image, kernel as shipped | No kernel rebuild. Apps run AI inference on the CPU, and neither the board's GPU nor its AI chip is used for it ([AI on this device](#ai-on-this-device)). Other arm64 Linux hosts, apart from the Raspberry Pi 5 in its own guide, are not verified. For the steps that can differ there, see [Other arm64 Linux hosts](running.md#other-arm64-linux-hosts). |
| **Container runtime** | Docker Engine from Ubuntu: `sudo apt update && sudo apt install docker.io` | Your user must be able to run `docker` without sudo ([post-install steps](https://docs.docker.com/engine/install/linux-postinstall/)). |
| **Storage** | The image takes about 2.0 GB on disk. With Docker's containerd image store it takes about 2.9 GB, because that store keeps the download too (*measured*; [details](running.md#host-requirements)). You need at least **4 GB free** where Docker keeps its data, and the host check enforces this. *Suggested:* 8 GB free if you plan to update. | The 4 GB is the host check's threshold: the image plus room for `/data`. The 8 GB is two image versions (4 to 6 GB, because an update keeps the previous image for roll-back) plus a copy of the data volume. How fast `/data` grows on RUBIK depends on your app; we have not measured it yet. |
| **Memory** | 8 GB board. The host check uses 2 GB as its pass threshold and adds no note from 4 GB up. That is the check's threshold, not a measured amount. | How much of the 8 GB an idle container uses on RUBIK Ubuntu is **not measured yet**. |
| **CPU and power** | Use a power supply that meets the board vendor's recommendation. The Quick start command includes `--cpus 4`. You can remove it if your board has active cooling. | On the first boot, Android compiles apps on all 8 cores. On our own RUBIK setup this once pushed the temperature from 65 °C to 80 °C and reset the board; a 4-core limit fixed it. We use the same limit on our boards, but we have not yet measured it with Docker on the official Ubuntu image. |
| **Network** | Internet access once, for `apt` and for downloading the image (about 0.9 GB, compressed). The Ethernet or Wi-Fi that Ubuntu already uses is fine. | The container reads the host's address, route and DNS from Docker and does not change them. The quick start binds the console and adb to `127.0.0.1`. |
| **Start-up time** | Measured once on RUBIK Pi 3 with Docker (2026-12-04, pre-release test build). The first boot of a new volume finished within about 17 seconds, counted from `docker run` until `sys.boot_completed` was `1` and the console answered. Later boots: on 2026-12-16, after `docker stop` and `docker start` on a RUBIK Pi 3, the console answered after about 26 seconds. | The first boot of a new volume is slower than later boots, because Android compiles apps once. Be patient the first time. Wait for `boot_completed` (`adb shell getprop sys.boot_completed` prints `1`) before you judge anything. |
| **Screen** | None on the board: nothing is shown on a connected screen (HDMI, DisplayPort) | The display is virtual (1280×720 by default) and drawn in software. To see it, use scrcpy over adb. If your device has to show your app on its own screen, this preview cannot do that. |
| **The computer you connect from** | Any OS with `adb` and a web browser; scrcpy to see the screen | See [What you need](#what-you-need). |

### What the host check looks at

`host-preflight.sh` reads the running system and prints what is missing and how to fix it. It only reads; it changes nothing.

- **Required items** (missing = cannot run): arm64 (4 KB or 16 KB pages), or x86_64 with 4 KB pages for a trial, Linux kernel 5.4 or newer, binder with binderfs, no known-bad binder (a bug in some Ubuntu 6.8 and 6.11 kernels; see [docs/running.md](running.md#host-requirements)), cgroup v2 with the memory controller, memfd, the DMA-BUF system heap, namespaces, eBPF (also on cgroups), policy routing for IPv4 and IPv6, netlink XFRM and NETFILTER, a container runtime, 4 GB free disk. The 6.8 kernel of the official RUBIK Pi 3 Ubuntu 24.04 image has these kernel options. On the kernel of the official RUBIK Pi 3 Ubuntu image, the check reports the binder bug as harmless (`ok`): that kernel is built with `CONFIG_INIT_STACK_ALL_ZERO=y`, which hides it. A kernel you build yourself may not have these options; the check prints the `CONFIG_` lines to add.
- **Recommended items** (missing = fewer features): 2 GB RAM or more, a kernel config at `/proc/config.gz` (the image supplies one if the host has none), PSI, legacy iptables with `xt_quota2` and `xt_bpf`, ashmem, FUSE, SELinux on the host (without it the image runs Android without its SELinux sandbox, and you do not need to change the host), and kernel options that single features need (closing TCP connections of a lost network, tc eBPF, tc actions, IPsec, network usage statistics, BPF JIT, seccomp, container limits, the Docker bridge network, overlayfs).
- **Optional items** (listed when found): GPU render node, the board's GPU device (`/dev/kgsl*`; listed only, this image does not use it), FastRPC, UVC cameras, `/dev/net/tun`, `/dev/uinput` and `/dev/uhid` (listed only, not supported in the container), `/dev/udmabuf`, user namespaces.

Each line of the report starts with a tag:

| Tag | Meaning |
|---|---|
| `ok` | The item is there. |
| `LOSS` | A recommended item is missing. The next line, `loses:`, names the feature you do not get. |
| `MISSING` | A required item is missing, so Kahlali cannot run. |
| `NOTICE` | A reminder that does not change the verdict. For example, the host has 16 KB pages, so every app's native libraries must be 16 KB-aligned. |
| `UNVERIFIED` | The check cannot tell on this host, for example because it cannot read the kernel config. It does not change the verdict. |
| `yes` / `no` | Optional devices: found or not found. |

A `fix:` line under an item says what to do. The last line, `Verdict:`, gives the result, which matches the exit code. With exit `1`, a `features lost:` line follows that lists every `LOSS` in one place.

| Exit code | `Verdict:` line | Meaning | What to do |
|---|---|---|---|
| `0` | `READY` | Ready | Run the container. |
| `1` | `READY, REDUCED FEATURES` | Ready, with some features missing | You can run it. Every required item is there; only some recommended items are missing. The report lists what each one costs, for example tethering NAT, data usage accounting, NNAPI shared memory, closing TCP connections when a network goes away, or the developer-options download rate limit. Android starts without them. For three of them the image has a fallback that is already switched on: netd without iptables, memfd instead of ashmem, and binder without SELinux labels. For the others the feature is simply missing. **Expect `1` on RUBIK Pi 3 with Ubuntu 24.04.** It is not an error. |
| `2` | `NOT READY: fix the MISSING items` | Cannot run | A required item is missing. The report says which one and how to add it, for example `sudo apt update && sudo apt install linux-modules-extra-$(uname -r)` when the binder module is absent. Fix it and run the check again. |
| `64` | (none; it prints a usage line instead) | Usage error | You passed a wrong option. |

`sudo sh host-preflight.sh --json` prints the same result as JSON; attach it to a bug report. `-h` prints the usage and exits with `0`. The full list, with the reason for each item, is in [docs/running.md](running.md#host-requirements).

### Socket destroy and tc actions

Two recommended items depend only on how the host kernel was built. Without them Android still starts. It logs the failure and goes on.

| Item in the report | Kernel options | Without it |
|---|---|---|
| `socket diagnostics and destroy` | `CONFIG_INET_DIAG`, `CONFIG_INET_TCP_DIAG`, `CONFIG_INET_DIAG_DESTROY` | When a network goes away or an app loses network access, open TCP connections are not closed. They hang until they time out. |
| `tc actions (act_bpf, police, matchall)` | `CONFIG_NET_ACT_BPF`, `CONFIG_NET_ACT_POLICE`, `CONFIG_NET_CLS_MATCHALL` | The network download rate limit in developer options (off by default) does not work. |

To see what your host has:

```sh
sudo sh host-preflight.sh | grep -A1 -E 'socket diagnostics|tc actions'
```

- `ok ... available`: the kernel has it.
- `LOSS ... not in this kernel: CONFIG_...`: the kernel was built without it. If you do not need the feature, there is nothing to do; run the container. If you need it, the host kernel has to be rebuilt with the options in the item's `fix:` lines. To see those lines, run the full check without `grep`. [`kernel/kahlali-container.cfg`](../kernel/kahlali-container.cfg) lists every option Kahlali wants.
- `LOSS ... built as a module, but the file is not installed`: install the module package that the `fix:` line names, then run the check again. On Ubuntu that is `sudo apt update && sudo apt install linux-modules-extra-$(uname -r)`.

What we measured:

| Host | `Verdict:` | `LOSS` items | These two items |
|---|---|---|---|
| RUBIK Pi 3, official Ubuntu 24.04 image, kernel 6.8.0-1064-qcom (2026-11-27) and 6.8.0-1089-qcom (2026-12-04) | `READY, REDUCED FEATURES` (exit 1) | iptables for netd (no `xt_quota2`), ashmem, SELinux | `ok` (modules installed with the kernel, loaded on first use) |
| Raspberry Pi 5, Raspberry Pi OS based on Debian 13, kernel 6.18 as shipped, 16 KB pages (2026-11-28 and 2026-12-12) | `READY, REDUCED FEATURES` (exit 1), and a `NOTICE` for 16 KB pages | iptables for netd (no legacy `ip_tables`, no `xt_quota2`), ashmem, SELinux, socket diagnostics and destroy, tc actions | `LOSS`: not in this kernel |

We have not built or tested a kernel with these options for the Raspberry Pi 5.

## Quick start

### What you need

You use two machines, which can be the same one: the **host** that runs the container (the RUBIK Pi 3), and **your computer**, the one you connect from, where you run adb, scrcpy and the browser. Each item comes with its install command. If a tool is already installed, you can skip its line. On a host that also runs other services, keep in mind that `apt install` upgrades a package when a newer version is available. In the Version column, *tested* means the version we used. It is not a minimum. The hardware, disk and network needs are in [Requirements](#requirements).

**On the host (RUBIK Pi 3).** The official Ubuntu 24.04 image, installed with the board vendor's instructions. Your user must be able to run `sudo`.

| Software | How to install | Version |
|---|---|---|
| Docker Engine | `sudo apt update && sudo apt install docker.io`. Unlike the other rows, skip this install if Docker is already there (`docker --version` prints a version; if `docker version` then prints `permission denied` after the version, that is normal: your user is not in the `docker` group yet, which comes next): when Docker Engine from docker.com is installed, installing `docker.io` fails with a package conflict. On a freshly installed image, `apt install` alone can fail with 404 until the package lists are updated. Then let your user run docker without sudo: `sudo usermod -aG docker $USER`, then log out and back in (Docker's [post-install steps](https://docs.docker.com/engine/install/linux-postinstall/)). Check: `docker run --rm hello-world` (it downloads a small test image from Docker Hub) | cgroup v2. Tested: 29.1.3 |
| curl | `sudo apt update && sudo apt install curl` | The Ubuntu 24.04 package |
| SSH server, only if adb runs on another computer | `sudo apt update && sudo apt install openssh-server` | The Ubuntu 24.04 package |
| binder module, only if the host check says it is missing | `sudo apt update && sudo apt install linux-modules-extra-$(uname -r)` | Must match the running kernel; the command picks it |

Updating later needs a few more tools on the host; see [Updating and rolling back](#updating-and-rolling-back).

**On your computer (the one you connect from; it can be the host).**

| Software | How to install | Version |
|---|---|---|
| adb (Android SDK Platform-Tools) | [Download Platform-Tools](https://developer.android.com/tools/releases/platform-tools) for your system and agree to its terms there; on Linux, unpack it and put it on your `PATH`, as in [Try on a PC](try-on-pc.md#what-you-need). macOS: `brew install --cask android-platform-tools`. Check: `adb version` | Tested: 37.0.0 |
| scrcpy, the only way to see the screen in this preview | Linux: the static build, as [scrcpy's Linux guide](https://github.com/Genymobile/scrcpy/blob/master/doc/linux.md) says; that guide marks `apt install scrcpy` as an obsolete version. macOS: `brew install scrcpy`. Windows: [scrcpy's Windows guide](https://github.com/Genymobile/scrcpy/blob/master/doc/windows.md) | Tested: 4.0 |
| A web browser, for the console | Any current browser | — |
| ssh and scp, only if adb runs on another computer than the host | Linux: `sudo apt install openssh-client`. macOS: part of macOS; `ssh -V` shows it. Windows: the OpenSSH Client, as [Microsoft's guide](https://learn.microsoft.com/windows-server/administration/openssh/openssh_install_firstuse) says (we have not tested Windows) | — |

For the [Porting Kit](#port-a-linux-app) you need Docker, git and Python 3.8 or later on a development computer: x86_64 Linux, macOS or Windows with WSL2. It does not package on the board itself. Its [README](https://github.com/kahlali/kahlali-porting-kit) lists the install commands.

The quick start binds adb and the console to `127.0.0.1` on the host. If you connect from another computer, you can run the adb and browser steps on the host itself, or use an SSH tunnel (`ssh -L 5555:127.0.0.1:5555 -L 8080:127.0.0.1:8080 <host>`). Either way, the container needs the public key of the computer that **actually runs adb**. If that is not the host, copy the key to the host once. The host does not need adb and has no `~/.android`. On the computer with adb, run:

```sh
adb start-server                                         # creates ~/.android/adbkey.pub if it is missing
scp ~/.android/adbkey.pub <user>@<host>:kahlali-adbkey.pub  # lands in your home directory on the host
```

Then in step 2, use `-e CEL_ADB_KEYS="$(cat ~/kahlali-adbkey.pub)"` instead of the `~/.android/adbkey.pub` line.

**1. Check the host.** Download and run the host check on the host; the commands are in [Try it in the README](../README.md#try-it). The check only reads: it loads no module, writes no file and changes no setting.

It tells you what is missing and how to fix it. With `--json` it prints the same result; attach that to a bug report. On RUBIK Pi 3 with Ubuntu 24.04, expect `1` (`Verdict: READY, REDUCED FEATURES`). Some features need Android-only kernel options: data-usage accounting needs `xt_quota2`, and NNAPI shared memory needs ashmem. The host does not run SELinux either, so the Android SELinux sandbox is off. The image turns on its fallbacks for these by itself. To read the report, see [What the host check looks at](#what-the-host-check-looks-at). If it reports that the binder module is missing, install it with `sudo apt update && sudo apt install linux-modules-extra-$(uname -r)`.

**2. Read the image license, then run Kahlali.** The image is free for evaluation, learning, development and demonstrations. Using it in products or services you sell, rent out or charge for, or for real operation in the field (non-profits too), needs a separate agreement. The summary is below in [License and trademarks](#license-and-trademarks), and the full text is in [LICENSE-IMAGE](../LICENSE-IMAGE).

In the command, `-e CEL_ACCEPT_LICENSE=0.3` says that you accept version 0.3 of the license. Without it, Android does not start. The container prints the license summary and exits. Because of `--restart unless-stopped`, Docker then starts it again and again, and it prints the summary each time. To fix that, run `docker rm -f kahlali` and run the command again with the variable. `CEL_ACCEPT_LICENSE=yes` also works and accepts whatever version the image ships. We suggest naming the version, though: then an image with new terms tells you so. The acceptance is recorded only on this data volume and is never sent anywhere.

adb only accepts the public key you hand to the container. If you have never used adb on this machine, run `adb start-server` once. It creates `~/.android/adbkey.pub`.

```sh
sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap   # an empty folder for a password reset (only root can read it)
docker run -d --name kahlali --hostname kahlali --privileged --ulimit nofile=32768:32768 --restart unless-stopped --cpus 4 \
  -p 127.0.0.1:5555:5555 -p 127.0.0.1:8080:8080 \
  -v kahlali-data:/data -v /lib/modules:/cel/host-modules:ro \
  --mount type=bind,src=/var/lib/kahlali/kahlali/bootstrap,dst=/cel/bootstrap \
  -e CEL_ADB_KEYS="$(cat ~/.android/adbkey.pub)" \
  -e TZ="$(timedatectl show -p Timezone --value)" \
  -e CEL_ACCEPT_LICENSE=0.3 \
  ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
docker logs kahlali 2>&1 | grep "Kahlali adb"   # Kahlali adb: 1 key(s) authorized.
```

If the last line prints `WARNING`, adb will refuse your computer. Check the path in `$(cat …)` first: a wrong path leaves the key list empty. Fix the path, run `docker rm -f kahlali`, and run the command again. The `kahlali-data` volume keeps your data.

What some of the options do:

- `-v /lib/modules:/cel/host-modules:ro` lets the container load the host's own binder module.
- `--mount …,dst=/cel/bootstrap` gives the container the empty folder that the `sudo install` line creates. Only root can read it. You need it to sign in again after you forget the admin password or press **Reset Kahlali settings** in the console ([Password reset](running.md#password-reset)). Until then it stays empty.
- `-e TZ=…` gives Android the host's time zone.
- `--ulimit nofile=32768:32768` gives Android tools you start with `docker exec` (for example `screencap`) a sensible open-file limit.
- `-e CEL_ACCEPT_LICENSE=…` is your acceptance of the image license.
- `--hostname kahlali` names the device. The device name in Android Settings, the console header and the setup wizard all show it. To set it separately, use `-e CEL_DEVICE_NAME=<name>`, and give each container on a host its own name. `--name` alone does not change the device name, because Docker's default hostname is the container ID.

The console's sign-in page shows the device's serial number instead; in the container, that is its [install ID](running.md#install-id). [docs/running.md](running.md) lists all mounts and options.

**3. Get the first admin password.** On the first start of a new volume, the container prints a one-time admin password. It prints it only once:

```sh
docker logs kahlali 2>&1 | grep "initial admin password"
```

The password is not written to logcat, to a file or to a system property; only a hash is kept. To choose the password yourself, give the container a file with one line of 8–128 printable ASCII characters. Then set `CEL_ADMIN_PASSWORD_FILE` to the file's path inside the container. The `docker run` options and a complete Compose file are in [docs/running.md](running.md#first-admin-password). We deliberately offer no plain-text environment variable for the password.

The password is printed only for a new volume. If `kahlali-data` already exists from an earlier try, nothing is printed, and the admin password from that try still applies. To start from scratch, remove the container and then the volume before step 2: first `docker rm -f kahlali`, then `docker volume rm kahlali-data`. Removing the volume deletes everything in it, so copy out anything you want to keep first.

**4. Open the console.** Go to `http://127.0.0.1:8080` and sign in as `admin` with that password. Set a new password (this is required), then finish the setup wizard. The wizard's license step shows that you already accepted the license with `CEL_ACCEPT_LICENSE`; the full text is one click away. If a later image comes with a new version of the license, the console shows a bar at the top with a summary of what changed. The device keeps working, and only an admin can accept the new version. If you later forget the password, or press **Reset Kahlali settings** in the console, see [Password reset](running.md#password-reset). The folder it needs is already mounted (step 2).

**5. Install your app and [lock it](#lock-mode).** After the setup wizard, the device is already locked, to a full-screen web page with a built-in demo page ([what you see](../README.md#what-you-see-when-the-device-is-locked)). The orange test button is in the top-left corner. Your app takes the place of that page. You can upload the APK in the console: go to **Apps › Managed app**, and on the **Installed apps** card use *Upload an APK to install or update* and tick *After installing, make it the managed app and lock*. The device stays locked and shows your app. Or use adb:

```sh
adb connect 127.0.0.1:5555
adb -s 127.0.0.1:5555 install your-app.apk
```

If you installed it with adb, go to **Apps › Lock & on-site access**, pick it under **Foreground app when locked**, press **Switch to it and stay locked** and confirm with **OK**. If you unlocked the device earlier, make it the managed app under **Apps › Managed app** instead, then press **Switch to lock mode** and confirm with **OK**.

No app of your own yet? The demo page already has a test button for a crash and a hang ([what you see](../README.md#what-you-see-when-the-device-is-locked)). The image also includes the sample app. In the console, the **Sample app** card under **Apps › Managed app** has **Use the sample app (replaces the web page)**: it makes the sample app the managed app in one step, and the device stays locked. Over REST, use an `admin` account to send `POST /api/v1/apps/sample` with the body `{"action": "install", "confirm": true}`. If the device is unlocked, lock it with **Switch to lock mode** and then **OK**. Then on the sample app's home screen, open **Self-healing**, press **Crash now** and confirm with **Run**, and watch Kahlali restart it. To try a hang (ANR), press **Hang (ANR)** on the same page, confirm with **Run**, and tap the screen within the next 20 seconds. The tap is how Android notices: when the app does not respond to your tap, Android treats it as hung. If you stop the app from the console or with `/api/v1/managed/stop`, that is a deliberate stop, and Kahlali does not bring it back. Building the sample yourself is optional; see the [Sample app README](https://github.com/kahlali/kahlali-sample#build-and-install).

The container has a virtual display and no output to a connected screen. To see it, use [scrcpy](https://github.com/Genymobile/scrcpy) over the same adb connection:

```sh
scrcpy -s 127.0.0.1:5555
```

`-s` picks this container when the computer has more than one adb device, for example a phone as well.

For all `docker run` options, the display size, adb key rotation and password reset, see [docs/running.md](running.md).

### Stop and remove

```sh
docker stop kahlali                  # stop (apps and settings stay in the kahlali-data volume)
docker start kahlali                 # start again
docker rm -f kahlali                 # remove the container (the volume stays)
docker volume rm kahlali-data        # delete apps, settings and the admin account too: cannot be undone
sudo rm -r /var/lib/kahlali/kahlali     # delete the password-reset folder from step 2 too
sudo rmdir /var/lib/kahlali             # and its empty parent folder (skip if other containers on this host use it)
docker image rm ghcr.io/kahlali/kahlali-container:1.1.0-a16-user   # delete the image too (docker pull brings it back)
```

On a RUBIK Pi 3, after `docker stop` and `docker start` the same app came back, still locked; the console answered about 26 seconds after `docker start`.

### Typing through scrcpy

On a Mac, switch the input source to an English one, such as ABC, before you type in the scrcpy window. With a Chinese input method on, the characters it sends do not reach the device, and scrcpy prints `Could not inject char`. This is how scrcpy's default keyboard mode behaves; switch to an English input source and typing works. scrcpy's `--keyboard=uhid` and `--mouse=uhid` modes do not work in the container.

## Updating and rolling back

The community edition has no automatic updates, and releases have no fixed schedule ([Main limitations](../README.md#main-limitations)). Each release is a container image with a fixed version and digest. The release notes list the Android security patch level, the fixed issues (CVEs), the version of the AI platform data, the image digest and the corresponding source. Each release has a signed manifest, and `kahlali-update.sh` refuses an update whose signature does not verify.

**What you need.** Run `kahlali-update.sh` on the Linux host that runs the container. On a Mac, that host is the colima VM: open it with `colima ssh --profile kahlali`, run `cd ~` (the VM's home folder, where step 4 of the [Mac guide](try-on-mac.md) puts `host-preflight.sh`), and run every command of this section there. In a Mac terminal the script fails, because the data volume lives in the VM and the script uses GNU tools. On the host you need:

| Software | How to install (Ubuntu, Debian, Raspberry Pi OS) | Version |
|---|---|---|
| bash, GNU tar, GNU coreutils (`du`, `df`, `stat`, `sha256sum`) | `sudo apt update && sudo apt install bash tar coreutils` | The distribution's package |
| python3 | `sudo apt install python3` | Standard library only |
| curl | `sudo apt install curl` | The distribution's package |
| `ssh-keygen`, to verify the signature | `sudo apt install openssh-client` | OpenSSH 8.1 or later (`ssh -V` shows it) |
| root | Run the update with `sudo` | — |
| Disk | Room for one copy of the data volume in `/var/lib/kahlali-update` (see below) | — |

First, get the update script and its key file on the host, next to `host-preflight.sh`. You do this once:

```sh
curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/kahlali-update.sh
curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/kahlali-release-keys.txt
chmod +x kahlali-update.sh
ssh-keygen -lf kahlali-release-keys.txt   # compare the fingerprint with SECURITY.md before you trust it
```

Then, whenever you want to update:

```sh
./kahlali-update.sh --check           # is there a newer release? (reads GitHub Releases only; exit code 10 = yes)
./kahlali-update.sh --dry-run         # verify the newest release and print every step; changes nothing
sudo ./kahlali-update.sh              # verify the signature, pull the new image, stop the container, back up the
                                   # data volume, recreate the container on the same volume, health check
sudo ./kahlali-update.sh --rollback   # go back: the previous image together with the data backup from before the update
```

- In the Quick start the container is called `kahlali`. If yours has another name, add `--name <container>`. Its settings (ports, volumes, environment, `--cpus`, restart policy) are carried over to the new container.
- The update needs free space for a copy of the data volume in `/var/lib/kahlali-update`. The script checks this before it stops anything. The previous container is kept, stopped, as `kahlali-pre-<version>-…`. The previous image stays too, so `--rollback` works without a download.
- If the new version does not finish booting within 10 minutes, or the console does not answer, the script rolls back by itself and exits with code `4`.
- `sudo ./kahlali-update.sh --list` shows the updates recorded on this host.
- For more options (`--to <version>`, `--health-timeout <seconds>`, `--no-auto-rollback`, `--pre`, `--keys <file>`), see `./kahlali-update.sh -h`.
- To clean up later, `docker ps -a` lists the stopped `kahlali-pre-…` containers and `docker images` lists the previous images. Once you no longer need `--rollback`, remove them with `docker rm` and `docker image rm`. The data backups are under `/var/lib/kahlali-update`; `sudo rm -r` it when you are done with roll-back.

A roll-back restores the previous image *together with* the data backup taken before the update. Android does not support running an older version on data written by a newer one, so the two always go back together. Anything written to `/data` after the update is lost when you roll back.

### New-version notice (optional)

The device can check GitHub Releases once a day, anonymously. When there is a new version, the console's overview page shows a notice and Android shows a quiet notification. A new image and new AI platform data get separate notices, each with a link to the release notes and the `kahlali-update.sh` command. It only shows a notice: it does not download or install anything, and it sends no device data. When the device is offline, it shows nothing. It never interrupts your app, with no sound and no pop-up. The setup wizard asks whether to turn it on; it stays off unless you say yes. You can change it later under **System › Updates**.

## Lock mode

Lock mode changes how much Kahlali does to keep your app running. While unlocked, Kahlali restarts the managed app only after a crash or an ANR. If someone closes the app, or the system ends it to free memory, it stays closed. While locked, Kahlali restarts it in those cases too, and keeps it in the foreground. The table has the details. The device starts unlocked. In this edition, finishing the setup wizard locks it to a full-screen web page, the built-in demo page, and you can then change the address or replace the page with your own app ([what you see](../README.md#what-you-see-when-the-device-is-locked)).

| | Unlocked | Locked (this edition, once the setup wizard is done) |
|---|---|---|
| Screen | Regular Android with a home screen | Only the managed app (kiosk), with the status bar off. Other apps installed on the device are not shown, but the managed app or adb can still open them, for example a companion app. While one of them is in front, the managed app does not come back by itself. The Home button opens a read-only console that shows the device status. Press Back there, or leave it for about 75 seconds without input, and the managed app returns |
| Supervision | Opened once at each start. Restarted after a crash (being ended by a signal counts as one) or ANR. Not restarted when someone closes or force-stops it, or when the system ends it to free memory. Not pulled back to the foreground if someone leaves it | Full: kept in the foreground, except while the read-only console is open or another app opened by the managed app is in front. Restarted after a crash or ANR or when it is killed, with back-off and cool-down |
| Apps that need Google Play services | Once it is clear the app crashes because it needs Google Play services, which this edition does not include, it is not restarted again. If only the app's install file shows that it uses Google Play services and it keeps crashing right at startup, it is stopped as well, but the console only says it may need them. The console shows the cause and what to do next | Not restarted again either. The device stays locked and shows the screen for a stopped managed app; the console shows the cause and what to do next |
| Android settings | Open only while developer mode is on | Not available, even with developer mode on: opening Android settings shows the read-only console. To use them, enter maintenance mode on the device (below); the unlocked rule then applies |
| Restriction set | Off, except items set to *Always*. By default those are: no factory reset, no safe boot, no new users. In this edition these also apply, whatever you set: no date and time, tethering, screen timeout, system language or location changes, and no network reset in Android settings. See [Default settings](defaults.md#restriction-set) | Applied |

**Read-only console, local accounts and maintenance mode.** The read-only console is the same Kahlali console you open in your browser, shown on the device screen. While the device is locked, it only shows the device status, and any change needs a sign-in. Local accounts are the console's own accounts, stored on the device. An admin creates them in the console (**System › Accounts & sign-in**). The `admin` account can do everything, including unlocking. An `engineer` account is for maintenance and diagnostics. All roles are in [Accounts and roles](https://github.com/kahlali/kahlali-sdk/blob/main/docs/en/04-rest.md#accounts-and-roles). Maintenance mode is a temporary state for a technician on site. The device leaves the lock, and the managed app stops until maintenance ends. How to enter it on the device is under **Maintenance on the device** below.

A helper app without a screen can be a *background* managed app. It is supervised the same way but never brought to the front. We checked this in the container with test apps, on a pre-release `-user` image on RUBIK Pi 3 ([Concepts](https://github.com/kahlali/kahlali-sdk/blob/main/docs/en/01-concepts.md#the-managed-app)). The first app in the list is the foreground one unless you choose another. `PUT /api/v1/managed` with `{"foreground": "<package>"}` picks one from the list; `"none"` leaves no foreground app, and `""` goes back to the first in the list. Installing the sample app, or locking with `PUT /api/v1/lock` and a `pkg`, sets this choice too ([REST guide](https://github.com/kahlali/kahlali-sdk/blob/main/docs/en/04-rest.md#common-tasks)). The whole list is kept in a system property and may be at most 91 characters, commas included. That is about three apps with package names of ordinary length. A longer list is rejected (`400`, `reason: too_long`), and nothing changes.

In unlocked mode, the managed app is opened once each time the device (or the container) starts, so it comes back after `docker restart`. To keep it on screen at all times, lock the device. A deliberate stop (`POST /api/v1/managed/stop`, admin only) stays in force across restarts. The console shows the app as stopped on purpose, with a **Resume** button; `POST /api/v1/managed/resume` does the same. To take the app off screen from the console, remove it from the managed apps or enter maintenance.

Only an admin can switch lock mode. Every switch, install and uninstall is written to the activity log. The same operations are available over the local REST API (`GET/PUT /api/v1/lock`, `POST /api/v1/apps/install?then=lock`). These are console endpoints. They are not part of the stable API for apps, so their responses may change between releases. The REST guide says [how to sign in](https://github.com/kahlali/kahlali-sdk/blob/main/docs/en/04-rest.md#sign-in) and [what the calls take](https://github.com/kahlali/kahlali-sdk/blob/main/docs/en/04-rest.md#other-console-endpoints).

The **restriction set** is the device restrictions you can apply while locked (or always). They are applied through standard Android Device Owner policies: no factory reset, no safe boot, no new users, no app installs from unknown sources, no date/time changes, no volume changes, camera off, and others. Each item has a policy, *Off*, *When locked* or *Always*. The console lists only items that take effect on this platform. The defaults are in [Default settings](defaults.md#restriction-set).

**Android settings in the container.** You change settings in the console. Android settings on the device keeps three entries on its home page: the Kahlali console, Apps and Accessibility. Items the console manages are greyed out and marked *Managed by the Kahlali Console*. Links into hidden pages open a short Kahlali explanation instead, and app permission pages are read-only. On the device, Android settings opens only while developer mode is on (**System › Developer & debugging**). To see every Android setting for a while, an admin turns on **Show all Android settings** on that page. It asks for the password again and lasts 5–120 minutes, 30 by default. It can be turned on only while unlocked or in maintenance, and it ends when the device locks. Meanwhile a banner stays on the device screen, and risky items show a warning first. Developer options appear only in that mode. While unlocked, the quick settings panel has Kahlali tiles for the console address, the managed app, the network and maintenance mode. They only show information or open the console; they change no setting.

**Maintenance on the device.** A technician on site can take a locked device out of the kiosk. To do that, tap the top-right corner of the device screen 5 times within 3 seconds; in the container, the device screen is the one you see in scrcpy. Then sign in with a local `admin` or `engineer` account. The managed app stops until maintenance ends. Maintenance ends by itself after 30 minutes with no input on the device and no changes from the console. After 3 wrong passwords, that sign-in locks for 30 seconds, and the lock doubles each time up to 15 minutes. This is on by default. The corner taps and the sign-in have been checked in the container. The console of this edition has no card for these settings yet. To change them or turn this way out off, use REST ([Default settings](defaults.md#android-confirmations-maintenance-and-the-lock-hint)).

**Keyboard while locked.** A USB keyboard plugged into the host after the container has started is passed to Android, also while the device is locked. We checked this with a simulated keyboard; it has not yet been verified with a physical keyboard (see [Hardware in the container](#hardware-in-the-container)). scrcpy keeps working while the device is locked.

**Time and screen lock.** The container's clock is the host's clock. Whether locked or unlocked, you can't set or sync the time from inside the container, in Android Settings or in the console. Change the time on the host. The time zone follows the host: add `-e TZ=<Area/City>` to `docker run`, or bind-mount `/etc/timezone`. It is read-only in Android Settings. If you change it in the console, your choice stays until you set it back to the host's zone. Screen lock (PIN, pattern, password) can't be set at all, because on an unattended device a lock would keep the managed app from starting after a reboot.

**Daily restart (optional).** **System › Restart & reset › Daily restart** restarts Android once a day at a set time. The default is 04:00 plus a random 0–15 minutes, and the restart is skipped when Android has been up for less than 6 hours. It is off unless an admin turns it on. Kahlali tells the managed app first and gives it 30 seconds to exit. In a container, restarting Android stops the container, and Docker's restart policy starts it again. So keep `--restart unless-stopped` (as in the command above), or the container stays stopped.

## Port a Linux app

If you already have a Python program on Linux, for example one that reads sensors, reports data or serves a small web page, the [Porting Kit](https://github.com/kahlali/kahlali-porting-kit) turns it into a managed APK:

```sh
./kahlali-build doctor path/to/your-app                        # 0. check Docker, amd64 support, disk, network and licenses first
./bin/kahlali-port-check --lang en path/to/your-app           # 1. what does not carry over to Android, and what to do instead
./kahlali-build --accept-android-sdk-licenses path/to/your-app # 2. once: accept Google's Android SDK licenses yourself
./kahlali-build path/to/your-app                               # 3. -> dist/*.apk, then upload and lock it in the console
```

Step 2 is about the Android SDK licenses. The packaging container needs Google's Android SDK. We do not redistribute it, and we never accept its licenses for you. On the first build, Google's `sdkmanager` shows each license in full and asks you to answer `y`/`N`, in your own name. The terms are also published at [Android Studio / SDK terms](https://developer.android.com/studio/terms). You do this once. The result is kept in a Docker volume; delete the volume and you will be asked again. `doctor` tells you whether the licenses are already accepted.

The checker is pure Python and works offline. We use Python 3.10 because that is where native Android builds of numpy and OpenCV line up. Qt and "web page + native daemon" templates are planned.

## AI on this device

In the community edition (container), the model check looks at the model's structure only. To actually run a model and measure NPU speed, use the native edition on a board or phone. The native editions are the evaluation image and the integrated version. Both are installed directly on the device and integrated together with the board maker's drivers, and running models with AI-chip acceleration in a product is offered only in them ([Working with us](#working-with-us)). In this edition, apps run AI inference on the CPU. The console's AI pages also detect what this device has for AI.

**AI › Platform capability** in the console shows what the device in front of you has for on-device AI. It reports only what it detects on this device, and it does not compare platforms. In the container edition the page shows only what is detected, and the last card on the page ends with this note: *AI-chip acceleration is offered only in the native editions; apps in the community edition (container) run inference on the CPU, and the GPU is not used for inference.* When the device has an NPU, the note first says that an NPU was detected.

![AI › Platform capability in the container on a Raspberry Pi 5, set up as in the guide: NPU not present, GPU detected but not used in the container, CPU detected, and the acceleration path NPU → GPU → CPU](images/ai-platform.en.png)

- The **Platform** card names the chip and shows when detection last ran. **Detect again** (`admin` and `engineer` accounts) runs it again.
- The **NPU**, **GPU** and **CPU** cards each show a status, for example *Detected*, *Not present* or *Not working*, and the reason when there is one.
- If the device has an NPU, the **NPU software stack** card shows every layer an app goes through to reach it, top to bottom: **App (inference)**, **Runtime**, **Driver service (HAL)**, **Device node**, **Hardware**. Each layer has its own status, so you can see which layer the chain stops at, and the reason shown for that layer. **App (inference)** shows *Needs testing* until a model has actually been run.
- If the device has no NPU, an **Acceleration path** card takes the place of the stack: NPU (marked *Not present*), then the GPU if there is a usable one, then the CPU.
- If an add-on AI accelerator card is attached, an **Add-on AI accelerator** card shows the state of the host driver: **Driver installed**, **No driver** or **Restart needed**. This card is separate from the board's own NPU, so the **NPU** card can still read *Not present*. In the container edition this card, too, only shows what is detected, with the same note as above.

The [Sample app](https://github.com/kahlali/kahlali-sample) runs a real detector (EfficientDet-Lite0, Apache-2.0). It shows which backend it actually used and the time per frame, and it falls back GPU → CPU when a backend is not available. Inside the container it runs inference on the CPU, so what it shows does not measure the board's AI chip.

### Measured speed in the container

We measured the sample app's camera detection on a pre-release test build on 2026-12-12. Inference ran on the CPU (XNNPACK); the sample app does not use the GPU or NPU. The model is EfficientDet-Lite0 (trained on COCO, uint8 input at 320×320), and the USB camera delivered 640×480. The time counts model inference only, for each frame, not capture or drawing. The numbers come from the sample app's demo dashboard: once its log is turned on, the sample app writes one line of per-frame inference times to logcat every 10 seconds; the numbers below are the median of seven such windows, about 70 seconds in all.

On 2026-12-16 we measured the Raspberry Pi 5 again on a later test build, with the same result (half under about 23 ms, 9 in 10 under about 29 ms). Meanwhile the whole loop ran at about 8 frames a second, limited by the camera: our USB camera sends only about 8 frames a second.

| Host | CPUs given to the container | Half of the frames under (p50) | 9 in 10 frames under (p90) |
|---|---|---|---|
| Raspberry Pi 5 | 2 | about 23 ms | about 29 ms |
| x86_64 desktop (Intel Core i9-12900K) | 4 | about 14 ms | about 20 ms |

Another host, model or camera size gives different numbers.

On the sample app's Camera + AI detection page, the line "Backend in use (inference time: median of the last 30 frames)" also shows the median of inference alone (the first 3 warm-up frames are not counted). To see the time 9 in 10 frames stay under, read the log as below.

To see this number yourself, the sample app must be the managed app (for example after [step 9 of the Raspberry Pi 5 guide](try-on-pi5.md#9-try-the-test-button-then-switch-to-the-sample-app)). Then, on the computer with the adb connection, run:

```sh
adb -s 127.0.0.1:5555 shell setprop log.tag.CelSample DEBUG     # turn on the sample app's timing log
adb -s 127.0.0.1:5555 shell am start -n com.coreedgelab.cel.sample/.MainActivity --ez demo true   # open the demo dashboard
adb -s 127.0.0.1:5555 logcat -s CelSample | grep "inference over"   # one line every 10 s, with p50=… and p90=…
```

The camera card on the dashboard also shows the time per frame live, in its lower-right corner. The sample app's camera detection page does not log this line and does not show this number.

## Platforms

| Platform | Form | Status |
|---|---|---|
| RUBIK Pi 3 (official Ubuntu 24.04 image) | Container | Checked before release. On a RUBIK Pi 3 with the official Ubuntu 24.04 image (kernel 6.8.0-1089-qcom), we installed a pre-release test build (2026-12-04) from scratch by following the Quick start steps, and every step passed: installation, first-time setup, locking the sample app, restarting it after a crash and after an ANR, and still locked after `docker stop` and `docker start` |
| Raspberry Pi 5 (Raspberry Pi OS, Debian 13) | Container | Checked before release, for demonstration and trial. With a pre-release test build (2026-12-12), every step of [Try on a Raspberry Pi 5](try-on-pi5.md) passed: first-time setup, locking the sample app, restarting it after a crash and after an ANR, a USB camera with AI detection, and still locked after `docker stop` and `docker start`. The OS, Docker and the boot options were already set up on that board |
| Other arm64 Linux hosts with Docker | Container | Not verified; run `host-preflight.sh` |
| x86_64 PC (Ubuntu 24.04) | Container | **Trial only**, not for deployment: [Try Kahlali on a PC](try-on-pc.md) |
| Mac with Apple silicon (colima) | Container | **Trial only**, not for deployment: [Try Kahlali on a Mac](try-on-mac.md) |

## Known limitations

- **No Google Play / GMS**, and none will be added. If you need Google services, use hardware certified by Google.
- **No network (Wi-Fi / cell) location.** AOSP has no network location provider, so where no GNSS signal is received, for example indoors, there is no position. This container has no GNSS receiver either, so it has no position at all.
- **No Android Enterprise (Google) enrolment.** Microsoft Intune and other enterprise mobility management services (EMMs) that enrol through Android Enterprise need Google services. Also, Kahlali acts as the Device Owner itself, so an EMM or MDM that wants that role cannot enrol it today. If you need central management, write to us first about integration ([Working with us](#working-with-us)).
- **On a board** (for demonstration and trial): arm64 (RUBIK Pi 3, Raspberry Pi 5). **Trying Kahlali on a computer**: x86_64 Linux (Ubuntu 24.04) and macOS (Apple silicon, with colima); see [Getting started](get-started.md). The x86_64 image has no ARM translation, so apps that ship only arm64 native libraries do not run on it.
- On hosts with 16 KB memory pages, such as the Raspberry Pi 5, apps whose native libraries are aligned only for 4 KB pages run only in the Android page size compatibility mode, if at all. Android shows a warning first. For the managed app, Kahlali confirms it when Android already runs the app in that mode; for other apps, the warning waits for someone to tap OK. Rebuild such apps; Android Gradle Plugin 8.5.1+ / NDK r28+ align by default. `host-preflight.sh` warns about 16 KB pages, and [`tools/check_16k_align.py`](../tools/check_16k_align.py) checks an APK ([how](try-on-pi5.md#10-check-your-apk-for-16-kb-pages)).
- Software rendering only. Nothing is shown on a screen connected to the host (HDMI, DisplayPort).
- If your host kernel lacks `CONFIG_INET_DIAG_DESTROY`, open TCP connections are not closed when a network goes away or an app loses network access; they hang until they time out. If it lacks tc actions (`CONFIG_NET_ACT_BPF` and related), the download rate limit in developer options does not work. `host-preflight.sh` reports both. The kernel of the official RUBIK Pi 3 Ubuntu image has them. The kernel of Raspberry Pi OS on the Raspberry Pi 5 does not. See [Socket destroy and tc actions](#socket-destroy-and-tc-actions).
- No telephony.
- The host manages the network. The container reads it and does not change it.
- Some features depend on host kernel options (tethering NAT, data quotas, data saver, NNAPI shared memory). `host-preflight.sh` lists what your host lacks and what that costs.
- Not a phone ROM. There are no consumer features, and none are planned.

### Hardware in the container

Here is what works in this preview, what we have not verified, and what is not supported. "Not verified" means exactly that: it may work, but we have no test of it on this image, so do not plan on it.

| | Status | Notes |
|---|---|---|
| Screen connected to the host (HDMI, DisplayPort) | Not supported | Virtual display; use scrcpy |
| Touch, mouse and keyboard through scrcpy | Works | The default scrcpy input mode (over adb). To type, see [Typing through scrcpy](#typing-through-scrcpy). `--keyboard=uhid` and `--mouse=uhid` are not supported |
| USB touch screen, keyboard or mouse plugged into the host | Not verified with real devices | By design, devices plugged in after the container has started are passed to Android, **also while locked**; the ones already plugged in at the start are not. We checked this with a simulated keyboard, so by design a keyboard can then be used on a locked device; this has not been verified with a physical keyboard. To keep these devices out, see `androidboot.cel.input_allow` in [docs/running.md](running.md#command-line-boot-options) |
| Sound through scrcpy | Works | scrcpy carries the sound to the computer you connect from |
| Sound on the host's speakers, HDMI audio | Not supported | Software audio only; nothing is sent to the host's sound hardware |
| Microphone | Not supported | |
| USB camera (UVC) | Verified on an x86_64 PC, on RUBIK Pi 3 and on Raspberry Pi 5 | x86_64 PC (Ubuntu 24.04): detected, also when plugged in while running. RUBIK Pi 3 (Ubuntu 24.04): detected. We simulated a disconnect and reconnect on the host (not a pulled cable) while the sample app used the camera. The app showed the camera as disconnected and did not crash, and its picture came back about 2 seconds after reconnecting. Raspberry Pi 5 (Raspberry Pi OS): detected when plugged in before the container started; the sample app showed detection boxes (2026-12-12). Other arm64 boards are not verified; the host check lists the UVC cameras it finds. Mac: not supported. More than one container on the same host: if an app in one container is already using a USB camera, an app in another container may not be able to open that camera. We saw this on RUBIK Pi 3: the sample app in the second container showed a camera error. Stop the app (or the container) that is using the camera before you open it from another container |
| Bluetooth, Wi-Fi radio, cellular | Not supported | The host owns them; the app uses the host's network |
| USB serial adapters (`/dev/ttyUSB*`, `/dev/ttyACM*`) | Not verified | |
| GPIO, on-board UART, I2C | Not supported | Not part of this edition |
| Motion sensors | Not supported | |

## Related projects and thanks

Kahlali is built on other people's open-source work. Here are the projects closest to it: what each one is for, what Kahlali uses or learned from it, and how Kahlali's goal differs. "Differs" means a different use and a different user, not better or worse.

| Project | What it is for | License | Relation to Kahlali |
|---|---|---|---|
| **Android Open Source Project (AOSP)** | The open-source code of the Android platform | Mostly Apache-2.0 | Kahlali is based on it. The system image is built from AOSP (Android 16) source, and the rendering in this preview (ANGLE on SwiftShader) comes from the AOSP tree. |
| **redroid** | Android in containers on Linux hosts, for the cloud: cloud gaming, virtual phones, automated testing, many instances on one host | Apache-2.0 (as stated in the redroid docs) | Kahlali's container edition follows the approach redroid showed works. A few source files derive from redroid's work and are credited in the image NOTICE; no redroid binaries are shipped. |
| **LineageOS** | A free, community-maintained distribution based on Android, for people's own phones and tablets | Per component (Jelly: Apache-2.0) | Kahlali's built-in browser is based on LineageOS Jelly, renamed and restyled, with its NOTICE kept. |
| **Waydroid** | Android in a container on a regular desktop Linux system, so Android apps run next to Linux apps | GPL-3.0 | No shared code. A related project in the same space. |

**AOSP.** Kahlali would not exist without the Android Open Source Project. On top of it, Kahlali adds a system layer for single-purpose devices: supervision of the managed app, lock mode, and the local console. Graphics in this preview use ANGLE (BSD-3-Clause, The ANGLE Project Authors) on SwiftShader (Apache-2.0), both from the AOSP tree. The container also depends on Linux kernel features such as binderfs, which gives each container its own binder devices.

**redroid.** redroid showed that a full Android system can boot in an ordinary Linux container on Docker, and Kahlali's container edition followed that path. What Kahlali ships today is its own container vendor and start-up programs. The parts that derive from redroid's source are named in the image NOTICE: the gralloc module (AOSP gralloc, modified by redroid, then by us), framework overlay values, and the HAL list from redroid's device configuration. redroid is built to run many Android instances, mostly in the cloud. Kahlali is the system of a single device that keeps running its apps with no one watching it. Thank you to the redroid maintainers.

**LineageOS.** For years, the LineageOS community has kept AOSP-based systems going on a very wide range of phones and tablets. Kahlali and LineageOS are both based on AOSP, for different users: LineageOS is for a person's everyday phone or tablet, and Kahlali is for a device in the field. Kahlali's built-in browser is based on LineageOS Jelly (Apache-2.0). We changed its package name, colours and icon, and the LineageOS icon is not used. Its NOTICE keeps the LineageOS copyright and lists our changes. Thank you to the LineageOS contributors.

**Others.** Waydroid runs Android in a container on a regular desktop Linux system, for people who want Android apps on their Linux computer. Kahlali shares no code with it. It is listed here for comparison.

Every component in the image, with its license, is listed in `/system/etc/NOTICE.xml.gz` and `/vendor/etc/NOTICE.xml.gz`. Project names are used only to identify those projects; Kahlali is not affiliated with or endorsed by any of them.

## Where the name comes from

Kahlali (say *KAH-lah-lee*) is made from two Taiwanese (Taigi) word parts: 甲 *kah* means scales or armour, and 鯪鯉 *lâ-lí* is the pangolin. It is a coined name, not an existing Taigi word. The Ministry of Education's [Dictionary of Frequently-Used Taiwan Taigi](https://sutian.moe.edu.tw/zh-hant/su/12938/) (entry for 鯪鯉, in Chinese) describes the pangolin as covered in horny scales, toothless and good at digging. That is why Kahlali's pangolin holds your app in its front paws rather than in its mouth.

If you come across a pangolin in Taiwan, the Wildlife Rescue Center of the Taiwan Biodiversity Research Institute (Ministry of Agriculture) explains what to do: [發現穿山甲怎麼辦](https://www.tbri.gov.tw/WRRC/view.php?theme=web_structure&id=98) (in Chinese). We link to it for information only; Kahlali has no connection with these institutions.

## Security notes

- **This release publishes the image as a user build only.** A user build behaves like a device in production: an authorized adb key gives a shell and app installs, but not `adb root`. Its tag is **`1.1.0-a16-user`**, which always means this release; the `user` tag moves to each newer release. There is no userdebug image (with `adb root`) in this release. The image accepts only the keys you pass in and carries none of its own. It refuses to start rather than fall back to unauthenticated adb. Whoever controls Docker on the host controls the container.
- To profile your own app on this image (Android Studio Profiler, heap dumps), install a debuggable build of it, such as the debug variant Android Studio builds by default. A release build that only declares `<profileable android:shell="true"/>` gets the reduced profiling Android allows for profileable apps, without heap dumps.
- **Forgot the admin password, or pressed *Reset Kahlali settings*?** If you started the container as in the Quick start, the bootstrap directory is already mounted at `/cel/bootstrap`. Download the tool next to `host-preflight.sh` with `curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/kahlali-bootstrap-pw.sh`. Then put a one-time password in place with `sudo bash kahlali-bootstrap-pw.sh --dir /var/lib/kahlali/kahlali/bootstrap`. When you sign in with it, you must set a new password. A container started without that mount has to be recreated on the same volume first, and the `kahlali-data` volume keeps your apps and data. Details: [docs/running.md](running.md#password-reset).
- Keep ports on `127.0.0.1` as in the example. Ports published with `-p` bypass host firewalls such as ufw. For remote access, use an SSH tunnel. The console is plain HTTP on those ports.
- The preview image is signed with the Kahlali community keys (certificate `O=Kahlali, CN=Kahlali Community`), not the AOSP test keys. Every copy of the preview uses the same keys, so they cannot stand in for a product's own signing keys. That is why the preview image is not for commercial use as is. For commercial customization, [talk to us](#working-with-us); the signing keys are part of what we settle there. Re-signing the image yourself is not a way around this. The OS source is not part of this release, and [LICENSE-IMAGE](../LICENSE-IMAGE) (section 4) does not allow distributing modified Kahlali components.
- Report vulnerabilities privately; see [SECURITY.md](../SECURITY.md).

## Working with us

Kahlali is maintained by Hsin-Hsien Lee, who started the project. Project page: [https://github.com/kahlali](https://github.com/kahlali).

- **Working together, or a license for commercial deployment**: for your board, your app or your deployment, write to **contact@kahlali.org**. Tell us what the device does, which board and operating system it has, and what you want from Kahlali. For commercial customization, tell us how many devices and which board, and we will reply with how pricing works.
- **Questions and bugs**: ask in [Discussions and issues](../SUPPORT.md), in public, so the next person finds the answer. **Security vulnerabilities**: report them privately; see [SECURITY.md](../SECURITY.md).

There is no guaranteed response time for mail or community questions, and the preview has no committed support period or fixed update schedule ([SUPPORT](../SUPPORT.md), [SECURITY](../SECURITY.md#supported-versions)). Security reports are read and handled as described in [SECURITY.md](../SECURITY.md), with no guaranteed fix date. Support periods and response times for deployed products are part of a commercial agreement.

If maintenance of Kahlali stops, that will be announced, and the parts that can be made public at that time will be made public.

On one page: [What is open, what is by separate agreement](open-and-agreement.md). Want to try it first? [A short trial for device makers and distributors](quick-trial.md).

## License and trademarks

- Tools and porting kit: Apache-2.0. SDK and sample app: Apache-2.0 OR MIT, your choice. Each repository has its `LICENSE` and `NOTICE`.
- The container image is a free evaluation binary; it is not open source. It contains Android Open Source Project components under their own licenses. GPL components come with a written offer for the corresponding source, linked from each release.
- The Kahlali components in the image (system agent and web console, console app, system daemon) are provided under the **[Kahlali Container Image License](../LICENSE-IMAGE)**: free for evaluation, learning, development, demonstrations and other non-commercial use, as long as it is not a commercial deployment. **Commercial deployment requires a separate agreement**; [write to the project](#working-with-us). Section 3 of that license defines commercial deployment: devices or services provided to others for a fee, and production use (real operations of a business, public body or other organisation, such as devices doing actual work in the field; non-profit organisations count too). Open-source components in the image (AOSP, Mesa, WebView …) and our code published under Apache-2.0 are not restricted by it. Inside the image they are listed in `/system/etc/NOTICE.xml.gz` and `/vendor/etc/NOTICE.xml.gz`, and the license itself is at `/system/etc/LICENSE-IMAGE`.
- Accepting the license: the container starts only with `-e CEL_ACCEPT_LICENSE=<license version>` (or `yes`). The setup wizard in the console shows the same summary with a link to the full text. The acceptance (account or deployer, time, license version) is recorded only on the device's data volume and is never sent anywhere. When a release changes the license, the console shows what changed, and the device keeps running as before.
- The Kahlali name, logo, boot animation, console intro and default wallpaper are **not** covered by the code licenses. You may use them unmodified, replace them with your own, or turn them off. You may not modify, adapt or make derivative works of them without our written permission, or use them on derived products. There are two exceptions. First, the logo (not the character) may be used unmodified in articles, tutorials, slides and videos about Kahlali itself, without suggesting that we have endorsed them. Second, a system you ship yourself may say in plain text that it is based on Kahlali, as long as the Kahlali name is not part of your product name and you do not use the logo or character. See section 6 of [LICENSE-IMAGE](../LICENSE-IMAGE) and [TRADEMARK.md](../TRADEMARK.md).

Android is a trademark of Google LLC. Kahlali is based on the Android Open Source Project (AOSP). Raspberry Pi is a trademark of Raspberry Pi Ltd. Other product names (RUBIK Pi, Docker, GitHub …) are used only to identify the hardware and software Kahlali runs on or works with; they belong to their owners, and no affiliation or endorsement is implied. See [TRADEMARK.md](../TRADEMARK.md).
