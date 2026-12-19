# Try Kahlali on a RUBIK Pi 3

[繁體中文](try-on-rubik.zh-TW.md)

> **This is for evaluation and trial.** On a [RUBIK Pi 3](https://www.rubikpi.ai/) you can look at the console, install your app, try supervision and lock mode, and use a USB camera with AI detection. It is not for commercial use as is ([Main limitations](../README.md#main-limitations)). You see the screen with scrcpy, and nothing appears on a screen connected to the board.

This guide takes you from a RUBIK Pi 3 with its official Ubuntu 24.04 image to the Kahlali console in your browser, the sample app locked on screen, and a USB camera with AI detection. The console is the web page where you manage the device. Kahlali runs in a container, a packaged environment that Docker runs on the board. scrcpy is a tool that shows an Android screen in a window. adb is the Android tool for installing apps and running commands on a device. The content is the same as the [Quick start](details.md#quick-start); this page puts the steps for a RUBIK Pi 3 in one place, from start to finish.

## What you need

You use two machines: the **host** that runs the container (the RUBIK Pi 3), and **your computer**, the one you connect from, which runs adb, scrcpy and a browser. Each item comes with an install command. If an item is already installed, you can skip its line. On a host that also runs other services, keep in mind that `apt install` upgrades a package when a newer version is available. Where the Version column says "Tested", that is the version we used, not a minimum.

### On the host (RUBIK Pi 3)

- A RUBIK Pi 3, the 8 GB RAM / 128 GB storage model.
- The official Ubuntu 24.04 image, installed as the board maker describes, with its kernel as is; no kernel rebuild. We used Ubuntu 24.04.4 with kernel 6.8.0-1093-qcom. Your user needs `sudo`.
- CPU: the container gets 4 CPUs (`--cpus 4` in step 4); step 4 says why.
- Disk: at least 4 GB free where Docker keeps its data. This is the host check's threshold.
- Network: access to the Ubuntu package archive and to `ghcr.io` during setup.
- USB camera (optional): a UVC camera, the kind that works without installing a driver. We tested one. Plug it in before you start the container.

| Software | How to install | Version |
|---|---|---|
| Docker Engine | Step 1: `sudo apt update && sudo apt install docker.io`, then add your user to the `docker` group | Needs cgroup v2 (step 1 checks it). Tested: 29.1.3 |
| curl | `sudo apt update && sudo apt install curl` | The Ubuntu 24.04 package |
| SSH server | `sudo apt update && sudo apt install openssh-server`. Steps 3 and 5 use it. | The Ubuntu 24.04 package |

### On your computer (the one you connect from)

| Software | How to install | Version |
|---|---|---|
| adb (Android SDK Platform-Tools) | Download Platform-Tools for your system from the [download page](https://developer.android.com/tools/releases/platform-tools) and accept its terms there; on Linux, unpack it and add it to `PATH`, as in [Try on a PC](try-on-pc.md#what-you-need). macOS: `brew install --cask android-platform-tools`. Check: `adb version` | Tested: 37.0.0 |
| scrcpy | Linux: the static build, as [scrcpy's Linux guide](https://github.com/Genymobile/scrcpy/blob/master/doc/linux.md) describes; that guide marks `apt install scrcpy` as outdated. macOS: `brew install scrcpy`. Windows: [scrcpy's Windows guide](https://github.com/Genymobile/scrcpy/blob/master/doc/windows.md) | Tested: 4.0 |
| ssh and scp | Linux: `sudo apt install openssh-client`. macOS: built in; check with `ssh -V`. Windows: install OpenSSH Client as [Microsoft describes](https://learn.microsoft.com/windows-server/administration/openssh/openssh_install_firstuse) (we have not tested Windows) | — |
| A web browser | Any current browser | — |

Our test board already had the official Ubuntu 24.04 image and Docker installed. We did not repeat those parts from a freshly written system. Every other step on this page we ran on that board on 2026-12-16, with a pre-release test build.

## 1. Install Docker

If Docker is already installed (`docker --version` prints a version), skip the `sudo apt install -y docker.io` line. If you run `docker version` at this point, a `permission denied` after the version is normal: your user is not in the `docker` group yet, which the next lines fix. When Docker Engine from docker.com is already on the board, installing `docker.io` fails with a package conflict. On a freshly written image, run `sudo apt update` first; otherwise `apt install` can fail with 404 because the package lists are out of date.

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

## 2. Check the host (read-only, changes nothing)

```sh
curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/host-preflight.sh
less host-preflight.sh            # read it before you run it
sudo sh host-preflight.sh         # 0 = ready, 1 = ready with reduced features, 2 = cannot run
```

The host check only reads; it lists what is missing and how to fix it. On our board the exit code was **1** (`Verdict: READY, REDUCED FEATURES`); that is not an error. The official Ubuntu kernel lacks a few Android-only options, so the image switches to workarounds by itself. The report has three `LOSS` lines, and these are the features you lose:

| Missing | Effect |
|---|---|
| `xt_quota2` (only in Android kernels) | Tethering NAT, data usage accounting and quotas, data saver |
| ashmem (removed from mainline Linux in 5.18) | NNAPI shared memory, MPEG-2 extractor (memfd is used instead) |
| No SELinux on the host (Ubuntu uses AppArmor) | The Android SELinux sandbox is off (inside the container on any host; see [SECURITY.md](../SECURITY.md)) |

With a USB camera plugged in, the optional items include a `UVC cameras` line. To read the report, see [What the host check looks at](details.md#what-the-host-check-looks-at). If the check says the binder module is missing, run `sudo apt update && sudo apt install linux-modules-extra-$(uname -r)` and check again.

## 3. Prepare an adb key

adb accepts only the public key you give the container. You run adb on another computer, so copy that computer's public key to the board. The `scp` here and the tunnel in step 5 go through the board's SSH server ([What you need](#what-you-need)). On the computer with adb:

```sh
adb start-server                  # creates ~/.android/adbkey.pub
scp ~/.android/adbkey.pub <user>@<the board>:kahlali-adbkey.pub   # lands in your home directory on the board
```

## 4. Read the image license, then run Kahlali

The image is free for evaluation, learning, development and demonstrations. Using it in a product or service you sell, rent out or charge for, or in live operation in the field, needs a separate agreement. Read [LICENSE-IMAGE](../LICENSE-IMAGE) first. `-e CEL_ACCEPT_LICENSE=0.3` says you accept its version 0.3. Without it, Android does not start: the container prints a summary of the license and exits, and Docker restarts it again and again. The acceptance is stored only in the data volume `kahlali-data` and is not sent anywhere. A volume is storage that Docker keeps for a container.

On the board:

```sh
sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap   # an empty folder for a password reset (only root can read it)
docker run -d --name kahlali --hostname kahlali --privileged --ulimit nofile=32768:32768 --restart unless-stopped --cpus 4 \
  -p 127.0.0.1:5555:5555 -p 127.0.0.1:8080:8080 \
  -v kahlali-data:/data -v /lib/modules:/cel/host-modules:ro \
  --mount type=bind,src=/var/lib/kahlali/kahlali/bootstrap,dst=/cel/bootstrap \
  -e CEL_ADB_KEYS="$(cat ~/kahlali-adbkey.pub)" \
  -e TZ="$(timedatectl show -p Timezone --value)" \
  -e CEL_ACCEPT_LICENSE=0.3 \
  ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
```

- `--privileged` lets Android in the container use the host's devices and the kernel features it needs, such as binder and network settings. It also gives the container full control of the host, so run it only on a host meant for evaluation ([SECURITY.md](../SECURITY.md)).
- `--cpus 4`: on the first start, Android compiles apps on all 8 cores, and the board can overheat and reset ([Requirements](details.md#requirements)). With the limit of 4, the highest temperature we saw on the first start was 79.8 °C.
- `-v /lib/modules:/cel/host-modules:ro` lets the container load the host's own binder module.
- `--mount …,dst=/cel/bootstrap` hands the empty folder from the `sudo install` line to the container; only root can read it. If you forget the admin password, or press **Reset Kahlali settings** in the console, you need it to sign in again ([Password reset](running.md#password-reset)). Until then it stays empty.
- `-e TZ=…` gives Android the board's time zone. `--hostname kahlali` is the device name the console shows.
- All options: [docs/running.md](running.md).

Check that the container got your key:

```sh
docker logs kahlali 2>&1 | grep "Kahlali adb"   # Kahlali adb: 1 key(s) authorized.
```

If the line has a `WARNING`, adb will refuse your computer. Check the path in `$(cat …)`, run `docker rm -f kahlali` and run the command above again.

The first start of a new volume is slower than later ones, because Android compiles the apps once. On our board the console answered about 17 seconds after `docker run`.

## 5. Get the first password and sign in

```sh
docker logs kahlali 2>&1 | grep "initial admin password"
```

The password is printed once, on the first start of a new volume. The console and adb listen only on the board's `127.0.0.1`. To use them from another computer, open an SSH tunnel on that computer and keep it open:

```sh
ssh -N -L 8080:127.0.0.1:8080 -L 5555:127.0.0.1:5555 <user>@<the board>
```

Open <http://127.0.0.1:8080> on that computer and sign in as `admin` with the password. Set a new password (this is required), then finish the setup wizard. Its license step shows that you already accepted the license with `CEL_ACCEPT_LICENSE`. If you later forget the password, or press **Reset Kahlali settings** in the console, see [Password reset](running.md#password-reset). The folder it needs is already mounted (step 4).

## 6. Check that it works

On the computer with the SSH tunnel:

```sh
adb connect 127.0.0.1:5555
adb -s 127.0.0.1:5555 shell getprop sys.boot_completed    # 1 = boot completed
adb -s 127.0.0.1:5555 shell getprop ro.product.cpu.abi    # arm64-v8a
scrcpy -s 127.0.0.1:5555                                  # shows the device screen in a window
```

scrcpy names the device `Kahlali Container on RUBIK Pi 3 (Android 16)`. `-s` picks this container when the computer has more than one adb device, for example a phone as well.

## 7. Try the test button, then switch to the sample app

1. After the setup wizard in step 5, the device is locked to a full-screen web page with a built-in demo page. The orange test button is in the top-left corner. Its menu also has **Unlock**, which is how you leave lock mode ([what you see](../README.md#what-you-see-when-the-device-is-locked)).
2. Tap the orange test button and choose **End process**. The page closes and Kahlali brings it back. On our board that took about 1.6 seconds, and the button showed 1.7 seconds.
3. Open the button again, choose **Freeze it** and tap the page. Android decides the page is not responding, and Kahlali brings it back without the Android dialog. On our board the page was back about 7 seconds after the tap.
4. For the camera in step 8 you need the sample app. In the console, go to **Apps › Managed app**. On the **Sample app** card, press **Use the sample app (replaces the web page)**, then **OK**. The device stays locked and now shows the sample app.
5. In the sample app, open **Self-healing**, press **Crash now** and confirm with **Run**. The app ends and Kahlali starts it again. On our board a new app process was running within 0.2 seconds.
6. To try a hang in the sample app (an ANR: the app is not responding), press **Hang (ANR)** on the same page, confirm with **Run**, and tap the screen within the next 20 seconds. Android then decides the app is not responding, and Kahlali starts it again without the Android dialog. On our board the app was back about 9 seconds after **Run**.

We left about a minute between these tests. When failures come close together, Kahlali waits longer each time before the restart ([What you see when the device is locked](../README.md#what-you-see-when-the-device-is-locked)), so the times are longer than above.

To go back to the web page, press **Use the web page (replaces the sample app)** on the **Web page (full screen)** card. Your own APK can take the place of either: see [step 5 of the Quick start](details.md#quick-start).

## 8. Use a USB camera with AI detection

Plug the camera into the board before `docker run` (step 4). The host check lists it under the optional items as `UVC cameras`. We did not try plugging it in while the container was running on the RUBIK Pi 3.

In the sample app, open **Camera + AI detection**. You see the camera picture with boxes around the objects the model detects, a count per class, and the backend in use with its time. The label in the corner reads **Real · USB camera**. On our board (with `--cpus 4` from step 4), the FPS in the corner was about 10.

The FPS in the corner counts the frames handled per second through the whole loop: waiting for the camera, scaling, inference and drawing; another camera may differ. The **Backend in use (inference time: median of the last 30 frames)** line counts model inference only, not waiting for the camera or drawing. When the page opens, the first 3 frames are a warm-up and are not counted; until 30 frames are in, the line reads *measuring over 30 frames…*, and from then on it keeps showing the median of the last 30. **Inference** at the top right of the preview is the time of the current frame. We have not yet measured this line on the RUBIK Pi 3; for the Raspberry Pi 5 and x86_64 numbers, see [Measured speed in the container](details.md#measured-speed-in-the-container). AI in the container always runs on the CPU; the board's GPU and AI chip are not used.

When you leave the page, the app closes the camera. Only one container on the board can use the camera at a time.

## Known limitations

- This is for evaluation and trial. It is not for commercial use as is.
- Graphics are drawn in software only. Nothing appears on a screen connected to the board. The display is virtual; use scrcpy.
- Apps run AI inference on the CPU, and neither the board's GPU nor its AI chip is used for inference; AI-chip acceleration is offered only in the evaluation image and the integrated version, which are installed directly on the device ([Edge AI](../README.md#edge-ai)).
- The feature gaps the host check lists in step 2.
- No Google Play / GMS.

## Stop and remove

```sh
docker stop kahlali                  # stop (apps and settings stay in the kahlali-data volume)
docker start kahlali                 # start again
docker rm -f kahlali                 # remove the container (the volume stays)
docker volume rm kahlali-data        # delete apps, settings and the admin account too: cannot be undone
sudo rm -r /var/lib/kahlali/kahlali     # delete the password-reset folder from step 4 too
sudo rmdir /var/lib/kahlali             # and its empty parent folder (skip if other containers on this host use it)
docker image rm ghcr.io/kahlali/kahlali-container:1.1.0-a16-user   # delete the image too (docker pull brings it back)
```

After `docker stop` and `docker start`, our board came back with the same app, still locked; the console answered about 26 seconds after `docker start`.

## Troubleshooting

| Problem | What to do |
|---|---|
| The host check says the binder module is missing | `sudo apt update && sudo apt install linux-modules-extra-$(uname -r)`, then check again. |
| The container stops, or keeps restarting, right after it starts | `docker logs kahlali`. If it shows the license summary, `-e CEL_ACCEPT_LICENSE=0.3` is missing or has another value. |
| `docker: permission denied` | You have not logged out and back in after `usermod -aG docker` (step 1). |
| No "initial admin password" line | The volume is not new: the password was printed on its first start. If you have lost it, see [Password reset](running.md#password-reset). |
| The console does not load | On the board, `curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8080` must print `200`. If not, wait for the boot to finish (step 6). On the other computer, check that the SSH tunnel is still open. |
| Port 8080 or 5555 is already in use (`docker run` says `address already in use`) | Change only the left number of `-p`, for example `-p 127.0.0.1:18080:8080`. Then open `http://127.0.0.1:18080`, and use the same number on both sides of the SSH tunnel: `-L 18080:127.0.0.1:18080`. If you change 5555, for example to 15555, change the tunnel the same way and use `127.0.0.1:15555` in step 6 too: `adb connect`, `adb -s` and `scrcpy -s`. |
| `adb` says `unauthorized` | `docker logs kahlali 2>&1 \| grep "Kahlali adb"`: with a `WARNING`, no key arrived. Otherwise the key you gave the container is not the key of the computer that runs adb. Recreate the container with the right key (`docker rm -f kahlali`, then step 4 again); your data in `kahlali-data` stays. |
| The camera page shows no picture | The camera must be plugged in before the container starts, and no other container may be using it. `sudo fuser /dev/video0` does not see programs inside a container; to check whether anything has the camera open, run `sudo find /proc/[0-9]*/fd -lname '/dev/video*' 2>/dev/null` on the board. Any line it prints means a program has it open; stop the other Kahlali containers first. |

RUBIK Pi is a trademark of Thundercomm. Android is a trademark of Google LLC. Other names are used only to identify the hardware and software they refer to; no affiliation or endorsement is implied. See [TRADEMARK.md](../TRADEMARK.md).
