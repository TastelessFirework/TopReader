import CoreGraphics
import Foundation
import Testing
import TopReaderCore

struct WindowPlacementMathTests {
    private let screen = CGRect(x: -1440, y: 24, width: 1440, height: 900)
    private let dropZoneSize = CGSize(width: 240, height: 48)

    @Test func centersDropZoneUnderStatusItemOnSecondaryScreen() {
        let item = CGRect(x: -616, y: 916, width: 32, height: 20)
        let frame = WindowPlacementMath.dropZoneFrame(
            size: dropZoneSize, visibleFrame: screen, statusItemFrame: item
        )
        #expect(frame == CGRect(x: -720, y: 860, width: 240, height: 48))
    }

    @Test func clampsDropZoneAtStatusItemNearRightEdge() {
        let item = CGRect(x: -32, y: 932, width: 32, height: 20)
        let frame = WindowPlacementMath.dropZoneFrame(
            size: dropZoneSize, visibleFrame: screen, statusItemFrame: item
        )
        #expect(frame == CGRect(x: -252, y: 868, width: 240, height: 48))
    }

    @Test func ignoresStatusItemHeightFarFromMenuBar() {
        let item = CGRect(x: -616, y: 700, width: 32, height: 20)
        let frame = WindowPlacementMath.dropZoneFrame(
            size: dropZoneSize, visibleFrame: screen, statusItemFrame: item
        )
        #expect(frame == CGRect(x: -720, y: 868, width: 240, height: 48))
    }

    @Test func fallsBackToScreenTopRightWithoutUsableStatusItem() {
        let unusableItems: [CGRect?] = [
            nil,
            CGRect(x: 600, y: 924, width: 32, height: 20),
            CGRect(x: -600, y: 924, width: 0, height: 20)
        ]
        for item in unusableItems {
            let frame = WindowPlacementMath.dropZoneFrame(
                size: dropZoneSize, visibleFrame: screen, statusItemFrame: item
            )
            #expect(frame == CGRect(x: -252, y: 868, width: 240, height: 48))
        }
    }

    @Test func fitsOversizedDropZoneInsideSmallVisibleFrames() {
        let smallScreen = CGRect(x: -100, y: -80, width: 80, height: 40)
        let frame = WindowPlacementMath.dropZoneFrame(size: dropZoneSize, visibleFrame: smallScreen)
        #expect(frame == CGRect(x: -88, y: -64, width: 56, height: 16))

        let tinyScreen = CGRect(x: -100, y: -80, width: 10, height: 4)
        let tinyFrame = WindowPlacementMath.dropZoneFrame(size: dropZoneSize, visibleFrame: tinyScreen)
        #expect(tinyFrame == CGRect(x: -95, y: -80, width: 0, height: 0))
    }

    @Test func comparesEuclideanDistanceAtDragThreshold() {
        let start = CGPoint(x: -10, y: -20)
        #expect(!WindowPlacementMath.exceedsDragThreshold(from: start, to: CGPoint(x: 1, y: -9)))
        #expect(WindowPlacementMath.exceedsDragThreshold(from: start, to: CGPoint(x: -26, y: -20)))
        #expect(WindowPlacementMath.exceedsDragThreshold(from: start, to: CGPoint(x: 2, y: -8)))
        #expect(WindowPlacementMath.exceedsDragThreshold(from: start, to: CGPoint(x: -7, y: -16), threshold: 5))
        #expect(WindowPlacementMath.exceedsDragThreshold(from: start, to: start, threshold: -1))
    }

    @Test func capsOpacityAndSizesAcrossImageShapes() {
        #expect(WindowPlacementMath.clampedOpacity(0) == 0.30)
        #expect(WindowPlacementMath.clampedOpacity(0.6) == 0.6)
        #expect(WindowPlacementMath.clampedOpacity(2) == 1)
        #expect(WindowPlacementMath.initialSize(
            for: .image, screen: screen, imageSize: CGSize(width: 800, height: 15_000)
        ) == CGSize(width: 360, height: 585))
        #expect(WindowPlacementMath.initialSize(
            for: .image, screen: screen, imageSize: CGSize(width: 1000, height: 600)
        ) == CGSize(width: 936, height: 561.6))
    }

    @Test func cascadesAndWrapsInsideSecondaryScreen() {
        let size = CGSize(width: 500, height: 500)
        let first = WindowPlacementMath.frame(size: size, screen: screen, after: nil)
        let second = WindowPlacementMath.frame(size: size, screen: screen, after: first)
        #expect(second.origin == CGPoint(x: first.minX + 28, y: first.minY - 28))
        let edge = CGRect(x: screen.maxX - 500, y: screen.minY, width: 500, height: 500)
        let wrapped = WindowPlacementMath.frame(size: size, screen: screen, after: edge)
        #expect(screen.contains(wrapped))
        #expect(wrapped.minX == screen.minX + 28)
        #expect(wrapped.maxY == screen.maxY - 28)
    }
}
