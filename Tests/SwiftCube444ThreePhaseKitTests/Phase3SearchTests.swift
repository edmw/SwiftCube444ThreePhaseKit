// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Testing

@testable import SwiftCube444ThreePhaseKit

/// Tests for the phase-3 IDA\* search (`Phase3Search.swift`).
///
/// The phase-3 search needs the full coordinate set: Center1/Center2 to generate the
/// phase-1/2 candidates, and Center3/Edge3 for the phase-3 coordinates themselves. The
/// suite builds those once (guarded) instead of per test.
@Suite(.serialized) struct Phase3SearchTests {

    // MARK: - Shared Table Setup

    private nonisolated(unsafe) static var tablesReady = false

    private static func ensureTables() async {
        guard !tablesReady else { return }
        tablesReady = true
        // Use the thread-safe TableStore to avoid races with other test suites
        TableStore.ensureTables()
    }

    // MARK: - Verification Helpers

    /// Replays a candidate's moves onto `base` and compares the realized state.
    private static func replaysTo(_ candidate: Phase3Search.Candidate, base: CubeState.FullCube) -> Bool {
        var replay = base
        for m in candidate.moves {
            replay.move(m)
        }
        var result = candidate.cube
        return replay.getCenter() == result.getCenter()
            && replay.getEdge() == result.getEdge()
            && replay.getCorner() == result.getCorner()
    }

    /// Whether the candidate's cube sits at the phase-3 goal (both coordinates at index 0),
    /// recomputed independently of the search's internal state.
    private static func isPhase3Solved(_ candidate: Phase3Search.Candidate) -> Bool {
        var cube = candidate.cube
        var e12 = Edge3()
        let eparity = e12.set(cube.getEdge())
        let ct3 = Center3(cube: cube.getCenter(),
                          eXcParity: eparity ^ cube.getCorner().getParity())
        return e12.get(10) == 0 && ct3.getct() == 0
    }

    /// Shared assertions every collected solution must satisfy.
    private static func verify(_ solution: Phase3Search.Candidate, base: CubeState.FullCube) {
        // The recorded lengths are consistent with the total value.
        #expect(solution.value == solution.length1 + solution.length2 + solution.length3)
        // Replaying the moves reproduces the solution's cube state.
        #expect(Self.replaysTo(solution, base: base))
        // The search goal (Edge3 and Center3 at index 0) holds for the realized cube.
        #expect(Self.isPhase3Solved(solution))
        // The wing edges are reducible (a solvable 3×3 reduction exists).
        var cube = solution.cube
        #expect(cube.getEdge().checkEdge())
    }

    // MARK: - Solved Cube

    @Test func testSolvedCubeFindsTrivialSolution() async throws {
        await Self.ensureTables()
        let solved = CubeState.FullCube()

        let phase2 = Phase2Search.search(phase1: Phase1Search.search(cube: solved))
        let solution = try #require(Phase3Search.search(phase2: phase2))

        Self.verify(solution, base: solved)

        // A solved cube is phase-3 optimal: the search needs no phase-3 moves and the
        // total value is zero. (The move list may still carry phase-1 symmetry finishing
        // moves, which belong to the phase-1 candidate, not to phase 3.)
        #expect(solution.value == 0)
        #expect(solution.length3 == 0)
    }

    // MARK: - Scrambled Cube

    @Test func testScrambledCubeSolvesEdgeAndCenter3() async throws {
        await Self.ensureTables()

        // Rw + Fw scramble the center and edge coordinates.
        var scramble = CubeState.FullCube()
        scramble.move(21) // Rw
        scramble.move(24) // Fw

        let phase2 = Phase2Search.search(phase1: Phase1Search.search(cube: scramble))
        let solution = try #require(Phase3Search.search(phase2: phase2))

        Self.verify(solution, base: scramble)

        // The solution cannot beat the best phase-2 lower bound.
        #expect(solution.value >= (phase2.first?.value ?? 0))
    }

    // MARK: - Direct IDA* Recursion

    @Test func testSearch3SolvesFromPhase2Candidate() async throws {
        await Self.ensureTables()

        var scramble = CubeState.FullCube()
        scramble.move(24) // Fw

        let phase2 = Phase2Search.search(phase1: Phase1Search.search(cube: scramble))
        let best = try #require(phase2.first)

        var cube = best.cube
        var e12 = Edge3()
        let eparity = e12.set(cube.getEdge())
        let ct3 = Center3(cube: cube.getCenter(),
                          eXcParity: eparity ^ cube.getCorner().getParity())
        let ct = ct3.getct()
        let edge = e12.get(10)
        let prun = Edge3.getprun(e12.getsym())

        var search = Phase3Search()
        search.prepare(cube: best.cube, moves: best.moves,
                       length1: best.length1, length2: best.length2,
                       sym: best.sym, add1: best.add1)

        // Widen the depth bound until the recursion finds a solution, mirroring the
        // driver's iterative relaxation.
        var found = false
        var successLength3 = 0
        var length3 = max(prun, 0)
        while length3 <= Phase3Search.initialMaxLength3 && !found {
            if search.search3(edge: edge, ct: ct, prun: prun, maxl: length3, lm: 20, depth: 0) {
                found = true
                successLength3 = length3
            }
            length3 += 1
        }
        try #require(found)

        let solution = search.makeCandidate(length3: successLength3,
                                            value: best.length1 + best.length2 + successLength3)
        Self.verify(solution, base: scramble)
    }

    // MARK: - Budget Overrides

    @Test func testZeroAttemptsFindsNoSolution() async throws {
        await Self.ensureTables()
        let solved = CubeState.FullCube()
        let phase2 = Phase2Search.search(phase1: Phase1Search.search(cube: solved))

        // With zero attempts no phase-2 candidate is ever tried, so phase 3
        // exhausts its length budget and returns nil.
        #expect(Phase3Search.search(phase2: phase2, maxAttempts: 0) == nil)
        // The default budget still solves the solved cube.
        #expect(Phase3Search.search(phase2: phase2) != nil)
    }
}
