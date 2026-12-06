# Dependencies and asset notices · 依赖与素材说明

| Item | Use and distribution |
| --- | --- |
| Swift and Xcode | Xcode is the build tool. Swift's open-source components use the Apache License 2.0 with the Swift runtime exception. The source tree vendors no compiler, Swift runtime, package, or external SDK. [Swift license](https://www.swift.org/LICENSE.txt) · [Xcode and Apple SDK terms](https://developer.apple.com/support/terms/) |
| Apple system frameworks | The app links to frameworks supplied by macOS, iOS, or iPadOS, including AppKit, SwiftUI, AVFoundation, ScreenCaptureKit, Speech, Translation, Foundation Models, and their dependencies. These are supplied by Apple. The GPLv3 §1 System Libraries provision is relevant to this form of system linking. The project does not redistribute these frameworks or change their terms. [GPLv3 §1](https://www.gnu.org/licenses/gpl-3.0.html#section1) · [Apple terms](https://www.apple.com/legal/sla/) |
| SQLite | The project uses the system `libsqlite3` through the Apple SDKs. Upstream SQLite is dedicated to the public domain. The project vendors no SQLite source or binary. [SQLite copyright](https://www.sqlite.org/copyright.html) |
| Speech, translation, system voices, and Apple Intelligence | HoverCue calls OS APIs. Apple supplies the corresponding resources. No model runtime, checkpoint, weights, tokenizer, or voice asset is distributed in the source tree. Apple assets remain subject to their applicable terms. [Foundation Models](https://developer.apple.com/foundation-models-framework/) |
| Project visuals | The HoverCue AppIcon files are the project's branding assets. The mountain-lake preview is an OpenAI GPT Image output. The bundled original PNG preserves its embedded Content Credentials. README screenshots use the app’s built-in sample captions. [OpenAI output terms](https://openai.com/policies/eu-terms-of-use/) |

The dependency review covers both app projects. Downstream distributors should check the terms and contents of any system components they add to their own binary packages.

本仓库发布 HoverCue 的 macOS 和 iOS/iPadOS 源码与项目素材。Swift 工具链、Apple 系统库、SQLite 系统库和 Apple 的语言资源均由系统或开发工具提供。仓库没有第三方 Swift 软件包、复制进来的模型权重或随包分发的第三方运行时。各组件继续适用自身条款。
