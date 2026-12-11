import Foundation
import Testing
import TopReaderCore

struct TextEncodingDetectorTests {
    @Test func recoversCommonEncodings() throws {
        let utf8 = Data([0xEF, 0xBB, 0xBF] + Array("中文".utf8))
        #expect(try TextEncodingDetector.decode(utf8, fileName: "utf8.txt") == "中文")
        let utf16 = Data([0xFF, 0xFE, 0x2D, 0x4E, 0x87, 0x65])
        #expect(try TextEncodingDetector.decode(utf16, fileName: "utf16.txt") == "中文")
        let utf16WithoutBOM = Data([0x68, 0, 0x69, 0, 0x21, 0])
        #expect(try TextEncodingDetector.decode(utf16WithoutBOM, fileName: "utf16.txt") == "hi!")
        let utf32 = Data([0x00, 0x00, 0xFE, 0xFF, 0, 0, 0x4E, 0x2D])
        #expect(try TextEncodingDetector.decode(utf32, fileName: "utf32.txt") == "中")
        #expect(try TextEncodingDetector.decode(Data([0xD6, 0xD0, 0xCE, 0xC4]), fileName: "gb.txt") == "中文")
    }

    @Test func preservesTerminalEscapesAndRejectsBinaryNuls() throws {
        let text = "\u{1b}[31mError\u{1b}[0m"
        #expect(try TextEncodingDetector.decode(Data(text.utf8), fileName: "log.txt") == text)
        #expect(try TextEncodingDetector.decode(Data(), fileName: "empty.txt") == "")
        #expect(throws: DocumentError.binaryOrInvalidText(fileName: "binary.txt")) {
            try TextEncodingDetector.decode(Data([0x89, 0x50, 0, 0x47, 0, 0, 0x0A, 0xFF]), fileName: "binary.txt")
        }
    }
}
