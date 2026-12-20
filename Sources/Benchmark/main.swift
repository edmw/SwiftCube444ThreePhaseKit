// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif
import SwiftCube444ThreePhaseKit

#if canImport(Darwin)
/// Resident set size in bytes, via `task_info` (mirrors the 333 kit's benchmark).
private func reportMemory() -> UInt64 {
    var info = mach_task_basic_info()
    var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4

    let kerr: kern_return_t = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
            task_info(
                mach_task_self_,
                task_flavor_t(MACH_TASK_BASIC_INFO),
                $0,
                &count, )
        }
    }

    return kerr == KERN_SUCCESS ? info.resident_size : 0
}
#else
/// Resident set size in bytes, read from the Linux proc filesystem.
private func reportMemory() -> UInt64 {
    guard let statm = try? String(contentsOfFile: "/proc/self/statm", encoding: .utf8) else {
        return 0
    }
    let fields = statm.split(separator: " ")
    guard fields.count >= 2, let residentPages = UInt64(fields[1]) else {
        return 0
    }
    return residentPages * UInt64(sysconf(Int32(_SC_PAGESIZE)))
}
#endif

/// Distribution benchmark: solves N random 4×4×4 scrambles, measures per-solve
/// wall time, and prints timing stats.
///
/// Usage: `swift run Benchmark [--runs N] [--workers N] [--json]`
struct BenchmarkRunner {

    struct Options {
        var runs = 2000
        var json = false
    }

    struct Stats {
        var runs = 0
        var solved = 0
        var failed = 0
        var coldInstallMs = 0.0
        var memoryBeforeBytes: UInt64 = 0
        var memoryAfterInstallBytes: UInt64 = 0
        var memoryEndBytes: UInt64 = 0
        var timeMs: [Double] = []
        var moves: [Int] = []
        var movesHistogram: [Int: Int] = [:]
    }

    static func parseArgs(_ args: [String]) -> Options {
        var options = Options()
        var i = 1
        while i < args.count {
            switch args[i] {
            case "--runs":
                if i + 1 < args.count, let n = Int(args[i + 1]) { options.runs = n }
                i += 2
            case "--json":
                options.json = true
                i += 1
            default:
                i += 1
            }
        }
        return options
    }

    func run(_ options: Options) async throws -> Stats {
        // Cold start: table generation, timed separately, with RSS before/after.
        var stats = Stats()
        stats.memoryBeforeBytes = reportMemory()
        let coldStart = ContinuousClock.now
        await Solver.installTables(progress: nil)
        stats.coldInstallMs = Self.ms(since: coldStart)
        stats.memoryAfterInstallBytes = reportMemory()

        // Generate the scrambles, then solve them in parallel on one shared solver.
        let scrambles = (0..<options.runs).map { _ in Random.faceletString() }
        let solver = Solver()
        stats.runs = options.runs

        let results = try await withThrowingTaskGroup(of: (Double, Int?).self) { group in
            for facelets in scrambles {
                group.addTask {
                    let solveOptions: SolverOptions = [.measureSearchDuration]
                    let result = try solver.search(
                        faceletString: facelets,
                        maxDepth: 21,
                        probeMax: 1_000_000,
                        probeMin: 500,
                        options: solveOptions
                    )
                    switch result {
                    case let .success(solution, duration):
                        return (duration.map { $0 / .milliseconds(1) } ?? 0, Self.moveCount(solution))
                    case .noSolution:
                        return (0, nil)
                    }
                }
            }
            var results: [(Double, Int?)] = []
            results.reserveCapacity(options.runs)
            for try await result in group {
                results.append(result)
            }
            return results
        }

        for (ms, moves) in results {
            stats.timeMs.append(ms)
            if let moves {
                stats.solved += 1
                stats.moves.append(moves)
                stats.movesHistogram[moves, default: 0] += 1
            } else {
                stats.failed += 1
            }
        }
        stats.memoryEndBytes = reportMemory()
        return stats
    }

    /// Number of moves in a rendered solution (wide moves count as one,
    /// cube-rotation suffix tokens are not counted).
    static func moveCount(_ solution: String) -> Int {
        solution.split(separator: " ").compactMap { parseFaceMove(String($0)) }.count
    }

    private static func parseFaceMove(_ token: String) -> Int? {
        let baseFaces: [Character: Int] = ["U": 0, "R": 1, "F": 2, "D": 3, "L": 4, "B": 5]
        guard let first = token.first, let base = baseFaces[first] else { return nil }
        var rest = token.dropFirst()
        var wide = false
        if rest.first == "w" {
            wide = true
            rest = rest.dropFirst()
        }
        let power: Int
        switch rest.first {
        case nil: power = 0
        case "2": power = 1
        case "'": power = 2
        default: return nil
        }
        return (base + (wide ? 6 : 0)) * 3 + power
    }

    private static func ms(since start: ContinuousClock.Instant) -> Double {
        let elapsed = ContinuousClock.now - start
        return Double(elapsed.components.seconds) * 1000
            + Double(elapsed.components.attoseconds) / 1e15
    }

    // MARK: - Output

    func printHuman(_ stats: Stats) {
        let times = stats.timeMs.sorted()
        let moves = stats.moves.sorted()
        let tMean = times.isEmpty ? 0 : times.reduce(0, +) / Double(times.count)
        let tStd = Self.std(times, mean: tMean)
        let mMean = moves.isEmpty ? 0 : Double(moves.reduce(0, +)) / Double(moves.count)

        print("SwiftCube444ThreePhaseKit — distribution benchmark")
        let solvedPct = stats.runs == 0 ? 0 : 100 * stats.solved / stats.runs
        print("Runs: \(stats.runs)   Solved: \(stats.solved)/\(stats.runs) (\(solvedPct)%)")
        print(String(format: "Table install (cold): %.1f ms", stats.coldInstallMs))
        print(String(format: "Memory: RSS %.1f MB -> %.1f MB after table install (delta %.1f MB), %.1f MB at end",
                         Double(stats.memoryBeforeBytes) / 1e6,
                         Double(stats.memoryAfterInstallBytes) / 1e6,
                         Double(stats.memoryAfterInstallBytes - stats.memoryBeforeBytes) / 1e6,
                         Double(stats.memoryEndBytes) / 1e6))
        print("")
        if !times.isEmpty {
            print(String(format: "  Time  (ms):   min %8.1f   max %8.1f   mean %8.1f   std %8.1f",
                         times.first!, times.last!, tMean, tStd))
        }
        if !moves.isEmpty {
            print(String(format: "  Moves:        min %8d   max %8d   mean %8.1f",
                         moves.first!, moves.last!, mMean))
            print(String(format: "  Mean solution length: %.1f moves   Median: %d   Max: %d",
                         mMean, moves[moves.count / 2], moves.last!))
        }
        print("")
        print("Histogram (moves):")
        for length in stats.movesHistogram.keys.sorted() {
            let count = stats.movesHistogram[length]!
            let bar = String(repeating: "#", count: min(count / 5, 50))
            print(String(format: "  %3d: %5d %@", length, count, bar))
        }
    }

    private static func std(_ values: [Double], mean: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let variance = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count)
        return variance.squareRoot()
    }

    func printJSON(_ stats: Stats) throws {
        let times = stats.timeMs.sorted()
        let moves = stats.moves.sorted()
        let tMean = times.isEmpty ? 0 : times.reduce(0, +) / Double(times.count)
        let mMean = moves.isEmpty ? 0 : Double(moves.reduce(0, +)) / Double(moves.count)
        let payload: [String: Any] = [
            "runs": stats.runs,
            "solved": stats.solved,
            "failed": stats.failed,
            "cold_install_ms": stats.coldInstallMs,
            "memory_rss_bytes": [
                "before": Double(stats.memoryBeforeBytes),
                "after_install": Double(stats.memoryAfterInstallBytes),
                "end": Double(stats.memoryEndBytes),
                "table_delta": Double(stats.memoryAfterInstallBytes - stats.memoryBeforeBytes),
            ] as [String: Double],
            "time_ms": [
                "min": times.first ?? 0,
                "max": times.last ?? 0,
                "mean": tMean,
                "std": Self.std(times, mean: tMean),
            ] as [String: Double],
            "moves": [
                "min": Double(moves.first ?? 0),
                "max": Double(moves.last ?? 0),
                "mean": mMean,
                "median": Double(moves.isEmpty ? 0 : moves[moves.count / 2]),
            ] as [String: Double],
            "moves_histogram": Dictionary(
                uniqueKeysWithValues: stats.movesHistogram.map { (String($0.key), $0.value) }),
            "times_ms": stats.timeMs,
        ]
        let data = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
        print(String(data: data, encoding: .utf8)!)
    }
}

let options = BenchmarkRunner.parseArgs(CommandLine.arguments)
let stats = try await BenchmarkRunner().run(options)
if options.json {
    try BenchmarkRunner().printJSON(stats)
} else {
    BenchmarkRunner().printHuman(stats)
}
