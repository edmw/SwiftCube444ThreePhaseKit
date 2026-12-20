// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Testing

@testable import SwiftCube444ThreePhaseKit

@Suite struct SolverErrorTests {

    /// All four documented cases of the error surface.
    private static let allCases: [SolverError] = [
        .invalidFaceletString("invalid character 'X' at index 0"),
        .invalidFaceletStringLength(expected: 96, actual: 9),
        .invalidCubeState,
        .solverError("boom"),
    ]

    @Test func allCasesAreDistinct() {
        for (index, error) in Self.allCases.enumerated() {
            for other in Self.allCases.dropFirst(index + 1) {
                #expect(error != other)
            }
        }
    }

    @Test func equalCasesCompareEqual() {
        #expect(SolverError.invalidCubeState == SolverError.invalidCubeState)
        #expect(SolverError.invalidFaceletString("x") == SolverError.invalidFaceletString("x"))
        #expect(
            SolverError.invalidFaceletStringLength(expected: 96, actual: 9)
                == SolverError.invalidFaceletStringLength(expected: 96, actual: 9)
        )
        #expect(SolverError.solverError("boom") == SolverError.solverError("boom"))
        #expect(SolverError.solverError("boom") != SolverError.solverError("bang"))
        #expect(SolverError.invalidFaceletString("x") != SolverError.invalidFaceletString("y"))
    }

    @Test func mapsFaceletErrorsLikeTheSiblingKits() {
        #expect(
            SolverError(from: .invalidLength(expected: 96, actual: 9))
                == .invalidFaceletStringLength(expected: 96, actual: 9)
        )
        #expect(
            SolverError(from: .invalidCharacter(index: 3, character: "X"))
                == .invalidFaceletString("invalid character 'X' at index 3")
        )
        #expect(
            SolverError(from: .unmatchedEdgeColors(index: 5, first: "U", second: "U"))
                == .invalidFaceletString("unmatched edge colors 'UU' at index 5")
        )
        #expect(
            SolverError(from: .unmatchedCornerColors(index: 2, colors: "UUR"))
                == .invalidFaceletString("unmatched corner colors 'UUR' at index 2")
        )
    }

    @Test func solverErrorCarriesPayload() {
        let error = SolverError.solverError("table CRC mismatch")
        guard case let .solverError(message) = error else {
            Issue.record("Expected .solverError with a payload")
            return
        }
        #expect(message == "table CRC mismatch")
    }

    @Test func throwsAsError() {
        #expect(throws: SolverError.self) {
            throw SolverError.invalidCubeState
        }
    }

    @Test func localizedDescriptionsAreNonEmpty() {
        for error in Self.allCases {
            #expect(error.errorDescription?.isEmpty == false)
        }
        #expect(
            SolverError.solverError("boom").errorDescription?.contains("boom") == true
        )
    }

    @Test func isSendable() async {
        // Crossing a task boundary proves the Sendable conformance.
        let error = SolverError.invalidCubeState
        let received = await Task { error }.value
        #expect(received == error)
    }
}
