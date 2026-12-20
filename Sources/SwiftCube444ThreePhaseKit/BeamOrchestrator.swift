// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import SwiftCube333TwoPhaseKit

/// Orchestrates a full 4×4×4 solve: the three TPR reduction phases (Center1 → Center2 →
/// Center3/Edge3) followed by the 3×3 finisher from `SwiftCube333TwoPhaseKit`.
///
/// Mirrors `Search.doSearch` of the MIT-licensed `TPR-4x4x4-Solver` reference:
/// the phase searches each return materialised cube states and the
/// canonical move sequences that lead to them, so the orchestrator only has to chain the
/// phases, append the 3×3 solution, and render the combined move sequence as output
/// notation (including the cube-rotation symmetry of the solved state).
internal struct BeamOrchestrator {

    /// Solves the reduced 3×3 position (54-character facelet string) and returns the
    /// solution as a string of Singmaster moves. Injectable for testing.
    internal typealias Solve333 = @Sendable (String) throws -> String

    /// The default 3×3 finisher: calls `SwiftCube333TwoPhaseKit.Solver` with the
    /// reference's parameters (maxDepth 21, probeMax 1 000 000, probeMin 500).
    internal static let defaultSolve333: Solve333 = { facelet in
        let result = try SwiftCube333TwoPhaseKit.Solver().search(
            faceletString: facelet,
            maxDepth: 21,
            probeMax: 1_000_000,
            probeMin: 500,
            options: []
        )
        switch result {
        case let .success(solution, _):
            return solution
        case let .noSolution(reason):
            throw BeamOrchestratorError.noSolution(reason: Self.mapFinisherReason(reason))
        }
    }

    /// Errors the orchestrator can throw.
    internal enum BeamOrchestratorError: Error, Equatable {
        /// No solution was found within the search budgets. The associated reason is
        /// the public `SolverSearchResult.NoSolutionReason` the caller should report.
        case noSolution(reason: SolverSearchResult.NoSolutionReason)
        /// The 3×3 finisher returned an unparseable solution string.
        case invalidSolution333(String)
    }

    /// Maps the 3×3 finisher's no-solution reason to the public 444-kit reason.
    internal static func mapFinisherReason(
        _ reason: SwiftCube333TwoPhaseKit.SolverSearchResult.NoSolutionReason
    ) -> SolverSearchResult.NoSolutionReason {
        switch reason {
        case .maxDepthLimitReached:
            return .maxDepthLimitReached
        case .maxProbeLimitExceeded:
            return .maxProbeLimitExceeded
        }
    }

    /// The 3×3 finisher used by this orchestrator.
    private let solve333: Solve333

    /// Creates an orchestrator.
    ///
    /// - Parameter solve333: The 3×3 finisher; defaults to the real
    ///   `SwiftCube333TwoPhaseKit` solver.
    internal init(solve333: @escaping Solve333 = BeamOrchestrator.defaultSolve333) {
        self.solve333 = solve333
    }

    /// The result of a full solve.
    internal struct Solution {
        /// The complete move sequence (canonical 4×4×4 moves 0...35) that solves the cube.
        internal var moves: [Int]
        /// The output notation: the move sequence plus the solved-state cube rotation.
        internal var notation: String
        /// Number of moves contributed by the 3×3 finisher.
        internal var length333: Int
        /// The solved-state cube rotation appended to the notation ("" when canonical).
        internal var rotation: String
        /// Number of phase-1 moves (the `outputSeparatePhases` boundary within `moves`).
        internal var length1: Int
    }

    /// Runs the full solve: phases 1 → 2 → 3, then the 3×3 finisher.
    ///
    /// - Parameters:
    ///   - cube: The cube to solve.
    ///   - phase1MaxSolutions / phase1BeamWidth / phase2MaxCandidates /
    ///     phase3MaxAttempts: The phase budgets, defaulting to the documented
    ///     10 000 / 500 / 100 / 100; values below 1 are clamped to 1 so the
    ///     searches always terminate.
    /// - Returns: The reconstructed `Solution`.
    /// - Throws: `BeamOrchestratorError` if no solution is found or the 3×3 finisher
    ///   fails.
    internal func doSearch(cube: CubeState.FullCube,
                           phase1MaxSolutions: Int = Phase1Search.maxSolutions,
                           phase1BeamWidth: Int = Phase1Search.maxCandidates,
                           phase2MaxCandidates: Int = Phase2Search.maxSolutions,
                           phase3MaxAttempts: Int = Phase3Search.maxAttempts) throws -> Solution {
        // Phase 1: solve the Center1 coordinate (best beam-width of up to max-solutions).
        let phase1 = Phase1Search.search(
            cube: cube,
            maxSolutions: max(1, phase1MaxSolutions),
            maxCandidates: max(1, phase1BeamWidth)
        )
        // Phase 2: solve the Center2 coordinate (up to the candidate budget).
        let phase2 = Phase2Search.search(
            phase1: phase1,
            maxSolutions: max(1, phase2MaxCandidates)
        )
        // Phase 3: solve the Center3/Edge3 coordinates (first solution found).
        guard let phase3 = Phase3Search.search(
            phase2: phase2,
            maxAttempts: max(1, phase3MaxAttempts)
        ) else {
            // Phase 3 exhausted its attempt and length budgets: the solution would
            // be deeper than the allowed maximum depth.
            throw BeamOrchestratorError.noSolution(reason: .maxDepthLimitReached)
        }

        // 3×3 finisher: reduce to a 3×3 and solve it.
        let facelet = phase3.cube.to333Facelet()
        let solution333 = try solve333(facelet)
        let moves333 = try Self.parseMoves333(solution333)

        // Reconstruct and canonicalise the full move sequence.
        let rawMoves = phase3.moves + moves333
        let physical = Self.physicalMoves(
            rawMoves, length1: phase3.length1, add1: phase3.add1, sym: phase3.sym
        )

        // Render the output notation, applying the solved-state cube rotation: replay the
        // raw search moves to realize the final state and read off the symmetry that
        // orients its centers to the canonical color scheme.
        var finalCube = cube
        for m in rawMoves {
            finalCube.move(m)
        }
        let solvedSym = Self.solvedSym(center: finalCube.getCenter())
        let finishSym = Center1.symmult[Center1.syminv[physical.sym]][solvedSym]
        let rotation = Constants.rot2str[finishSym]
        let notation = Self.toNotation(physical.moves, rotation: rotation)

        return Solution(
            moves: physical.moves,
            notation: notation,
            length333: moves333.count,
            rotation: rotation,
            length1: phase3.length1
        )
    }

    // MARK: - Solution Move Rendering

    /// Converts raw search moves into the physical move sequence, mirroring
    /// `FullCube.getMoveString` in the TPR reference:
    /// - the phase-1 path is kept as-is (WITHOUT the optional finishing moves),
    /// - the optional two finishing moves are omitted,
    /// - later moves are conjugated by the carried symmetry (and wide D/L/B moves
    ///   are folded into the equivalent U/R/F moves while advancing the symmetry).
    internal static func physicalMoves(
        _ moves: [Int], length1: Int, add1: Bool, sym initialSym: Int
    ) -> (moves: [Int], sym: Int) {
        var fixed: [Int] = []
        // `length1` counts the phase-1 moves before the optional finishing moves;
        // the finishing moves sit at moves[length1 ..< length1 + 2] and are skipped,
        // mirroring `FullCube.getMoveString` in the reference.
        let phase1PathLength = length1
        fixed.reserveCapacity(moves.count - (add1 ? 2 : 0))
        for i in 0..<min(phase1PathLength, moves.count) {
            fixed.append(moves[i])
        }
        var sym = initialSym
        // Phase-2/3 moves start after the full phase-1 sequence (including finishing moves).
        let start = length1 + (add1 ? 2 : 0)
        if start < moves.count {
            for i in start..<moves.count {
                let m = Center1.symmove[sym][moves[i]]
                if m >= 27 {
                    fixed.append(m - 9)
                    sym = Center1.symmult[sym][Constants.move2rot[m - 27]]
                } else {
                    fixed.append(m)
                }
            }
        }
        return (fixed, sym)
    }

    // MARK: - Symmetry Rotation

    /// Returns the symmetry index that orients the centers of `center` to the
    /// canonical solved color scheme, mirroring `Center1.getSolvedSym`.
    internal static func solvedSym(center: CubeState.CenterCube) -> Int {
        var current = Center1(center.ct)
        let solved = Center1(CubeState.CenterCube().ct)
        for j in 0..<48 {
            if current == solved { return j }
            current.rot(0)
            if j % 2 == 1 { current.rot(1) }
            if j % 8 == 7 { current.rot(2) }
            if j % 16 == 15 { current.rot(3) }
        }
        return 0
    }

    /// The cube rotation (Singmaster rotation string, e.g. `"y2"`) that orients the
    /// centers of a solved cube to the canonical color scheme, or `""` when they are
    /// already canonical.
    internal static func solvedRotation(center: CubeState.CenterCube) -> String {
        Constants.rot2str[Self.solvedSym(center: center)]
    }

    // MARK: - Notation

    /// Renders a canonical move sequence as a space-separated Singmaster string,
    /// optionally followed by the solved-state cube rotation (see `solvedRotation`).
    internal static func toNotation(_ moves: [Int], rotation: String = "") -> String {
        let moveString = moves.map { moveNotation($0) }.joined(separator: " ")
        if rotation.isEmpty {
            return moveString
        }
        return moveString.isEmpty ? rotation : moveString + " " + rotation
    }

    /// The Singmaster notation for a single canonical move (0...35).
    internal static func moveNotation(_ move: Int) -> String {
        let faces = ["U", "R", "F", "D", "L", "B", "Uw", "Rw", "Fw", "Dw", "Lw", "Bw"]
        let powers = ["", "2", "'"]
        guard (0..<36).contains(move) else { return "?" }
        return faces[move / 3] + powers[move % 3]
    }

    /// Parses a 3×3 Singmaster solution string (e.g. `"U R2 F'"`) into canonical
    /// 4×4×4 outer-layer move indices (0...17).
    internal static func parseMoves333(_ solution: String) throws -> [Int] {
        var moves: [Int] = []
        for token in solution.split(separator: " ") {
            guard let move = parseMove333(String(token)) else {
                throw BeamOrchestratorError.invalidSolution333(solution)
            }
            moves.append(move)
        }
        return moves
    }

    /// Parses a single 3×3 Singmaster token (`U`, `R2`, `F'`, ...) into a canonical
    /// 4×4×4 move index, or `nil` if the token is not a valid outer-layer move.
    private static func parseMove333(_ token: String) -> Int? {
        let faceIndex: Int
        switch token.first {
        case "U": faceIndex = 0
        case "R": faceIndex = 1
        case "F": faceIndex = 2
        case "D": faceIndex = 3
        case "L": faceIndex = 4
        case "B": faceIndex = 5
        default: return nil
        }
        let power: Int
        switch token.dropFirst().first {
        case nil: power = 0
        case "2": power = 1
        case "'": power = 2
        default: return nil
        }
        return faceIndex * 3 + power
    }
}
