import Foundation
import os

/// Destination for diagnostic messages emitted by RDS components.
///
/// This is the Provider the guide uses as its worked example: a framework
/// declares that it wants somewhere to log, and the application decides where
/// those messages actually go. No RDS component should call `print`.
public protocol LoggingProvider: Sendable {
    func info(_ message: String) async
    func warning(_ message: String) async
    func error(_ message: String, inner: Error?) async
}

/// Routes messages to the unified logging system.
public struct OSLogLoggingProvider: LoggingProvider {
    public init(subsystem: String = Bundle.main.bundleIdentifier ?? "RDS", category: String) {
        self.logger = Logger(subsystem: subsystem, category: category)
    }

    public func info(_ message: String) async {
        logger.info("\(message, privacy: .public)")
    }

    public func warning(_ message: String) async {
        logger.warning("\(message, privacy: .public)")
    }

    public func error(_ message: String, inner: Error?) async {
        if let inner {
            logger.error("\(message, privacy: .public) - \(String(describing: inner), privacy: .public)")
        } else {
            logger.error("\(message, privacy: .public)")
        }
    }

    private let logger: Logger
}
