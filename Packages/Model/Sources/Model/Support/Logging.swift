import OSLog

public enum LogCategory: String {
    case market = "Market"
}

/// The one place the logging subsystem is named. Each module builds its own
/// logger from this, with its module as the category.
public func makeLogger(category: LogCategory) -> Logger {
    Logger(subsystem: "com.papertrader.simulator", category: category.rawValue)
}
