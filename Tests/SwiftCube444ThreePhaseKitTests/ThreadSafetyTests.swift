// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation
import Testing

@testable import SwiftCube444ThreePhaseKit

/// Thread-safety test: 100 solves run in parallel on a shared `Solver` must
/// all succeed and every returned solution must actually solve its input when
/// replayed. No crashes, no wrong results.
@Suite struct ThreadSafetyTests {

    private static let parallelSolves = 100

    @Test func test100ParallelSolvesAreAllCorrect() async throws {
        await Solver.installTables(progress: nil)
        let solver = Solver()
        let ok = try await withThrowingTaskGroup(of: Bool.self) { group in
            for _ in 0..<Self.parallelSolves {
                group.addTask {
                    let facelets = Random.faceletString()
                    guard case let .success(solution, _) = try SolverTestSupport.solve(
                        facelets, solver: solver
                    ) else { return false }
                    return SolverTestSupport.replaySolves(solution, input: facelets)
                }
            }
            var ok = 0
            for try await result in group where result { ok += 1 }
            return ok
        }
        #expect(ok == Self.parallelSolves,
                 "only \(ok)/\(Self.parallelSolves) parallel solves succeeded and replayed correctly")
    }
}
