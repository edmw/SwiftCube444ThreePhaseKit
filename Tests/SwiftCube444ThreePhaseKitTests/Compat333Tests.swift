// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Testing
import SwiftCube333TwoPhaseKit

/// Compile-time guard for the Phase-4 dependency on `SwiftCube333TwoPhaseKit`:
/// the 3×3 finisher must keep compiling against the exact signature the
/// orchestrator uses — `search(faceletString:maxDepth: 21, probeMax:
/// 1_000_000, probeMin: 500, options: [])`. If the 333 kit's API drifts, this
/// file fails to build.
///
/// Only `SwiftCube333TwoPhaseKit` is imported here, so `Solver` refers to the
/// 333 kit's solver without qualification.
@Suite struct Compat333Tests {

    /// Solves a scramble from the 333 kit's own test suite with the exact
    /// Phase-4 budgets, proving the signature resolves and the call succeeds.
    @Test func phase4SignatureSolvesScramble() throws {
        let scramble = "DUUBULDBFRBFRRULLLBRDFFFBLURDBFDFDRFRULBLUFDURRBLBDUDL"

        let result = try Solver().search(
            faceletString: scramble,
            maxDepth: 21,
            probeMax: 1_000_000,
            probeMin: 500,
            options: []
        )

        guard case .success(let solution, _) = result else {
            Issue.record("Expected a solution, got \(result)")
            return
        }
        #expect(!solution.isEmpty)
    }
}
