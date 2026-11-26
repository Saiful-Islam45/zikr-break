import Foundation

/// Explicit entry point so debug builds can run the self-test suite or render
/// screens before SwiftUI starts (Command Line Tools on this machine ships no
/// XCTest module).
@main
enum ZikrBreakMain {
    static func main() async {
        #if DEBUG
        let args = CommandLine.arguments

        if args.contains("--self-test") {
            let failures = await SelfTests.runAll()
            exit(failures == 0 ? 0 : 1)
        }

        if let path = value(for: "--render-break", in: args) {
            let cardID = value(for: "--card", in: args)
            await MainActor.run { DebugRenderer.renderBreak(to: path, cardID: cardID) }
            exit(0)
        }

        if let path = value(for: "--render-settings", in: args) {
            await MainActor.run { DebugRenderer.renderSettings(to: path) }
            exit(0)
        }
        #endif

        ZikrBreakApp.main()
    }

    /// Returns the argument following `flag`, or a default file name in the
    /// temporary directory when the flag is present without a path.
    private static func value(for flag: String, in args: [String]) -> String? {
        guard let index = args.firstIndex(of: flag) else { return nil }
        let next = args.index(after: index)
        if next < args.endIndex, !args[next].hasPrefix("--") {
            return args[next]
        }
        let name = flag.replacingOccurrences(of: "--", with: "") + ".png"
        return FileManager.default.temporaryDirectory
            .appendingPathComponent(name).path
    }
}
