# Architecture · 技术架构

## Mac

```mermaid
flowchart LR
    S["App or system audio<br/>应用或系统音频"] --> C["ScreenCaptureKit audio"]
    M["Selected microphone<br/>所选麦克风"] --> A["Apple audio input"]
    C --> B["Bounded audio pipeline<br/>有界音频流"]
    A --> B
    B --> R["On-device speech recognition<br/>本机语音识别"]
    R --> P["Partial captions<br/>临时原文"]
    R --> T["Stable segments and ordered translation<br/>稳定句子与有序翻译"]
    P --> O["Floating captions<br/>悬浮字幕"]
    T --> O
    T --> V["Optional spoken translation<br/>可选译文朗读"]
    T --> H["Opt-in local text history<br/>手动开启的本地文字历史"]
```

| Area | Source | Responsibility |
| --- | --- | --- |
| Input and permissions | [Audio](../LocalDualCaption/Audio/), [AppModel](../LocalDualCaption/App/AppModel.swift) | Captures only the selected audio source. The ScreenCaptureKit stream registers audio output only. The microphone uses a separate Apple input path. |
| Speech and session lifetime | [Speech](../LocalDualCaption/Speech/), [Pipeline](../LocalDualCaption/Pipeline/) | Converts audio to partial and stable text using local Speech APIs. Bounded queues and session generations prevent a stopped session from updating current captions. |
| Translation and terminology | [Translation](../LocalDualCaption/Translation/) | Preserves stable segment order, applies terminology rules, and uses system translation. Contextual enhancement uses the on-device Apple model where supported and falls back to local system translation when necessary. |
| Presentation | [Overlay](../LocalDualCaption/Overlay/), [UI](../LocalDualCaption/UI/) | Displays current bilingual captions, offers settings and permissions, and drives optional system-voice playback. |
| Local text | [History](../LocalDualCaption/History/), [Privacy](privacy.md) | Stores only consented stable text in the app container, applies storage and queue limits, and optionally generates on-device summaries. TXT export requires a user-selected destination. |

## Build boundaries · 构建边界

The Xcode project uses the macOS SDK and has no Swift package resolution step. macOS manages downloadable speech and translation assets. Apple Intelligence availability depends on the Mac and its system configuration. Local settings and optional histories belong to the user's app container. The source tree contains no sample databases or real recordings.

Xcode 工程直接使用 macOS SDK，无需解析 Swift 软件包。语音和翻译资源的下载由 macOS 管理，Apple 智能功能取决于硬件和系统配置。设置与可选历史保存在用户的应用容器中，源码不包含示例数据库或真实录音。

The app bundles its preview landscape as `OverlayPreviewLandscape.png` in the Xcode asset catalog. See the [asset provenance note](../THIRD_PARTY_NOTICES.md).

## iPhone and iPad · 移动端

The [mobile app](../HoverCue-iPhone/README.md) uses an independent SwiftUI target. [MobileAudio](../HoverCue-iPhone/App/MobileAudio.swift) connects the device microphone and headphone output, [MobileModel](../HoverCue-iPhone/App/MobileModel.swift) manages the session, and [Core](../HoverCue-iPhone/App/Core/) handles bounded streaming, on-device translation, and optional local text history. The operating system provides speech resources, translation resources, and voices.

[移动版](../HoverCue-iPhone/README.zh-CN.md)使用独立的 SwiftUI 工程，通过本机麦克风收音，在应用内显示双语字幕，并可通过耳机朗读译文。语音、翻译资源和朗读音色由系统提供。
