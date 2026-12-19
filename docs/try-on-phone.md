# Try it on a phone

[繁體中文](try-on-phone.zh-TW.md)

Kahlali itself does not run on a phone. What you can try on an ordinary Android phone is the **Kahlali SDK Samples** app: the same app that is built into the Kahlali image. On a phone it runs in **simulated mode**. You can write and try your own app this way before you have a board, and later install the same APK on Kahlali.

Installing the whole Kahlali system on a phone is currently not offered.

## What you need

Each item comes with its install command. If a tool is already installed, you can skip its line. In the Version column, *tested* means the version we used. It is not a minimum.

### On the phone

- Android 13 (API level 33) or later, or the Android emulator.
- On a physical phone: USB debugging turned on in the developer options, so that adb can install the app ([how](https://developer.android.com/studio/debug/dev-options)).

### On your computer (the development computer)

| Software | How to install | Version |
|---|---|---|
| git | Ubuntu: `sudo apt install git`. macOS: `xcode-select --install` | — |
| JDK | Android Studio comes with one. Without Android Studio: `sudo apt install openjdk-17-jdk` on Ubuntu, `brew install openjdk@17` on macOS | 17 or later. We built with JDK 25 |
| Android SDK pieces | Android Studio's SDK Manager, or the `sdkmanager` command (below) | Platform 36, NDK 28.2.13676358 (the build asks for this exact version), CMake 3.22.1 (we built with it), build-tools, Platform-Tools. About 3.4 GB installed |
| Where the SDK is | Gradle has to find the SDK: `export ANDROID_HOME=$HOME/Library/Android/sdk` on macOS or `export ANDROID_HOME=$HOME/Android/Sdk` on Linux (the folders Android Studio uses), or a `local.properties` file with `sdk.dir=…` | — |
| adb | Part of Platform-Tools, above. Check: `adb version` | Tested: 37.0.0 |

Without Android Studio, download "Command line tools only" for your system from the [Android Studio download page](https://developer.android.com/studio#command-line-tools-only), put them where the SDK will live, and install the pieces:

```sh
export ANDROID_HOME=$HOME/Library/Android/sdk    # Linux: $HOME/Android/Sdk
mkdir -p "$ANDROID_HOME/cmdline-tools"
unzip commandlinetools-*.zip -d "$ANDROID_HOME/cmdline-tools"
mv "$ANDROID_HOME/cmdline-tools/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$ANDROID_HOME" \
  "platforms;android-36" "build-tools;36.0.0" "ndk;28.2.13676358" "cmake;3.22.1" "platform-tools"
```

Read the [Android SDK terms](https://developer.android.com/studio/terms) before you run it. With the current command-line tools (checked in December 2026, version 24.0), `sdkmanager` hands the work to the newer [Android CLI](https://d.android.com/tools/agents/android-cli). It prints a link to the terms and installs without asking you to accept them, so `sdkmanager --licenses` is no longer needed. It also adds about 260 MB under `~/.android` and collects usage data by default. To turn that off, put `--no-metrics` in `~/.androidrc` before you run it (we checked this with version 24.0; the Android CLI page has the details): `echo --no-metrics >> ~/.androidrc`

The first build also needs network access: Gradle, Google Maven, Maven Central and the model. The full list, with disk and memory, is in [Development machine](https://github.com/kahlali/kahlali-sample/blob/main/docs/details.md#development-machine) of the sample app.

We checked this page on the Android emulator (Android 17), on 2026-12-12. We have not repeated it on a physical phone for this release.

## Build and install

Get the source:

```sh
git clone https://github.com/kahlali/kahlali-sample.git
cd kahlali-sample
```

Then build the app and install it on the phone as [Build and install](https://github.com/kahlali/kahlali-sample#build-and-install) in the kahlali-sample README says: you run `./gradlew :app:assembleDebug` in that folder, then install the APK with `adb install`. The first build downloads the model, about 4.4 MB.

The app is called **Kahlali SDK Samples** on the phone. Its package name is `com.coreedgelab.cel.sample.dev`.

## What you see

At the top, the app shows **Kahlali platform: simulated**. Each row on the home screen has a lamp: **Real** means it runs for real on this phone, **Simulated** means it shows made-up data from the same interface, and **Not supported** means the phone does not have what it needs. The Self-healing row reads **Stock Android**: its page works, but what it demonstrates needs Kahlali, so on a phone you see what standard Android does.

The main rows:

| Row | On a phone | Why |
|---|---|---|
| Self-healing | **Stock Android**, on the row and on the card; the buttons work | Nothing on a phone watches your app. The exit records on this page come from a standard Android API, so they are real. |
| Camera + AI detection | **Real** with a camera; **Not supported** without one | Camera2 and LiteRT are standard Android. The backend it picks (GPU or CPU) can differ from Kahlali's. |
| Choosing an accelerator | **Real** | It measures the backends on this phone. |
| Network status & events | **Simulated** | The values are made up, and IP addresses come from the ranges reserved for documentation. |
| Location | **Simulated** | The same: made-up values. |
| App exit reasons | **Real** | A standard Android API. The restart reason that Kahlali adds when it brings the app back never arrives on a phone. |
| Version & capability check | **Simulated** | There is no Kahlali interface to check. |

Simulated values are fake. Do not use them to judge how Kahlali behaves.

**What happens after "Crash now".** On a phone the app is not supervised. When we tried it on the emulator, after **Crash now** on the Self-healing page, Android started the app again and showed its home screen: the page that crashed had been opened from the home screen, and Android went back to the page before it. Android sometimes reopens an app by itself, but there is no guarantee. This is not supervision. When the app ends in other ways, Android does not guarantee to bring it back. When an app stops responding (ANR), Android shows its own dialog and waits for a person ([the Android description of ANRs](https://developer.android.com/topic/performance/vitals/anr)).

## What a phone does not have

These come with the Kahlali system, not with the app:

- **Supervision.** On Kahlali, the managed app is started again after a crash or an ANR, without a dialog. In lock mode it is also started again when it ends for any other unexpected reason.
- **Lock mode with one switch.** Lock task and device restrictions are part of standard Android, but you need your own Device Owner app to use them. On Kahlali they are already set up together, and the read-only console replaces the home screen while locked.
- **The web console and the local REST API**, with the app kill log and the activity log.
- **The platform interfaces** behind the network and location rows (`ICelNetwork`, `ICelLocation`), such as the connection self-heal state.

## Next steps

- To see these features for real, run Kahlali on a computer or a board: [Getting started](get-started.md).
- Native Android on boards is planned; there is no date. To use Kahlali on your own board, write to **contact@kahlali.org**.
- How your code tells real from simulated, and how to write the fallback: [Developing on an ordinary Android phone](https://github.com/kahlali/kahlali-sample/blob/main/docs/details.md#developing-on-an-ordinary-android-phone).

Android is a trademark of Google LLC. See [TRADEMARK.md](../TRADEMARK.md).
