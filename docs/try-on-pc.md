# Try Kahlali on a PC: x86_64 Linux (Ubuntu 24.04)

> **This is a trial and development setup.** On a PC you can look at the console, install your app, and try supervision and lock mode. It is not a deployment platform. Kahlali running on a PC does not mean an x86 board can be used in the field. To run Kahlali on a board, see [Getting started](get-started.md#run-it-on-a-board). You see the screen with scrcpy, and nothing appears on a connected screen.

This guide takes you from an x86_64 computer with Ubuntu 24.04 to the Kahlali console in your browser. The console is the web page where you manage the device. Kahlali runs in a container, a packaged environment that Docker runs on your computer. scrcpy is a tool that shows an Android screen in a window. adb is the Android tool for installing apps and running commands on a device.

## What you need

You use two machines, which can be the same one: the **host** that runs the container (this PC), and **your computer**, the one you connect from, where you run adb, scrcpy and the browser. Each item comes with its install command. If a tool is already installed, you can skip its line. On a host that also runs other services, keep in mind that `apt install` upgrades a package when a newer version is available. In the Version column, *tested* means the version we used. It is not a minimum.

### On the host (this PC)

- An x86_64 computer with Ubuntu 24.04 LTS and the Ubuntu generic kernel (`uname -r` ends in `-generic`). We tested Ubuntu 24.04.5 with kernel 6.8.0-149-generic. Your user must be able to run `sudo`.
- CPU and memory: the container gets 4 CPUs and 3 GB of memory (`--cpus 4 --memory 3g` in step 5). These are the values we tested. The computer needs that much to spare, on top of what it already runs.
- Disk: at least 4 GB free where Docker keeps its data. That is the host check's threshold. The x86_64 image takes about 3.1 GB once pulled (*measured*). If you plan to update, we *suggest* 8 GB free, because an update keeps the previous image.
- Network: access to the Ubuntu archive and to `ghcr.io` during setup.

| Software | How to install | Version |
|---|---|---|
| Docker Engine | Step 2: `sudo apt update && sudo apt install docker.io`, and your user in the `docker` group. Docker Engine from docker.com works too. | cgroup v2 (step 2 checks it). Tested: 29.9 |
| curl | `sudo apt update && sudo apt install curl` | The Ubuntu 24.04 package |
| SSH server, only if adb runs on another computer | `sudo apt update && sudo apt install openssh-server` | The Ubuntu 24.04 package |
| binder module, only if step 3 says it is missing | `sudo apt update && sudo apt install linux-modules-extra-$(uname -r)` | Must match the running kernel; the command picks it |

### On your computer (the one you connect from; it can be this PC)

| Software | How to install | Version |
|---|---|---|
| adb (Android SDK Platform-Tools) | [Download Platform-Tools](https://developer.android.com/tools/releases/platform-tools) for your system and agree to its terms there. On Linux, unpack it and put it on your `PATH` (commands below). On macOS you can also use `brew install --cask android-platform-tools`. Check: `adb version` | Tested: 37.0.0 |
| scrcpy | Linux: the static build, as [scrcpy's Linux guide](https://github.com/Genymobile/scrcpy/blob/master/doc/linux.md) says; that guide marks `apt install scrcpy` as an obsolete version. macOS: `brew install scrcpy`. Windows: [scrcpy's Windows guide](https://github.com/Genymobile/scrcpy/blob/master/doc/windows.md) | Tested: 4.0 |
| A web browser | Any current browser | — |
| ssh and scp, only if adb runs on another computer | Linux: `sudo apt install openssh-client`. macOS: part of macOS; `ssh -V` shows it. Windows: the OpenSSH Client, as [Microsoft's guide](https://learn.microsoft.com/windows-server/administration/openssh/openssh_install_firstuse) says (we have not tested Windows) | — |

adb on Linux, after the download:

```sh
sudo apt update && sudo apt install unzip
unzip ~/Downloads/platform-tools-latest-linux.zip -d ~               # creates ~/platform-tools
echo 'export PATH="$HOME/platform-tools:$PATH"' >> ~/.bashrc         # open a new terminal afterwards
```

We have not tested other Linux distributions, other Ubuntu releases, or Windows (including WSL) as the host.

## 1. Check the computer

```sh
uname -m          # must print x86_64
uname -r          # must end in -generic
```

## 2. Install Docker

If Docker is already installed (`docker version` responds), skip the `sudo apt install -y docker.io` line. When Docker Engine from docker.com is already there, installing `docker.io` fails with a package conflict.

```sh
sudo apt update
sudo apt install -y docker.io
sudo usermod -aG docker $USER
```

Log out and back in, so that your user can run `docker` without `sudo`. Then check:

```sh
docker version --format '{{.Server.Version}}'    # prints the Docker Engine version
docker info --format '{{.CgroupVersion}}'        # must print 2
```

## 3. Check the host (read-only, changes nothing)

```sh
curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/host-preflight.sh
less host-preflight.sh            # read it before you run it
sudo sh host-preflight.sh         # 0 = ready, 1 = ready with reduced features, 2 = cannot run
```

The host check only reads, and it tells you what is missing and how to fix it. On Ubuntu 24.04 with the generic kernel we get **1**. The reason is that Ubuntu's kernel lacks a few Android-specific options, so the image switches to its fallbacks by itself. This is what you lose:

| Missing | Effect |
|---|---|
| `xt_quota2` (Android Common Kernel only) | Tethering NAT, data usage accounting and quotas, data saver |
| ashmem (removed from mainline Linux in 5.18) | NNAPI shared memory, the MPEG-2 extractor (memfd is used instead) |
| `CONFIG_INET_DIAG_DESTROY` (if your host kernel lacks it) | Open TCP connections are not closed when a network goes away or an app loses network access; they hang until they time out |
| tc actions, `CONFIG_NET_ACT_BPF` and related (if your host kernel lacks them) | The download rate limit in developer options does not work |
| SELinux on the host (Ubuntu uses AppArmor) | The Android SELinux sandbox is not enforced (it is not enforced in the container on any host; see [SECURITY.md](../SECURITY.md)) |

- Binder is the part of the Linux kernel that Android programs use to talk to each other. If the check reports a missing binder module, run `sudo apt update && sudo apt install linux-modules-extra-$(uname -r)`, then run the check again.
- The item "Ubuntu 6.8/6.11 binder bug" must be `ok`. On the generic kernel, it is. If it is `MISSING`, see [Troubleshooting](#troubleshooting).

## 4. Prepare an adb key

adb only accepts the public keys you give the container. On the computer that will run adb, run this once:

```sh
adb start-server                  # creates ~/.android/adbkey.pub
```

If adb runs on another computer, the computer that runs the container needs no adb and has no `~/.android`. In that case, copy the other computer's key here first. `scp` here and the tunnel in step 6 need the SSH server on this PC ([What you need](#what-you-need)). On the computer with adb, run:

```sh
scp ~/.android/adbkey.pub <user>@<this computer>:kahlali-adbkey.pub   # lands in your home directory here
```

Then in step 5, use `-e CEL_ADB_KEYS="$(cat ~/kahlali-adbkey.pub)"` instead of the `~/.android/adbkey.pub` line.

## 5. Read the image license, then run Kahlali

The image is free for evaluation, learning, development and demonstrations. Using it in products or services you sell, rent out or charge for, or for real operation in the field, needs a separate agreement. Read [LICENSE-IMAGE](../LICENSE-IMAGE) first. `-e CEL_ACCEPT_LICENSE=0.3` says that you accept version 0.3 of it. Without it, Android does not start. The container prints the license summary and exits. Because of `--restart unless-stopped`, Docker then starts it again and again, and it prints the summary each time. To fix that, run `docker rm -f kahlali` and run the command again with the variable. The acceptance is recorded only on this data volume, and it is never sent anywhere. A volume is the storage Docker keeps for the container; here it is called `kahlali-data`.

```sh
sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap   # an empty folder for a password reset (only root can read it)
docker run -d --name kahlali --hostname kahlali --privileged --ulimit nofile=32768:32768 --restart unless-stopped \
  --cpus 4 --memory 3g \
  -p 127.0.0.1:5555:5555 -p 127.0.0.1:8080:8080 \
  -v kahlali-data:/data -v /lib/modules:/cel/host-modules:ro \
  --mount type=bind,src=/var/lib/kahlali/kahlali/bootstrap,dst=/cel/bootstrap \
  -e CEL_ADB_KEYS="$(cat ~/.android/adbkey.pub)" \
  -e TZ="$(timedatectl show -p Timezone --value)" \
  -e CEL_ACCEPT_LICENSE=0.3 \
  ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
```

- `--privileged` gives Android in the container access to the host's devices and kernel features it needs, such as binder and the network setup. It also gives the container full control of the host, so run it only on a host you use for evaluation ([SECURITY.md](../SECURITY.md)).
- `-v /lib/modules:/cel/host-modules:ro` lets the container load the host's own binder module.
- `--mount …,dst=/cel/bootstrap` gives the container the empty folder that the `sudo install` line creates. Only root can read it. You need it to sign in again after you forget the admin password or press **Reset Kahlali settings** in the console ([Password reset](running.md#password-reset)). Until then it stays empty.
- `-e TZ=…` gives Android the host's time zone.
- `--hostname kahlali` is the device name shown in Android Settings and the console.
- `--ulimit nofile=32768:32768` gives Android tools you start with `docker exec` (for example `screencap`) a sensible open-file limit. Without it, they can fail with `fdsan: mmap failed: Out of memory`.
- `--cpus 4 --memory 3g` are the resources we tested with. We have not tested other values.
- All options are in [docs/running.md](running.md).

Check that the container took your key:

```sh
docker logs kahlali 2>&1 | grep "Kahlali adb"   # Kahlali adb: 1 key(s) authorized.
```

If that line shows `WARNING`, adb will refuse your computer. Check the path in `$(cat …)` first. Fix it, run `docker rm -f kahlali`, and run the command again. The volume stays.

The first start of a new volume is slower than later ones, because Android compiles apps once. That took about 30 seconds on our test PC. `docker logs` does not say when booting is done. Step 7 checks it: `sys.boot_completed` prints `1`.

## 6. Get the first password and sign in

```sh
docker logs kahlali 2>&1 | grep "initial admin password"
```

The password is printed once, on the first start of a new volume. Only a hash is kept. Open <http://127.0.0.1:8080> and sign in as `admin` with that password. Set a new password (this is required), then finish the setup wizard. Its license step shows that you already accepted the license with `CEL_ACCEPT_LICENSE`. If you later forget the password, or press **Reset Kahlali settings** in the console, see [Password reset](running.md#password-reset). The folder it needs is already mounted (step 5).

The console and adb listen only on this computer's `127.0.0.1`, so other computers cannot reach them directly. To connect from another computer, open an SSH tunnel and keep it open:

```sh
ssh -N -L 8080:127.0.0.1:8080 -L 5555:127.0.0.1:5555 <user>@<this computer>
```

Then use `http://127.0.0.1:8080` and `127.0.0.1:5555` on the other computer.

## 7. Check that it works

```sh
adb connect 127.0.0.1:5555
adb -s 127.0.0.1:5555 shell getprop sys.boot_completed    # 1 = boot completed
adb -s 127.0.0.1:5555 shell getprop ro.product.cpu.abi    # x86_64
```

To see the screen, run `scrcpy -s 127.0.0.1:5555`. After the setup wizard, the device is locked to a full-screen web page with a built-in demo page. Tap the orange test button on it and choose **End process** or **Freeze it** to watch Kahlali bring the page back ([what you see](../README.md#what-you-see-when-the-device-is-locked)). Next, put your own app in its place, as in [step 5 of the Quick start](details.md#quick-start).

## Known limitations

- This is a trial and development setup, not a deployment platform.
- The x86_64 image has no ARM translation. Apps that ship only arm64 native libraries do not run here.
- Graphics are drawn in software only, with no GPU acceleration. Nothing appears on a screen connected to the computer. The display is virtual; use scrcpy.
- USB cameras are not covered by this guide yet.
- The feature gaps the host check lists (tethering NAT, data usage accounting, NNAPI shared memory, SELinux sandbox).
- No Google Play / GMS.

## Stop and remove

```sh
docker stop kahlali                  # stop (apps and settings stay in the kahlali-data volume)
docker start kahlali                 # start again
docker rm -f kahlali                 # remove the container (the volume stays)
docker volume rm kahlali-data        # delete apps, settings and the admin account too: cannot be undone
sudo rm -r /var/lib/kahlali/kahlali     # delete the password-reset folder from step 5 too
sudo rmdir /var/lib/kahlali             # and its empty parent folder (skip if other containers on this host use it)
docker image rm ghcr.io/kahlali/kahlali-container:1.1.0-a16-user   # delete the image too (frees about 3.1 GB; docker pull brings it back)
```

## Troubleshooting

| Problem | What to do |
|---|---|
| The container stops, or keeps restarting, right after it starts | `docker logs kahlali`. If it shows the license summary, `-e CEL_ACCEPT_LICENSE=0.3` is missing or has another value. |
| `docker: permission denied` | You have not logged out and back in after `usermod -aG docker` (step 2). |
| The check exits with 2 | Follow its `fix:` line. For a missing binder module: `sudo apt update && sudo apt install linux-modules-extra-$(uname -r)`. |
| "Ubuntu 6.8/6.11 binder bug" is `MISSING` | This kernel is not built with `CONFIG_INIT_STACK_ALL_ZERO=y`; Android processes crash at random and the image cannot work around it. Use the Ubuntu generic kernel, or change the kernel as the `fix:` line says. |
| No "initial admin password" line | The volume is not new: the password was printed on its first start. If you have lost it, see [Password reset](running.md#password-reset). |
| The console does not load | `curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8080` on the host must print `200`. If not, wait for the boot to finish (step 7: `sys.boot_completed` prints `1`). From another computer, check that the SSH tunnel is still open. |
| Port 8080 or 5555 is already in use (`docker run` says `address already in use`) | Change only the left number of `-p`, for example `-p 127.0.0.1:18080:8080`. Then open `http://127.0.0.1:18080`, and use the same number on both sides of the SSH tunnel: `-L 18080:127.0.0.1:18080`. If you change 5555, for example to 15555, change the tunnel the same way and use `127.0.0.1:15555` in step 7 too: `adb connect`, `adb -s` and `scrcpy -s`. |
| No network in the container after `docker network disconnect` / `connect` | On a running container, `connect` after a `disconnect` fails (`failed to set gateway`). Change the network while the container is stopped: `docker stop kahlali`, then `docker network connect …`, then `docker start kahlali`. |
| `adb` says `unauthorized` | `docker logs kahlali 2>&1 \| grep "Kahlali adb"`: with a `WARNING`, no key arrived (check the path in `$(cat …)`). Otherwise the key you gave the container is not the key of the computer that runs adb. Recreate the container with the right `adbkey.pub` (`docker rm -f kahlali`, then step 5 again); your data in `kahlali-data` stays. |
