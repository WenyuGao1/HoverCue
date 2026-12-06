import Foundation

enum ModelState: String, Sendable {
    case checking
    case unsupported
    case downloadable
    case downloading
    case installed
    case error
}
