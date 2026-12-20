// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Testing

@testable import SwiftCube444ThreePhaseKit

/// Parsing and replay invariants of the internal cube model.
@Suite struct CubeStateReplayTests {

    /// The solved cube as a 96-character facelet string (16 per face, URFDLB).
    private static let solvedFacelets =
        String(repeating: "U", count: 16) + String(repeating: "R", count: 16)
        + String(repeating: "F", count: 16) + String(repeating: "D", count: 16)
        + String(repeating: "L", count: 16) + String(repeating: "B", count: 16)

    @Test func parsingSolvedStringReproducesSolvedCube() throws {
        let fromString = try CubeState.FullCube(faceletString: Self.solvedFacelets)
        var parsed = fromString
        var reference = CubeState.FullCube()
        #expect(parsed.getCenter() == reference.getCenter())
        #expect(parsed.getEdge() == reference.getEdge())
        #expect(parsed.getCorner() == reference.getCorner())
        #expect(fromString.to333Facelet() == reference.to333Facelet())
        #expect(fromString.isValid())
    }

    @Test func moveAndInverseReturnToStart() throws {
        var cube = try CubeState.FullCube(faceletString: Self.solvedFacelets)
        let start = cube.toFaceletString()
        // A few outer and wide moves, each followed by its inverse power.
        for m in [0, 7, 21, 24, 35] {
            cube.move(m)
            cube.move(m / 3 * 3 + (2 - m % 3))
        }
        #expect(cube.toFaceletString() == start)
    }

    @Test func renderedTokensParseBackAndReplay() throws {
        var cube = try CubeState.FullCube(faceletString: Self.solvedFacelets)
        let start = cube.toFaceletString()
        let tokens = ["Fw", "Rw2", "U'", "D2", "Bw'"]
        for token in tokens {
            let m = try #require(SolverTestSupport.parseFaceMove(token))
            cube.move(m)
        }
        // The inverted sequence in reverse order restores the start state.
        for token in tokens.reversed() {
            let m = try #require(SolverTestSupport.parseFaceMove(token))
            cube.move(m / 3 * 3 + (2 - m % 3))
        }
        #expect(cube.toFaceletString() == start)
    }
}
