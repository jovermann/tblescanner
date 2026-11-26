// Copyright (c) 2026 Johannes Overmann. Licensed under the Boost Software License 1.0.
import Foundation

/// Command line configuration for the graphical app and bounded headless scans.
struct Options: Equatable {
    /// Run without a SwiftUI window and print results to stdout.
    var headless = false
    /// Stop a headless scan after this many seconds.
    var duration: TimeInterval = 10
    /// Stop a headless scan after this many advertising callbacks, if nonzero.
    var count = 0
    /// Sort column for headless output.
    var sort: SortColumn = .received
    /// Reverse the default descending order.
    var ascending = false
    /// Print one JSON object per advertising callback.
    var json = false
    /// Generate repeatable sample frames without Bluetooth hardware.
    var demo = false
    /// Print every advertising callback in text mode.
    var verbose = false
    /// Print usage and exit.
    var help = false
    /// Print version and exit.
    var version = false

    /// Parse validated command line arguments.
    static func parse(_ arguments: [String]) throws -> Options {
        var options = Options()
        var index = 0
        while index < arguments.count {
            let arg = arguments[index]
            switch arg {
            case "--headless": options.headless = true
            case "--json": options.json = true
            case "--demo": options.demo = true
            case "--ascending": options.ascending = true
            case "-v", "--verbose": options.verbose = true
            case "-h", "--help": options.help = true
            case "--version": options.version = true
            case "--duration", "--count", "--sort":
                index += 1
                guard index < arguments.count else { throw OptionError.invalid("Missing value for \(arg)") }
                let value = arguments[index]
                switch arg {
                case "--duration":
                    guard let number = Double(value), number > 0, number.isFinite else { throw OptionError.invalid("Invalid duration: \(value)") }
                    options.duration = number
                case "--count":
                    guard let number = Int(value), number > 0 else { throw OptionError.invalid("Invalid count: \(value)") }
                    options.count = number
                default:
                    guard let column = SortColumn(rawValue: value) else { throw OptionError.invalid("Invalid sort column: \(value)") }
                    options.sort = column
                }
            default: throw OptionError.invalid("Unknown option: \(arg)")
            }
            index += 1
        }
        if (options.json || options.demo || options.count > 0) && !options.headless && !options.help && !options.version {
            throw OptionError.invalid("--json, --demo and --count require --headless")
        }
        return options
    }

    /// Human readable help for the executable.
    static let usage = """
    Continuously scan for Bluetooth Low Energy advertisements.

    Usage: BLEScanner [OPTIONS]

      --headless            Scan without a window; print summary and exit
      --duration SECONDS    Headless scan duration (default: 10)
      --count NUMBER        Exit after this many advertisements
      --sort COLUMN         name, identifier, rssi, last-seen, received (default), connectable, manufacturer
      --ascending           Reverse the default descending sort
      --json                Print each received frame as JSON lines
      --demo                Use deterministic sample advertisements for testing
      -v, --verbose         Print each received frame in text mode
      -h, --help            Show this help
      --version             Show the version

    BLEScanner version 0.0.1 (2026-11-20)
    Copyright (c) 2026 Johannes Overmann. BSL-1.0.
    https://github.com/jovermann/tblescanner
    """
}

/// A user facing command line error.
enum OptionError: Error, Equatable, CustomStringConvertible {
    case invalid(String)
    /// Text displayed on standard error.
    var description: String { if case let .invalid(message) = self { return message }; return "Invalid options" }
}
