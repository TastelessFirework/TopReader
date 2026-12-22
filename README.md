# TopReader

**中文** | [English](README_en.md)

<img src="TopReader/Resources/AppIcon.png" alt="TopReader 应用图标" width="96">

**轻量、纯本地的 macOS 置顶文件阅读器。**  
选一份参考图、PDF、笔记或纯文本，以极简置顶浮窗固定在工作窗口上方，随时对照查阅，不打断手头任务。

[公开预览版 v0.1.1](https://github.com/TastelessFirework/TopReader/releases/tag/v0.1.1) · `macOS 14+` · `Apple Silicon (arm64)` · `App Sandbox` · `MIT`

> [v0.1.1 更新说明](RELEASE_NOTES_v0.1.1.md) · 新窗口会记住上次的标题栏设置。现在可以拖动图片移动整个窗口，Markdown 排版和文件打开失败提示也有改进。

> 当前源码已加入图片阅读器增强功能，包括 Ctrl + 滚轮缩放、四边裁切式调整窗口尺寸及悬停滚动条。上述功能已通过本地实机验收，可通过源码构建体验。

---

## 核心功能

- **多入口与顶部拖拽悬浮框**：支持 Dock、系统菜单栏与右上角状态栏图钉菜单打开文件；在 Finder 或桌面拖动受支持文件时，菜单栏下方自动浮现毛玻璃投放框，松手即可单份或批量置顶打开（可在菜单随时开关）。
- **独立多窗对照**：可同时打开多份参考材料，各浮窗独立维护缩放比例、滚动位置、置顶状态、跨 Space 跟随与透明度（`30%–100%`）；重复打开同一文件时自动前置已有浮窗。
- 在「视图」菜单或「窗口选项」中切换**自动隐藏标题栏**，只改变当前窗口。新窗口沿用上一次选择，重启后仍会记住。开启后，鼠标移到窗口顶部即可显示标题栏。
- **批量打开文件**时，可读的文件会照常打开。独立提示窗会列出打不开的文件及原因，长文件名自动换行，列表较长时可滚动查看。点击「好」、按回车或按 Esc 即可关闭提示。
- **手动重载**：打开时读取文件快照；原文件在外部修改保存后，可手动「重新加载」刷新内容并尽量保留阅读位置。关闭所有浮窗后应用继续待命。

### 支持的文件格式

| 格式 | 扩展名 | 阅读体验 |
| --- | --- | --- |
| **图片** | `.png`、`.jpg`、`.jpeg`、`.heic` | 大图初始等比适应窗口，小图以 `100%` 居中。支持 Ctrl + 滚轮向上放大、向下缩小（以鼠标位置为中心）、捏合和菜单缩放、双击切换原始尺寸。拖动窗口任意边缘调整尺寸时，图片保持当前尺寸和屏幕位置。扩大窗口且宽高均超过图片显示尺寸时自动等比放大。拖动图片或留白可移动窗口，普通滚动查看图片。鼠标悬停时显示可用的横向和竖向滚动条，移出阅读区域后隐藏。支持 EXIF 方向校正与透明图棋盘格底纹 |
| **PDF** | `.pdf` | 原生 PDFKit，适应宽度、连续滚动、翻页、缩放、文本复制、目录跳转与外部链接打开；加密 PDF 友好提示 |
| **纯文本** | `.txt` | 原生只读视图，自动换行、浅/深色自适应、字号缩放与页内查找；自动识别 UTF-8（含 BOM）、UTF-16、GB18030 等常见编码，自动拒绝二进制文件 |
| **Markdown** | `.md`、`.markdown` | 离线预览随窗口宽度调整留白，宽屏居中显示。支持分级标题、列表、任务框、嵌套引用、带隔行底色的 GFM 表格、代码块和常见基础标签。支持页内跳转，预览与源文分别保留缩放和阅读位置 |

> 顶部拖拽悬浮框在 macOS 15.4+ 上支持弹出前格式预判：单独拖动文件夹、压缩包或代码文件时不弹出打扰；macOS 14.0–15.3 自动回退为松手后校验。

## 下载与安装

前往 **[GitHub Releases](https://github.com/TastelessFirework/TopReader/releases)** 下载最新预览版（含 `DMG`、`ZIP` 及 `SHA256SUMS` 校验文件）：

- **DMG**：打开镜像后，将 `TopReader.app` 拖入 `Applications`。
- **ZIP**：解压后，将完整的 `TopReader.app` 放入 `/Applications` 或 `~/Applications`。

> [!NOTE]
> **关于未公证与权限**
> - 预览版使用 ad-hoc 签名，未经过 Apple 公证。首次打开若被 macOS 阻止，请前往 **系统设置 → 隐私与安全性** 点击 **仍要打开** 并确认（详情见 [Apple 官方说明](https://support.apple.com/zh-cn/102445)）。
> - TopReader **不会**请求网络、屏幕录制、辅助功能或后台文件目录授权，下载即可直接按需选文件使用。

## 隐私与安全边界

TopReader 全程离线运行，无账号、无广告、无 Telemetry、无自动更新服务。

| 权限 / 能力 | 状态与说明 |
| --- | --- |
| App Sandbox | 开启（`com.apple.security.app-sandbox`） |
| 文件读取 | 仅限用户主动选定文件的只读访问（`com.apple.security.files.user-selected.read-only`），关闭窗口即释放 |
| 网络访问 | 未申请网络权限；Markdown 预览默认离线渲染，不自动拉取远程图片或脚本 |
| 屏幕录制 / 辅助功能 / 书签持久化 | 均未申请 |

## 更新与卸载

- **更新**：退出 TopReader，替换为新版 `TopReader.app` 后重新打开即可。
- **卸载**：退出应用并将 `TopReader.app` 移至废纸篓；应用仅在用户偏好中保存轻量开关状态，无本地数据库或缓存文件残留。

## 从源码构建

环境要求：Apple Command Line Tools 或 Xcode，**Swift 6+**（仅依赖 `swiftlang/swift-markdown` `0.7.3`，用于离线解析 Markdown）。

```bash
make test      # 运行 TopReaderCore 全部单元测试
make app       # Release 构建，生成 ad-hoc 签名的 build/TopReader.app
make smoke     # 检查文档加载、图片缩放、Markdown 原生排版与异常处理
make install   # 构建并安装到 ~/Applications（可用 INSTALL_DIR 覆盖）
make package   # 生成 arm64 DMG、ZIP 与 SHA256SUMS 至 dist/
```

安装后可直接启动：

```bash
open ~/Applications/TopReader.app
```

<details>
<summary>更多构建说明与项目结构</summary>

- **Xcode 运行**：直接打开 `TopReader.xcodeproj`，选择 `TopReader` scheme 运行。
- **首次构建说明**：首次构建时 SwiftPM 会拉取锁定的 `swift-markdown` 依赖；应用运行时 Markdown 渲染完全离线。
- **架构限制**：`make app` 默认按主机原生架构编译；`make package` 发布打包要求 `arm64`，暂不提供 Intel 或 Universal 构建。

| 路径 | 职责 |
| --- | --- |
| `Packages/TopReaderCore` | 独立核心逻辑包（格式识别、编码回退、离线 Markdown HTML 渲染、窗口布局计算与单元测试） |
| `TopReader/App` | 应用入口、系统菜单、状态栏图钉菜单、文件打开协调与全局拖拽监听 |
| `TopReader/Window` | `NSPanel` 置顶浮窗壳、极简标题栏、多窗管理与菜单栏下方拖拽悬浮框 |
| `TopReader/Session` | 沙盒只读文件会话、异步加载与重载快照管理 |
| `TopReader/Readers` | 图片、PDF、TXT、Markdown 四类原生 AppKit 阅读器 |
| `TopReader/Resources` | 应用图标、`Info.plist` 与 App Sandbox entitlements |
| `Scripts/` | 本地构建、冒烟校验与发布打包脚本 |

</details>

## 许可证

基于 [MIT License](LICENSE) 开源，`Copyright (c) 2026 Eric`。应用包内附带许可证副本。
