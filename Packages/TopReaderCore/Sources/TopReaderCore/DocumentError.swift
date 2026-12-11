import Foundation

public enum DocumentError: LocalizedError, Sendable, Equatable {
    case unsupportedFormat(fileName: String)
    case fileNotFound(fileName: String)
    case permissionDenied(fileName: String)
    case resourceLimitExceeded(fileName: String)
    case corruptedOrUnreadable(fileName: String)
    case passwordProtectedPDF(fileName: String)
    case binaryOrInvalidText(fileName: String)

    public var fileName: String {
        switch self {
        case let .unsupportedFormat(name), let .fileNotFound(name), let .permissionDenied(name),
             let .resourceLimitExceeded(name), let .corruptedOrUnreadable(name),
             let .passwordProtectedPDF(name), let .binaryOrInvalidText(name):
            return name
        }
    }

    public var reason: String {
        switch self {
        case .unsupportedFormat: return "暂不支持此文件格式"
        case .fileNotFound: return "找不到该文件"
        case .permissionDenied: return "没有读取权限"
        case .resourceLimitExceeded: return "文件过大，无法在当前视图安全加载"
        case .corruptedOrUnreadable: return "文件无法读取或可能已损坏"
        case .passwordProtectedPDF: return "暂不支持受密码保护的 PDF"
        case .binaryOrInvalidText: return "文件不是有效的纯文本"
        }
    }

    public var errorDescription: String? { "\(fileName)：\(reason)" }
}
