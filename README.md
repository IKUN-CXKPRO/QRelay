# QRelay

> 本项目由GPT-5.6-Sol xHigh全栈开发并全自动调用工具发布，软件可能存在bug过多的问题（

> 请把它当作仍需真实设备验证的工程版本；传输重要文件前先在可信环境中完成双端校验）。

![QRelay 暗色主题动态二维码界面](docs/images/qrelay-dark.png)

QRelay 是一个纯离线的 Flutter 二维码数据传输工具。发送端把文本、文件或受限能力包切成帧并循环显示二维码；接收端用摄像头扫描，在本地乱序去重、重组并校验。传输过程不需要账号、局域网、蓝牙、云服务或互联网。

Flutter 工程同时保留 Android、Web、macOS、Windows 和 Linux 构建目标，iOS 也保留在同一代码库中。移动端和 macOS 是实时扫码的稳定基线；Windows/Linux 原生摄像头扫码受 Flutter 插件能力限制，详见下方矩阵。

项目使用 [Apache License 2.0](LICENSE) 发布，允许商用、修改、分发和闭源再分发；再分发时必须保留许可证、版权与 [`NOTICE`](NOTICE) 中的 QRelay / IKUN-CXKPRO 项目归属。它不依赖应用商店分发，用户可以从源码构建，或侧载可信发布者提供的 APK/桌面安装包；自行修改和重新签名的构建不会因此自动获得信任。

界面字体使用随包分发的 Noto Sans SC，授权见 [`assets/fonts/OFL.txt`](assets/fonts/OFL.txt)。Web 端不依赖 Google Fonts 或系统在线字体回退。

## 核心能力

- 从循环中的任意一帧开始接收，支持乱序帧和重复帧。
- 使用单帧 CRC-32 检测损坏，使用整包 SHA-256 校验最终内容。
- 支持 UTF-8 文本、任意二进制文件和声明式 JSON 能力包。
- 共用一套移动优先的 Material 3 界面，在宽屏上变为双栏工作区。
- 能力包只能描述已编译进应用的白名单功能，不执行 Dart、JavaScript、原生库、Shell 或其他代码。

## 界面

亮色主题使用白底深色二维码；暗色主题使用近黑底与高对比绿色模块。文字、普通文件和能力包共用同一个二维码渲染与协议入口。

![QRelay 亮色主题动态二维码界面](docs/images/qrelay-light.png)

## 下载与自动发布

正式构建从 [GitHub Releases](https://github.com/IKUN-CXKPRO/QRelay/releases) 下载。推送 `v*` 标签会触发 GitHub Actions，在原生宿主上构建 Android、Web、macOS、Windows、Linux 和未签名 iOS 产物，并把校验值与产物上传到对应 Release。

公开 CI 不持有 Android、Apple、Windows 或 Linux 发布者私钥。除非 Release 明确标注并能通过操作系统验证，否则二进制只能视为自动构建产物，不能仅凭 QRTX SHA-256 或仓库来源判断发布者身份。

## 平台策略

| 平台 | 发送二维码 | 摄像头实时接收 | 发布策略 |
| --- | --- | --- | --- |
| Android | 支持 | 支持 | 使用 `mobile_scanner` 内置 ML Kit，禁止首次扫码下载模型 |
| iOS | 支持 | 支持 | 使用 AVFoundation/Apple Vision，声明摄像头用途 |
| macOS | 支持 | 支持 | 原生桌面端的完整基线，开启 Camera entitlement |
| Web | 支持 | 有条件支持 | 当前强制原生 `BarcodeDetector` 以避免 CDN；需安全上下文与支持的浏览器 |
| Windows | 支持 | 原生端暂不承诺 | 当前提供手动帧入口；实时接收优先使用已离线安装的 Web/PWA 版 |
| Linux | 支持 | 原生端暂不承诺 | 当前提供手动帧入口；实时接收优先使用已离线安装的 Web/PWA 版 |

Windows 的 `camera_windows` 目前不提供图像帧流，Linux 现有摄像头包也不足以作为长期稳定的实时扫码基线。`flutter_zxing` 能在桌面端解码图片，但其自身文档同样明确标注桌面端无摄像头支持。因此本项目不会把“能编译”写成“实时扫码已支持”。

## 纯离线约束

“纯离线”指已安装应用的运行和传输不发起网络请求。依赖获取、平台签名和首次安装可以在构建环境中联网。发布版必须满足：

- Android 保持 `mobile_scanner` 的 bundled ML Kit 模式，不设置 `dev.steenbakker.mobile_scanner.useUnbundled=true`。
- Web 当前在启动时强制 `WebBarcodeReader.barcodeDetector`，因此不会触发插件的 CDN 回退；不支持原生 API 的浏览器应明确报不可用。如改回 WASM/JS 后端，必须把全部资源本地打包，不允许 jsDelivr、unpkg 或其他 CDN。
- Web 摄像头必须运行在 HTTPS 或 `localhost` 等浏览器认可的安全上下文；不把直接打开 `file://` 当作可支持的部署方式。
- 不接入遥测、广告、远程配置、云端签名验证或在线更新检查。
- 不从二维码内容自动打开 URL、文件或系统命令。
- Android Release APK 不声明 `INTERNET`、`ACCESS_NETWORK_STATE` 或广泛媒体/外部存储权限；只保留扫码相机权限，以及用户明确选择“交给系统安装”时所需的 APK 侧载权限。Debug/Profile 的 Flutter 调试联网权限不属于发布产物。

## 能力包与“热更新”

QRelay 只允许通过二维码同步受限的声明式 JSON/资源包。它是数据更新，不是代码热更新。详情见 [架构与安全策略](docs/ARCHITECTURE.md)。

APK、MSIX/EXE、DMG/PKG、AppImage/DEB 等应用外壳安装包只能走“普通文件传输 -> 显式风险确认 -> 交给操作系统验签/安装”路径。它们可能包含原生代码，因此绝不能伪装成能力包，QRelay 的 SHA-256 完整性也不能替代平台发布者签名。

当前应用级单次接收上限为 64 MiB / 150000 帧。完整 APK 建议使用 `flutter build apk --split-per-abi` 生成较小的设备架构包；即使低于上限，大型二进制通过屏幕二维码传输仍会耗时很长，日常动态同步应使用小型能力包或后续的签名差分包。

安全 UI 要求是硬约束：

- 应用外壳更新区常驻提示修改版恶意代码风险，并要求依赖操作系统验证安装包签名。
- 有效且受信任的签名才显示为“已验证”。
- 未签名、未知签名者或无法验签的能力包，必须在安装/更新界面显示“未签名或未验证，可能含恶意代码或恶意内容”。
- 用户如果勾选明确的风险确认后继续启用不受信任的包，应用顶层必须常驻风险标识，重启后也不得自动消失。
- 内容哈希不匹配或签名无效视为“已修改”，默认拒绝激活，同时在更新界面保留明确恶意风险警告。

当前应用已实现 `qrelay.capability/1` 的严格字段白名单、未验证安装确认、持久化风险状态和常驻顶层警告。它尚未配置受信任公钥和具体签名验证器，因此当前接收的能力包不会被标记为“已验证”。

不开应用商店不会改变这条安全边界：完整应用升级仍然是普通安装包侧载，不会在 Flutter 进程内加载二维码携带的 Dart、JavaScript、Wasm 或原生代码。

## 开发

本机创建工程时的基线是 Flutter 3.44.5 / Dart 3.12.2。

```bash
flutter pub get
flutter analyze
flutter test
flutter build web --no-web-resources-cdn
```

`--no-web-resources-cdn` 是 Web 离线发布的必选项，因为 Flutter 3.44 默认允许从 Google CDN 加载 CanvasKit。项目使用 Flutter 官方 `file_selector`，避免旧版文件插件带来的 Android Gradle 和 WebAssembly 兼容问题。

在对应的主机系统上运行：

```bash
flutter run -d android
flutter run -d macos
flutter run -d windows
flutter run -d linux
flutter run -d chrome
```

Flutter 桌面端不支持跨操作系统构建：macOS 构建需要 macOS/Xcode，Windows 构建需要 Windows/Visual Studio，Linux 构建需要 Linux 桌面工具链。

## 项目导航

- [`lib/core/transfer_protocol.dart`](lib/core/transfer_protocol.dart)：无 UI 的 QRTX v1 编解码、重组、完整性和能力包信任分类。
- [`lib/features/`](lib/features/)：发送、接收、更新中心和本地能力包存储编排。
- [`lib/ui/`](lib/ui/)：共享主题、响应式工作区、摄像头、二维码预览和进度组件。
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md)：协议、平台、离线发布与能力包安全设计。
- [`AGENTS.md`](AGENTS.md)：本仓库的 AI/贡献者工作约束。
- [`skills/qrx-project/SKILL.md`](skills/qrx-project/SKILL.md)：下一个 Codex 实例的精简项目交接入口。
- [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)：直接依赖、字体和第三方授权说明。
- [`.github/workflows/release.yml`](.github/workflows/release.yml)：全平台自动构建与 Release 发布。

二维码传输是可见广播，默认提供完整性而不提供保密性。不要在附近摄像头可见时传输未加密的敏感数据。
