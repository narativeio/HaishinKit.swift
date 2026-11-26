import Foundation

enum SRTError: Error {
    case illegalState(message: String)
    case invalidArgument(message: String)

    var message: String {
        switch self {
        case .illegalState(let message), .invalidArgument(let message):
            return message
        }
    }
}
