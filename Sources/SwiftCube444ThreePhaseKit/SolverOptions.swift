// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

/// Options that control how the solver formats its results.
///
/// Mirrors the option flags of `SwiftCube333TwoPhaseKit` (same bit positions).
/// Unlike the sibling kits there is no `guaranteeOptimalSolution` flag — the
/// TPR search is a beam search and cannot guarantee optimality.
///
/// Search budgets are not part of the options: like in the sibling kits, the
/// 3×3 finisher's `maxDepth`/`probeMax`/`probeMin` are plain parameters of
/// `Solver.search`, and the TPR phase budgets (`phase1MaxSolutions`,
/// `phase1BeamWidth`, `phase2MaxCandidates`, `phase3MaxAttempts`) are parameters
/// of `Solver.search` with defaults as well.
public struct SolverOptions: OptionSet, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// Requests the inverse of the found solution instead of the forward sequence.
    public static let generateInverseSolution = SolverOptions(rawValue: 1 << 1)

    /// Measures and reports the time spent searching for a solution:
    /// with this flag set, `.success` carries a non-`nil` `duration`.
    public static let measureSearchDuration = SolverOptions(rawValue: 1 << 2)

    /// Outputs the total move count in the textual solution output.
    public static let outputAppendLength = SolverOptions(rawValue: 1 << 3)

    /// Outputs phase 1 and phase 2 moves as two separate sequences
    /// in the textual solution output.
    public static let outputSeparatePhases = SolverOptions(rawValue: 1 << 4)
}
