// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation
import Testing

@testable import SwiftCube444ThreePhaseKit

@Suite struct SolverSearchResultTests {

    /// All documented reasons why a search can fail.
    private static let allReasons: [SolverSearchResult.NoSolutionReason] = [
        .maxDepthLimitReached,
        .maxProbeLimitExceeded,
    ]

    @Test func allReasonsAreDistinct() {
        for (index, reason) in Self.allReasons.enumerated() {
            for other in Self.allReasons.dropFirst(index + 1) {
                #expect(reason != other)
            }
        }
    }

    @Test func equalReasonsCompareEqual() {
        #expect(
            SolverSearchResult.NoSolutionReason.maxDepthLimitReached
                == SolverSearchResult.NoSolutionReason.maxDepthLimitReached
        )
        #expect(
            SolverSearchResult.NoSolutionReason.maxDepthLimitReached
                != SolverSearchResult.NoSolutionReason.maxProbeLimitExceeded
        )
    }

    @Test func successCarriesPayload() {
        let result = SolverSearchResult.success(solution: "U R2 F'", duration: .seconds(1.5))
        guard case let .success(solution, duration) = result else {
            Issue.record("Expected .success with a payload")
            return
        }
        #expect(solution == "U R2 F'")
        #expect(duration == .seconds(1.5))
    }

    @Test func noSolutionCarriesReason() {
        let result = SolverSearchResult.noSolution(reason: .maxProbeLimitExceeded)
        guard case let .noSolution(reason) = result else {
            Issue.record("Expected .noSolution with a reason")
            return
        }
        #expect(reason == .maxProbeLimitExceeded)
    }

    @Test func successAndNoSolutionDiffer() {
        #expect(
            SolverSearchResult.success(solution: "U", duration: .milliseconds(100))
                != SolverSearchResult.noSolution(reason: .maxDepthLimitReached)
        )
    }

    @Test func noSolutionPatternMatching() {
        let result = SolverSearchResult.noSolution(reason: .maxDepthLimitReached)
        if case let .noSolution(reason) = result {
            #expect(reason == .maxDepthLimitReached)
        } else {
            Issue.record("Expected .noSolution")
        }
    }

    @Test func isSendable() async {
        // Crossing a task boundary proves the Sendable conformance.
        let result = SolverSearchResult.success(solution: "U R2 F'", duration: .seconds(2))
        let received = await Task { result }.value
        #expect(received == result)
    }
}
