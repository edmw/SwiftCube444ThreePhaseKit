// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Testing

@testable import SwiftCube444ThreePhaseKit

/// Tests for the phase-2 IDA\* search (`Phase2Search.swift`).
///
/// The phase-2 search needs the full coordinate set: Center1/Center2 to generate the
/// phase-1 candidates, and Center3/Edge3 to score the collected phase-2 candidates. The
/// suite builds those once (guarded) instead of per test.
@Suite(.serialized) struct Phase2SearchTests {

    // MARK: - Shared Table Setup

    private nonisolated(unsafe) static var tablesReady = false

    private static func ensureTables() async {
        guard !tablesReady else { return }
        tablesReady = true
        // Use the thread-safe TableStore to avoid races with other test suites
        TableStore.ensureTables()
    }

    // MARK: - Verification Helpers

    /// Recomputes a candidate's value from its realized cube, independently of the search.
    ///
    /// Mirrors the scoring in `Phase2Search.collect`: the phase-3 pruning values are
    /// derived from the candidate's own edge/center/corner state.
    private static func recomputedValue(_ candidate: Phase2Search.Candidate) -> Int {
        var cube = candidate.cube
        var e12 = Edge3()
        let eparity = e12.set(cube.getEdge())
        let ct3 = Center3(cube: cube.getCenter(), eXcParity: eparity ^ cube.getCorner().getParity())
        let prun3 = Int(Center3.prun[ct3.getct()])
        let prunEdge = Edge3.getprun(e12.getsym())
        return candidate.length1 + candidate.length2 + max(prunEdge, prun3)
    }

    /// Replays a candidate's moves onto `base` and compares the realized state.
    private static func replaysTo(_ candidate: Phase2Search.Candidate, base: CubeState.FullCube) -> Bool {
        var replay = base
        for m in candidate.moves {
            replay.move(m)
        }
        var result = candidate.cube
        return replay.getCenter() == result.getCenter()
            && replay.getEdge() == result.getEdge()
            && replay.getCorner() == result.getCorner()
    }

    /// Shared assertions every collected candidate must satisfy.
    private static func verify(_ candidates: [Phase2Search.Candidate], base: CubeState.FullCube) {
        #expect(!candidates.isEmpty)
        #expect(candidates.count <= Phase2Search.maxSolutions)
        let values = candidates.map(\.value)
        #expect(values == values.sorted())

        for candidate in candidates {
            // The value matches an independent recomputation from the realized cube.
            #expect(candidate.value == Self.recomputedValue(candidate))
            // Replaying the moves reproduces the candidate's cube state.
            #expect(Self.replaysTo(candidate, base: base))
            // The wing edges are reducible (the `checkEdge` gate in `collect`).
            var cube = candidate.cube
            #expect(cube.getEdge().checkEdge())
            // The stored lengths are consistent with the move sequence.
            #expect(candidate.length1 >= 0)
            #expect(candidate.length2 >= 0)
            #expect(candidate.moves.count >= candidate.length1 + candidate.length2)
        }
    }

    // MARK: - Solved Cube

    @Test func testSolvedCubeFindsOptimalCandidates() async {
        await Self.ensureTables()
        let solved = CubeState.FullCube()

        let candidates = Phase2Search.search(phase1: Phase1Search.search(cube: solved))

        Self.verify(candidates, base: solved)

        // A solved cube is phase-1 optimal: the empty phase-1 path scores value 0, and
        // phase 2 needs no moves, so the best candidate has value 0.
        #expect(candidates.first?.value == 0)
        #expect(candidates.contains { $0.value == 0 && $0.length1 == 0 && $0.length2 == 0 })
    }

    // MARK: - Scrambled Cube

    @Test func testScrambledCubeSolvesCenter2() async {
        await Self.ensureTables()

        // Rw + Fw scramble the center coordinate; phase 1 needs at least two moves.
        var scramble = CubeState.FullCube()
        scramble.move(21) // Rw
        scramble.move(24) // Fw

        let candidates = Phase2Search.search(phase1: Phase1Search.search(cube: scramble))

        Self.verify(candidates, base: scramble)

        // The best candidate cannot beat the phase-1 lower bound (value >= best phase-1 value).
        let phase1 = Phase1Search.search(cube: scramble)
        #expect((candidates.first?.value ?? 0) >= (phase1.first?.value ?? 0))
    }

    // MARK: - Direct IDA* Recursion

    @Test func testSearch2SolvesFromPhase1Candidate() async throws {
        await Self.ensureTables()

        var scramble = CubeState.FullCube()
        scramble.move(24) // Fw

        let phase1 = Phase1Search.search(cube: scramble)
        let best = try #require(phase1.first)

        // Drive the IDA* recursion directly from the best candidate's Center2 state.
        var search = Phase2Search()
        var cube = best.cube
        let ct2 = Center2(cube: cube.getCenter(), edgeParity: cube.getEdge().getParity())
        let length2 = max(0, 9 - best.length1)
        search.prepare(cube: best.cube, moves: best.moves, length1: best.length1, length2: length2,
                       sym: best.sym, add1: best.add1)

        let found = search.search2(ct: ct2.getct(), rl: ct2.getrl(), maxl: length2, lm: 28, depth: 0)
        let solutions = search.solutions()

        // Either the recursion hit the 100-solution budget, or it collected some solutions.
        #expect(found == (solutions.count == Phase2Search.maxSolutions))
        if !solutions.isEmpty {
            Self.verify(solutions, base: scramble)
        }
    }
}
