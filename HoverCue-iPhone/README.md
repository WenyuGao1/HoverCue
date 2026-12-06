# HoverCue for iPhone and iPad

[简体中文](README.zh-CN.md) · [Mac download and source](../README.md)

HoverCue turns speech from your device microphone into live bilingual captions. With headphones connected, turn on **Interpretation** to hear each translation as it is ready. The same SwiftUI project builds for iPhone and iPad.

## Screenshots

<a href="Screenshots/iphone-live-captions.png"><img src="Screenshots/iphone-live-captions.png" width="205" alt="iPhone showing live bilingual captions and the Interpretation toggle"></a>
<a href="Screenshots/ipad-live-captions.png"><img src="Screenshots/ipad-live-captions.png" width="330" alt="iPad showing live bilingual captions and the sidebar"></a>

### Settings and session summary

<a href="Screenshots/iphone-settings.png"><img src="Screenshots/iphone-settings.png" width="205" alt="Settings on iPhone"></a>
<a href="Screenshots/ipad-bilingual-summary.png"><img src="Screenshots/ipad-bilingual-summary.png" width="155" alt="Bilingual session summary in a narrow iPad window"></a>

[Live captions in a narrow iPad window](Screenshots/ipad-narrow-captions.png)

The screenshots show the app running in simulators with sample text.

## Install from source

You need a Mac with **Xcode 27.2 or later** and a device running **iOS or iPadOS 27.1 or later**. The mobile version is published here as source code for Xcode installation.

```sh
git clone https://github.com/WenyuGao1/HoverCue.git
cd HoverCue
open HoverCue-iPhone/HoverCue.xcodeproj
```

1. In **Xcode → Settings → Accounts**, add your Apple Account. Select the **HoverCue** target and open **Signing & Capabilities**. Keep **Automatically manage signing** enabled, select your team, and use a unique bundle identifier such as `com.yourname.hovercue` if the default is unavailable.
2. Connect and unlock your iPhone or iPad. Tap **Trust** if prompted. On the device, enable **Settings → Privacy & Security → Developer Mode** and confirm after the restart if prompted. [Apple’s Developer Mode guide](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)
3. In Xcode, choose the **HoverCue** scheme and your connected device, then press **⌘R**. If the device shows **Untrusted Developer**, follow its prompt under **Settings → General → VPN & Device Management** and select the developer identity you used in Xcode.

A free Apple Account works with a **Personal Team**. Its provisioning expires after seven days, at which point you need to build and install again in Xcode. [Apple’s account documentation](https://developer.apple.com/help/account/basics/about-your-developer-account/)

## Use HoverCue

1. Choose the source and target languages. In **Settings → Offline languages**, download any speech or translation resources the system requests. Available language combinations depend on your device and system resources.
2. Tap **Start Captions**, choose the device microphone, and allow microphone access. HoverCue displays both the original and translated text inside the app.
3. Connect headphones and turn on **Interpretation** for spoken translations. With a session active and headphones selected as audio output, interpretation can continue when you lock the screen or switch apps. If the headphones disconnect in the background, return to HoverCue to start a new session.

Audio stays on your device and is never saved. Text history is off at each launch and requires participant consent before saving new text. Settings include app language, subtitle appearance, voice, terminology, and local history. Contextual translation and bilingual summaries are available when the device’s on-device Apple Intelligence model is available. [Privacy details](../docs/privacy.md)

## Build and test

Run these commands from `HoverCue-iPhone`. Replace the simulator name with one installed in Xcode.

```sh
xcodebuild -project HoverCue.xcodeproj -scheme HoverCue \
  -destination 'platform=iOS Simulator,name=iPhone 17e' \
  -parallel-testing-enabled NO test

xcodebuild -project HoverCue.xcodeproj -scheme HoverCue \
  -configuration Release -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO build
```

Simulator UI tests use sample captions and summaries. A device is needed to test real microphone input, offline language resources, headphone routing, and lock-screen audio.

[GPL-3.0-only license](../LICENSE) · [Report an issue](https://github.com/WenyuGao1/HoverCue/issues)
