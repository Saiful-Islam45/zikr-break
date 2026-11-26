import Foundation

/// Injectable clock so scheduling logic can be unit tested deterministically.
protocol Clock: Sendable {
    func now() -> Date
}

/// Real wall-clock time.
struct SystemClock: Clock {
    func now() -> Date { Date() }
}