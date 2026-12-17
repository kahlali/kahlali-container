# Getting started with Kahlali

Kahlali is based on the Android™ Open Source Project (AOSP) and is designed for single-purpose devices that run unattended. It supervises your app: when the app crashes or hangs, Kahlali starts it again, and you can lock the device to that app.

There are two ways to try it: on your own computer, or on a board. You can pick just one. Both are for evaluation. To use Kahlali in a product, you evaluate it on a board in the end. This is a preview. It does not yet have the security hardening that a production deployment needs ([Security notes](details.md#security-notes)).

Either way, you see the device's screen on a computer with scrcpy, a tool that shows an Android screen in a window. Nothing appears on a screen connected to the host (HDMI, DisplayPort). The host is the machine that runs the container.

When you finish the setup wizard in the console, the device shows a full-screen demo page with an orange test button, so you can watch Kahlali bring the page back right away. Then you put your own web page or app in its place ([What you see when the device is locked](../README.md#what-you-see-when-the-device-is-locked)).

## Try it on a computer

On a computer you get a **trial and development setup**. You can look at the console, install your app, and try supervision and lock mode. It is not a device platform we support, and neither are x86 boards.

| Your computer | Guide |
|---|---|
| x86_64 PC with Ubuntu 24.04 | [Try Kahlali on a PC](try-on-pc.md) |
| Mac with Apple silicon, using colima | [Try Kahlali on a Mac](try-on-mac.md) |

We have not tested Windows or other Linux distributions, and Intel Macs are not supported. "What you need" at the top of each guide lists what to install, with the commands.

## Run it on a board

On a board, you evaluate Kahlali on the kind of hardware a device is built from. We checked it on [RUBIK Pi 3](https://www.rubikpi.ai/) and [Raspberry Pi 5](https://www.raspberrypi.com/products/raspberry-pi-5/). On boards, Kahlali is for demonstration and trial ([Main limitations](../README.md#main-limitations)). [Platforms](details.md#platforms) says what is verified. To use Kahlali in a product, or for real operation in the field, write to us first: [Working with us](details.md#working-with-us).

| Board | Guide |
|---|---|
| RUBIK Pi 3 with the official Ubuntu 24.04 image (arm64) | [Try Kahlali on a RUBIK Pi 3](try-on-rubik.md) (same steps as the [Quick start](details.md#quick-start)) |
| Raspberry Pi 5 with Raspberry Pi OS (arm64, 16 KB pages) | [Try Kahlali on a Raspberry Pi 5](try-on-pi5.md) |
| Another arm64 Linux board with Docker (not verified) | The same [Quick start](details.md#quick-start). What can differ is in [Other arm64 Linux hosts](running.md#other-arm64-linux-hosts) |

## On a phone

Kahlali itself does not run on a phone. On an ordinary Android phone you can try the sample app, with simulated data where the phone lacks the platform: [Try it on a phone](try-on-phone.md).

## More

Are you evaluating Kahlali for a device maker or a distributor? [A short trial](quick-trial.md) says what to look at and who to write to.

All `docker run` options, adb keys and password reset are in [docs/running.md](running.md).
