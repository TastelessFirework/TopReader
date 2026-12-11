# TopReader v0.1.0 — 首个公开预览版

`v0.1.0` 为首个公开预览版，使用 ad-hoc 签名，未经过 Apple 公证。项目采用 MIT 许可证，版权署名为 `Eric`。

TopReader 是一款轻量、纯本地的 macOS 置顶文件阅读器，支持将图片、PDF、纯文本与 Markdown 文件以极简置顶浮窗固定在工作窗口上方对照查阅。

## 本版功能

- **多入口打开与顶部拖拽悬浮框**：提供 Dock、顶部系统菜单与右上角状态栏图钉入口；在 Finder 或桌面拖动受支持文件时，菜单栏下方自动浮现毛玻璃投放框，支持单文件与批量拖入（可在菜单关闭）；macOS 15.4+ 支持弹出前格式预判，拖动文件夹、压缩包或代码文件时不弹出打扰。
- **独立多窗与无扰阅读**：支持同时打开多份文档，每窗独立维护缩放、滚动位置、置顶开关、跨 Space 跟随（含全屏应用上方显示）、透明度（`30%–100%`）以及按单窗开启的「自动隐藏标题栏」；同一文件重复打开时直接前置已有浮窗。
- **四类原生离线阅读器**：
  - **图片（PNG / JPEG / HEIC）**：等比适应窗口 / `100%` 居中、捏合与菜单缩放、拖拽平移、双击切换原始尺寸、EXIF 方向校正与透明图棋盘格底纹。
  - **PDF**：基于原生 PDFKit，适应宽度、连续滚动、翻页、缩放、文本复制、内部目录跳转与外部链接打开；加密 PDF 友好提示。
  - **TXT**：原生只读文本视图，自动换行、浅/深色自适应、字号缩放、页内查找，支持 UTF-8 / UTF-16 / GB18030 自动识别并过滤二进制文件。
  - **Markdown（`.md` / `.markdown`）**：全程离线渲染常用语法、GFM 表格与代码块，支持页内锚点跳转与一键切换「源文视图」。
- **最小权限与只读沙盒**：开启 App Sandbox，仅申请 `com.apple.security.files.user-selected.read-only`，关闭窗口即释放访问权限；无网络、屏幕录制、辅助功能或持久化书签权限。

## 安装说明

`v0.1.0` 支持 **macOS 14+、Apple Silicon（M 系列 Mac / `arm64`）**，暂不提供 Intel 或 Universal 构建。

- **DMG**：打开镜像后，将 `TopReader.app` 拖入 `Applications`。
- **ZIP**：解压后将完整的 `TopReader.app` 移至 `/Applications` 或 `~/Applications`。

> [!NOTE]
> 当前预览包使用 ad-hoc 签名，未经过 Apple 公证。首次打开如遇 Gatekeeper 提示，请前往 **系统设置 → 隐私与安全性** 点击 **仍要打开** 并确认（参考 [Apple 官方说明](https://support.apple.com/zh-cn/102445)）。

## 发行文件

- `TopReader-0.1.0-arm64.dmg`：磁盘映像，内含 `TopReader.app` 与 `Applications` 快捷方式。
- `TopReader-0.1.0-arm64.zip`：可直接解压运行的压缩包。
- `SHA256SUMS`：DMG 与 ZIP 的 SHA-256 校验值。

更多使用与源码构建说明见 [README](https://github.com/TastelessFirework/TopReader/blob/v0.1.0/README.md)（[English](https://github.com/TastelessFirework/TopReader/blob/v0.1.0/README_en.md)）。
