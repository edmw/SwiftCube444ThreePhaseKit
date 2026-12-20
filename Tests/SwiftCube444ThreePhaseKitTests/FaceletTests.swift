// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Testing

@testable import SwiftCube444ThreePhaseKit

@Suite struct FaceletTests {

    /// A solved 4×4×4 state as a 96-character facelet string: 16 stickers per face, U R F D L B.
    private var solvedFaceletString: String {
        ["U", "R", "F", "D", "L", "B"]
            .map { String(repeating: $0, count: 16) }
            .joined()
    }

    @Test func testFaceletRoundtrip() throws {
        let faceletString = solvedFaceletString
        #expect(faceletString.count == 96)

        let colors = try Facelet.colors(from: faceletString)
        #expect(colors.count == 96)

        let rendered = Facelet.string(from: colors)
        #expect(rendered == faceletString, "String → [Color] → String roundtrip failed")
    }

    @Test func testFaceletRoundtripPreservesScrambledState() throws {
        // A valid (16 of each color) but non-solved facelet string.
        let scrambled =
            String(repeating: "U", count: 8) + String(repeating: "R", count: 16)
            + String(repeating: "F", count: 16) + String(repeating: "D", count: 16)
            + String(repeating: "L", count: 16) + String(repeating: "B", count: 16)
            + String(repeating: "U", count: 8)

        let colors = try Facelet.colors(from: scrambled)
        #expect(Facelet.string(from: colors) == scrambled)
    }

    @Test func testColorsMatchFaceLayout() throws {
        let colors = try Facelet.colors(from: solvedFaceletString)
        // Each face occupies 16 consecutive positions with its own color.
        for (faceIndex, face) in Color.allCases.enumerated() {
            let range = (faceIndex * 16)..<((faceIndex + 1) * 16)
            for index in range {
                #expect(colors[index] == face, "Position \(index) should be \(face)")
            }
        }
    }

    @Test func testInvalidLengthThrows() {
        #expect(throws: FaceletError.invalidLength(expected: 96, actual: 5)) {
            _ = try Facelet.colors(from: "URFDB")
        }
    }

    @Test func testInvalidCharacterThrows() {
        let bad = String(repeating: "X", count: 96)
        #expect(throws: FaceletError.invalidCharacter(index: 0, character: "X")) {
            _ = try Facelet.colors(from: bad)
        }
    }

    @Test func testFaceletIndexRoundtrip() {
        #expect(Facelet.allCases.count == 96)
        for facelet in Facelet.allCases {
            #expect(Facelet(index: facelet.index) == facelet)
        }
        #expect(Facelet(index: 0) == .U1)
        #expect(Facelet(index: 95) == .B16)
        #expect(Facelet(index: 96) == nil)
        #expect(Facelet(index: -1) == nil)
    }

    @Test func testFaceletFace() {
        #expect(Facelet.U1.face == .U)
        #expect(Facelet.U16.face == .U)
        #expect(Facelet.R1.face == .R)
        #expect(Facelet.F5.face == .F)
        #expect(Facelet.D16.face == .D)
        #expect(Facelet.L1.face == .L)
        #expect(Facelet.B10.face == .B)
    }

    @Test func testColorCharacterMapping() {
        for color in Color.allCases {
            #expect(Color.color(for: color.character) == color)
        }
        #expect(Color.color(for: "X") == nil)
        #expect(Color.U.index == 0)
        #expect(Color.B.index == 5)
    }
}
