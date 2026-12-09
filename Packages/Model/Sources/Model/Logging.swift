import OSLog

/// The one place the logging subsystem is named. Each module builds its own
/// logger from this, using its module name as the category.
public func makeLogger(category: String) -> Logger {
    Logger(subsystem: "com.papertrader.simulator", category: category)
}
