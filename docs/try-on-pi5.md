# Try Kahlali on a Raspberry Pi 5

[繁體中文](try-on-pi5.zh-TW.md)

> **This is for demonstration and trial.** On a [Raspberry Pi 5](https://www.raspberrypi.com/products/raspberry-pi-5/) you can look at the console, install your app, try supervision and lock mode, and use a USB camera with AI detection. It is not for commercial use as is, and Kahlali on the Raspberry Pi 5 has no fixed update schedule ([Main limitations](../README.md#main-limitations)). You see the screen with scrcpy, and nothing appears on a screen connected to the board.

**Read this first: 16 KB memory pages.** The kernel manages memory in fixed-size blocks called pages. Raspberry Pi OS on the Raspberry Pi 5 uses 16 KB pages. This matters only for apps that bring their own native libraries (`.so` files, for example for AI, video or a game engine). Apps written only in Java or Kotlin are not affected. If the native libraries in your app were built for 4 KB pages, Android shows a warning when the app starts and runs it in a compatibility mode. Some apps work in that mode and some do not, so do not rely on it: rebuild the app with 16 KB alignment (Android Gradle Plugin 8.5.1 or later and NDK r28 or later do this by default). For the managed app, Kahlali taps OK on that warning for you, so it does not cover the app on an unattended device; any other app shows it until someone taps **OK**. [Step 10](#10-check-your-apk-for-16-kb-pages) shows how to check an APK before you install it.

This guide takes you from a Raspberry Pi 5 with Raspberry Pi OS to the Kahlali console in your browser, the sample app locked on screen, and a USB camera with AI detection. The console is the web page where you manage the device. Kahlali runs in a container, a packaged environment that Docker runs on the board. scrcpy is a tool that shows an Android screen in a window. adb is the Android tool for installing apps and running commands on a device.

## What you need

You use two machines: the **host** that runs the container (the Raspberry Pi 5), and **your computer**, the one you connect from, where you run adb, scrcpy and the browser. Each item comes with its install command. If a tool is already installed, you can skip its line. On a host that also runs other services, keep in mind that `apt install` upgrades a package when a newer version is available. In the Version column, *tested* means the version we used. It is not a minimum.

### On the host (the Raspberry Pi 5)

- A Raspberry Pi 5. We tested the 8 GB model.
- Raspberry Pi OS (64-bit) based on Debian 13 (trixie), with the kernel it ships. We tested kernel 6.18.50, the build for the Raspberry Pi 5, which uses 16 KB pages. Your user must be able to run `sudo`.
- CPU and memory: the container gets 2 CPUs and 1.5 GB of memory (`--cpus 2 --memory 1536m` in step 6). These are the values we tested, including the camera and AI detection.
- Disk: at least 4 GB free where Docker keeps its data. That is the host check's threshold.
- Network: access to the Debian archive and to `ghcr.io` during setup.
- USB camera (optional): a UVC camera, the kind that works without a driver. We tested one. Plug it in before you start the container.

| Software | How to install | Version |
|---|---|---|
| SSH server | Turned on when you write the card: in Raspberry Pi Imager, **Customisation › Remote Access › Enable SSH**. On a board that is already running: `sudo raspi-config`, then **Interface Options › SSH › Yes**. Both are in [the Raspberry Pi documentation](https://www.raspberrypi.com/documentation/computers/remote-access.html#ssh). Steps 5 and 7 need it. | — |
| Boot options `cgroup_enable=memory psi=1` | Step 2 | — |
| Docker Engine | Step 3: `sudo apt update && sudo apt install docker.io`, and your user in the `docker` group | cgroup v2 (step 3 checks it). Tested: 26.1.5 |
| curl | `sudo apt update && sudo apt install curl` | The Debian 13 package |

### On your computer (the one you connect from)

| Software | How to install | Version |
|---|---|---|
| adb (Android SDK Platform-Tools) | [Download Platform-Tools](https://developer.android.com/tools/releases/platform-tools) for your system and agree to its terms there; on Linux, unpack it and put it on your `PATH`, as in [Try on a PC](try-on-pc.md#what-you-need). macOS: `brew install --cask android-platform-tools`. Check: `adb version` | Tested: 37.0.0 |
| scrcpy | Linux: the static build, as [scrcpy's Linux guide](https://github.com/Genymobile/scrcpy/blob/master/doc/linux.md) says; that guide marks `apt install scrcpy` as an obsolete version. macOS: `brew install scrcpy`. Windows: [scrcpy's Windows guide](https://github.com/Genymobile/scrcpy/blob/master/doc/windows.md) | Tested: 4.0 |
| ssh and scp | Linux: `sudo apt install openssh-client`. macOS: part of macOS; `ssh -V` shows it. Windows: the OpenSSH Client, as [Microsoft's guide](https://learn.microsoft.com/windows-server/administration/openssh/openssh_install_firstuse) says (we have not tested Windows) | — |
| A web browser | Any current browser | — |
| Python 3, only to check an APK (step 10) | Linux: `sudo apt install python3`. macOS: `xcode-select --install` | 3.6 or later; standard library only |

Our test board already had Raspberry Pi OS and Docker installed, and the boot options of step 2 already set. We did not repeat those parts from an empty card. Every other step on this page we ran on that board on 2026-12-20, with the public 1.1.0 release.

## 1. Check the board

```sh
uname -m                                       # must print aarch64
getconf PAGESIZE                               # 16384 = 16 KB pages
tr -d '\0' < /proc/device-tree/model; echo     # Raspberry Pi 5 Model B ...
```

## 2. Turn on the memory controller and PSI

Android needs the kernel's memory controller (cgroup) and its memory pressure reports (PSI). Raspberry Pi OS turns both off by default. Check first:

```sh
cat /sys/fs/cgroup/cgroup.controllers   # must include memory
ls /proc/pressure                       # must include memory
```

If either one is missing, add two options to the end of the single line in `/boot/firmware/cmdline.txt`, then restart the board:

```sh
sudo cp /boot/firmware/cmdline.txt /boot/firmware/cmdline.txt.bak
sudo sed -i '1 s/$/ cgroup_enable=memory psi=1/' /boot/firmware/cmdline.txt
sudo reboot
```

The file must stay one line. After the restart, run the two checks again. We ran the `sed` command on a copy of the file and checked the result. On our board the options were already set, so we did not restart it for this guide.

The host check in step 4 looks at the same two things. On Raspberry Pi OS, its fix line for either one names this same file and these same options.

## 3. Install Docker

If Docker is already installed (`docker --version` prints a version), skip the `sudo apt install -y docker.io` line. If you run `docker version` at this point, a `permission denied` after the version is normal: your user is not in the `docker` group yet, which the next lines fix. When Docker Engine from docker.com is already there, installing `docker.io` fails with a package conflict.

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

## 4. Check the host (read-only, changes nothing)

```sh
curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/host-preflight.sh
less host-preflight.sh            # read it before you run it
sudo sh host-preflight.sh         # 0 = ready, 1 = ready with reduced features, 2 = cannot run
```

The host check only reads, and it tells you what is missing and how to fix it. On our board it exits with **1**, and prints a `NOTICE` about 16 KB pages. The kernel of Raspberry Pi OS lacks a few Android-specific options, so the image switches to its fallbacks by itself. This is what you lose:

| Missing | Effect |
|---|---|
| Legacy `ip_tables` and `xt_quota2` | Tethering NAT, data usage accounting and quotas, data saver |
| ashmem (removed from mainline Linux in 5.18) | NNAPI shared memory, the MPEG-2 extractor (memfd is used instead) |
| `CONFIG_INET_DIAG_DESTROY` | Open TCP connections are not closed when a network goes away or an app loses network access; they hang until they time out |
| tc actions, `CONFIG_NET_ACT_BPF` and related | The download rate limit in developer options does not work |
| SELinux on the host (Raspberry Pi OS uses AppArmor) | The Android SELinux sandbox is not enforced (it is not enforced in the container on any host; see [SECURITY.md](../SECURITY.md)) |

If the check says the memory controller or PSI is off, go back to step 2.

## 5. Prepare an adb key

adb only accepts the public keys you give the container. You will run adb on your other computer, so copy that computer's key to the board. `scp` here and the tunnel in step 7 go through the board's SSH server ([What you need](#what-you-need)). On the computer with adb, run:

```sh
adb start-server                  # creates ~/.android/adbkey.pub
scp ~/.android/adbkey.pub <user>@<the board>:kahlali-adbkey.pub   # lands in your home directory on the board
```

## 6. Read the image license, then run Kahlali

The image is free for evaluation, learning, development and demonstrations. Using it in products or services you sell, rent out or charge for, or for real operation in the field, needs a separate agreement. Read [LICENSE-IMAGE](../LICENSE-IMAGE) first. `-e CEL_ACCEPT_LICENSE=0.3` says that you accept version 0.3 of it. Without it, Android does not start: the container prints the license summary and exits, and Docker starts it again and again. The acceptance is recorded only on the data volume `kahlali-data`, and it is never sent anywhere. A volume is the storage Docker keeps for the container.

On the board, run:

```sh
sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap   # an empty folder for a password reset (only root can read it)
docker run -d --name kahlali --hostname kahlali --privileged --ulimit nofile=32768:32768 --restart unless-stopped \
  --cpus 2 --memory 1536m \
  -p 127.0.0.1:5555:5555 -p 127.0.0.1:8080:8080 \
  -v kahlali-data:/data -v /lib/modules:/cel/host-modules:ro \
  --mount type=bind,src=/var/lib/kahlali/kahlali/bootstrap,dst=/cel/bootstrap \
  -e CEL_ADB_KEYS="$(cat ~/kahlali-adbkey.pub)" \
  -e TZ="$(timedatectl show -p Timezone --value)" \
  -e CEL_ACCEPT_LICENSE=0.3 \
  ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
```

- `--privileged` gives Android in the container access to the host's devices and kernel features it needs, such as binder and the network setup. It also gives the container full control of the host, so run it only on a host you use for evaluation ([SECURITY.md](../SECURITY.md)).
- `--cpus 2 --memory 1536m` are the resources we tested with on the Raspberry Pi 5.
- `--mount …,dst=/cel/bootstrap` gives the container the empty folder that the `sudo install` line creates. Only root can read it. You need it to sign in again after you forget the admin password or press **Reset Kahlali settings** in the console ([Password reset](running.md#password-reset)). Until then it stays empty.
- `-e TZ=…` gives Android the board's time zone. `--hostname kahlali` is the device name shown in the console.
- All options are in [docs/running.md](running.md).

Check that the container took your key:

```sh
docker logs kahlali 2>&1 | grep "Kahlali adb"   # Kahlali adb: 1 key(s) authorized.
```

If that line shows `WARNING`, adb will refuse your computer. Check the path in `$(cat …)`, run `docker rm -f kahlali`, and run the command again.

The first start of a new volume is slower than later ones, because Android compiles apps once. On our board, booting finished in about 42 seconds, and the console answered a few seconds later. A later start, after `docker stop`, took about 11 seconds.

## 7. Get the first password and sign in

```sh
docker logs kahlali 2>&1 | grep "initial admin password"
```

The password is printed once, on the first start of a new volume. The console and adb listen only on the board's `127.0.0.1`. To use them from your other computer, open an SSH tunnel there and keep it open:

```sh
ssh -N -L 8080:127.0.0.1:8080 -L 5555:127.0.0.1:5555 <user>@<the board>
```

Open <http://127.0.0.1:8080> on that computer and sign in as `admin` with the password. Set a new password (this is required), then finish the setup wizard. Its license step shows that you already accepted the license with `CEL_ACCEPT_LICENSE`. When you reach the console after the wizard, the memory card on the overview may be yellow, **Warning** (we saw 92%, 1.38 G of 1.50 G). That is expected with the 1.5 GB limit of step 6, and no app was ended. The limit is the setting we ran the demo with, not a sizing recommendation for your own app. If you later forget the password, or press **Reset Kahlali settings** in the console, see [Password reset](running.md#password-reset). The folder it needs is already mounted (step 6).

## 8. Check that it works

On the computer with the SSH tunnel:

```sh
adb connect 127.0.0.1:5555
adb -s 127.0.0.1:5555 shell getprop sys.boot_completed    # 1 = boot completed
adb -s 127.0.0.1:5555 shell getprop ro.product.cpu.abi    # arm64-v8a
```

To see the screen, run `scrcpy -s 127.0.0.1:5555`.

## 9. Try the test button, then switch to the sample app

1. After the setup wizard in step 7, the device is locked to a full-screen web page with a built-in demo page. The screen can stay black for a moment before the page appears; on our board the page was there within about 6 seconds of confirming the wizard. The orange test button's menu also has **Unlock**, which is how you leave lock mode ([what you see](../README.md#what-you-see-when-the-device-is-locked)). On the device screen, tap the orange test button and choose **End process**. The page closes and Kahlali brings it back. Then open the button again, choose **Freeze it** and tap the page. Android decides the page is not responding, and Kahlali brings it back without the Android dialog.
2. For the camera in step 11 you need the sample app. In the console, go to **Apps › Managed app**. On the **Sample app** card, press **Use the sample app (replaces the web page)**, then **OK**. The device stays locked and now shows the sample app.
3. In the sample app, open **Self-healing**, press **Crash now** and confirm with **Run**. The app ends and Kahlali starts it again. On our board a new app process was running within a second.
4. To try a hang in the sample app (an ANR: the app is not responding), press **Hang (ANR)** on the same page, confirm with **Run**, and tap the screen within the next 20 seconds. Android then decides the app is not responding, and Kahlali starts it again without the Android dialog. On our board the app was back about 6 seconds after **Run**.

To go back to the web page, press **Use the web page (replaces the sample app)** on the **Web page (full screen)** card. Your own APK can take the place of either: see [step 5 of the Quick start](details.md#quick-start).

## 10. Check your APK for 16 KB pages

On any computer with Python 3.6 or later, download [`tools/check_16k_align.py`](../tools/check_16k_align.py) from this repository and run it on your APK. It needs only the Python standard library:

```sh
curl -fsSLO https://raw.githubusercontent.com/kahlali/kahlali-container/main/tools/check_16k_align.py
python3 check_16k_align.py your-app.apk    # 0 = aligned, 1 = not aligned (each problem is printed as FAIL)
```

- `0` means every native library in the APK is aligned for 16 KB pages, or the APK has none.
- `1` means the app needs to be rebuilt. Each `FAIL` line names a library: either its segments are aligned for 4 KB (`p_align 0x1000`), or it is stored at a position in the APK that is not a multiple of 16 KB.

We tried an APK that fails this check. Android installed it and ran it "using page size compatible mode". Opened by hand, it showed a warning that the app "isn't 16 KB compatible", and the app ran after we tapped **OK**. After we made it the managed app and switched to lock mode, the warning did not come back: not when Kahlali brought the app back after a crash, and not after `docker stop` and `docker start`. Kahlali taps OK only for the managed app, and only when Android already runs that app in the compatibility mode. The Android developer guide to this mode: [Support 16 KB page sizes](https://developer.android.com/guide/practices/page-sizes).

## 11. Use a USB camera with AI detection

Plug the camera into the board before `docker run` (step 6). The host check lists it under the optional items as `UVC cameras`. We did not try plugging it in while the container was running on the Raspberry Pi 5.

In the sample app, open **Camera + AI detection**. You see the camera picture with boxes around the objects the model detects, a count per class, and the backend in use with its time. The label in the corner reads **Real · USB camera**.

The FPS in the corner counts the frames handled per second through the whole loop: waiting for the camera, scaling, inference and drawing. On our board it is about 8 FPS, which is the camera's limit: our USB camera sends only about 8 frames a second; another camera may differ.

The **Backend in use (inference time: median of the last 30 frames)** line counts model inference only, not waiting for the camera or drawing, so it is much faster than the FPS suggests. When the page opens, the first 3 frames are a warm-up and are not counted; until 30 frames are in, the line reads *measuring over 30 frames…*, and from then on it keeps showing the median of the last 30. **Inference** at the top right of the preview is the time of the current frame. With 2 CPUs given to the container as in step 6, half of the frames took under about 23 ms and 9 in 10 under about 29 ms (EfficientDet-Lite0 with uint8 input at 320×320, CPU; [how we measured](details.md#measured-speed-in-the-container)); with other programs running on the host it reads a little higher, and we saw 24 to 26 ms. AI in the container always runs on the CPU; the board's GPU is not used.

When you leave the page, the app closes the camera. Only one container on the board can use the camera at a time.

## Known limitations

- This is for demonstration and trial. It is not for commercial use as is, and there is no fixed update schedule.
- Apps whose native libraries are aligned for 4 KB pages run only in the page size compatibility mode of Android, if at all (see the top of this page).
- Graphics are drawn in software only. Nothing appears on a screen connected to the board. The display is virtual; use scrcpy.
- Apps run AI inference on the CPU. The container does not use an AI accelerator, even one attached to the board; AI-chip acceleration is offered only in the evaluation image and the integrated version, which are installed directly on the device ([Edge AI](../README.md#edge-ai)).
- The feature gaps the host check lists in step 4.
- No Google Play / GMS.

## Stop and remove

```sh
docker stop kahlali                  # stop (apps and settings stay in the kahlali-data volume)
docker start kahlali                 # start again
docker rm -f kahlali                 # remove the container (the volume stays)
docker volume rm kahlali-data        # delete apps, settings and the admin account too: cannot be undone
sudo rm -r /var/lib/kahlali/kahlali     # delete the password-reset folder from step 6 too
sudo rmdir /var/lib/kahlali             # and its empty parent folder (skip if other containers on this host use it)
docker image rm ghcr.io/kahlali/kahlali-container:1.1.0-a16-user   # delete the image too (docker pull brings it back)
```

After `docker stop` and `docker start`, our board came back with the same app, still locked.

## Troubleshooting

| Problem | What to do |
|---|---|
| The host check says the memory controller or PSI is off | Step 2, then restart the board. |
| The container stops, or keeps restarting, right after it starts | `docker logs kahlali`. If it shows the license summary, `-e CEL_ACCEPT_LICENSE=0.3` is missing or has another value. |
| `docker: permission denied` | You have not logged out and back in after `usermod -aG docker` (step 3). |
| No "initial admin password" line | The volume is not new: the password was printed on its first start. If you have lost it, see [Password reset](running.md#password-reset). |
| The console does not load | On the board, `curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8080` must print `200`. If not, wait for the boot to finish (step 8). On the other computer, check that the SSH tunnel is still open. |
| Port 8080 or 5555 is already in use (`docker run` says `address already in use`) | Change only the left number of `-p`, for example `-p 127.0.0.1:18080:8080`. Then open `http://127.0.0.1:18080`, and use the same number on both sides of the SSH tunnel: `-L 18080:127.0.0.1:18080`. If you change 5555, for example to 15555, change the tunnel the same way and use `127.0.0.1:15555` in step 8 too: `adb connect`, `adb -s` and `scrcpy -s`. |
| `adb` says `unauthorized` | `docker logs kahlali 2>&1 \| grep "Kahlali adb"`: with a `WARNING`, no key arrived. Otherwise the key you gave the container is not the key of the computer that runs adb. Recreate the container with the right key (`docker rm -f kahlali`, then step 6 again); your data in `kahlali-data` stays. |
| An app shows "This app isn't 16 KB compatible" | Its native libraries are aligned for 4 KB pages. For the managed app Kahlali taps OK on the warning; other apps show it until someone taps **OK**. Either way, check the app with step 10 and rebuild it. |
| The camera page shows no picture | The camera must be plugged in before the container starts, and no other container may be using it. `sudo fuser /dev/video0` does not see programs inside a container; to check whether anything has the camera open, run `sudo find /proc/[0-9]*/fd -lname '/dev/video*' 2>/dev/null` on the board. Any line it prints means a program has it open; stop the other Kahlali containers first. |

Raspberry Pi is a trademark of Raspberry Pi Ltd. Android is a trademark of Google LLC. Other names are used only to identify the hardware and software they refer to; no affiliation or endorsement is implied. See [TRADEMARK.md](../TRADEMARK.md).
