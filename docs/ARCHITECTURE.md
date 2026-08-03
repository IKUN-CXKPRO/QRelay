# QRelay 架构

本文档定义 QRelay 的已实现 QRTX v1 协议、平台边界、纯离线发布条件，以及桌面端通过二维码同步能力包时必须遵守的安全模型。

## 目标和非目标

目标：

- 一个 Flutter 代码库构建 Android、Web、macOS、Windows 和 Linux，并保留 iOS。
- 使用 Apache License 2.0 开源并支持直接侧载，不依赖应用商店、账号或在线更新服务；商业或闭源衍生分发必须保留 `LICENSE`、修改声明以及 `NOTICE` 中的 QRelay/IKUN-CXKPRO 归属。
- 已安装端到端全离线，仅通过显示器和摄像头传输。
- 丢帧、重复帧和乱序帧下可恢复，损坏数据不会被当成完整文件。
- 移动优先地完善实时扫描，桌面端在插件现实支持的范围内逐步增强。
- 只允许数据型能力更新，禁止任意代码热更新。

非目标：

- 不提供默认保密性。二维码对周围摄像头可见。
- 不以服务器、WebSocket、WebRTC、局域网或用户账号作为隐形传输通道。
- 不把 Windows/Linux 上“能打开应用”等同于“原生摄像头实时扫码可用”。
- 不使用能力包替换 Flutter 代码、插件、原生库或应用签名。

## 系统形状

```mermaid
flowchart LR
  A["Text, file, or capability JSON"] --> B["QRTX v1 encoder"]
  B --> C["Ordered frame carousel"]
  C --> D["QR renderer"]
  D -. "visible light" .-> E["Camera / local image source"]
  E --> F["Barcode decoder"]
  F --> G["QRTX parser and one-session receiver"]
  G --> H["CRC, length, and SHA-256 verification"]
  H --> I{"Payload kind"}
  I -->|"text / file"| J["Explicit preview or save"]
  I -->|"capability"| K["Schema, policy, and signature gate"]
  K --> L["Atomic activation or rejection"]
```

代码边界：

- `lib/core/transfer_protocol.dart` 是不依赖 Flutter UI 的协议核心。它负责编码、解析、去重、重组、完整性校验和能力包传输层信任分类。
- `lib/ui/` 是纯展示层组件，包含主题、模式切换、摄像头面板、二维码预览、进度和响应式布局。
- `lib/features/send/` 和 `lib/features/receive/` 负责文件选择、帧轮播、平台扫描门禁、手动帧入口、进度和完成后动作。
- `lib/features/updates/` 负责 `qrelay.capability/1` 白名单 schema、本地持久化、更新中心和安全警告。
- 应用编排层负责文件选择、帧轮播计时器、相机生命周期、保存路径和能力包激活。不要把平台 API 塞进协议层。
- 将摄像头/图片解码适配成产生已解码 `String` 的 frame source。协议层不应了解 `mobile_scanner`、`CameraImage` 或文件选择器。

## QRTX v1 线上协议

实现位于 `lib/core/transfer_protocol.dart`。每个二维码是一行 ASCII 文本，由 16 个 `|` 分隔字段组成：

| 序号 | 字段 | 约束 |
| --- | --- | --- |
| 0 | magic | 固定为 `QRTX` |
| 1 | version | 十进制 `1` |
| 2 | transferId | 8..64 个 URL-safe Base64 字符 |
| 3 | index | 从 0 开始的标准十进制序号 |
| 4 | totalFrames | 1..1,000,000 |
| 5 | payloadKind | `text`、`file` 或 `capability` |
| 6 | byteLength | 整包原始字节数 |
| 7 | sha256 | 整包 64 位十六进制 SHA-256 |
| 8 | crc32 | 当前 chunk 的 8 位 IEEE CRC-32 |
| 9 | fileName | UTF-8 后的无 padding Base64url，仅文件使用 |
| 10 | mimeType | UTF-8 后的无 padding Base64url |
| 11 | capabilityManifest | UTF-8 后的无 padding Base64url |
| 12 | capabilityVersion | UTF-8 后的无 padding Base64url |
| 13 | capabilityHash | 能力 JSON 原始字节的 SHA-256 |
| 14 | signature | 无 padding Base64url 签名字节，可为空 |
| 15 | payload | 当前 chunk 的无 padding Base64url |

空的可选字段仍保留分隔位。所有 Base64 都必须是 URL-safe 字母表且不带 `=` padding，十进制整数不允许前导零。字段顺序或含义如果改变，必须升级协议版本，不能在 v1 中静默更改。

默认 raw chunk 大小为 700 bytes。它经过 Base64url 和元数据扩展后仍保持在较容易扫描的二维码密度。调大 chunk 必须通过真机、低亮度、远距离和低端摄像头测试，不只看理论容量。

### 发送方流程

1. 读取用户明确选择的文本或文件，不自动扫描其他路径。
2. 计算整包 SHA-256，根据内容和元数据派生稳定 `transferId`。
3. 分块，为每块计算 CRC-32，并把完整元数据重复到每帧。
4. 以稳定节拍循环显示 `0..n-1`。协议不需要接收端回传确认。
5. 让用户手动停止；发送端不能从单向光学通道推断对方已完成。

轮播顺序不属于 wire format。将来可增加旋转起点、节拍抖动或 FEC，但不得破坏单帧解析。

### 接收方流程

`TransferReceiver` 一次只收集一个 session：

1. 第一帧建立 transfer metadata 模板。
2. 后续帧必须在 transfer ID、版本、总帧数、字节数、整包 hash 和 metadata 上完全一致。
3. 帧可乱序到达。相同序号和相同内容的重复帧是幂等的；相同序号不同内容必须报错。
4. 齐帧后按 index 重组，先校验声明长度，再校验整包 SHA-256。
5. 文本或文件进入预览/保存流程；能力包额外进入信任和 schema 门禁。

摄像头、手工输入和图片导入都是不受信任输入。在调用协议解析前限制扫描字符串长度，在建立 receiver 前检查应用级最大总字节数和最大帧数。协议的 1,000,000 帧上限是防御性最终上限，不是建议产品配额。

## 完整性、身份和保密性

- CRC-32 只用于快速发现单帧传输损坏，不是安全校验。
- 整包 SHA-256 能发现重组后内容变化，但不能证明发送者身份。
- 只有受信任密钥验证成功的能力包才具有来源身份。
- v1 不加密。如果增加保密性，必须使用带认证的加密容器并升级协议，不要自创密码算法。

## 平台和依赖决策

以 2026-08-04 查验的包元数据和发布包 README 为基线：

| 依赖 | 决策 | 原因 |
| --- | --- | --- |
| `qr_flutter` 4.1.0 | 保留 | 纯 Dart/Flutter 渲染，Android、Web 和桌面端一致，运行时无网络 |
| `mobile_scanner` 7.4.0 | 主扫码路径 | 明确支持 Android、iOS、macOS、Web；明确不支持 Windows/Linux |
| `crypto` 3.0.7 | 保留 | QRTX 整包 SHA-256，纯本地 |
| `file_selector` 1.1.0 | 保留 | Flutter 官方跨平台文件选择接口；替代不兼容 AGP 9 且使用 `dart:html` 的旧 `file_picker` |
| `path_provider` 2.1.6 | 保留 | Android/iOS 无保存对话框时写入应用本地目录，不需要广泛存储权限 |
| `open_filex` 4.7.0 | 仅 APK 交接 | Android 上把用户明确保存的 APK 交给系统安装器；合并进来的媒体/存储权限必须从 Release 清单移除 |
| Noto Sans SC variable | 本地字体 | 以 SIL OFL 随包分发，避免 CanvasKit 为中文回退到 `fonts.gstatic.com` |
| `zxing2` 0.2.4 + `image` | 备选 | 纯 Dart 且仅解码 QR，适合 Windows/Linux 本地图片导入兜底，不解决摄像头帧获取 |
| `camera_windows` 0.2.6+4 | 不作为实时扫码基线 | 发布包 README 明确说 image streaming 未实现 |
| `camera_linux` 0.0.8 | 不作为稳定基线 | 不是 federated `camera` 实现，文档聚焦单张捕获，维护和帧流能力不足 |
| `flutter_zxing` 2.3.0 | 不用于实时桌面摄像头 | FFI 解码支持 macOS/Linux/Windows，但官方 README 明确标注桌面端无 Camera、Web 不支持 |
| `cryptography` | 实现签名验证时再引入 | 建议 Ed25519；在锁定版本前必须做各平台离线和构建验证 |

实时扫码矩阵：

| 平台 | 主路径 | 离线条件 | 发布级别 |
| --- | --- | --- | --- |
| Android | `mobile_scanner` / CameraX + bundled ML Kit | 不启用 unbundled ML Kit | 完整 |
| iOS | `mobile_scanner` / AVFoundation + Apple Vision | 摄像头权限说明 | 完整，但需单独 CI/真机验证 |
| macOS | `mobile_scanner` / AVFoundation + Apple Vision | Info.plist 和 sandbox camera entitlement | 完整，需真机验证 |
| Web | `mobile_scanner` / native BarcodeDetector 或本地 ZXing WASM | secure context，不得访问 CDN | 有条件完整 |
| Windows native | 无可承诺的长期帧流适配器 | 当前使用手动帧入口；实时扫码用离线 Web/PWA | 发送完整，原生实时接收延后 |
| Linux native | 无可承诺的长期帧流适配器 | 当前使用手动帧入口；实时扫码用离线 Web/PWA | 发送完整，原生实时接收延后 |

### Web 的纯离线门禁

`mobile_scanner` Web 默认可在原生 `BarcodeDetector` 不可用时从 jsDelivr 加载 `zxing-wasm`，legacy 路径可从 unpkg 加载 ZXing-js。这不符合本项目的运行时离线定义。Web 发布前必须二选一：

1. 强制使用经过支持检测的原生 `BarcodeDetector`，对不支持的浏览器明确显示不可用。
2. 把解码 JS/WASM 和相关 worker 全部置于 Flutter Web 本地资源，通过插件公开 API 配置本地 URL，并在断网的新建浏览器 profile 中验证。

当前 `lib/main.dart` 明确选择第 1 条，设置 `WebBarcodeReader.barcodeDetector`。这保证不回退到 CDN，但也意味着 Firefox 等缺少原生 API 的浏览器不在当前支持范围。

Flutter 3.44 的 `flutter build web` 默认启用 Web resources CDN，即使产物目录存在 CanvasKit 文件，启动器也可能选择 `gstatic.com/flutter-canvaskit`。离线发布必须使用：

```bash
flutter build web --no-web-resources-cdn
```

经验证的产物应在 `flutter_bootstrap.js` 的 build config 中包含 `"useLocalCanvasKit":true`。`web/index.html` 已把脚本和静态资源收紧为同源，`connect-src` 不允许外部来源；其中 `blob:` 只用于 `file_selector_web` 读取用户刚选中的本地 object URL，不会产生网络传输。由于 Flutter 和 `mobile_scanner` 库代码仍可把 gstatic/jsDelivr/unpkg 字面量编入 JS，单纯搜索到 URL 不等于发起了请求；仍必须以 CSP、强制后端和断网 Network trace 三者一起验证。如果发布策略连未达的外部 URL 字面量也禁止，需要审核并裁剪/分叉相关 Web 实现。

CanvasKit 在没有应用字体时会尝试从 `fonts.gstatic.com` 获取 Noto 中文回退字体，Flutter Web 引擎启动时也会探测 Roboto；CSP 阻止后可能造成文字不可见或留下失败请求。项目因此把 Noto Sans SC 可变字体声明为 `QRelaySans` 和本地 `Roboto` 回退别名并随应用打包；发布验收必须同时检查中文截图和控制台，不能只确认 CanvasKit 本地化。

Flutter 3.44 仍会生成 service worker，但构建产物已提示该默认机制将被移除。把 Web/PWA 当作 Windows/Linux 离线扫码兜底时，发布流程需要长期自己维护可验证的预缓存/service worker 或本地安全静态服务容器，不能永久依赖 Flutter 生成默认值。

只有 service worker 缓存还不够；第一次启动时引用过 CDN 的资源仍然违反约束。摄像头还需要 HTTPS 或 `localhost` 安全上下文。

## 应用外壳安装包边界

本项目不计划通过应用商店分发，默认发布方式是源码构建或直接侧载可信发布者提供的安装包。Apache License 2.0 允许修改、商业使用和闭源衍生分发，但再分发必须遵守许可证、标注修改，并按 `NOTICE` 保留 QRelay/IKUN-CXKPRO 归属；“代码可见”“本地构建”或“QRTX hash 一致”都不等于发布者身份可信。

APK、MSIX/EXE、DMG/PKG、AppImage/DEB 等应用安装包可以作为普通二进制文件传输，但绝不属于能力包。它们本质上可能包含任意原生代码，必须遵守：

- QRTX CRC/SHA 只证明接收 bytes 和发送画面一致，不证明发布者身份或软件安全。
- 接收界面必须明确警告未验证/修改版可能含恶意代码，并只在用户显式操作后交给操作系统。
- 更新中心的应用外壳区域常驻同类警告并标记“需系统验签”，不能因为项目开源或当前版本可运行就显示为可信发布通道。
- 使用 Android package verifier、Windows Authenticode/MSIX、Apple code signing/notarization 或 Linux 发行包签名等平台信任链。不绕过系统签名、quarantine 或安装确认。
- 当前接收 UI 对 `.apk` 已有风险提示和显式“交给系统安装”动作。在宣称桌面安装包更新完整前，必须为各平台扩展文件类型识别、风险 UI 和签名验证测试。

## 声明式能力包

### 定义

能力包是 UTF-8 JSON object，MIME 为 `application/vnd.qrelay.capability+json`。它只能引用应用二进制中预先实现的白名单能力。当前 `qrelay.capability/1` 只允许快捷文本 `quickMessages` 和本地公告 `notice`；主题、翻译、传输 profile 或其他类型必须通过新 schema 明确定义后才能增加。

不允许：

- Dart/JavaScript/Wasm bytecode、原生动态库、Shell、PowerShell、批处理、可执行文件或可执行权限。
- `eval`、动态表达式、反射调用、模板中的任意运算或根据字符串实例化类。
- `http:`、`https:`、`file:` 或任何远程/绝对 URI，也不允许 `..` 路径穿越。
- 自动打开文件、浏览器、外部应用或操作系统设置。

v1 建议把小型资源作为受限 Base64url 字段嵌入 JSON，并在 manifest 中列出每个资源的 MIME、字节数和 SHA-256。不要在 v1 中把 ZIP 或其他可展开容器伪装成 JSON。如果未来引入容器，必须另定版本并加入文件数、解压总量、压缩比、路径穿越、symlink 和文件类型检查。

### 层次职责

QRTX 核心已经做到：

- 只编码 `Map<String, Object?>`，接收后只返回不可变 JSON map，不执行内容。
- 校验传输层整包 SHA-256 和 capability metadata 的声明 hash。
- 将能力包分类为 `trusted`、`untrusted` 或 `modified`，并产生结构化 warning。
- 通过注入 `CapabilitySignatureVerifier` 把密钥库和算法保留给应用/平台层。

应用层已实现：

- `qrelay.capability/1` 根字段白名单，以及 `content.quickMessages`/`content.notice` 白名单和长度/数量上限。
- 拒绝未知字段，拒绝 `modified` 包，并要求用户勾选风险确认后才可安装 `untrusted` 包。
- 持久化单个活动包的信任状态，在更新页和应用顶层显示恶意风险警告。

应用层仍然必须完成：

- 在现有字段限制上增加整包字节配额、递归深度和将来资源数/总字节数限制。
- 增加最低/最高应用版本检查，防止旧应用错误解释新 schema。
- 使用编译进应用的受信任公钥做本地验签。
- 用显式预览、用户确认、分阶段写入、原子激活和上一版回滚完成安装。

当前 `ReceiveScreen` 创建的 `TransferReceiver` 没有注入签名 verifier，发送界面也不产生签名。所以目前任何能力包都不会成为 `trusted`；界面不得因为包自报 publisher 就显示“官方签名”。

### 签名规范

v1 的 `CapabilityVerificationContext.signedMessage` 是以固定键顺序、无额外空白编码的 UTF-8 JSON：

```json
{"manifest":"<manifest>","version":"<version>","hash":"<64-char-lowercase-sha256>"}
```

这不是对能力 JSON 本身做通用 canonicalization；`hash` 已覆盖传输的原始 JSON bytes。跨语言签名工具必须复制上述精确编码。建议验证器使用 Ed25519，并在消息前增加协议域隔离的需求必须通过新协议版本实现，不能单方修改 v1 签名字节。

签名是可选字段，但信任结果不可选：

| 状态 | 条件 | 默认动作 |
| --- | --- | --- |
| `trusted` | 内容 hash 正确，签名有效，签名者在本地信任库 | 仍需 schema 检查和更新预览，可允许激活 |
| `untrusted` | 未签名、无 verifier、验签失败无结果，或签名者未受信任 | 只能在用户明确勾选风险确认后激活；激活后常驻警告 |
| `modified` | 非 JSON object、capability hash 不匹配或签名无效 | 拒绝激活；保留审计信息和明确恶意风险警告 |

有效签名不替代 capability sandbox。受信任发布者也只能使用白名单 schema。

### 安装和状态 UI

安装管线必须按以下顺序，不得在验证前解释内容：

1. 完成 QRTX 重组和整包 SHA-256。
2. 解析有严格大小限制的 JSON object。
3. 验证 manifest、capability schema、应用版本和嵌入资源 hash。
4. 本地验证签名并计算 trust state。
5. 在更新页展示包 ID、版本、发布者/密钥指纹、权限化能力变化、hash 和信任状态。
6. 只在许可状态下由用户明确激活，先写 staging，再原子切换 active pointer。
7. 保留上一个通过验证的版本用于回滚。

对任何 `untrusted` 包，更新界面和激活后的应用顶层都必须显示类似下列、语义不可弱化的文案：

> 未签名或未验证，可能含恶意代码或恶意内容。

顶层警告在该包仍活动时常驻、不能通过关闭一次永久隐藏、应用重启后仍显示，并提供进入详情或停用包的路径。`modified` 包显示同等或更强警告，但默认不提供激活按钮。

## 文件和内存安全

- 普通接收文件完成校验前只存 staging，不自动打开，不依赖传入 MIME 决定执行。
- 清理文件名，只取 basename，拒绝绝对路径、设备名、路径分隔符和穿越片段。
- 在 UI 层设置明确的最大接收大小和帧数，超限在创建大量内存对象前拒绝。
- 当前 receiver 在内存中保存 chunks，大文件支持应改为经校验的临时存储，不应直接抬高内存配额。
- 对普通文件也把二维码内容视为恶意输入；完整性正确不代表文件安全。

## 测试和发布门禁

每次协议修改至少运行：

```bash
flutter analyze
flutter test
```

`test/transfer_protocol_test.dart` 应持续覆盖：Unicode 文本，0..255 二进制数据，空文件，乱序/重复/冲突帧，CRC 损坏，整包 hash 损坏，元数据冲突，未知协议版本，非 canonical Base64url，以及 trusted/untrusted/modified 能力包。

发布前还必须做平台验证：

- Android 真机在飞行模式首次进入扫码页仍可用。
- 用 `aapt dump permissions` 检查最终 Android Release APK：不得包含 `INTERNET`、`ACCESS_NETWORK_STATE`、`READ/WRITE_EXTERNAL_STORAGE` 或 `READ_MEDIA_*`；只保留相机、明确的 APK 安装交接和 Android 内部签名级权限。Debug/Profile 可保留 Flutter 热重载所需的开发权限。
- macOS 新安装、拒绝权限、再次授权、外接摄像头和重启流程都可预期。
- Web 在断网、空缓存/新 profile 的可支持安装形态下扫码，DevTools Network 没有任何外网请求。
- Windows 和 Linux 原生构建不得因 unsupported scanner 初始化崩溃，UI 应显示真实能力和替代路径。
- 发送屏与接收摄像头以多种屏幕密度、距离、亮度、视角和刷新频率做端到端实测。
- 未签名能力包的更新页警告和激活后常驻警告都有 widget/integration 测试；修改包无法激活。

## 已知延后项

- Windows/Linux 原生实时摄像头接收需要独立的原型、真机性能数据和长期维护主体。在此之前不把试验包纳入稳定协议层。
- Web 当前以原生 `BarcodeDetector` 保持离线。要扩展到 Firefox 等浏览器，必须先把解码 JS/WASM/worker 资源完整本地打包并做断网验证。
- Flutter 默认 Web service worker 已进入废弃路径；用于桌面兜底的 PWA 需要发布方自有的离线缓存策略。
- 现有 schema 与常驻风险 UI 已落地；Ed25519 信任库、资源 manifest、原子 staging/激活和上一版回滚仍属于延后安全功能。
- 大文件吞吐、断点持久化和前向纠错需要使用真实摄像头数据驱动，不在 v1 中过早复杂化 wire format。
