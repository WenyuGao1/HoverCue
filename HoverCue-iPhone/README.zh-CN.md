# HoverCue iPhone 和 iPad 版

[English](README.md) · [Mac 版下载与源码](../README.zh-CN.md)

HoverCue 通过本机麦克风收音，在应用内显示实时双语字幕。连接耳机并开启「同传」后，可以听到逐句播报的译文。iPhone 和 iPad 共用一个 SwiftUI 工程。

## 应用截图

<a href="Screenshots/iphone-live-captions.png"><img src="Screenshots/iphone-live-captions.png" width="205" alt="iPhone 上的实时双语字幕和同传开关"></a>
<a href="Screenshots/ipad-live-captions.png"><img src="Screenshots/ipad-live-captions.png" width="330" alt="iPad 上的实时双语字幕和侧边栏"></a>

### 设置和会话总结

<a href="Screenshots/iphone-settings.png"><img src="Screenshots/iphone-settings.png" width="205" alt="iPhone 设置界面"></a>
<a href="Screenshots/ipad-bilingual-summary.png"><img src="Screenshots/ipad-bilingual-summary.png" width="155" alt="iPad 窄窗口中的双语会话总结"></a>

[iPad 窄窗口中的实时字幕](Screenshots/ipad-narrow-captions.png)

截图来自模拟器中运行的应用，使用示例字幕和总结。

## 从源码安装

你需要一台装有 **Xcode 27.2 或更新版本**的 Mac，以及运行 **iOS/iPadOS 27.1 或更新版本**的设备。GitHub 提供移动版源码，可通过 Xcode 构建并安装。

```sh
git clone https://github.com/WenyuGao1/HoverCue.git
cd HoverCue
open HoverCue-iPhone/HoverCue.xcodeproj
```

1. 在 **Xcode → Settings → Accounts** 添加 Apple 账户。选择 **HoverCue** 应用目标，打开 **Signing & Capabilities**，保持自动签名开启并选择自己的 Team。如果默认 Bundle Identifier 无法注册，换成自己独有的标识，例如 `com.yourname.hovercue`。
2. 连接并解锁 iPhone 或 iPad，按提示信任电脑。在设备上打开 **设置 → 隐私与安全性 → 开发者模式**，按提示重启并确认。[Apple 开发者模式说明](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)
3. 在 Xcode 顶部选择 **HoverCue** 和已连接的设备，按 **⌘R**。如果设备提示「不受信任的开发者」，按提示到 **设置 → 通用 → VPN 与设备管理**，选择并信任自己在 Xcode 使用的开发者身份。

免费的 Apple 账户可以使用 **Personal Team** 安装。签名配置七天到期，到期后需要在 Xcode 重新构建和安装。[Apple 账户说明](https://developer.apple.com/help/account/basics/about-your-developer-account/)

## 开始使用

1. 选择原文和译文语言。在「设置 → 离线语言」按提示下载语音及翻译资源。可用的语言组合取决于设备和系统资源。
2. 点「开始字幕」，选择本机麦克风，再允许麦克风访问。应用内会同时显示原文和译文。
3. 连接耳机并开启「同传」即可听译文。开始同传且耳机为当前输出时，锁屏或切到其他应用后仍可继续。如果在后台断开耳机，返回 HoverCue 后需重新开始。

音频在设备上处理并且从不保存。每次启动时文字历史默认关闭，确认参与者知晓并同意后才可保存。设置里可调整应用语言、字幕外观、朗读音色和术语。应用也可在系统本机 Apple 智能模型可用时提供上下文增强和双语总结。[隐私说明](../docs/privacy.md)

[构建与测试命令](README.md#build-and-test) · [GPL-3.0-only 许可证](../LICENSE) · [反馈问题](https://github.com/WenyuGao1/HoverCue/issues)
