// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation

/// Errors that the solver throws when the given facelet string does not
/// describe a valid, solvable 4×4×4 cube state, or when the search fails.
///
/// The facelet-string cases mirror the error surface of the sibling kits
/// (`SwiftCube333TwoPhaseKit`, `SwiftCube222FullDistanceKit`). Two cases are
/// 4×4×4-specific deviations, documented on the cases: `invalidCubeState`
/// (a 4×4×4 solvability invariant is violated) and `solverError` (internal
/// errors, e.g. an unparseable 3×3 finisher solution).
public enum SolverError: Error, Equatable, Sendable {
    /// The facelet string contains an invalid character.
    /// The associated value describes the problem.
    case invalidFaceletString(String)
    /// The facelet string does not have the expected length of 96 facelets.
    /// The associated values are the expected and the actual length.
    case invalidFaceletStringLength(expected: Int, actual: Int)
    /// The facelet string does not describe a valid, solvable 4×4×4 cube state:
    /// a corner or wing-edge permutation, the corner twist parity, or the
    /// center color counts are violated.
    case invalidCubeState
    /// An internal solver error. The associated value describes the error.
    case solverError(String)
}

extension SolverError {
    /// Maps an internal facelet-parsing error to the public error surface,
    /// mirroring `SolverError.init(from:)` in the sibling kits.
    internal init(from error: FaceletError) {
        switch error {
        case let .invalidLength(expected, actual):
            self = .invalidFaceletStringLength(expected: expected, actual: actual)
        case let .invalidCharacter(index, character):
            self = .invalidFaceletString("invalid character '\(character)' at index \(index)")
        case let .unmatchedEdgeColors(index, first, second):
            self = .invalidFaceletString("unmatched edge colors '\(first)\(second)' at index \(index)")
        case let .unmatchedCornerColors(index, colors):
            self = .invalidFaceletString("unmatched corner colors '\(colors)' at index \(index)")
        }
    }
}

extension SolverError: LocalizedError {
    /// A human-readable description of the error.
    public var errorDescription: String? {
        switch self {
        case .invalidFaceletString(let description):
            return "Invalid facelet string: \(description)"
        case .invalidFaceletStringLength(let expected, let actual):
            return "Invalid facelet string length: expected \(expected), got \(actual)"
        case .invalidCubeState:
            return "Invalid cube state"
        case .solverError(let message):
            return "Solver error: \(message)"
        }
    }
}
