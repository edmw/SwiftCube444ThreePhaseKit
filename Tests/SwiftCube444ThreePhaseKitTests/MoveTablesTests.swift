// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Testing

@testable import SwiftCube444ThreePhaseKit

@Suite struct MoveTablesTests {

    @Test func testMoveIndexSpace() {
        #expect(Move.count == 36)
        #expect(Move.allCases.count == 36)
        for (index, move) in Move.allCases.enumerated() {
            #expect(move.index == index)
            #expect(Move(index: index) == move)
        }
        #expect(Move.Ux1.index == 0)
        #expect(Move.Bx3.index == 17)
        #expect(Move.Uw1.index == 18)
        #expect(Move.Bw3.index == 35)
        #expect(Move(index: 36) == nil)
        #expect(Move(index: -1) == nil)
    }

    @Test func testMove2stdMatchesReference() {
        // The 18 outer moves, then Uw2, Rw, Rw2, Rw', Fw2, Dw2, Lw, Lw2, Lw', Bw2, then EOM.
        let expected = [
            0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17,
            19, 21, 22, 23, 25, 28, 30, 31, 32, 34,
            36,
        ]
        #expect(MoveTables.move2std == expected)
        #expect(MoveTables.move2std.count == 29)
        #expect(MoveTables.move2std[28] == MoveTables.endOfMoves)
        // Real moves must be valid, strictly increasing canonical indices.
        let real = MoveTables.move2std[0..<28]
        #expect(zip(real, real.dropFirst()).allSatisfy { $0.0 < $0.1 })
        #expect(real.allSatisfy { (0..<Move.count).contains($0) })
    }

    @Test func testMove3stdMatchesReference() {
        // U, U2, U', R2, F, F2, F', D, D2, D', L2, B, B2, B', then the six wide half-turns, then EOM.
        let expected = [
            0, 1, 2, 4, 6, 7, 8, 9, 10, 11, 13, 15, 16, 17,
            19, 22, 25, 28, 31, 34,
            36,
        ]
        #expect(MoveTables.move3std == expected)
        #expect(MoveTables.move3std.count == 21)
        #expect(MoveTables.move3std[20] == MoveTables.endOfMoves)
        let real = MoveTables.move3std[0..<20]
        #expect(zip(real, real.dropFirst()).allSatisfy { $0.0 < $0.1 })
        #expect(real.allSatisfy { (0..<Move.count).contains($0) })
    }

    @Test func testCkmvShapeAndSentinelRow() {
        #expect(MoveTables.ckmv.count == 37)
        #expect(MoveTables.ckmv.allSatisfy { $0.count == 36 })
        #expect(MoveTables.ckmv[36].allSatisfy { !$0 })
    }

    @Test func testCkmvSameFaceMovesAreRedundant() {
        for face in 0..<12 {
            for power1 in 0..<3 {
                for power2 in 0..<3 {
                    #expect(MoveTables.ckmv[face * 3 + power1][face * 3 + power2])
                }
            }
        }
    }

    @Test func testCkmvAxisOrderRules() {
        // Same axis, canonical order: the earlier face's move makes the later one redundant.
        #expect(MoveTables.ckmv[Move.Dx1.index][Move.Ux1.index]) // U after D
        #expect(!MoveTables.ckmv[Move.Ux1.index][Move.Dx1.index]) // D after U
        #expect(MoveTables.ckmv[Move.Lx1.index][Move.Rx1.index]) // R after L
        #expect(!MoveTables.ckmv[Move.Rx1.index][Move.Lx1.index]) // L after R
        #expect(MoveTables.ckmv[Move.Bx3.index][Move.Fx3.index]) // F after B
        // Wide moves commute with outer moves of the same axis.
        #expect(MoveTables.ckmv[Move.Uw2.index][Move.Dx1.index]) // D after Uw2
        #expect(!MoveTables.ckmv[Move.Dx1.index][Move.Uw2.index]) // Uw2 after D
        // Different axes are never redundant.
        #expect(!MoveTables.ckmv[Move.Ux1.index][Move.Rx1.index])
        #expect(!MoveTables.ckmv[Move.Fx1.index][Move.Ux1.index])
    }

    @Test func testCkmv2MatchesReference() {
        #expect(MoveTables.ckmv2.count == 29)
        #expect(MoveTables.ckmv2.allSatisfy { $0.count == 28 })
        #expect(MoveTables.ckmv2[28].allSatisfy { !$0 })
        for i in 0..<29 {
            for j in 0..<28 {
                #expect(
                    MoveTables.ckmv2[i][j]
                        == MoveTables.ckmv[MoveTables.move2std[i]][MoveTables.move2std[j]],
                    "ckmv2[\(i)][\(j)] mismatch"
                )
            }
        }
        // Spot checks: U2 after U redundant; Rw after Uw2 not; Rw2 after Rw redundant.
        #expect(MoveTables.ckmv2[0][1])
        #expect(!MoveTables.ckmv2[18][19])
        #expect(MoveTables.ckmv2[19][20])
    }

    @Test func testCkmv3MatchesReference() {
        #expect(MoveTables.ckmv3.count == 21)
        #expect(MoveTables.ckmv3.allSatisfy { $0.count == 20 })
        #expect(MoveTables.ckmv3[20].allSatisfy { !$0 })
        for i in 0..<21 {
            for j in 0..<20 {
                #expect(
                    MoveTables.ckmv3[i][j]
                        == MoveTables.ckmv[MoveTables.move3std[i]][MoveTables.move3std[j]],
                    "ckmv3[\(i)][\(j)] mismatch"
                )
            }
        }
        // Spot checks: U2 after U redundant; F after R2 not; R2 after L2 redundant.
        #expect(MoveTables.ckmv3[0][1])
        #expect(!MoveTables.ckmv3[3][4])
        #expect(MoveTables.ckmv3[10][3])
        #expect(!MoveTables.ckmv3[3][10])
    }

    @Test func testSkipAxisMatchesReference() {
        // skipAxis[i] is the end of i's face run; the last face's run reaches the sentinel.
        let expected = [
            2, 2, 2, 5, 5, 5, 8, 8, 8, 11, 11, 11, 14, 14, 14, 17, 17, 17,
            20, 20, 20, 23, 23, 23, 26, 26, 26, 29, 29, 29, 32, 32, 32,
            36, 36, 36,
        ]
        #expect(MoveTables.skipAxis == expected)
    }

    @Test func testSkipAxis2MatchesReference() {
        // Phase-2 face runs: six outer triples, then Uw2 | Rw-triple | Fw2 | Dw2 | Lw-triple | Bw2.
        let expected = [
            2, 2, 2, 5, 5, 5, 8, 8, 8, 11, 11, 11, 14, 14, 14, 17, 17, 17,
            18, 21, 21, 21, 22, 23, 26, 26, 26, 28,
        ]
        #expect(MoveTables.skipAxis2 == expected)
    }

    @Test func testSkipAxis3MatchesReference() {
        // Phase-3 face runs: U-triple | R2 | F-triple | D-triple | L2 | B-triple | six wide half-turns.
        let expected = [
            2, 2, 2, 3, 6, 6, 6, 9, 9, 9, 10, 13, 13, 13, 14, 15, 16, 17, 18, 20,
        ]
        #expect(MoveTables.skipAxis3 == expected)
    }
}
