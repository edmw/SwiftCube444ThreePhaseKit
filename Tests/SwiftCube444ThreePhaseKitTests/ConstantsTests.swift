// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Testing

@testable import SwiftCube444ThreePhaseKit

@Suite struct ConstantsTests {

    @Test func testCenterFaceletIndices() {
        #expect(Constants.centerFacelet.count == 24)
        #expect(Set(Constants.centerFacelet).count == 24)
        #expect(Constants.centerFacelet.allSatisfy { (0..<96).contains($0) })
        // Each group of four is the inner 2×2 of one face; the groups are ordered
        // U, D, F, B, R, L (Color indices 0, 3, 2, 5, 1, 4).
        let faceOrder = [0, 3, 2, 5, 1, 4]
        for (group, face) in faceOrder.enumerated() {
            let expected = Set([face * 16 + 5, face * 16 + 6, face * 16 + 9, face * 16 + 10])
            let actual = Set(Constants.centerFacelet[(group * 4)...((group + 1) * 4 - 1)])
            #expect(actual == expected, "centerFacelet group \(group) mismatch")
        }
    }

    @Test func testEdgeFaceletIndices() {
        #expect(Constants.edgeFacelet.count == 24)
        for edge in Constants.edgeFacelet {
            #expect(edge.count == 2)
            #expect(edge.allSatisfy { (0..<96).contains($0) })
            // The two facelets of a wing edge lie on different faces.
            #expect(edge[0] / 16 != edge[1] / 16)
        }
        #expect(Set(Constants.edgeFacelet.map { Set($0) }).count == 24)
    }

    @Test func testCornerFaceletIndices() {
        #expect(Constants.cornerFacelet.count == 8)
        for corner in Constants.cornerFacelet {
            #expect(corner.count == 3)
            #expect(corner.allSatisfy { (0..<96).contains($0) })
            // The three facelets of a corner lie on three different faces.
            #expect(Set(corner.map { $0 / 16 }).count == 3)
        }
        #expect(Set(Constants.cornerFacelet.map { Set($0) }).count == 8)
    }

    @Test func test333ConversionMappings() {
        #expect(Constants.center333Map == [0, 4, 2, 1, 5, 3])
        #expect(Set(Constants.center333Map) == Set(0..<6))

        #expect(Constants.edge333Map.count == 24)
        #expect(Constants.edge333Map.allSatisfy { (0..<54).contains($0) })
        // The 24 wing edges map onto the 24 distinct 3×3 edge facelets.
        #expect(Set(Constants.edge333Map).count == 24)

        #expect(Constants.edge333Color.count == 12)
        #expect(
            Constants.edge333Color.allSatisfy {
                $0.count == 2 && $0[0] != $0[1] && $0.allSatisfy { (0..<6).contains($0) }
            }
        )
        #expect(Set(Constants.edge333Color.map { Set($0) }).count == 12)

        #expect(Constants.corner333Facelet.count == 8)
        #expect(
            Constants.corner333Facelet.allSatisfy {
                $0.count == 3 && $0.allSatisfy { (0..<54).contains($0) }
            }
        )
    }

    @Test func testBinomialCoefficients() {
        #expect(Constants.cnk.count == 25)
        #expect(Constants.cnk.allSatisfy { $0.count == 25 })
        #expect(Constants.cnk[0][0] == 1)
        #expect(Constants.cnk[4][2] == 6) // C(4, 2)
        #expect(Constants.cnk[10][5] == 252) // C(10, 5)
        #expect(Constants.cnk[24][12] == 2704156) // C(24, 12)
        // Pascal's rule and the boundary conditions.
        for n in 0..<25 {
            #expect(Constants.cnk[n][0] == 1)
            #expect(Constants.cnk[n][n] == 1)
            if n >= 2 {
                for k in 1..<n {
                    #expect(
                        Constants.cnk[n][k] == Constants.cnk[n - 1][k - 1] + Constants.cnk[n - 1][k],
                        "cnk[\(n)][\(k)] violates Pascal's rule"
                    )
                }
            }
        }
    }

    @Test func testFactorials() {
        #expect(Constants.fact.count == 13)
        #expect(Constants.fact[0] == 1)
        #expect(Constants.fact[5] == 120)
        #expect(Constants.fact[12] == 479001600)
        for n in 1..<13 {
            #expect(Constants.fact[n] == Constants.fact[n - 1] * n)
        }
    }

    @Test func testRotationGeneratorsArePermutations() {
        #expect(Constants.rotGenerators.count == 4)
        for generator in Constants.rotGenerators {
            #expect(generator.count == 24)
            #expect(Set(generator) == Set(0..<24))
        }
    }

    @Test func testRotationGeneratorsGenerateGroupOfOrder48() {
        let generators = Constants.rotGenerators

        func compose(_ first: [Int], _ second: [Int]) -> [Int] {
            (0..<24).map { second[first[$0]] }
        }

        var seen = Set<[Int]>()
        var frontier: [[Int]] = [Array(0..<24)]
        while !frontier.isEmpty {
            var next: [[Int]] = []
            for element in frontier {
                for generator in generators {
                    let candidate = compose(element, generator)
                    if seen.insert(candidate).inserted {
                        next.append(candidate)
                    }
                }
            }
            frontier = next
        }
        #expect(seen.count == 48)
    }

    @Test func testRotationTables() {
        #expect(Constants.move2rot.count == 9)
        #expect(Constants.move2rot.allSatisfy { (0..<48).contains($0) })
        #expect(Constants.rot2str.count == 48)
        #expect(Constants.rot2str[1] == "y2")
        #expect(Constants.rot2str[2] == "x")
        #expect(Constants.rot2str[35] == "y")
    }

    @Test func testMoveNames() {
        #expect(Constants.move2str.count == 36)
        #expect(Constants.move2str[0] == "U  ")
        #expect(Constants.move2str[18] == "Uw ")
        #expect(Constants.move2str[19] == "Uw2")
        #expect(Constants.move2str[35] == "Bw'")
        #expect(Constants.move2str.allSatisfy { $0.count == 3 })
    }
}
