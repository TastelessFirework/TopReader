import CoreGraphics
import Foundation

public enum WindowPlacementMath {
    public static func exceedsDragThreshold(
        from start: CGPoint, to current: CGPoint, threshold: CGFloat = 16
    ) -> Bool {
        hypot(current.x - start.x, current.y - start.y) >= max(0, threshold)
    }

    public static func dropZoneFrame(
        size: CGSize,
        visibleFrame: CGRect,
        statusItemFrame: CGRect? = nil,
        topSpacing: CGFloat = 8,
        edgeInset: CGFloat = 12
    ) -> CGRect {
        let horizontalInset = min(max(0, edgeInset), visibleFrame.width / 2)
        let verticalInset = min(max(0, edgeInset), visibleFrame.height / 2)
        let width = min(max(0, size.width), visibleFrame.width - 2 * horizontalInset)
        let height = min(max(0, size.height), visibleFrame.height - 2 * verticalInset)
        let left = visibleFrame.minX + horizontalInset
        let right = visibleFrame.maxX - horizontalInset - width
        let top = visibleFrame.maxY

        var x = right
        var topAnchor = top
        if let statusItemFrame, statusItemFrame.width > 0,
           (visibleFrame.minX...visibleFrame.maxX).contains(statusItemFrame.midX) {
            x = statusItemFrame.midX - width / 2
            if abs(statusItemFrame.minY - top) <= 64 {
                topAnchor = min(top, statusItemFrame.minY)
            }
        }

        return CGRect(
            x: min(max(left, x), right),
            y: max(visibleFrame.minY, topAnchor - max(0, topSpacing) - height),
            width: width, height: height
        )
    }

    public static func clampedOpacity(_ value: CGFloat) -> CGFloat {
        value.isNaN ? 1 : min(max(value, 0.30), 1)
    }

    public static func initialSize(
        for kind: DocumentKind, screen: CGRect, imageSize: CGSize? = nil
    ) -> CGSize {
        let available = screen.size
        let preferred: CGSize
        switch kind {
        case .image:
            let image = imageSize ?? CGSize(width: 640, height: 480)
            let scale = min(1, available.width * 0.65 / max(1, image.width),
                            available.height * 0.65 / max(1, image.height))
            preferred = CGSize(width: max(360, image.width * scale), height: max(280, image.height * scale))
        case .pdf:
            preferred = CGSize(width: 640, height: 820)
        case .text, .markdown:
            preferred = CGSize(width: 620, height: 720)
        }
        return CGSize(width: min(available.width, preferred.width), height: min(available.height, preferred.height))
    }

    public static func frame(size: CGSize, screen: CGRect, after previous: CGRect?) -> CGRect {
        let width = min(size.width, screen.width)
        let height = min(size.height, screen.height)
        let centered = CGRect(x: screen.midX - width / 2, y: screen.midY - height / 2,
                              width: width, height: height)
        guard let previous, screen.intersects(previous) else { return centered }
        let next = CGRect(x: previous.minX + 28, y: previous.maxY - 28 - height,
                          width: width, height: height)
        if screen.contains(next) { return next }
        let left = min(28, screen.width - width)
        let top = min(28, screen.height - height)
        return CGRect(x: screen.minX + left, y: screen.maxY - height - top, width: width, height: height)
    }
}
