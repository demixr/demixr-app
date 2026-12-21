# Demixr mobile application

> Music source separation on mobile

[Demixr website](https://demixr.github.io/) · [Download the latest release](https://github.com/demixr/demixr-app/releases/latest)

<p align="center">
	<img src="doc/screens.png" />
</p>

![Version badge](https://img.shields.io/github/v/release/demixr/demixr-app?color=orange&label=version&style=for-the-badge)
[![Build status on main](https://github.com/demixr/demixr-app/actions/workflows/release_app.yml/badge.svg?branch=main&event=push)](https://github.com/demixr/demixr-app/actions/workflows/release_app.yml?query=branch%3Amain)

> :warning: This project is still in development, all the features might not work perfectly yet


| Platform | Support |
| -------- | ------- |
| Android  | :white_check_mark: Downloadable (APK) |
| macOS    | :white_check_mark: Downloadable (.dmg) |
| iOS      | :white_check_mark: Unsigned device build ([iPhone setup](#ios)) |



## Music source separation

Music source separation is the task of decomposing music into its constitutive components, e. g., yielding separated stems for the vocals, bass, and drums.



## Features

* Load songs from the device
  * Supported formats: `mp3`, `wav`, `flac`, `m4a` (AAC or ALAC), `ogg` (Vorbis or Opus), and `opus`
* Download songs from YouTube
* Source separation in 4 different stems: `Vocals`, `Bass`, `Drums` and `Other`
* Local library of unmixed songs
* Integrated music player with the ability to mute / unmute each stem



## Demixing

The **demixing** uses [Demucs v4 (htdemucs)](https://github.com/facebookresearch/demucs),
a hybrid-transformer source separation model, and runs cross-platform on
Android, iOS and macOS. The decode, chunked overlap-add and the inverse STFT all
run in Dart; only the conv + transformer core runs on the model runtime.



### Models

The same htdemucs weights ship in two interchangeable backends, selectable at
download time:

| Model           | Engine                  | Notes                                              |
| --------------- | ----------------------- | -------------------------------------------------- |
| htdemucs (GPU)  | ExecuTorch — CoreML (Apple) / Vulkan (Android) | Default. GPU-accelerated; per-platform `.pte`.     |
| htdemucs (ONNX) | ONNX Runtime — CPU      | Cross-platform, smaller download, runs everywhere. |

Both separate audio into 4 stems: `Vocals`, `Drums`, `Bass`, `Other`.

> **No 6-stem model.** A 6-stem htdemucs variant (which adds `Guitar` and
> `Piano`) was evaluated but **excluded** — the guitar and piano separation
> quality was poor in our initial testing, so we kept the app to the 4 stems
> that work well.

The GPU `.pte` exports are built and hosted at
[demixr/demucs-executorch](https://github.com/demixr/demucs-executorch); the
ONNX model is hosted on [Hugging Face](https://huggingface.co/StemSplitio).

## Performance

GPU (ExecuTorch) vs CPU (ONNX) on a 4-minute song, measured:

* **macOS** — GPU ~8.4× faster than CPU.
* **iPhone** — GPU ~2.5× faster than CPU (≈4× on compute, excluding the one-time
  model compile, which is warmed up at download time).

> Note: Inference is done on CPU as GPU is not yet fully supported by PyTorch Mobile.

## Download & install

Grab the build for your platform from the [latest GitHub release](https://github.com/demixr/demixr-app/releases/latest/).

### Android (`.apk`)
1. Download the `.apk` from the release.
2. Open it. Android will ask to allow installing from this source — enable it
   (Settings → "Install unknown apps") and confirm.
3. Open Demixr; on first use it downloads the separation model.

### macOS (`.dmg`)
1. Download `demixr-macos.dmg` and open it; drag **Demixr** to **Applications**.
2. The app isn't notarized (it's a free, unsigned build), so the first launch is
   blocked by Gatekeeper. **Right-click the app → Open → Open** once; afterwards
   it launches normally.

### iOS

#### Prepare the release IPA

Download [`demixr-ios-unsigned.zip` from the latest release](https://github.com/demixr/demixr-app/releases/latest/download/demixr-ios-unsigned.zip).
This build targets arm64 iPhones running iOS 16.0 or later.

1. Extract the ZIP and move `Runner.app` into a new folder named `Payload`.
2. ZIP the `Payload` folder itself so the archive contains `Payload/Runner.app`
   at its root. Save the ZIP with an `.ipa` extension, for example `Demixr.ipa`.

On macOS, you can do both steps from an empty folder containing the release ZIP.

```sh
ditto -x -k demixr-ios-unsigned.zip .
mkdir Payload
mv Runner.app Payload/
ditto -c -k --norsrc --keepParent Payload Demixr.ipa
```

#### Sign and sideload

The release bundle is unsigned. The tool you choose uses your Apple Account
to sign the app and obtain a provisioning profile for your iPhone.

- **AltStore Classic** uses AltServer on a Mac or Windows PC. Install AltStore
  Classic, then import the IPA on the iPhone. Installing and refreshing through
  AltStore requires a connection to AltServer over USB or the same Wi-Fi network.
  [macOS setup](https://faq.altstore.io/altstore-classic/how-to-install-altstore-macos) ·
  [Windows setup](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows) ·
  [AltServer](https://faq.altstore.io/altstore-classic/altserver)
- **Sideloadly** is a Mac or Windows desktop alternative. Select the IPA and the
  connected iPhone in Sideloadly. Optional automatic refresh uses Sideloadly's
  desktop background process and a phone reachable over USB or configured Wi-Fi.
  [Setup and refresh requirements](https://sideloadly.io/faq) ·
  [Sideloadly downloads](https://sideloadly.io/)
- **SideStore** uses a computer and USB for initial setup with iloader. Once set
  up, import the IPA in SideStore and refresh it on the iPhone over Wi-Fi with
  LocalDevVPN connected. [Prerequisites](https://docs.sidestore.io/docs/installation/prerequisites) ·
  [Setup](https://docs.sidestore.io/docs/installation/install) ·
  [IPA support](https://docs.sidestore.io/docs/faq)

During USB setup, unlock the iPhone and accept **Trust This Computer** if
prompted. Follow the tool's setup guide to trust your developer profile under
**Settings → General → VPN & Device Management** if prompted. Enable
**Developer Mode** under **Settings → Privacy & Security**, then restart and
confirm when iOS asks. [Trusting a computer](https://support.apple.com/en-us/109054) ·
[Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)

With Apple's free Personal Team provisioning, profiles expire after seven
days. Refresh the app before it expires or reinstall it with your tool.
Apple documents a limit of three apps per device and up to ten registered App
IDs that expire after seven days for Personal Teams. Refresh options depend on
the tool, and other provisioning types have different limits.
[Apple’s Personal Team limits](https://developer.apple.com/help/account/basics/about-your-developer-account)

An IPA packaged this way reached the Welcome screen on an iPhone using AltStore
Classic. The smoke test covered phone launch. Separation engines, CarPlay, and
the other tools above remain untested. To test CarPlay on a head unit, sign with
Apple's approved CarPlay Audio entitlement for the App ID and a matching
provisioning profile.
[Apple’s CarPlay requirements](https://developer.apple.com/documentation/carplay/preparing-your-ios-app-for-carplay-development)

#### Build from source

You can also build from source on a Mac with Flutter and Xcode. Connect your
iPhone, select your Apple account's development team for the Runner target in
Xcode, and run `flutter run` from the project root.

### In-car playback

Android Auto and Apple CarPlay let you browse saved songs and use the dashboard
to play, pause, seek, and skip tracks. The dashboard plays the same stem mix as
the phone.

Open the mix picker in the player to choose Original, Instrumental, Karaoke,
Vocals Only, Bass & Drums, or a mix you saved. Karaoke leaves the original
vocals at 20% and keeps the other stems at full volume.

On either dashboard, the microphone applies Karaoke. CarPlay's Mix button
opens presets and shows each stem's current level. On Android Auto, cycle presets
or select a stem and cycle its level through 0%, 25%, 50%, 75%, and 100%.
The car may place some actions in its overflow menu.

Android Auto uses the regular Android build. For CarPlay device builds, enable
the CarPlay Audio capability for the app ID after Apple approves the entitlement
and use the matching provisioning profile. Set the iOS Runner target's
`CODE_SIGN_ENTITLEMENTS` build setting to `Runner/Runner-CarPlay.entitlements`
for the build you intend to sign with that profile. The standard iOS build
continues to use `Runner/Runner.entitlements`.

For a head-unit smoke test, save at least two songs, close the phone UI, and open
Demixr in the car. Select a song and verify Now Playing, pause/resume, seeking,
next/previous, and that opening the phone app shows the same selection. Also
check that an empty library displays correctly. See the
[Android Auto Desktop Head Unit guide](https://developer.android.com/training/cars/testing/dhu)
and [Apple's CarPlay Simulator guide](https://developer.apple.com/documentation/carplay/testing-your-app-in-carplay-simulator).

## Demo

https://user-images.githubusercontent.com/34341442/151656743-57e4d414-d8a8-4495-962a-55b27e08ab4c.mp4

## Contributing

You are more than welome to contribute to Demixr, whether it's for:

* Reporting a bug
* Discussing the current state of the code
* Submitting a fix
* Proposing new features
* Becoming a maintainer

### Report a bug

You can report bugs using Github issues. Consider filling in the following informations for an optimal report:

* Quick summary
* Steps to reproduce
* What you expected would happen
* What actually happend
* A screenshot if the bug is graphical

### Submiting a new feature / fix

1. Fork the repo and create your branch from `main`
2. Make sure to add documentation and tests if necessary
3. Create a pull request



## References

* [Open-Unmix](https://sigsep.github.io/open-unmix/)
* [Flutter](https://docs.flutter.dev/)
* [Pytorch Mobile](https://pytorch.org/mobile/home/)
* [Oboe](https://github.com/google/oboe)
* [Youtube Explode Dart](https://github.com/Hexer10/youtube_explode_dart)
* [WaveFiles](http://www.labbookpages.co.uk/audio/javaWavFiles.html)
