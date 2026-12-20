<p align="center"><img src="docs/assets/kahlali-logo.svg" width="120" alt="Kahlali"></p>

# Kahlali

[繁體中文](README.zh-TW.md)

Kahlali is based on the Android™ Open Source Project (AOSP) and is designed for single-purpose devices that run unattended. When an app crashes or hangs, Kahlali gets it running again automatically. It also comes with a web console and shows what the device has for AI.

> This is a trial preview: a container you run with Docker on a board ([RUBIK Pi 3](https://www.rubikpi.ai/) or [Raspberry Pi 5](https://www.raspberrypi.com/products/raspberry-pi-5/)), or try on an x86_64 Linux PC or a Mac. It is free to evaluate, but not for commercial use as is. For commercial customization, [contact us](docs/details.md#working-with-us). The image is not open source, and it cannot show its screen on a connected display. See [Main limitations](#main-limitations).

### Apps that stop are restarted automatically

Android was designed for devices with a person nearby: when your app crashes or is ended by the system, it is not guaranteed to come back on its own, and if it does not, someone has to open it. Your own watchdog that checks whether your app is running is an ordinary app, so Android can end it too; Kahlali builds the watchdog into the system, and the system starts it again if it stops ([how they differ](docs/details.md#how-kahlali-differs-from-a-device-owner-you-write)).

After a crash or an ANR (the app stops responding), Kahlali restarts your app whether or not the device is locked. When the system ends the app on screen (the foreground app), for example to free memory, or it ends for any other unexpected reason, Kahlali by default restarts it only while the device is locked. While it is unlocked, the device is used like ordinary Android, so Kahlali takes such an end as a pause: it does not bring the app back, and supervises it again the next time the app is opened. To make it behave as when locked, see [Default settings](docs/defaults.md#unlocked-mode-app-installs-and-logs). Kahlali grants a managed app the runtime permissions it declares, so no one on site has to tap Allow (a Device Owner, the Android role that can fully manage a device, can do this too).

You can manage several apps, with one in the foreground: by default the first in the managed list (**Apps › Managed app**; [how to change it](docs/details.md#lock-mode)). The other managed apps run in the background and are supervised too, with a different rule from the foreground app: they are restarted after a crash, an ANR, or when the system ends them to free memory, whether or not the device is locked, because a background app has no screen and nobody would open it again. A background app that is restarted does not come to the foreground.

You can lock the device to them: people on site then cannot switch to other apps, not even between managed apps, or open Android settings (a switch happens only when your app itself opens another app, and Back returns to yours), and unlocking requires signing in with the local admin account.

![Left: standard Android. When the app crashes or is ended by the system, it does not necessarily come back; if it does not, someone has to tap it. Your own watchdog can be ended too. Right: Kahlali. The supervisor in the system restarts the app. While locked, people can't switch to other apps, and Home only opens a read-only console.](docs/images/how-it-works.en.svg)

### A built-in web console

Open the console in a browser on your computer to see the device status and manage the device, without typing adb commands (adb is the command-line tool for Android devices). **Overview** shows the network, memory, storage, CPU and the managed app on one page. In **Apps › Managed app** you upload an APK and choose the apps Kahlali manages, and in **Apps › Lock & on-site access** you lock and unlock the device (while it is unlocked, **Apps › Managed app** also has a **Switch to lock mode** button). **Tools › App kill log** records every app the system ended, why, and the memory state at the time; **Tools › Activity log** records who changed what.

![The console's Overview page: one tile each for the network, temperature, memory, storage, managed app (the Kahlali browser), uptime, CPU and system load](docs/images/console-overview.en.png)

*A trial container on an x86_64 Linux PC, set up as in [Try it on a PC](docs/try-on-pc.md) (4 CPUs and 3 GB of memory for the container), pre-release test build, 2026-12-12. The managed app is the default Kahlali browser. The storage tile counts the host's disk.*

### Edge AI

**AI › Platform capability** in the console shows the AI hardware this device has: an NPU (a chip made for running AI models), a GPU and a CPU. In this community edition it shows only what it detects. The console's model check looks at a model's structure and does not run the model. The sample app (it comes with the image and is installed when you press a button in the console) detects objects live from a USB camera.

**Running models with AI-chip acceleration in a product is offered only in the evaluation image and the integrated version.** Both are installed directly on the device and integrated together with the board maker's drivers. This community edition (container) only checks a model's structure, and apps run AI inference on the CPU; the board's GPU is not used for inference either. The sample app runs on the CPU too: on a Raspberry Pi 5 with 2 CPUs given to the container, it took about 23 ms per frame at the median (p50) (EfficientDet-Lite0 with uint8 input at 320×320, USB camera at 640×480, model inference only; [how we measured](docs/details.md#measured-speed-in-the-container)). This is a CPU figure, not an accelerator figure. To ask about the evaluation image or the integrated version, see [Working with us](docs/details.md#working-with-us).

![The sample app on a Raspberry Pi 5 (English interface): live detection from a USB camera, with a box labelled book 0.46 and a count of 1 book](docs/images/camera-detect.png)

The FPS in the corner of the picture counts the frames shown per second through the whole loop: waiting for the camera, scaling, inference and drawing the boxes. That is why it is far lower than the inference time alone would allow.

## What you see when the device is locked

You go through the setup wizard in the console, in your computer's browser ([Quick start, step 4](docs/details.md#quick-start)). When you finish it, Kahlali locks the device to a full-screen web page. The container has no physical screen, so you watch the device screen on your computer with scrcpy (a tool that shows the Android screen in a window). The built-in Kahlali browser shows a demo page (just a web page in the browser) that comes with the image and needs no network: a large clock, a short note and a timer that counts how long the page has been open. The page lays itself out for landscape or portrait. An orange test button sits at the edge of the screen, so you can make the browser fail and watch Kahlali bring it back. A problem inside the web page itself is a different matter; see [Show your own web page](#show-your-own-web-page).

We recorded these in a trial container on an x86_64 Linux PC, with pre-release test builds (2026-12-12 and 2026-12-13) and the device language set to English. We used the screen recorder built into Android on the container's virtual screen, and added the captions. Times are from a single run.

**End the page, and it comes back.** Tap the orange button to open its menu, then choose **End process**. Kahlali's lock screen shows for a moment, and the page is back in about 1.5 seconds, with its timer at zero. If you end it again and again, the wait grows each time: 3 seconds, then 6, [doubling each time](docs/defaults.md#restart-back-off-and-cool-down), so it does not restart in a tight loop. Once the page has run for about a minute, the wait goes back to 1.5 seconds.

![The demo page while locked. Tapping the orange test button opens a menu; after End process, Kahlali's lock screen shows briefly and the page is back in about 1.5 seconds](docs/images/1-end-process-en.gif)

**Freeze it, and it comes back.** Choose **Freeze it**, and the whole page stops, video included. Then tap the page. The tap is how Android notices: when the page does not react, Android waits about 5 seconds and decides the app is not responding (an ANR). Kahlali ends the app at that moment, with no Android dialog and without waiting for Android to write its report on the hang, and brings the page back after the usual wait (1.5 seconds the first time). The page that comes back is the one that froze.

How long it takes: on a RUBIK Pi 3, about 7.7 seconds from the tap to the page being back, most of which is the 5 seconds Android waits. The time on the button counts only Kahlali's part: from the moment Android decides to the moment the page is back on the screen, wait included. We measured 1.7 seconds on a RUBIK Pi 3 and 1.6 seconds on an x86_64 PC. The console records the same number under **Apps › Managed app › Recent automatic restarts**.

If nobody taps the page, the test ends the freeze by itself after 60 seconds and the page carries on. That is not Kahlali bringing it back.

![After choosing Freeze it and tapping the page, Android decides the page is not responding; Kahlali brings it back without a dialog](docs/images/2-unresponsive-en.gif)

The menu also has **Lock** or **Unlock**, whichever applies, and **Close**. **Unlock** asks you to sign in with a local account first: the admin account (the one you sign in to the console with in the Quick start) can unlock the device, and other accounts with permission can only enter maintenance mode. Maintenance mode is a temporary state for a technician on site: the managed app stops and the device screen shows the console. Press **Maintenance · Exit** at the top, and the device locks again and the page comes back ([details](docs/details.md#lock-mode)). In this edition the test button is on by default. An admin can turn it off in the console under **Apps › Managed app**: on the **Self-heal test** card, switch off **Test button**. (Self-heal means that Kahlali brings your app back by itself when it fails.)

**Back and Home don't take you to another app.** Back leaves you on the page. Home only opens a read-only console, where you can see the device status but not change settings; press Back there to return to the page. There is no Recents button while locked.

![While locked, Back keeps the demo page; Home opens a read-only console, and Back returns to the page](docs/images/3-cannot-leave-en.gif)

### Show your own web page

In the console, go to **Apps › Managed app**. On the **Web page (full screen)** card, type the address under **Address** and press **Save address**. The device switches to it right away, still full screen and locked. There is no address bar, no tabs and no menu, and links cannot open other apps. When it is brought back after a crash or a hang, the browser opens the page that was showing. If the page stops again less than a minute after coming back, the next time it opens the address you set instead, so it does not keep going back to a page that may be the problem. To always open the address you set, clear **Return to the last page when brought back** on the same card. Kahlali watches the browser app: it brings the page back when the browser crashes, stops responding or is ended by the system. It cannot tell when the page itself has a problem, such as a server error, an address it cannot reach, or a script in the page that hangs, and the page does not reload by itself. Only addresses that start with `http://` or `https://` work. To go back to the demo page, clear the field and press **Save address**. For the recording below we used a plain test page we made ourselves.

![The device switches from the demo page to the test page whose address was set in the console, without leaving full screen](docs/images/4-own-address-en.gif)

![The Web page (full screen) card in the console, showing the address of the test page](docs/images/web-page-card.en.png)

*The address in the picture is the test page we used for the recording; `127.0.0.1` means the device itself. The device has to be able to reach the address you enter.*

### Use the sample app or your own app instead

- **The sample app.** On the same page, the **Sample app** card has **Use the sample app (replaces the web page)**. Confirm with **OK**. The device stays locked and now shows the sample app. To switch back, press **Use the web page (replaces the sample app)** on the **Web page (full screen)** card.
- **Your own APK.** Upload it under **Apps › Managed app** and tick *After installing, make it the managed app and lock*, as in [step 5 of the Quick start](docs/details.md#quick-start). Your app replaces the web page, and the device stays locked. To go back to the web page later, press **Remove from managed** on your app's row in the managed list. Its screen closes (the app stays installed), the device stays locked, and Kahlali's welcome screen shows. Then press **Use the web page**, and the page comes back.

### Turn the screen

Under **Hardware › Display & input**, the **Display** card has **Screen orientation**: 0°, 90°, 180° or 270°. The container's screen is landscape by default (1280×720); 90° and 270° turn it to portrait. The change applies at once and is kept after the device restarts. The demo page switches to its portrait or landscape layout. **Back to default** removes the choice you made there.

## When Kahlali is not a fit

- **The device has to be managed by another MDM or Device Owner.** An MDM is a service that manages devices remotely. Device Owner is the Android role that lets one app control the whole device. A device can have only one Device Owner, and on Kahlali that role is taken by Kahlali itself, so it cannot go to another MDM. If you need one, write to us first.
- **Your app has its own watchdog or restarts itself.** That works against Kahlali's supervision, so turn it off before you evaluate.
- **The product needs a screen connected to the device.** This edition does not output to a physical screen. To use Kahlali on your board, write to us first.
- **The app needs Google services (GMS).** Kahlali has no GMS and will not add it. Use a device that comes with Google services and is certified by Google instead.

Each point is explained in more detail in [Kahlali in detail](docs/details.md#when-kahlali-is-not-a-fit).

## Try it

You can try Kahlali on a board or on a computer. On a phone you can try only the sample app; see [Try it on a phone](docs/try-on-phone.md).

| Platform | For | What we checked | Limits |
|---|---|---|---|
| RUBIK Pi 3, official Ubuntu 24.04 image | Evaluating on a board | Every [Quick start](docs/details.md#quick-start) step, from a fresh install (pre-release test build, 2026-12-04). Step by step from start to finish: [Try on a RUBIK Pi 3](docs/try-on-rubik.md) | Demonstration and trial. Host check result `1` (reduced features; see below) |
| Raspberry Pi 5, Raspberry Pi OS (Debian 13) | Evaluating on a board | Every step of [Try on a Raspberry Pi 5](docs/try-on-pi5.md), with a USB camera (pre-release test build, 2026-12-12). The OS and Docker were already installed | Demonstration and trial. 16 KB memory pages. Host check result `1` (reduced features; see below) |
| x86_64 PC, Ubuntu 24.04 | Trying it and developing on a computer | Every step of [Try on a PC](docs/try-on-pc.md) (2026-11-21, earlier test build) | Trial only. No ARM translation |
| Mac with Apple silicon, colima | Trying it and developing on a computer | [Try on a Mac](docs/try-on-mac.md). We followed it from a fresh colima VM on 2026-12-21, with the public 1.1.0 release | Trial only. No USB camera |

These platforms are for evaluation and demonstration only, not for commercial products ([Main limitations](#main-limitations)).

You need a host from the table with Docker and curl, and a computer with adb, scrcpy (a tool that shows the Android screen in a window) and a browser; it can be the same machine. "What you need" at the start of each guide and of the [Quick start](docs/details.md#what-you-need) lists them with their install commands.

Start by running the host check on the machine that will run the container: the board, or the PC you are trying it on. On a Mac, run it in the Linux VM, as [Try on a Mac](docs/try-on-mac.md) shows. The check only reads, and it tells you what is missing and how to fix it:

```sh
curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/host-preflight.sh
less host-preflight.sh            # read it before you run it
sudo sh host-preflight.sh         # 0 = ready, 1 = ready with reduced features, 2 = cannot run
```

On RUBIK Pi 3 and Raspberry Pi 5, expect `1`; it is not an error. The host lacks some Android-only kernel options, for example data-usage accounting and ashmem (an Android kind of shared memory). The image switches to fallbacks for these by itself. Either way, these options do not change where AI runs ([Edge AI](#edge-ai)). Then follow the [Quick start](docs/details.md#quick-start) (on a Raspberry Pi 5: [its guide](docs/try-on-pi5.md)): read the image license and start the container, get the admin account's first password, sign in to the console and set a new password, and install and lock your app. No app of your own yet? Once setup is done, the device is already locked to the built-in demo page, and its test button lets you try the automatic restart after a crash and after a hang ([What you see when the device is locked](#what-you-see-when-the-device-is-locked)).

[Getting started](docs/get-started.md) lists every way to try Kahlali. Device makers and distributors can use the [short trial](docs/quick-trial.md).

## Main limitations

- **It is a preview.** This is the first public release, meant for evaluation, and it is not hardened for production.
- **On boards it is for demonstration and trial.** There is no fixed update schedule. For use in a product that needs ongoing maintenance, write to **contact@kahlali.org** about working together.
- **No connected screen.** The container's display is virtual; you see it from a computer with [scrcpy](https://github.com/Genymobile/scrcpy).
- **Not for commercial use as is.** The preview image is signed with the Kahlali community keys, which every copy of the preview shares, so it cannot go into a product. For commercial customization, write to **contact@kahlali.org**.
- **No AI-chip acceleration in the container.** Apps run AI inference on the CPU, and neither the GPU nor the AI chip is used for it. The console's model check looks at a model's structure only. Running models with AI-chip acceleration is offered only in the evaluation image and the integrated version, which are installed directly on the device ([Edge AI](#edge-ai)).
- **No Google Play / GMS**, and none will be added.
- **The console is plain HTTP.** Keep ports on `127.0.0.1` as in the example. Report vulnerabilities privately, see [SECURITY.md](SECURITY.md).

License: the image is free for evaluation, learning, development and demonstrations (including to customers); using it in products or services you sell, rent out or charge for, or for real operation in the field (non-profits too), needs a separate agreement. The tools, SDK, sample app and porting kit are under open-source licenses; the image itself is not open source. Full text in [LICENSE-IMAGE](LICENSE-IMAGE), summary in [License and trademarks](docs/details.md#license-and-trademarks).

The full lists are in [Known limitations](docs/details.md#known-limitations) and [Hardware in the container](docs/details.md#hardware-in-the-container).

## Where to find details

- [Kahlali in detail](docs/details.md): how Kahlali differs from a Device Owner you write, requirements and the host check, the full quick start, updating and rolling back, lock mode, AI, platforms, known limitations, security notes, working with us, license and trademarks
- [docs/get-started.md](docs/get-started.md): try Kahlali on a computer (PC, Mac) or on a board ([RUBIK Pi 3](docs/try-on-rubik.md), [Raspberry Pi 5](docs/try-on-pi5.md)); [on a phone](docs/try-on-phone.md), the sample app only
- [docs/quick-trial.md](docs/quick-trial.md): a short trial for device makers and distributors, with what to look at, limits, license and contact
- [docs/open-and-agreement.md](docs/open-and-agreement.md): what is open, what is planned and what is done by separate agreement
- [docs/running.md](docs/running.md): host requirements, `docker run` options, adb keys, password reset
- [docs/defaults.md](docs/defaults.md): default values of the supervision and lock settings, and how to change them
- [docs/building-from-source.md](docs/building-from-source.md): what a build computer will need once the OS source is released (planned)
- [Porting Kit](https://github.com/kahlali/kahlali-porting-kit) · [Sample](https://github.com/kahlali/kahlali-sample) · [SDK](https://github.com/kahlali/kahlali-sdk)
- [Local REST API](https://github.com/kahlali/kahlali-sdk/blob/main/docs/en/04-rest.md): sign in, common tasks, and runnable [Python and curl examples](https://github.com/kahlali/kahlali-sdk/tree/main/examples)
- [ROADMAP](ROADMAP.md) · [CONTRIBUTING](CONTRIBUTING.md) · [SUPPORT](SUPPORT.md) · [SECURITY](SECURITY.md) · [CODE_OF_CONDUCT](CODE_OF_CONDUCT.md)

For working together or a license for commercial deployment, write to **contact@kahlali.org** ([Working with us](docs/details.md#working-with-us)). Ask questions and report bugs in public in [Discussions and issues](SUPPORT.md).

## Trademarks

Android is a trademark of Google LLC. Raspberry Pi is a trademark of Raspberry Pi Ltd. RUBIK Pi is a trademark of Thundercomm. Other names are used only to identify the hardware and software they refer to; no affiliation or endorsement is implied. See [TRADEMARK.md](TRADEMARK.md).
