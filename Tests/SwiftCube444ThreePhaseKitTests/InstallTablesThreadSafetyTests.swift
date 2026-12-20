// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation
import Testing

@testable import SwiftCube444ThreePhaseKit

/// Thread-safety test for `Solver.installTables`: 100 concurrent calls must
/// complete without data races.
///
/// The first caller builds the tables without holding the `TableStore`
/// condition lock; the other 99 join it, so exactly one build runs per process
/// and its progress reports form a single, in-order run through the phase
/// contract. Run under TSAN (`swift test --sanitize=thread --filter
/// InstallTablesThreadSafety`) to verify the absence of races at runtime.
@Suite(.serialized) struct InstallTablesThreadSafetyTests {

    /// The solved cube as a 96-character facelet string (16 per face, URFDLB).
    private static let solvedFacelets =
        String(repeating: "U", count: 16) + String(repeating: "R", count: 16)
        + String(repeating: "F", count: 16) + String(repeating: "D", count: 16)
        + String(repeating: "L", count: 16) + String(repeating: "B", count: 16)

    @Test func hundredParallelInstallTablesAreRaceFree() async throws {
        let recorder = PhaseRecorder()
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<100 {
                group.addTask { await Solver.installTables(progress: recorder.record) }
            }
            await group.waitForAll()
        }

        // At most one build ran (none if an earlier test already installed the
        // tables): the reports are either empty or one complete, in-order run
        // through the phase contract.
        let reports = recorder.reports()
        if !reports.isEmpty {
            #expect(reports.map(\.phase) == TableBuilder.phaseContract)
            #expect(reports.last?.done == reports.last?.total)
        }

        // The tables are readable after the concurrent installs: the solver
        // works.
        let result = try Solver().search(
            faceletString: Self.solvedFacelets,
            maxDepth: 30, probeMax: 1_000_000, probeMin: 500,
            options: []
        )
        guard case .success = result else {
            Issue.record("Expected a solution, got \(result)")
            return
        }
    }

    @Test func progressCallbackMayReenterEnsureTables() async {
        // Regression test for the old NSLock deadlock: a progress callback that
        // calls ensureTables again must not deadlock — the reentrant call on
        // the building thread returns immediately. (If an earlier test
        // already installed the tables, the callback never fires and this
        // just exercises the no-op path.)
        await Solver.installTables { _, _, _ in
            TableStore.ensureTables()
        }
    }
}

/// One progress report of the build-triggering `installTables` call.
private struct PhaseReport {
    let phase: String
    let done: Int
    let total: Int
}

/// Collects the progress reports of the build-triggering `installTables` call.
///
/// Thread-safe by design: the reports arrive on the build thread while the
/// other installers join on the `TableStore` lock.
private final class PhaseRecorder: @unchecked Sendable {

    private let lock = NSLock()
    private var stored: [PhaseReport] = []

    /// Appends one progress report.
    func record(_ phase: String, _ done: Int, _ total: Int) {
        lock.lock()
        stored.append(PhaseReport(phase: phase, done: done, total: total))
        lock.unlock()
    }

    /// The collected reports, in arrival order.
    func reports() -> [PhaseReport] {
        lock.lock()
        defer { lock.unlock() }
        return stored
    }
}
