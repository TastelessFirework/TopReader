# TopReader v0.1.1 — 阅读排版与窗口交互优化

公开预览版 · Build 2 · macOS 14 或更高版本 · Apple 芯片 Mac（arm64）

## 本次更新

- **自动隐藏标题栏**会记住上次的选择，重启应用后仍然生效。切换设置只改变当前窗口和之后新建的窗口，其他已打开的窗口保持原样。
- **拖动图片或周围留白**即可移动整个窗口，图片在窗口中的位置保持固定。放大后可用滚轮、触控板或滚动条查看其他区域。
- **Markdown 预览**调整了标题分隔线、中文行距、任务框、引用和代码块。表格随正文宽度伸缩，保留列对齐和隔行底色。切换预览与源文时，各自保留缩放和阅读位置。
- **打开文件失败时**，独立提示窗会列出文件名和原因。长文件名自动换行，错误列表可以滚动，「好」按钮与窗口边缘留有间距。批量打开时，其他可读文件照常打开。

应用继续使用只读沙盒，仅访问用户选定的文件。Markdown 在本地渲染，不自动下载远程图片。

## 下载与更新

从下列两种安装包中任选一种。更新前请先退出正在运行的 TopReader。

- 打开 `TopReader-0.1.1-arm64.dmg`，将 `TopReader.app` 拖入「应用程序」文件夹。
- 或解压 `TopReader-0.1.1-arm64.zip`，将完整的 `TopReader.app` 移入「应用程序」文件夹。

如果已安装旧版，请替换旧应用并重新打开。在「关于 TopReader」中可核对版本 `0.1.1` 和构建号 `2`。

此预览版使用 ad-hoc 签名，未经 Apple 公证。安装包的 SHA-256 校验值见同一发布页的 `SHA256SUMS`。

[中文使用说明](https://github.com/TastelessFirework/TopReader/blob/v0.1.1/README.md) · [English guide](https://github.com/TastelessFirework/TopReader/blob/v0.1.1/README_en.md) · [与 v0.1.0 对比](https://github.com/TastelessFirework/TopReader/compare/v0.1.0...v0.1.1)
