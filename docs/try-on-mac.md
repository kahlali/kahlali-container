# Try Kahlali on a Mac: macOS (Apple silicon) with colima

> **This is a trial and development setup.** On a Mac you can look at the console, install your app, and try supervision and lock mode. It is not a deployment platform. To run Kahlali on a board, see [Getting started](get-started.md#run-it-on-a-board). You see the screen with scrcpy, and nothing appears on a connected screen.

Kahlali needs binder, a part of the Linux kernel that Android programs use to talk to each other. macOS does not have it. So on a Mac, [colima](https://github.com/abiosoft/colima) starts a Linux virtual machine (VM) with Ubuntu 24.04. You load the binder module in the VM. Then you run Kahlali from a Mac terminal, with the same `docker run` as on Linux.

The console is the web page where you manage the device. scrcpy is a tool that shows an Android screen in a window. adb is the Android tool for installing apps and running commands on a device.

## What you need

On a Mac, the **host** that runs the container is a Linux VM that colima creates in step 2. **Your computer** is the Mac itself: there you run colima, adb, scrcpy and the browser. Each item comes with its install command. If a tool is already installed, you can skip its line. Homebrew and `apt` upgrade a package when a newer version is available. In the Version column, *tested* means the version we used. It is not a minimum.

### On the host (the colima VM)

- colima creates it in step 2: Ubuntu 24.04 with 6 CPUs, 8 GiB memory and a 60 GiB disk. The container gets 4 CPUs and 3 GB of that (`--cpus 4 --memory 3g`). These are the values we tested. The Mac needs that much to spare.
- Network: access to the Ubuntu archive and to `ghcr.io`. The arm64 image is about 0.9 GB to download, and about 2.9 GB on the VM's disk once pulled.

| Software | How to install | Version |
|---|---|---|
| Docker Engine | colima installs it in the VM in step 2 | Tested: 29.5.2 |
| binder module | Step 3: `sudo apt install linux-modules-extra-$(uname -r)` in the VM | Must match the VM's kernel; the command picks it |
| curl and less | Step 3: `sudo apt install curl less` in the VM. Step 4 uses them. | The Ubuntu 24.04 package |

Later, `kahlali-update.sh` ([Updating](details.md#updating-and-rolling-back)) and the password reset tool ([Password reset](running.md#password-reset)) also run in the VM, not in a Mac terminal. Open it with `colima ssh --profile kahlali`, then `cd ~` as in step 4.

### On your computer (this Mac)

- A Mac with Apple silicon. Intel Macs are not supported.
- macOS 13 or later: colima's `--vm-type vz` needs it. We tested on macOS 26.

| Software | How to install | Version |
|---|---|---|
| Homebrew | As [brew.sh](https://brew.sh) says (command below) | Homebrew fully supports macOS 15 and later ([its requirements](https://docs.brew.sh/Installation)) |
| colima and the docker CLI | `brew install colima docker`, as [colima's installation instructions](https://github.com/abiosoft/colima#installation) say | Tested: colima 0.10.3 |
| adb (Android SDK Platform-Tools) | `brew install --cask android-platform-tools`, or the [Platform-Tools download](https://developer.android.com/tools/releases/platform-tools). Check: `adb version` | Tested: 37.0.0 |
| scrcpy | `brew install scrcpy`, as [scrcpy's macOS guide](https://github.com/Genymobile/scrcpy/blob/master/doc/macos.md) says | Tested: 4.0 |
| A web browser | Any current browser | — |

Homebrew, if you do not have it yet:

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

Install third-party tools as their own instructions say, and read their license terms yourself.

## 1. Check the Mac

```sh
uname -m          # must print arm64
colima version
docker --version
```

## 2. Start a VM for Kahlali

```sh
colima start --profile kahlali --arch aarch64 --vm-type vz --cpus 6 --memory 8 --disk 60
colima ssh --profile kahlali -- sh -c '. /etc/os-release; echo $PRETTY_NAME; uname -m; uname -r'
```

You should see `Ubuntu 24.04…`, `aarch64` and a kernel that ends in `-generic`. We tested 6.8.0-117-generic.

`colima start` also points the `docker` command on the Mac at this VM. From now on, `docker` in a Mac terminal runs in the VM. colima does this by switching the Mac's current docker context to `colima-kahlali`. The docker context is the setting that tells the `docker` command which Docker engine to talk to. If you also use Docker Desktop or another colima profile, `docker context ls` lists the contexts and marks the current one with `*`. Switch back later with `docker context use <name>`.

## 3. Load the binder module in the VM

Open a shell in the VM:

```sh
colima ssh --profile kahlali
```

In the VM, the prompt changes. Run:

```sh
sudo apt update
sudo apt install -y linux-modules-extra-$(uname -r)                 # about 123 MB to download when we tested
sudo apt install -y curl less                                         # used in step 4
sudo modprobe binder_linux
echo binder_linux | sudo tee /etc/modules-load.d/kahlali-binder.conf   # load it again after the VM restarts
grep -w binder /proc/filesystems                                     # must show binder
```

## 4. Check the VM (read-only, changes nothing)

Still in the VM. Go to the VM's own home folder first: `colima ssh` opens in a folder of your Mac, and a download there lands on the Mac.

```sh
cd ~                              # the VM's own home folder (colima ssh opens in a Mac folder)
curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/host-preflight.sh
less host-preflight.sh            # read it before you run it
sudo sh host-preflight.sh         # 0 = ready, 1 = ready with reduced features, 2 = cannot run
exit                              # back to the Mac
```

The host check only reads, and it tells you what is missing and how to fix it. With 0 or 1, go on. With 1, the report lists the features you lose. With 2, follow its `fix:` lines.

## 5. Read the image license, then run Kahlali

Go back to a **Mac terminal**. Read [LICENSE-IMAGE](../LICENSE-IMAGE) first. The image is free for evaluation, learning, development and demonstrations. Using it in products or services you sell, rent out or charge for, or for real operation in the field (non-profits too), needs a separate agreement. `-e CEL_ACCEPT_LICENSE=0.3` says that you accept version 0.3. Without it, Android does not start. The container prints the license summary and exits. Because of `--restart unless-stopped`, Docker then starts it again and again, and it prints the summary each time. To fix that, run `docker rm -f kahlali` and run the command again with the variable.

adb only accepts the public keys you give the container. If you have never used adb on this Mac, run `adb start-server` once. It creates `~/.android/adbkey.pub`.

```sh
colima ssh --profile kahlali -- sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap   # in the VM: an empty folder for a password reset
docker run -d --name kahlali --hostname kahlali --privileged --ulimit nofile=32768:32768 --restart unless-stopped \
  --cpus 4 --memory 3g \
  -p 127.0.0.1:5555:5555 -p 127.0.0.1:8080:8080 \
  -v kahlali-data:/data -v /lib/modules:/cel/host-modules:ro \
  --mount type=bind,src=/var/lib/kahlali/kahlali/bootstrap,dst=/cel/bootstrap \
  -e CEL_ADB_KEYS="$(cat ~/.android/adbkey.pub)" \
  -e TZ="$(readlink /etc/localtime | sed 's#.*/zoneinfo/##')" \
  -e CEL_ACCEPT_LICENSE=0.3 \
  ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
```

- The options are the ones from the Linux guide. `$(cat ~/.android/adbkey.pub)` and the time zone are read on the Mac. `-v /lib/modules:…` mounts the directory **in the VM**.
- The first line creates an empty folder **in the VM**, and `--mount …,dst=/cel/bootstrap` gives it to the container. Only root can read it. You need it to sign in again after you forget the admin password or press **Reset Kahlali settings** in the console ([Password reset](running.md#password-reset)). Until then it stays empty.
- macOS has no `timedatectl`. `readlink /etc/localtime` gives the Mac's time zone, for example `Asia/Taipei`.
- All options are in [docs/running.md](running.md).

```sh
docker logs kahlali 2>&1 | grep "Kahlali adb"   # Kahlali adb: 1 key(s) authorized.
```

If that line shows `WARNING`, adb will refuse the Mac. Check the path in `$(cat …)` first. Fix it, run `docker rm -f kahlali`, and run the command again. The volume stays: that is the storage Docker keeps for the container, called `kahlali-data`. `docker logs` does not say when booting is done. Step 7 checks it: `sys.boot_completed` prints `1`.

## 6. Get the first password and sign in

```sh
docker logs kahlali 2>&1 | grep "initial admin password"
```

The password is printed once, on the first start of a new volume. colima forwards ports bound to the VM's `127.0.0.1` to the Mac's `127.0.0.1`. So on the Mac, open <http://127.0.0.1:8080> and sign in as `admin` with that password. Set a new password (this is required), then finish the setup wizard. If you later forget the password, or press **Reset Kahlali settings** in the console, see [Password reset](running.md#password-reset). The folder it needs is already mounted (step 5).

## 7. Check that it works

```sh
adb connect 127.0.0.1:5555
adb -s 127.0.0.1:5555 shell getprop sys.boot_completed    # 1 = boot completed
adb -s 127.0.0.1:5555 shell getprop ro.product.cpu.abi    # arm64-v8a
```

To see the screen, run `scrcpy -s 127.0.0.1:5555`. To type in the scrcpy window, first switch the macOS input source to an English one, such as ABC. With a Chinese input method on, characters do not reach the device, and scrcpy prints `Could not inject char`. See [Typing through scrcpy](details.md#typing-through-scrcpy). After the setup wizard, the device is locked to a full-screen web page with a built-in demo page. Tap the orange test button on it and choose **End process** or **Freeze it** to watch Kahlali bring the page back ([what you see](../README.md#what-you-see-when-the-device-is-locked)). Next, put your own app in its place, as in [step 5 of the Quick start](details.md#quick-start).

## Known limitations

- This is a trial and development setup, not a deployment platform.
- Intel Macs are not supported. USB cameras on a Mac are not supported.
- Graphics are drawn in software only, with no GPU acceleration. Nothing appears on a screen connected to the computer. The display is virtual; use scrcpy.
- The feature gaps the host check lists in step 4.
- We have not measured boot time or inference speed on a Mac yet.
- No Google Play / GMS.

## Stop and remove

```sh
docker stop kahlali                  # stop the container (apps and settings stay in the kahlali-data volume)
colima stop --profile kahlali        # shut down the VM
colima start --profile kahlali       # start the VM again (then docker start kahlali, since you stopped it by hand)
docker rm -f kahlali                 # remove the container (the volume stays)
docker volume rm kahlali-data        # delete apps, settings and the admin account too: cannot be undone
colima ssh --profile kahlali -- sudo rm -r /var/lib/kahlali/kahlali   # delete the password-reset folder from step 5 too
docker image rm ghcr.io/kahlali/kahlali-container:1.1.0-a16-user   # delete the image too (frees about 2 to 3 GB in the VM; docker pull brings it back)
colima delete --data --profile kahlali   # delete the VM; --data also deletes the images and volumes in it (without it they stay on the Mac): cannot be undone
docker context ls                    # after deleting the VM: list the docker contexts (the one in use is marked *)
docker context use NAME              # NAME = the one you used before, from the docker context ls list above
```

## Troubleshooting

| Problem | What to do |
|---|---|
| The container stops, or keeps restarting, right after it starts | `docker logs kahlali`. If it shows the license summary, `-e CEL_ACCEPT_LICENSE=0.3` is missing or has another value. |
| `docker` cannot reach the daemon | `colima status --profile kahlali`; if the VM is not running, `colima start --profile kahlali`. |
| The check reports binder missing | Go back to step 3: `modprobe` runs **in the VM** (`colima ssh --profile kahlali`), not on the Mac. |
| The console does not load | On the Mac, `curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8080` must print `200`. If not, wait for the boot to finish (step 7: `sys.boot_completed` prints `1`). |
| Port 8080 or 5555 is already in use (`docker run` says `address already in use`) | Change only the left number of `-p`, for example `-p 127.0.0.1:18080:8080`, then open `http://127.0.0.1:18080` on the Mac. If you change 5555, for example to 15555, use `127.0.0.1:15555` in step 7 too: `adb connect`, `adb -s` and `scrcpy -s`. |
| Android keeps restarting after you changed the boot options (the log shows `Kernel configs could not be fetched`) | The default command reached Docker as one argument. zsh, the Mac's default shell, does not split a variable such as `$CMD` into words. Put the `$(docker image inspect …)` part directly on the `docker run` line, as in the example in [Command line](running.md#command-line-boot-options), or run the commands in bash. |
| No network in the container after `docker network disconnect` / `connect` | On a running container, `connect` after a `disconnect` fails (`failed to set gateway`). Change the network while the container is stopped: `docker stop kahlali`, then `docker network connect …`, then `docker start kahlali`. |
| `adb` says `unauthorized` | `docker logs kahlali 2>&1 \| grep "Kahlali adb"`: with a `WARNING`, no key arrived (check the path in `$(cat …)`). Otherwise the key you gave the container is not this Mac's. Recreate the container with the right `adbkey.pub` (`docker rm -f kahlali`, then step 5 again); your data in `kahlali-data` stays. |
| `docker run` fails with `port is already allocated` on 5555 | Something on the Mac already uses port 5555, for example the Android Emulator. Use another host port, for example `-p 127.0.0.1:5565:5555`, and connect with `adb connect 127.0.0.1:5565` (and `-s 127.0.0.1:5565` in the other adb commands). |
