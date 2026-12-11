import CoreFoundation
import Foundation

public enum TextEncodingDetector {
    public static func decode(_ data: Data, fileName: String) throws -> String {
        let invalidText = DocumentError.binaryOrInvalidText(fileName: fileName)
        let signatures: [([UInt8], String.Encoding)] = [
            ([0xFF, 0xFE, 0x00, 0x00], .utf32LittleEndian),
            ([0x00, 0x00, 0xFE, 0xFF], .utf32BigEndian),
            ([0xEF, 0xBB, 0xBF], .utf8),
            ([0xFF, 0xFE], .utf16LittleEndian),
            ([0xFE, 0xFF], .utf16BigEndian)
        ]
        for (bytes, encoding) in signatures where data.starts(with: bytes) {
            guard let text = String(data: data.dropFirst(bytes.count), encoding: encoding),
                  !text.contains("\0") else { throw invalidText }
            return text
        }

        let sample = Array(data.prefix(8192))
        if sample.contains(0) {
            guard let encoding = unicodeEncoding(for: sample, byteCount: data.count),
                  let text = String(data: data, encoding: encoding),
                  !text.contains("\0") else { throw invalidText }
            return text
        }

        let encodings: [String.Encoding] = [
            .utf8, encoding(.GB_18030_2000), encoding(.big5), .shiftJIS, .isoLatin1
        ]
        for encoding in encodings {
            if let text = String(data: data, encoding: encoding) { return text }
        }
        throw invalidText
    }

    private static func encoding(_ encoding: CFStringEncodings) -> String.Encoding {
        String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(encoding.rawValue)))
    }

    private static func unicodeEncoding(for bytes: [UInt8], byteCount: Int) -> String.Encoding? {
        if byteCount.isMultiple(of: 4), bytes.count >= 4 {
            let words = stride(from: 0, to: bytes.count - 3, by: 4)
            if words.allSatisfy({ bytes[$0 + 3] == 0 && bytes[$0 + 2] <= 0x10 })
                && words.contains(where: { bytes[$0] != 0 }) {
                return .utf32LittleEndian
            }
            if words.allSatisfy({ bytes[$0] == 0 && bytes[$0 + 1] <= 0x10 })
                && words.contains(where: { bytes[$0 + 3] != 0 }) {
                return .utf32BigEndian
            }
        }
        guard byteCount.isMultiple(of: 2), bytes.count >= 2 else { return nil }
        let pairs = stride(from: 0, to: bytes.count - 1, by: 2)
        let evenZeroes = pairs.filter { bytes[$0] == 0 }.count
        let oddZeroes = pairs.filter { bytes[$0 + 1] == 0 }.count
        if oddZeroes * 2 >= (bytes.count / 2) && evenZeroes == 0 { return .utf16LittleEndian }
        if evenZeroes * 2 >= (bytes.count / 2) && oddZeroes == 0 { return .utf16BigEndian }
        return nil
    }
}
