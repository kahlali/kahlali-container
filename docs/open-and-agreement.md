# What is open, what is by separate agreement

[繁體中文](open-and-agreement.zh-TW.md)

The part of Kahlali that gets an app on one device running again automatically when it crashes or hangs is **free to try today**. It is also the part we are working to open. To run a fleet of devices, or for commercial customization on a particular board, write to us.

This page shows the direction. What you may do **today** is set by the licenses. "Free to try" means the uses listed in section 2 of [LICENSE-IMAGE](../LICENSE-IMAGE). Using the image in production is a commercial deployment. It needs a separate agreement, even for a single device. If this page and a license differ, the license counts.

The table uses four states:

| State | Meaning |
|---|---|
| **Now** | In this preview. |
| **Planned** | We intend to do it. There is no date, and it is not a promise; see the [ROADMAP](../ROADMAP.md). |
| **Not available** | Not in this preview. |
| **By separate agreement** | Under a written agreement: [write to us](details.md#working-with-us). It is not part of this preview, and it is not a finished product you can order. What is possible depends on the board and its operating system. |

## The table

| | What | State | Terms |
|---|---|---|---|
| **1. Tools for developers** | Kahlali SDK, REST client samples, sample app, porting kit, host check | **Now**, open source | Apache-2.0; SDK and sample app: Apache-2.0 OR MIT |
| **2. One device, one app** | Supervision and self-heal, lock mode, web console and its local REST API | **Now** in the community edition (container) image, as binaries; **Planned**: the source, part by part, under Apache-2.0 | Today the [image license](../LICENSE-IMAGE); the image is not open source |
| | Manual update and roll-back of the image | **Now**: the update script is open source | Apache-2.0 (the script); the image as above |
| | Screen output on an off-the-shelf board such as [RUBIK Pi 3](https://www.rubikpi.ai/) | **Not available** | [Known limitations](details.md#known-limitations) |
| | Running models with AI-chip acceleration (an NPU or another AI accelerator) | **Not available** in the community edition (container): apps run AI inference on the CPU (not on the GPU either), and the model check looks at a model's structure only. Offered in the evaluation image and the integrated version, which are installed directly on the device | Evaluation image: on request; integrated version: written agreement ([Edge AI](../README.md#edge-ai)) |
| | Kahlali as the board's own Android system, not in a container | **Planned**. On your own board: by separate agreement | Not available today: [ROADMAP](../ROADMAP.md) |
| **3. A fleet of devices** | Delivering updates to devices in the field, remote access for maintenance, setting up many devices, images signed with keys for your product | **By separate agreement** | Written agreement |
| **4. A particular board** | Commercial customization on the board you chose: bring-up, its screen, its accelerator, peripherals wired to it (GPIO, serial), its [network settings](#network-settings) | **By separate agreement** | Written agreement |
| **5. The brand** | Kahlali name, logo, pangolin character, animations | Not part of any code license, now or later | [TRADEMARK](../TRADEMARK.md), [LICENSE-IMAGE](../LICENSE-IMAGE) section 6 |

Self-heal means that Kahlali restarts your app when it crashes or hangs. Bring-up is the work of getting an operating system to run on a new board for the first time.

## For engineers

Device Owner is the Android role that lets one management app control the whole device. In Kahlali, the Device Owner is built into the system image and set up in advance. Self-heal, locking, the runtime permissions for the managed app, the console and event logs are already there, and you can configure them, so you do not write a management app. The image is the evaluation edition, so the limits in the [README](../README.md) apply.

- **What you can do today.** Run the image on a [computer](get-started.md), a RUBIK Pi 3 or a Raspberry Pi 5. Install your own APK, lock it, crash it and change the [settings](defaults.md). Read, change and reuse the code in row 1 under its license.
- **What you cannot do today.** You cannot read or rebuild the source of the Kahlali components in the image. You cannot distribute modified Kahlali components, or re-sign the image as a way around that (LICENSE-IMAGE section 4). A few of our programs in the image are already marked Apache-2.0 in its notice files. Their source is not in the repositories of this preview.
- **What "part by part" means.** When we publish a part, that part is open source, not all of Kahlali. Until you can build the system from public files, we do not call the system open source. What a build computer would need is in [Building from source](building-from-source.md).
- **What Apache-2.0 would change.** The parts published under it may be used, changed and distributed under that license, also commercially. The name and logo stay outside (row 5).
- **What standard Android already does.** Lock task, restrictions, and restarting an app from your own Device Owner are standard Android. Kahlali sets them up for you, and we do not claim them as ours. [What needs system permissions and what a Device Owner can do too](details.md#how-kahlali-differs-from-a-device-owner-you-write).
- **Contributing.** Which repositories take pull requests, and how, is in [CONTRIBUTING](../CONTRIBUTING.md).

### Network settings

In an integrated version (row 4), you make network settings in the web console or over the local REST API. Your app does not have to use the SDK for them. This does not apply to this preview. In the container, the host manages the network. A write to a network setting such as Ethernet or Wi-Fi is refused with HTTP 409 (`managed_by_host`). Some parts are not in this edition at all, and they answer 501.

Examples of what such work can cover:

- wired network: a fixed IP address, and its role (internet access, or a local network for equipment on site)
- mobile network
- Wi-Fi hotspot
- a remote connection for maintenance next to your own VPN

These are examples of integration work by separate agreement. They are not features of this preview, and they have been checked only in part or not yet. What is possible depends on the board, so we check yours first. Take the fixed IP address as an example. The standard Android SDK has no public API to set one on Ethernet (`EthernetManager` is not in the public SDK). That is why it belongs in the system layer.

## For decision makers

- **Trying it costs nothing.** Evaluation, development, demonstrations to customers, and a time-limited pilot that is not used for real operations are free ([a short trial](quick-trial.md)). If you are not sure where a use falls, ask before you deploy.
- **Ask us before commercial use or going live.** That covers devices or services provided to others for a fee, and use for real operations. It also covers use inside your own organisation, and use with one device.
- **What an agreement covers** is rows 3 and 4: the work for your board and your devices. It also covers the responsibilities written into the agreement, such as a support period and response times.
- **There is no price list here**, because the work depends on the board and the number of devices. Tell us how many devices, which board and which operating system. Our reply explains how pricing works.
- **Limits to know first.** The preview shows nothing on a screen connected to the board. It is not hardened for production, and it is signed with community keys that every copy of the preview shares. Kahlali has no Google services. We check your board first, and we tell you if it does not fit.
- **One person** develops and maintains Kahlali. So not every request can be taken on, and mail has no guaranteed response time. If maintenance stops, we will announce it, and we will make public the parts that can be made public at that time.
