# TopReader v0.1.2 — 图片阅读器交互增强

公开预览版 · Build 3 · macOS 14 或更高版本 · Apple 芯片 Mac（arm64）

## 本次更新

- **Ctrl + 鼠标滚轮缩放**：滚轮向上放大、向下缩小，以鼠标指针为中心查看图片局部。仍支持触控板捏合、菜单缩放和双击切换原始尺寸。
- **四边裁切式调整窗口**：拖动窗口任意边缘时，图片保持当前尺寸和屏幕位置，超出窗口的内容可通过滚动查看。
- **自适应放大**：扩大窗口且内容区宽、高均超过图片当前显示尺寸时自动等比放大。再次缩小窗口时保留放大后的尺寸。
- **悬停滚动条**：鼠标停留在阅读区域时，持续显示可用的横向和竖向滚动条。移出后自动隐藏，显隐时图片位置与尺寸保持稳定。

上述交互均已通过本地实机验收及自动化回归检查。应用继续使用只读沙盒，仅访问用户选定的文件。

## 下载与更新

更新前请先退出正在运行的 TopReader，从以下两种安装包中任选一种。

- 打开 `TopReader-0.1.2-arm64.dmg`，将 `TopReader.app` 拖入「应用程序」文件夹。
- 或解压 `TopReader-0.1.2-arm64.zip`，将完整的 `TopReader.app` 移入「应用程序」文件夹。

安装后可在「关于 TopReader」中核对版本 `0.1.2` 和构建号 `3`。

此预览版使用 ad-hoc 签名，未经 Apple 公证。安装包的 SHA-256 校验值见同一发布页的 `SHA256SUMS`。

[中文使用说明](https://github.com/TastelessFirework/TopReader/blob/v0.1.2/README.md) · [English guide](https://github.com/TastelessFirework/TopReader/blob/v0.1.2/README_en.md) · [与 v0.1.1 对比](https://github.com/TastelessFirework/TopReader/compare/v0.1.1...v0.1.2)
