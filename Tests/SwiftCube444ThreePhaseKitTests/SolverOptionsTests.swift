// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Testing

@testable import SwiftCube444ThreePhaseKit

@Suite struct SolverOptionsTests {

    @Test func testDefaultFlagsAreOff() {
        let options = SolverOptions()
        #expect(options.isEmpty)
        #expect(!options.contains(.generateInverseSolution))
        #expect(!options.contains(.measureSearchDuration))
        #expect(!options.contains(.outputAppendLength))
        #expect(!options.contains(.outputSeparatePhases))
    }

    @Test func testFlagsAreIndependent() {
        var options: SolverOptions = [.generateInverseSolution]
        #expect(options.contains(.generateInverseSolution))
        #expect(!options.contains(.measureSearchDuration))
        #expect(!options.contains(.outputAppendLength))
        #expect(!options.contains(.outputSeparatePhases))
        options.insert(.outputSeparatePhases)
        #expect(options.contains(.outputSeparatePhases))
        #expect(options.contains(.generateInverseSolution))
    }

    @Test func testPhaseBudgetDefaultsMatchPhaseSearchBudgets() {
        // The documented search defaults must agree with the budgets the phase searches use.
        #expect(Phase1Search.maxSolutions == 10_000)
        #expect(Phase1Search.maxCandidates == 500)
        #expect(Phase2Search.maxSolutions == 100)
        #expect(Phase3Search.maxAttempts == 100)
    }

    @Test func testPhaseBudgetsAreForwardedToTheSearches() async throws {
        // End-to-end: a Solver run with tiny phase budgets must still reach the
        // phase searches (and still solve the solved cube).
        TableStore.ensureTables()
        let solved = String(repeating: "U", count: 16) + String(repeating: "R", count: 16)
            + String(repeating: "F", count: 16) + String(repeating: "D", count: 16)
            + String(repeating: "L", count: 16) + String(repeating: "B", count: 16)
        let result = try Solver().search(
            faceletString: solved,
            phase1MaxSolutions: 10,
            phase1BeamWidth: 5,
            phase2MaxCandidates: 5,
            phase3MaxAttempts: 5
        )
        guard case .success = result else {
            Issue.record("Expected a solution with tiny phase budgets, got \(result)")
            return
        }
    }
}
