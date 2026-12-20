// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Testing
import SwiftCube333TwoPhaseKit

@testable import SwiftCube444ThreePhaseKit

/// Behavior of the 333 kit's solver that the 444 finisher relies on: the
/// finisher feeds `to333Facelet()` output to `SwiftCube333TwoPhaseKit.Solver`,
/// and that string may be solved up to a whole-cube rotation.
@Suite struct Finisher333Tests {

    @Test func rotatedSolvedStateSolvesWithEmptySolution() throws {
        // Each face uniform but colors cycled: a whole-cube rotation of solved.
        let rotated = "UUUUUUUUUBBBBBBBBBRRRRRRRRRDDDDDDDDDFFFFFFFFFLLLLLLLLL"
        let solved = "UUUUUUUUURRRRRRRRRFFFFFFFFFDDDDDDDDDLLLLLLLLLBBBBBBBBB"

        let solver = SwiftCube333TwoPhaseKit.Solver()
        let rotatedResult = try solver.search(
            faceletString: rotated, maxDepth: 21, probeMax: 1_000_000, probeMin: 500, options: []
        )
        let solvedResult = try solver.search(
            faceletString: solved, maxDepth: 21, probeMax: 1_000_000, probeMin: 500, options: []
        )

        // The facelet centers define the color scheme, so a rotationally solved
        // cube is accepted and solves with the empty sequence.
        guard case let .success(rotatedSolution, _) = rotatedResult else {
            Issue.record("Rotated solved state rejected: \(rotatedResult)")
            return
        }
        #expect(rotatedSolution.isEmpty)
        guard case let .success(solvedSolution, _) = solvedResult else {
            Issue.record("Solved state rejected: \(solvedResult)")
            return
        }
        #expect(solvedSolution.isEmpty)
    }
}
