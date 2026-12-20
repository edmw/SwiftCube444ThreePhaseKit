// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Testing

@testable import SwiftCube444ThreePhaseKit

/// One progress callback invocation, recorded for assertions.
private struct ProgressEvent {
    let phase: String
    let done: Int
    let total: Int
}

// Serialized: runs a real `TableBuilder.build`, which rewrites the shared static
// tables; must not overlap with suites that read them during a search.
@Suite(.serialized) struct TableBuilderContract {

    /// The phase contract, spelled out independently of the implementation.
    private static let expectedPhases: [String] = [
        "Cnk",
        "Center1-sym",
        "Center1-move",
        "Center1-prune",
        "Center2",
        "Center3",
        "Edge3-mvrot",
        "Edge3-sym",
        "Edge3-prune",
    ]

    @Test func testPhaseContract() {
        #expect(TableBuilder.phaseContract == Self.expectedPhases)
        #expect(TableBuilder.defaultSteps().map(\.phase) == Self.expectedPhases)
    }

    @Test func testBuildReportsPhasesInOrderWithMonotonicProgress() {
        // Stub steps with the real phase names and weights, but no table work.
        var ran = 0
        let stubs = TableBuilder.defaultSteps().map { step in
            TableBuilder.Step(phase: step.phase, work: step.work) { ran += 1 }
        }
        var events: [ProgressEvent] = []
        TableBuilder.build(progress: { phase, done, total in
            events.append(ProgressEvent(phase: phase, done: done, total: total))
        }, steps: stubs)

        #expect(ran == Self.expectedPhases.count)
        #expect(events.map(\.phase) == Self.expectedPhases)
        // done is strictly increasing, stays within (0, total], and the final
        // event completes the build.
        let dones = events.map(\.done)
        #expect(zip(dones, dones.dropFirst()).allSatisfy { $0.0 < $0.1 })
        #expect(events.allSatisfy { $0.done > 0 && $0.done <= $0.total })
        #expect(events.last?.done == events.last?.total)
        // total is constant across all events and equals the sum of the weights.
        let total = stubs.reduce(0) { $0 + $1.work }
        #expect(events.allSatisfy { $0.total == total })
    }

    @Test func testBuildWithoutProgressRunsAllSteps() {
        var ran = 0
        let stubs = Self.expectedPhases.map { phase in
            TableBuilder.Step(phase: phase, work: 1) { ran += 1 }
        }
        TableBuilder.build(steps: stubs)
        #expect(ran == Self.expectedPhases.count)
    }

    @Test func testCnkPhaseSanityChecks() {
        // Traps if the binomial table no longer matches the coordinate spaces.
        TableBuilder.buildCnk()
    }
}
