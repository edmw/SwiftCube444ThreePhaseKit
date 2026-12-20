// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation

/// The result of a solver search.
///
/// Mirrors `SwiftCube333TwoPhaseKit.SolverSearchResult`: `.success` carries the
/// solution string and — only when ``SolverOptions/measureSearchDuration`` was
/// set — the search duration; `.noSolution` reports why the search stopped.
public enum SolverSearchResult: Equatable, Sendable {
    /// The search found a solution.
    ///
    /// - Parameters:
    ///   - solution: the solution as a string of Singmaster moves.
    ///   - duration: time spent searching; `nil` unless
    ///     ``SolverOptions/measureSearchDuration`` was set.
    case success(solution: String, duration: Duration?)
    /// The search did not find a solution within the given budgets.
    case noSolution(reason: NoSolutionReason)

    /// Why a search did not find a solution. The case names mirror the
    /// sibling kits.
    public enum NoSolutionReason: Equatable, Sendable {
        /// The solution would be longer than the allowed maximum depth.
        case maxDepthLimitReached
        /// The search exceeded the maximum number of probes.
        case maxProbeLimitExceeded
    }
}
