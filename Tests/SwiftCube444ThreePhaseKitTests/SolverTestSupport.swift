// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation

@testable import SwiftCube444ThreePhaseKit

/// Shared helpers for the solver end-to-end test suites (PropertyTests,
/// DistributionTests, ThreadSafetyTests): parsing the rendered solution,
/// counting its moves, and replaying it onto an input state.
enum SolverTestSupport {

    /// Reference search budgets: the 3×3 finisher's parameters as used by the
    /// TPR reference's `test`/`test_bench` (maxDepth 21, probeMax 1 000 000,
    /// probeMin 500) that generated `reference_histogram.json`.
    static let maxDepth = 21
    static let probeMax = 1_000_000
    static let probeMin = 500

    /// Runs one solve with the default budgets and options.
    static func solve(
        _ facelets: String,
        options: SolverOptions = [],
        solver: Solver = Solver()
    ) throws -> SolverSearchResult {
        try solver.search(
            faceletString: facelets,
            maxDepth: maxDepth,
            probeMax: probeMax,
            probeMin: probeMin,
            options: options
        )
    }

    /// Parses a 4×4×4 Singmaster token (`U`, `R2`, `Fw'`, ...) into a canonical
    /// move index (0...35), or `nil` for non-move tokens (cube rotations).
    static func parseFaceMove(_ token: String) -> Int? {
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

    /// The move tokens of a rendered solution as canonical move indices,
    /// skipping any cube-rotation suffix.
    static func solutionMoves(_ solution: String) -> [Int] {
        solution.split(separator: " ").compactMap { parseFaceMove(String($0)) }
    }

    /// The number of moves in a rendered solution (wide moves count as one,
    /// rotation suffixes are not counted), matching the reference metric.
    static func moveCount(_ solution: String) -> Int {
        solutionMoves(solution).count
    }

    /// Replays the solution's face-move tokens (skipping any cube-rotation
    /// suffix) onto the input state and checks that every face is uniform.
    static func replaySolves(_ solution: String, input: String) -> Bool {
        guard var cube = try? CubeState.FullCube(faceletString: input) else { return false }
        for move in solutionMoves(solution) {
            cube.move(move)
        }
        let facelet = cube.toFaceletString()
        for face in 0..<6 {
            let start = facelet.index(facelet.startIndex, offsetBy: face * 16)
            let first = facelet[start]
            for k in 1..<16 where facelet[facelet.index(start, offsetBy: k)] != first { return false }
        }
        return true
    }
}
