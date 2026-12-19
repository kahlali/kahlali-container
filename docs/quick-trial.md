# A short trial for device makers and distributors

[繁體中文](quick-trial.zh-TW.md)

Kahlali is based on the Android™ Open Source Project (AOSP) and is designed for single-purpose devices that run unattended. It supervises your app: when the app crashes or hangs, Kahlali starts it again, and you can lock the device to that app.

This page is for engineers at a device maker or a distributor. It helps you see what Kahlali does before you talk to anyone. A trial needs no separate contract. Evaluation is free, and you accept the image license in the `docker run` command. You read the license, run the image, look at four things, and remove it again.

Kahlali comes as a container image. An image is a packaged copy of the system, ready to run. Docker is the tool that downloads an image and runs it. A running image is called a container. On a Mac, colima provides Docker.

**You see the device's screen with scrcpy on a computer.** scrcpy is a tool that shows an Android screen in a window. This preview shows nothing on a screen connected to the host (HDMI, DisplayPort). Its display is virtual and drawn in software. If your product needs a screen on the device, the trial shows you how Kahlali supervises and locks an app, but not the finished setup.

We made Kahlali for companies that build a single-purpose device around one app and have no team for the system underneath it. The trial shows that system layer. The board support and the app stay with whoever does them today.

## Pick a path

There are two ways to try Kahlali, and you can pick just one. To use Kahlali in a product, you evaluate it on a board in the end, as in path B.

| | A. On a computer | B. On a [RUBIK Pi 3](https://www.rubikpi.ai/) |
|---|---|---|
| **What it is** | Trial / development setup, not a deployment platform | The board we test on, for evaluation |
| **You need** | An x86_64 PC with Ubuntu 24.04, or a Mac with Apple silicon; Docker (on the Mac: colima), `adb`, scrcpy, a browser. Windows (including WSL) is not tested and Intel Macs are not supported: use a PC with Ubuntu 24.04 | A RUBIK Pi 3 (8 GB RAM / 128 GB storage model) and a computer with `adb`, scrcpy and a browser. If that computer is not the board, the board needs an SSH server |
| **Steps** | [On a PC](try-on-pc.md) or [on a Mac](try-on-mac.md): 7 numbered steps each | Install the official Ubuntu 24.04 image with the board vendor's instructions, then the [Quick start](details.md#quick-start): 5 numbered steps |
| **Status** | Trial only | Checked before release, for demonstration and trial ([Main limitations](../README.md#main-limitations)): see [Platforms](details.md#platforms) |

We give the number of steps, not minutes. We have not timed the whole path, and it depends mostly on your network. The arm64 image is about 0.9 GB to download. The x86_64 image takes about 3.1 GB on disk once pulled. If you want to show Kahlali to someone, pull the image beforehand. Path A needs no board. The 5 steps of path B do not include installing the board's operating system.

Check these before you start:

- **Disk and memory.** You need at least 4 GB free where Docker keeps its data. The other values we tested are under "What you need" in each guide, and in [Requirements](details.md#requirements) for the board.
- **The host check.** Both paths run `host-preflight.sh`. It only reads and changes nothing. Exit code 0 or 1 means go on. Exit code 2 means something is missing, and it prints a `fix:` line that says how to add it.
- **The license.** Evaluation is free (see [License](#license) below). You accept the license in the `docker run` command.

On path B, Kahlali does not replace anything the board vendor provides. You get the board's operating system from the vendor, and Kahlali runs on it as a container. We publish our own container image only. We do not redistribute board vendors' images or firmware.

Do you have a [Raspberry Pi 5](https://www.raspberrypi.com/products/raspberry-pi-5/)? Follow [Try on a Raspberry Pi 5](try-on-pi5.md) instead of path B. It has its own steps, because Raspberry Pi OS needs two boot options and uses 16 KB memory pages.

Do you have another arm64 board? It is **not verified**, but you can run `host-preflight.sh` on its Linux system. Its `--json` report is useful when you ask a question; see [Questions and contact](#questions-and-contact).

## Four things to look at

The console is the Kahlali management page, which you open in a web browser. Start here once it is open and you have set your password. To see the device's screen, use [scrcpy](https://github.com/Genymobile/scrcpy#get-the-app) as in the guide. After the setup wizard, the device is locked to a full-screen web page with a built-in demo page, and the steps start from there. The sample app and your own APK can take its place ([step 5 of the Quick start](details.md#quick-start)).

A few words used in the table:

- Managed app: the app you hand to Kahlali to supervise.
- ANR: Android has decided an app is not responding.
- Lock task: the standard Android kiosk mode that keeps one app on screen.
- Restriction set: a group of device restrictions, such as no factory reset, that you can apply while locked or always.
- Read-only console: the same Kahlali console you open in your browser, shown on the device screen. While the device is locked, it only shows the device status, and any change needs a sign-in.

Lock task decides what is on screen, the restriction set decides which changes to the device are blocked, and locking the device turns on both.

| | Do this | What you see |
|---|---|---|
| **1. Kahlali brings the app back** | On the device screen, tap the orange test button and choose **End process**. Then open it again, choose **Freeze it** and tap the page. To try the same in the sample app, follow [step 5 of the Quick start](details.md#quick-start). | No crash dialog appears. Kahlali starts the app again and puts it back in front. A hang gives the same result, with no ANR dialog. If you press it many times in a row, Kahlali waits longer between restarts instead of restarting in a tight loop. |
| **2. Lock mode** | While it is locked, try to leave the page. Then unlock in **Apps › Lock & on-site access**. | Locked: only the managed app, with the status bar off. Home opens a read-only console. Press Back there, or leave it alone, and the app returns by itself (by default after 75 seconds). Unlocked: a regular Android with a home screen. The mechanism is the standard Android lock task. Kahlali has it set up, together with a restriction set, behind one switch. |
| **3. The web console** | **Tools › App kill log** and **Tools › Activity log**; **AI › Platform capability**. | Which app ended and why, who changed what, and what this device has for on-device AI, for example whether it detects a GPU or NPU (detecting one does not mean apps use it for AI; see "What the preview does not do" below). The console itself uses the [local REST API](https://github.com/kahlali/kahlali-sdk/blob/main/docs/en/04-rest.md), and programs can call it too. Console endpoints may change between releases. |
| **4. Kahlali Demo** | Unlocked, open **Kahlali Demo** from the app list on the home screen. | A tour for people who are not engineers. It is an app of its own: not the demo page you see while locked (a web page in the browser), and not the sample app for developers (Kahlali SDK Samples). Left alone, it turns the pages by itself. It is not the managed app here, so its own crash button leaves it closed, as on a regular device. Use the demo page or the sample app for item 1. |

A Device Owner is the Android role that lets one management app control the whole device. Some of these features are already possible with standard Android or a Device Owner, such as lock task and restrictions. Kahlali sets those up for you. Noticing that the managed app crashed or hangs, and bringing it back, is already built into the system layer, so you do not write it.

Bringing the app back means that Kahlali starts it again. While locked, the app that was in the foreground is also put back in front; a background managed app that is restarted does not come to the foreground. Whether this happens depends on how the app ended:

- If it crashes or hangs (ANR), Kahlali starts it again, locked or unlocked. Being ended by a signal counts as a crash.
- If someone closes or force-stops it, or the system ends it to free memory, Kahlali starts it again only while locked.
- If an admin stops it on purpose over the local REST API, Kahlali leaves it stopped, even after the device restarts, until an admin presses **Resume** under **Apps › Managed app** in the console. See [Lock mode](details.md#lock-mode).

## What the preview does not do

- It is for evaluation only. It does not have the security hardening that a production deployment needs, it is signed with the community keys that every copy of the preview shares (not for commercial use as is), and it has no automatic updates ([Security notes](details.md#security-notes)).
- It has no Google Play / GMS. It has no network (Wi-Fi / cell) location, and the container has no GNSS.
- Graphics are drawn in software, and nothing appears on a screen connected to the host (HDMI, DisplayPort). Apps run AI inference on the CPU, and neither the board's GPU nor its AI chip is used for it. The console's model check looks at a model's structure only. AI-chip acceleration is offered only in the evaluation image and the integrated version, which are installed directly on the device ([Edge AI](../README.md#edge-ai)).
- The host manages the network. There is no telephony.
- The x86_64 image has no ARM translation. An app that ships only arm64 native libraries does not run on a PC.

The full list is in [Known limitations](details.md#known-limitations). What is planned is in the [ROADMAP](../ROADMAP.md).

## License

- **Free**: evaluation, testing, learning, development, prototyping and demonstrations. This includes use inside a company, and demonstrations to a customer. A time-limited pilot that is not used for real operation is not commercial deployment either.
- **Needs a separate agreement**: devices or services provided to others for a fee, and use for real operation in the field (commercial deployment).
- You may pass on unmodified copies of the image for the free uses, as long as you do not charge for the image.

This is a summary. [LICENSE-IMAGE](../LICENSE-IMAGE) (sections 2 and 3) is what counts. A trial on site, at your customer's or in the field, can be such a pilot. If you are not sure which side your use is on, write to us before you deploy or install it.

## Remove it

`docker rm -f kahlali` and `docker volume rm kahlali-data` remove the container and its data. Each guide lists all the commands under "Stop and remove" ([PC](try-on-pc.md#stop-and-remove), [Mac](try-on-mac.md#stop-and-remove), [Raspberry Pi 5](try-on-pi5.md#stop-and-remove)).

## Questions and contact

- Something does not work, or you want to know how to do something: ask in [Discussions › Q&A](https://github.com/kahlali/kahlali-container/discussions/categories/q-a) or open an issue; see [SUPPORT](../SUPPORT.md).
- You want Kahlali on your board or in a product, or you need a commercial license: write to **contact@kahlali.org**; see [Working with us](details.md#working-with-us). These help in the first message: what the device does, the board and its operating system, the `host-preflight.sh --json` report if you have one, and what you want from Kahlali. Leave out serial numbers, addresses and anything confidential.

Kahlali is maintained by one person, and there is no guaranteed response time.
