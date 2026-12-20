# Running the Kahlali container

[繁體中文](running.zh-TW.md)

This page is the reference for the container image. It covers host requirements, `docker run` options, adb keys and password reset. The host is the machine that runs the container. For the short version, see the [Quick start](details.md#quick-start).

## Host requirements

Run `host-preflight.sh` first. It only reads: it loads no module, writes no file and changes no setting. It checks the running kernel, not just its config. The exit code means:

- `0`: ready.
- `1`: ready, with reduced features.
- `2`: cannot run.

`--json` prints the same result as JSON (`verdict`, `exit_code`, `host`, `image`, `losses`, `checks[]`).

Most items below are Linux kernel features. You do not need to know them all. The host check tells you which ones are missing, and how to add them. Two words come up often. Binder is the part of the kernel that Android programs use to talk to each other (IPC). netd is the Android program that sets up the network.

**Required**

| Item | Why |
|---|---|
| arm64 host | The preview image is arm64. 4 KB and 16 KB page sizes both work; 64 KB does not |
| or x86_64 host (trial) | For trying Kahlali on a PC only, not for deployment: 4 KB pages; see [Try Kahlali on a PC](try-on-pc.md). A Mac runs the arm64 image in a colima VM: [Try Kahlali on a Mac](try-on-mac.md) |
| Linux kernel ≥ 5.4 | Android 16 does not boot on older kernels |
| binder + binderfs | Android IPC. Built in, or a loadable `binder_linux` module (see [Extra mounts](#extra-mounts)) |
| No known-bad binder | Some Ubuntu 6.8 and 6.11 kernels carry a binder bug (an uninitialized LSM context) that makes Android processes crash at random. It is hidden when the kernel is built with `CONFIG_INIT_STACK_ALL_ZERO=y`, so the check fails only on affected kernels built without it (it reports UNVERIFIED if it cannot read the kernel config). The image cannot work around it; the check prints the steps for your kernel (on Ubuntu 24.04: the HWE kernel `linux-generic-hwe-24.04`; otherwise a kernel 6.14 or newer, or one built with `CONFIG_INIT_STACK_ALL_ZERO=y`) |
| cgroup v2 with the memory controller | Android task profiles |
| memfd with `F_SEAL_FUTURE_WRITE`, DMA-BUF system heap | Shared memory and graphics buffers |
| Namespaces; eBPF, also on cgroups (`CONFIG_BPF_SYSCALL`, `CONFIG_CGROUP_BPF`) | The container itself; the Android network programs. Without them the container does not finish booting |
| Policy routing for IPv4 **and** IPv6 (`CONFIG_IP_MULTIPLE_TABLES`, `CONFIG_IPV6_MULTIPLE_TABLES`; IPv6 not switched off with `ipv6.disable=1`) | The Android network daemon (netd) adds its routing rules for both at start and exits when one is refused: no network, and the boot does not finish. Turning IPv6 addresses off with the sysctl `net.ipv6.conf.all.disable_ipv6=1` is fine |
| Netlink XFRM and NETFILTER (`CONFIG_XFRM_USER`, `CONFIG_NETFILTER_NETLINK`; modules are fine) | netd opens both at start and exits without them |
| Docker, ≥ 4 GB free disk | — (the check also recognizes podman and LXC; this release supports Docker only) |

**Recommended.** Without these, the container still runs, with fewer features. The default command already turns on the matching fallbacks.

| Item | Without it |
|---|---|
| PSI (`psi=1`) | No low-memory killer daemon; the kernel OOM killer is used instead |
| Legacy iptables for netd (incl. `xt_quota2`, Android Common Kernel only) | No tethering NAT, data usage accounting/quotas or data saver |
| ashmem (Android Common Kernel only) | No NNAPI shared memory, no MPEG-2 extraction |
| FUSE | No `/sdcard` shared storage |
| SELinux on the host | Android runs without its SELinux sandbox: services and apps are not confined by policy (the default command sets `androidboot.cel.binder_nosid=1`). You do not need to switch the host to SELinux for Kahlali |
| Socket diagnostics with destroy (`CONFIG_INET_DIAG_DESTROY`) | Open TCP connections are not closed when a network goes away or an app loses network access; they hang until they time out |
| tc eBPF (`CONFIG_NET_SCH_INGRESS`, `CONFIG_NET_CLS_BPF`) | No eBPF fast path for tethering and 464XLAT, no DSCP marking |
| tc actions (`CONFIG_NET_ACT_BPF`, `CONFIG_NET_ACT_POLICE`, `CONFIG_NET_CLS_MATCHALL`) | No network download rate limit (developer options) |
| AF_KEY (`CONFIG_NET_KEY`) | No network usage statistics |
| ESP and XFRM interfaces (or VTI) | No built-in IKEv2/IPsec VPN |
| BPF JIT, seccomp filters | Slower network path; no system call sandbox for apps and media services (neither case is tested) |
| cgroup v2 controllers cpu, cpuset, io, pids | Limits on the container (`--cpus`, `--pids-limit`, ...) do not work |
| veth, bridge and NAT | `docker run -p` on the default bridge network does not work |
| overlayfs | Docker copies the whole image for every container (more disk) |
| ≥ 2 GB RAM | Apps get killed more often |
| Kernel config at `/proc/config.gz` | Android reads it. Without it the image supplies one: from `/boot/config-$(uname -r)` if you mount it (see [Extra mounts](#extra-mounts)), otherwise a minimal one. The check reports `ok` either way |

**Resources.** The tables above list what the host check looks at. This table shows what we have measured, and what we suggest:

| | Value | Basis |
|---|---|---|
| Image | about 0.9 GB to download; on disk about 2.0 GB, or about 2.9 GB with Docker's containerd image store | Measured (arm64). The download is compressed. The containerd image store (`docker info` shows `io.containerd.snapshotter.v1`; Ubuntu's Docker 29 on our [RUBIK Pi 3](https://www.rubikpi.ai/) uses it) keeps the download next to the unpacked image, and `docker image ls` shows the sum as `DISK USAGE` |
| Free disk | 4 GB (enforced); 8 GB if you update | Enforced by the check; 8 GB is *suggested*: two image versions plus a copy of the data volume |
| RAM | 2 GB passes the check, 4 GB has no note; we test on an 8 GB board | Idle memory use on RUBIK Pi 3 is not measured yet |
| CPU | `--cpus 4` in the commands above | Limits the first-boot app compilation (Android compiles on all cores) that has reset a RUBIK Pi 3 in our earlier tests; remove it if your board has active cooling. Not yet measured with Docker on RUBIK |

The full table, with the reason for each item, is in [Requirements](details.md#requirements).

Do you build your own host kernel, for example with Yocto or Buildroot? Use [`kernel/kahlali-container.cfg`](../kernel/kahlali-container.cfg) as a config fragment. Its sections match the two tables. Sometimes the check cannot read the kernel config, and the running kernel does not show the answer either. Then it prints `UNVERIFIED` for that item, and it does not block.

**16 KB pages.** The page size is the unit in which the kernel manages memory. On a host kernel with 16 KB pages, such as Raspberry Pi OS on the [Raspberry Pi 5](https://www.raspberrypi.com/products/raspberry-pi-5/), every native library in your app should be 16 KB-aligned. If it is not, Android shows a warning and tries a compatibility mode; some apps run that way and some do not, so do not rely on it. Check an APK with `tools/check_16k_align.py <apk>`, on any computer with Python 3.6 or later; it needs only the standard library ([how](try-on-pi5.md#10-check-your-apk-for-16-kb-pages)). Android Gradle Plugin 8.5.1+ / NDK r28+ align by default.

### Other arm64 Linux hosts

We check Kahlali on RUBIK Pi 3 with its official Ubuntu 24.04 image, for which the [Quick start](details.md#quick-start) is written, and on Raspberry Pi 5 with Raspberry Pi OS, which has [its own guide](try-on-pi5.md). Other arm64 Linux hosts with Docker are **not verified**. If you try one, use the same image and the same `docker run` command. These are the steps that can differ:

- **Docker.** Install Docker Engine the way your distribution does it (on Ubuntu and Debian: `sudo apt update && sudo apt install docker.io`), or with [Docker's instructions](https://docs.docker.com/engine/install/). Then let your user run `docker` without sudo ([post-install steps](https://docs.docker.com/engine/install/linux-postinstall/)).
- **Host check first.** `sudo sh host-preflight.sh` checks the running kernel of any host, and says what is missing. Its `fix:` lines give an Ubuntu or Debian command where there is one, and a general step otherwise. On other distributions, look for the same kernel module or option. If binder is missing altogether, the kernel has to be rebuilt (see the config fragment above).
- **16 KB pages.** Some arm64 boards run a kernel with 16 KB pages. The host check then prints a `NOTICE`. Every native library in your app should then be 16 KB-aligned (see above).
- **Time zone.** `-e TZ="$(timedatectl show -p Timezone --value)"` needs systemd. Without systemd, write the zone ID yourself, for example `-e TZ=Europe/Berlin`.
- **CPUs.** `--cpus` cannot be more than the number of CPUs the host has. On a board with fewer than 4, lower it.
- **Model.** The model name comes from the host's device tree, the file that describes the board's hardware (see [Model](#docker-run) below).
- **Hardware.** USB cameras (UVC) and the other items in [Hardware in the container](details.md#hardware-in-the-container) are verified only where that table says so. The host check lists the UVC cameras it finds, under the optional items.

## docker run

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
```

- `CEL_ACCEPT_LICENSE` is your acceptance of the [image license](../LICENSE-IMAGE). Give the license version (`0.3`), or `yes` for the version the image ships. A version newer than the one in the image also starts the container. In some cases the container does not start Android: the variable is missing, its value is not a version or `yes`, or it names an older version on a volume that has not accepted any license yet. Then the container prints the license summary, where to read the full text and how to accept. It exits with status 2 before Android starts, and `docker logs kahlali` shows this. With `--restart unless-stopped`, Docker then starts the container again and again, and the summary is printed each time. Run `docker rm -f kahlali` and start it again with the variable. The acceptance is recorded on the data volume (`/data/misc/cel/license/acceptance.json`, readable only by root inside the container), and it is never sent anywhere. A newer image may ship a new license version. A volume that accepted an earlier version then keeps starting as before, and the web console shows what changed until an admin accepts the new version. Update `CEL_ACCEPT_LICENSE` when you recreate the container. **Reset Kahlali settings** in the console also clears the record. The container records your `CEL_ACCEPT_LICENSE` acceptance again right after.

- `-v /lib/modules:/cel/host-modules:ro` lets the container load the host's own binder module when it is not loaded yet (see [Extra mounts](#extra-mounts)). It does no harm when binder is already loaded or built in.
- The default values of the supervision and lock settings, and how to change them, are in [Default settings](defaults.md).
- `/data` is the volume that holds apps, settings and the admin account. A volume is the storage Docker keeps for a container. Keep the same volume when you recreate the container, for example with a new image.
- `--ulimit nofile=32768:32768` sets the open-file limit for commands you run with `docker exec kahlali …`. Without it, they get the container runtime's default. That default depends on the Docker setup of the host. We have seen 1073741816 with Docker 26, and 1024 with Docker 29. When it is that high, Android tools such as `screencap` fail with `fdsan: mmap failed: Out of memory`, because Android sizes a per-process table from that limit. `adb shell` and scrcpy are not affected, because adbd sets its own limit.
- `--cpus 4` limits first-boot app compilation. Remove it if your board has active cooling (see [Requirements](details.md#requirements)).
- `TZ` is the host's time zone, as a zone ID (`Asia/Taipei`, `Europe/Berlin`). Android uses it at every start. Without `TZ`, a bind-mounted `/etc/timezone` (`-v /etc/timezone:/etc/timezone:ro`) works too. A bind-mounted `/etc/localtime` only works for zones without daylight saving. Once someone changes the zone in the console, the console's choice stays until it is set back to the host's zone. A POSIX rule such as `CST-8` is not accepted.
- `docker restart kahlali` works as usual. The container reads its address, route and DNS from Docker at every start. In unlocked mode, the managed app is opened once at every start, but not after a deliberate stop.
- **Changing the container's network.** Do it while the container is stopped: `docker stop kahlali`, then `docker network disconnect` / `docker network connect`, then `docker start kahlali`. On a running container, `docker network connect` after a `disconnect` fails (`failed to set gateway … network is unreachable`). The container then stays without network until it is stopped and started again.
- **Device name.** `--hostname kahlali` names this device. So does `-e CEL_DEVICE_NAME=<name>`; when both are set, `CEL_DEVICE_NAME` wins. The name shows as the *Device name* in Android Settings, in the console header, in the first-time setup wizard, and in `GET /api/v1/device` (`device_name`). The console's sign-in page shows the [install ID](#install-id) instead. Any text is fine (for example `RUBIK-展示機`), up to 32 characters. Control characters and quotes are dropped. Docker's default hostname is the container ID, and `--name` does not change it. So give each container its own `--hostname`. The name is set again at every start, so change it here rather than in Android Settings.
- **Model.** The model (`ro.product.model`) is shown for example in scrcpy and `adb devices -l`. It names the board the container runs on: `Container on <board>`. `<board>` comes from the host's device tree (on a PC, from its DMI product name, or from the motherboard name when the product name was never filled in), shortened to the board's name. On RUBIK Pi 3 the model is `Container on RUBIK Pi 3`, so scrcpy shows `Kahlali Container on RUBIK Pi 3`. When nothing is found (for example without `--privileged`), it is just `Container`. To set the board name yourself, use `-e CEL_PLATFORM_NAME=<name>`. The name may use ASCII letters, digits, blanks and `. - _ +`, up to 32 characters; a longer name ends at the last whole word that fits. `-e CEL_PLATFORM_NAME=none` leaves the board name out. `docker logs` shows the name it used (`Kahlali platform: …`), or `Kahlali platform: (none, CEL_PLATFORM_NAME)` when you turned it off.
- `-e CEL_MODEL_SUFFIX=on` also adds a suffix to the model, so that you can tell several containers apart. The suffix is the device name, when that name consists only of ASCII letters, digits, `.`, `_` and `-` (`--hostname kahlali-01` gives `Container on RUBIK Pi 3 · kahlali-01`). Otherwise, for a name with blanks or other characters such as `RUBIK-展示機`, the suffix is the last 4 characters of the [install ID](#install-id) (`Container on RUBIK Pi 3 · 2aa5`). `off` never adds a suffix. Without the variable (`auto`), the suffix follows developer mode as it was at the last start. On this image, it is on when developer mode is explicitly on, and off otherwise. Brand, product name, device and fingerprint never change.
- **Console address on the welcome screen.** The container cannot tell which address and port people on site use to open the console. That depends on your `-p` and on the host's address. So by default the welcome screen only says where to find the console. With `-e CEL_WELCOME_URL=<address>`, the welcome screen shows that address and a QR code for it. For example, on a host at 192.0.2.20 that publishes the console with `-p 8080:8080`, use `-e CEL_WELCOME_URL=http://192.0.2.20:8080/`. The address must start with `http://` or `https://` and contain no blanks. Anything else is ignored, and `docker logs` says so. `docker logs` shows the address it used (`Kahlali welcome screen: …`). `none` shows no address. It is set again at every start, so change it here.
- `--restart unless-stopped` also matters for the optional **daily restart** (console: *System › Restart & reset*). Restarting Android stops the container, and Docker starts it again. With `--restart no`, the container stays stopped after a daily restart.

### Extra mounts

`host-preflight.sh` tells you whether you need these. A mount makes a file or directory of the host visible inside the container.

| Mount | When |
|---|---|
| `-v /lib/modules:/cel/host-modules:ro` | binder is a module that is not loaded yet; the container loads the host's own `binder_linux` |
| `--mount type=bind,src=/boot/config-$(uname -r),dst=/cel/host-kconfig,readonly` | the host has no `/proc/config.gz` but has `/boot/config-*` (leave it out if the file does not exist) |

### Command line (boot options)

Boot options are settings Android reads when it starts. In this image they are the default command of the container. Arguments after the image name **replace** the whole default command. So to change one option, start from the image's default command, and pass all of it. This prints it:

```sh
docker image inspect --format '{{join .Config.Cmd " "}}' ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
```

You can paste the printed line after the image name in your `docker run` command, and change the option there. Or you can let the shell do it, as in the portrait example below. Do not store the line in a variable and pass `$CMD`. zsh, the default shell on macOS, does not split a variable into words. Docker then gets the whole line as one argument, and Android keeps restarting (the log shows `Kernel configs could not be fetched`). The `$(…)` form below works the same in bash and zsh.

| Option | Meaning |
|---|---|
| `androidboot.hardware=…` | container vendor (keep the value from the default command) |
| `androidboot.cel.gpu=guest` | software rendering |
| `androidboot.cel.display=1280x720@30` | screen: `WIDTHxHEIGHT[@Hz][:dpi]`. Leave out `:dpi` and the density is derived so the shortest side is just over 600dp (1280×720 → 191, 1920×1080 → 287): the tablet layout at any resolution, with the Back/Home/Recents buttons in the taskbar next to the dock. An explicit `:dpi` wins; "Display size" in Android settings or the Kahlali Console is kept on top of it. |
| `androidboot.cel.binder_nosid=1` | host without SELinux: binder does not require security labels |
| `androidboot.cel.ashmem_memfd=1` | host without ashmem: use memfd |
| `androidboot.cel.netd_no_iptables=1` | host without legacy iptables: netd runs without iptables |
| `androidboot.cel.net.eth=auto` | use the address, route and DNS Docker gives the container |
| `androidboot.cel.kconfig=auto` | supply a kernel config when the host has no `/proc/config.gz` |
| `androidboot.cel.binder_module=auto` | load the host's `binder_linux` from `/cel/host-modules` when needed |
| `androidboot.cel.input_allow=…` | not in the default command (or, without rewriting the command, `-e CEL_INPUT=…` with the same values; this option on the command line wins): which input devices plugged into the host (USB keyboard, mouse, touch screen) reach Android. Without it this image uses `auto`: every device plugged in after the container has started, also while locked; a device already plugged in when the container starts is not passed on, so plug it in again. `hotplug` = only devices plugged in after the start. `none` = none; `vvvv:pppp` (hexadecimal USB vendor and product ID, several separated by commas) = only these; add them after `hotplug,` to keep the hot-plugged ones too, for example `hotplug,046d:c31c`. `all` = every device, also the ones plugged in before and the host board's own buttons. The IDs identify a device but do not authenticate it. `docker logs kahlali 2>&1 \| grep 'input:'` shows the rule in effect and how to change it |

Example, a portrait screen: this is the default command with `androidboot.cel.display=720x1280@30` instead of the default display option. The other options are as in [docker run](#docker-run).

```sh
IMG=ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap   # an empty folder for a password reset (only root can read it)
docker run -d --name kahlali --hostname kahlali --privileged --ulimit nofile=32768:32768 --restart unless-stopped --cpus 4 \
  -p 127.0.0.1:5555:5555 -p 127.0.0.1:8080:8080 \
  -v kahlali-data:/data -v /lib/modules:/cel/host-modules:ro \
  --mount type=bind,src=/var/lib/kahlali/kahlali/bootstrap,dst=/cel/bootstrap \
  -e CEL_ADB_KEYS="$(cat ~/.android/adbkey.pub)" \
  -e TZ="$(timedatectl show -p Timezone --value)" \
  -e CEL_ACCEPT_LICENSE=0.3 \
  "$IMG" $(docker image inspect --format '{{join .Config.Cmd " "}}' "$IMG" | sed 's/androidboot\.cel\.display=[^ ]*/androidboot.cel.display=720x1280@30/')
docker inspect -f '{{join .Config.Cmd " "}}' kahlali   # the command the container got
```

## adb keys

adb is the Android tool for installing apps and running commands on a device. Each computer that runs adb has a key pair, and the public key is in `~/.android/adbkey.pub`. On a phone, you allow a new computer by tapping "Allow USB debugging". The container has no screen to tap, so adb accepts **only the public keys you give it**. Without a valid key, `adb devices` shows `unauthorized`. It never falls back to adb without authentication. If it cannot enforce authentication, the container does not start.

- **Where keys come from.** You can use both of these together. Merged, they can hold up to 32 keys.
  - environment variable `CEL_ADB_KEYS`: one key per line, in `adbkey.pub` format;
  - a mount at `/cel/adb_keys`: one file (several lines) or a directory of `*.pub` files, e.g. `--mount type=bind,src=$HOME/kahlali-keys,dst=/cel/adb_keys,readonly`.
- Every line is checked to be an adb public key. Anything else, for example a pasted private key, is dropped and not stored. Note that `docker inspect` shows what you put in `-e`. So **only ever pass the `.pub` file**.
- **At every start**, the key list in `/data` is replaced by the keys you passed. `CEL_ADB_KEYS=none`, with no mount, revokes all keys. If you pass nothing, the keys from the previous start stay. The log still prints a `WARNING` that no key was given, and the earlier keys keep working.
- `docker logs kahlali 2>&1 | grep "Kahlali adb"` shows how many keys the container took at this start (`Kahlali adb: 1 key(s) authorized.`). It prints a `WARNING` whenever no key is authorized. One example: `CEL_ADB_KEYS="$(cat …)"` pointed at a file that does not exist, and the list came out empty, which revokes every key. Another: nothing was given at all, and then only keys from an earlier start on this volume work.
- **Keys from another computer.** The host does not need adb. Copy the key of the computer that runs adb: `scp ~/.android/adbkey.pub <user>@<host>:kahlali-adbkey.pub`. Then use `-e CEL_ADB_KEYS="$(cat ~/kahlali-adbkey.pub)"`.
- **Changing keys.** With the environment variable, run `docker rm -f kahlali`, and run again on the **same volume** with the new key. With a mounted file, edit the file on the host and run `docker restart kahlali`.
- The image (`1.1.0-a16-user`) is a user build, the kind of build a device in production runs. An authorized key gives a shell and app installs, but not `adb root`. This release has no userdebug image.

**Port 5555.** adb connects to the container on port 5555. Docker opens a port to the outside only with `-p`. Keep `-p 127.0.0.1:5555:5555` unless you need access from your local network. Never publish it to the internet. Ports published with `-p` bypass host firewalls such as ufw. Other containers on the same Docker network can reach 5555 without `-p`, but they still need a key. For remote access, use an SSH tunnel.

## First admin password

On the **first start of a new volume**, the container generates a random one-time admin password. It prints it **once** to `docker logs`:

```sh
docker logs kahlali 2>&1 | grep "initial admin password"
```

Sign in to the console as `admin`. Set a new password (this is required), then finish the setup wizard. The printed password stops working once you change it. It is not written to logcat, to a file or to a system property. Only a hash is kept.

You can keep the password out of the log. Give the container a file with one line of 8–128 printable ASCII characters. Then set `CEL_ADMIN_PASSWORD_FILE` to the file's path inside the container. We deliberately offer no plain-text environment variable for this. With `docker run`, mount the file, and add two options to the [docker run](#docker-run) command. They are the last two lines before the image name:

```sh
install -m 600 /dev/null cel_admin_pw.txt   # an empty file only you can read; then write the password into it (one line)
sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap   # an empty folder for a password reset (only root can read it)
docker run -d --name kahlali --hostname kahlali --privileged --ulimit nofile=32768:32768 --restart unless-stopped --cpus 4 \
  -p 127.0.0.1:5555:5555 -p 127.0.0.1:8080:8080 \
  -v kahlali-data:/data -v /lib/modules:/cel/host-modules:ro \
  --mount type=bind,src=/var/lib/kahlali/kahlali/bootstrap,dst=/cel/bootstrap \
  -e CEL_ADB_KEYS="$(cat ~/.android/adbkey.pub)" \
  -e TZ="$(timedatectl show -p Timezone --value)" \
  -e CEL_ACCEPT_LICENSE=0.3 \
  --mount type=bind,src="$PWD/cel_admin_pw.txt",dst=/run/secrets/cel_admin_pw,readonly \
  -e CEL_ADMIN_PASSWORD_FILE=/run/secrets/cel_admin_pw \
  ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
```

With Docker Compose, you do the same as a secret. Docker Compose starts containers from a file instead of a long command. `docker compose` is a separate package, and Ubuntu's `docker.io` does not include it (on Ubuntu 24.04: `sudo apt install docker-compose-v2`). The file below has every option of the [docker run](#docker-run) command. If you leave out one of them, the container may not start. Without `CEL_ACCEPT_LICENSE`, it only prints the license summary. Save the file as `compose.yaml`, next to `cel_admin_pw.txt`:

```yaml
services:
  kahlali:
    image: ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
    container_name: kahlali        # the name kahlali-update.sh and the commands in these docs use
    hostname: kahlali
    privileged: true
    restart: unless-stopped
    cpus: 4
    ulimits:
      nofile: 32768
    ports:
      - "127.0.0.1:5555:5555"
      - "127.0.0.1:8080:8080"
    volumes:
      - kahlali-data:/data
      - /lib/modules:/cel/host-modules:ro
      - type: bind                 # the folder for a password reset (see Password reset)
        source: /var/lib/kahlali/kahlali/bootstrap
        target: /cel/bootstrap
    environment:
      CEL_ACCEPT_LICENSE: "0.3"
      CEL_ADB_KEYS: ${CEL_ADB_KEYS:?set CEL_ADB_KEYS to your adbkey.pub}
      TZ: ${TZ:?set TZ to the host time zone}
      CEL_ADMIN_PASSWORD_FILE: /run/secrets/cel_admin_pw
    secrets: [cel_admin_pw]
volumes:
  kahlali-data:
    name: kahlali-data             # the same volume as with docker run
secrets:
  cel_admin_pw:
    file: ./cel_admin_pw.txt       # create it yourself, chmod 600; the first sign-in still requires a change
```

```sh
sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap   # an empty folder for a password reset (only root can read it)
export CEL_ADB_KEYS="$(cat ~/.android/adbkey.pub)" TZ="$(timedatectl show -p Timezone --value)"
docker compose config --quiet && docker compose up -d   # config checks the file without starting anything
docker logs kahlali 2>&1 | grep CEL_ADMIN_PASSWORD_FILE   # first admin password: from CEL_ADMIN_PASSWORD_FILE; ...
```

If more than one is given, this order applies: the bootstrap file (below) first, then `CEL_ADMIN_PASSWORD_FILE`, then the random password in the log. The order applies only the first time a volume gets a password.

The file may not be readable, or it may not be one line of 8–128 printable ASCII characters. Then it is rejected, and **no** admin password is set. We deliberately do not fall back to a random one. `docker logs kahlali 2>&1 | grep CEL_ADMIN_PASSWORD_FILE` says why. Fix the file and restart the container. The next start tries again.

## Password reset

Root on the host can put a one-time password in place at any time. Before the first start, it replaces the random password. Later, it resets the `admin` password. The bootstrap directory `/var/lib/kahlali/kahlali/bootstrap` is where you put it. You need root (`sudo`), bash and curl on the host. On a Mac, the host is the colima VM: run the `sudo install` and `kahlali-bootstrap-pw.sh` lines in the VM (`colima ssh --profile kahlali`, then `cd ~`), not in a Mac terminal, because Docker and the directory are in the VM.

If you started the container with the `docker run` from the [Quick start](details.md#quick-start), the [PC](try-on-pc.md), [Raspberry Pi 5](try-on-pi5.md) or [Mac](try-on-mac.md) guide, or this page, the directory is already mounted at `/cel/bootstrap`. Go straight to the tool below.

A container started without that mount has to be recreated on the same volume first. Stop it, then rename it (or remove it with `docker rm kahlali`). Do not add `-v` to `docker rm`, and do not remove the `kahlali-data` volume: your apps, data and settings are in it. Then run your earlier `docker run` command again, with all its options and the `--mount` line added. If you renamed the old container and no longer have the command, `docker inspect kahlali-old` shows its options.

```sh
# only for a container started without the bootstrap mount
sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap
docker stop kahlali
docker rename kahlali kahlali-old    # keeps the old container; the kahlali-data volume stays either way
docker run ... --mount type=bind,src=/var/lib/kahlali/kahlali/bootstrap,dst=/cel/bootstrap ...   # your earlier command, plus this line
docker rm kahlali-old                # once the new container works (no -v: the volume stays)
```

```sh
# when you need it (the container may be running): you type the password; the tool does not generate or print it
curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/kahlali-bootstrap-pw.sh   # once, next to host-preflight.sh
less kahlali-bootstrap-pw.sh         # read it before you run it
sudo bash kahlali-bootstrap-pw.sh --dir /var/lib/kahlali/kahlali/bootstrap
```

- Within about 5 seconds, the password is applied to `admin`, and the file is deleted. The next sign-in must set a new password. Existing `admin` sessions end.
- The file must be owned by root, with mode 0600, one line and 8–128 characters. Otherwise it is rejected and left in place. The reason shows up in the activity log and in `GET /api/v1/setup/state` (`bootstrap.last`).
- The tool also refuses a password with a blank at the start or end, with control characters, or that is a factory default value. Its messages are in English, or in Traditional Chinese when `LANG` starts with `zh`. `--lang en|zh` chooses the language. Its `--adb` mode needs `adb root`, so it does not work with this user-build image. Use `--dir` on the host.
- **After *Reset Kahlali settings*** (**System › Restart & reset**), the accounts start over, and the admin password is a random one that nobody knows. To sign in again, put a one-time password in place as above.

## Install ID

A container has no hardware serial number. So on its first start, it generates an **install ID**: `kahlali-` and 8 hex digits, for example `kahlali-6b5a4fb7`. The ID is stored in the volume. It is printed in `docker logs` at every start. It is shown on the console's sign-in page and in **System › About**. `/api/v1/device` returns it as `serial`. It stays the same across `docker restart`, and when you recreate the container on the same volume. A new volume gets a new one.

## Known limitations

- On hosts without legacy iptables, there are no features that use iptables: tethering NAT, data usage accounting/quotas, and data saver.
- NNAPI shared memory and MPEG-2 extraction need ashmem.
- If your host kernel lacks `CONFIG_INET_DIAG_DESTROY`, open TCP connections are not closed when a network goes away or an app loses network access. If it lacks tc actions (`CONFIG_NET_ACT_BPF` and related), the download rate limit in developer options does not work.
- Graphics are drawn in software only. The preview has no host GPU acceleration.
- This edition cannot use a physical screen (HDMI, DisplayPort). The container's display is virtual; use scrcpy to see it.
- What works with USB input, sound, cameras and other hardware: [Hardware in the container](details.md#hardware-in-the-container).
