// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation
import Testing

@testable import SwiftCube444ThreePhaseKit

/// Tests for the phase-1 IDA\* search (`Phase1Search.swift`).
///
/// The phase-1 search only needs the Center1 and Center2 tables, so the suite builds
/// those once (guarded) instead of the full table set.
@Suite(.serialized) struct Phase1SearchTests {

    // MARK: - Shared Table Setup

    private nonisolated(unsafe) static var tablesReady = false

    private static func ensureTables() async {
        guard !tablesReady else { return }
        tablesReady = true
        // Use the thread-safe TableStore to avoid races with other test suites
        TableStore.ensureTables()
    }

    /// Recomputes a candidate's phase-2 pruning value independently of the search.
    private static func phase2Value(_ candidate: Phase1Search.Candidate) -> Int {
        var cube = candidate.cube
        let ct2 = Center2(cube: cube.getCenter(), edgeParity: cube.getEdge().getParity())
        return Int(Center2.ctprun[ct2.getct() * 70 + ct2.getrl()])
    }

    /// Replays a candidate's moves onto `base` and compares the realized state.
    private static func replaysTo(_ candidate: Phase1Search.Candidate, base: CubeState.FullCube) -> Bool {
        var replay = base
        for m in candidate.moves {
            replay.move(m)
        }
        var result = candidate.cube
        return replay.getCenter() == result.getCenter()
            && replay.getEdge() == result.getEdge()
            && replay.getCorner() == result.getCorner()
    }

    // MARK: - Solved Cube

    @Test func testSolvedCubeFindsOptimalCandidates() async {
        await Self.ensureTables()
        let solved = CubeState.FullCube()

        let candidates = Phase1Search.search(cube: solved)

        // The heap is capped and ordered best-first.
        #expect(!candidates.isEmpty)
        #expect(candidates.count <= Phase1Search.maxCandidates)
        let values = candidates.map(\.value)
        #expect(values == values.sorted())

        // A solved cube is phase-1 optimal: the three orientations each yield a
        // zero-length phase-1 solution scoring value 0.
        #expect(candidates.first?.value == 0)
        #expect(candidates.contains { $0.value == 0 && $0.length1 == 0 })

        // Every candidate's value matches an independent phase-2 recomputation, and
        // replaying its moves reproduces its cube state.
        for candidate in candidates {
            #expect(candidate.value == candidate.length1 + Self.phase2Value(candidate))
            #expect(Self.replaysTo(candidate, base: solved))
        }
    }

    // MARK: - Scrambled Cube (primitive, single orientation)

    @Test func testPhase1SolvesCenter1Coordinate() async throws {
        await Self.ensureTables()

        // Fw moves U/D-colored centers off the U/D faces, so the Center1 coordinate
        // (urf = 0) is genuinely unsolved: its pruning distance is > 0.
        var scramble = CubeState.FullCube()
        scramble.move(24) // Fw
        var probe = scramble
        let ud = Center1(cube: probe.getCenter(), urf: 0).getsym()
        let udprun = Int(Center1.csprun[ud >> 6])
        #expect(udprun > 0)

        // Search the ud orientation, widening the depth budget until solutions appear.
        var search = Phase1Search(cube: scramble)
        var candidates: [Phase1Search.Candidate] = []
        var length1 = udprun
        while length1 < udprun + 6 && candidates.isEmpty {
            search.setLength1(length1)
            _ = search.search1(ct: ud >> 6, sym: ud & 0x3f, maxl: length1, lm: -1, depth: 0)
            candidates = search.solutions()
            length1 += 1
        }
        try #require(!candidates.isEmpty)

        for candidate in candidates {
            // The phase-1 moves alone (finishing moves excluded) solve Center1.
            var replay = scramble
            for i in 0..<candidate.length1 {
                replay.move(candidate.moves[i])
            }
            let solvedUd = Center1(cube: replay.getCenter(), urf: 0).getsym()
            #expect(solvedUd >> 6 == 0)

            #expect(candidate.value == candidate.length1 + Self.phase2Value(candidate))
            #expect(Self.replaysTo(candidate, base: scramble))
        }
    }

    // MARK: - Scrambled Cube (entry point)

    @Test func testScrambledCubeCandidatesAreConsistent() async {
        await Self.ensureTables()

        // Rw + Fw scramble the center coordinate; phase 1 needs at least two moves.
        var scramble = CubeState.FullCube()
        scramble.move(21) // Rw
        scramble.move(24) // Fw

        let candidates = Phase1Search.search(cube: scramble)

        #expect(!candidates.isEmpty)
        #expect(candidates.count <= Phase1Search.maxCandidates)
        let values = candidates.map(\.value)
        #expect(values == values.sorted())

        // The best candidate cannot beat the phase-1 pruning lower bound.
        var probe = scramble
        let ud = Center1(cube: probe.getCenter(), urf: 0).getsym()
        let lowerBound = Int(Center1.csprun[ud >> 6])
        #expect((candidates.first?.value ?? 0) >= lowerBound)

        for candidate in candidates {
            #expect(candidate.value == candidate.length1 + Self.phase2Value(candidate))
            #expect(Self.replaysTo(candidate, base: scramble))
        }
    }

    // MARK: - Budget Overrides

    @Test func testSearchRespectsBudgetOverrides() async {
        await Self.ensureTables()

        var scramble = CubeState.FullCube()
        scramble.move(21) // Rw
        scramble.move(24) // Fw

        // A tiny budget stops the search early and caps the beam.
        let narrow = Phase1Search.search(cube: scramble, maxSolutions: 10, maxCandidates: 5)
        #expect(!narrow.isEmpty)
        #expect(narrow.count <= 5)

        // A wider beam keeps more candidates; collection order is identical, so the
        // wider run retains at least as many.
        let wide = Phase1Search.search(cube: scramble, maxCandidates: 50)
        #expect(wide.count <= 50)
        #expect(wide.count >= narrow.count)
    }
}
