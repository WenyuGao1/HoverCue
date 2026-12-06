# Verification · 验证记录

HoverCue 1.0.2 (Build 30) was verified on 20 November 2026 on Apple silicon using macOS 27.2.1 and Xcode 27.2. The documented verification command is:

```sh
./Scripts/verify_release.sh
```

| Check | Result |
| --- | --- |
| Localized resources and Info.plist | Valid |
| macOS tests | 197 passed, 0 failed, 0 skipped |
| Release static analysis and build | Passed |
| Local Release code signature | Passed strict verification |
| Signed entitlements | Exactly matched the four declared entitlement keys |
| Release binary libraries | All link paths resolve to macOS system locations |
| Restored preview artwork | Built-in PNG matched the installed reference and the DMG byte for byte. Its embedded Content Credentials passed signature and content hash validation. |
| README previews | English and Chinese main window and caption appearance captured from the running v1.0.2 app. |

## Manual coverage still open · 待补的手动验收

The automated run does not cover first-run privacy prompts on a separate Mac, every audio route and language pair, or downloading absent resources and then running offline. To check those paths, use public sample material, prepare the Apple language resources, confirm the selected audio route, and start and stop captions. If Apple Intelligence is available, also check contextual enhancement and its fallback behavior. Text history should start disabled, and the app should save no audio.

尚未在另一台 Mac 逐项重测首次授权、真实系统音频和麦克风设备、首次资源下载及断网运行。测试时使用公开素材，并检查启停字幕、上下文增强和回退、文字历史默认关闭等行为。

## iPhone and iPad · 移动版

The [mobile project](../HoverCue-iPhone/README.md#build-and-test) includes automated tests for caption layout, interpretation controls, history consent, settings, and Dynamic Type. Simulator screenshots use built-in text fixtures. Test real audio input, headphone playback and routing, and offline language downloads on a device.

[移动版测试说明](../HoverCue-iPhone/README.zh-CN.md)涵盖字幕布局、同传开关、历史授权、设置与大字号。麦克风收音、耳机播放和切换、首次语言资源下载及断网体验需要在真机上验证。

For the initial mobile source release, Xcode 27.2 on iOS/iPadOS 27.2 simulators ran 105 unit tests and four UI tests on each of iPhone 17e and iPad mini (A17 Pro). All passed. The iOS Release build includes both device families and declares 27.1 as its minimum OS.
