// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Testing

@testable import SwiftCube444ThreePhaseKit

@Suite struct RandomTests {

    @Test func testFaceletStringShapeAndColorCounts() {
        for _ in 0..<20 {
            let faceletString = Random.faceletString()
            #expect(faceletString.count == Facelet.count)
            var counts = [Character: Int]()
            for character in faceletString {
                counts[character, default: 0] += 1
            }
            // A 4×4×4 has 16 facelets per color.
            #expect(counts.count == 6)
            for (_, count) in counts {
                #expect(count == 16)
            }
        }
    }

    @Test func testFaceletStringIsLegal() {
        // Every generated state must parse and pass the internal legality check
        // (permutation parity, orientation invariants, center color counts).
        for _ in 0..<200 {
            let faceletString = Random.faceletString()
            let cube = try? CubeState.FullCube(faceletString: faceletString)
            #expect(cube != nil)
            #expect(cube?.isValid() == true)
        }
    }

    @Test func testFaceletStringVaries() {
        // Successive draws should (almost surely) differ; the generator is not
        // constant.
        let first = Random.faceletString()
        let second = Random.faceletString()
        #expect(first != second)
    }
}
