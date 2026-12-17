# Roadmap

[繁體中文](ROADMAP.zh-TW.md)

This roadmap shows direction, not dates. Priorities follow one rule: does it help the managed apps on the device get running again automatically when they crash or hang?

## Now — preview

- Container edition for arm64 Linux boards ([RUBIK Pi 3](https://www.rubikpi.ai/), [Raspberry Pi 5](https://www.raspberrypi.com/products/raspberry-pi-5/)), for demonstration and trial ([Main limitations](README.md#main-limitations)): read-only host check, first admin password printed once; a `-user` image that behaves like a device in production.
- Managed-app supervision and self-heal; lock mode you can switch on and off; APK upload from the console; restriction set.
- Manual update and roll-back of the container image; optional new-version notice.
- An SBOM (SPDX 2.3) with every image release; see [SECURITY](SECURITY.md#software-bill-of-materials).
- AI platform capability check on the device itself; in the container it shows the AI hardware it detects.
- Porting Kit, Python track: checker, template, containerised packaging, tutorial.
- Kahlali SDK Samples app, SDK stubs and REST client samples.

## Next

- **Native Android on boards** (Kahlali as the board's own system, not in a container). Planned. No date, and not a promise. To use Kahlali on your own board, write to **contact@kahlali.org**.
- **OS source** for the system layer, buildable without private files. What a build computer needs: [Building from source](docs/building-from-source.md).
- **Web console** as its own repository, with a demo that runs entirely in the browser.
- Porting Kit: Qt and "web page + native daemon" templates.
- A timeline of the managed app (started, crashed, hung, killed, given up) in the console.
- A board-check tool that tells you, before you start, what a board needs.

## Later

- Published vulnerability status for every release, tracked against its SBOM.
- A documented board-package format, so others can bring up new boards.

## Through partnership

Capabilities for deployed fleets and for specific hardware are available through partnership. Write to **contact@kahlali.org** ([Working with us](docs/details.md#working-with-us)).

- **Screen output**: show the app on a screen connected to the board (HDMI, DisplayPort). The container edition does not support it: its display is virtual and drawn in software, and you see it with scrcpy from a computer ([Known limitations](docs/details.md#known-limitations)).
- **AI-chip acceleration**: running models with AI-chip acceleration in a product is offered only in the evaluation image and the integrated version, which are installed directly on the device and integrated together with the board maker's drivers. The container edition does not support it: apps run AI inference on the CPU, and the model check looks at a model's structure only ([Edge AI](README.md#edge-ai)).

## Not planned

- Google Play / GMS in any image.
- Consumer phone features.
- A hosted management SaaS.
