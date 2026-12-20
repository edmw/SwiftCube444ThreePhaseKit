// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

/// The six face colors of a 4×4×4 cube, in facelet-string order `U`, `R`, `F`, `D`, `L`, `B`.
internal enum Color: UInt8, CaseIterable, Sendable {
    case U = 0
    case R
    case F
    case D
    case L
    case B

    var index: Int {
        Int(rawValue)
    }

    init?(index: Int) {
        guard (0..<6).contains(index) else {
            return nil
        }
        self.init(rawValue: UInt8(index))
    }

    /// The facelet-string character that represents this color.
    var character: Character {
        switch self {
        case .U: return "U"
        case .R: return "R"
        case .F: return "F"
        case .D: return "D"
        case .L: return "L"
        case .B: return "B"
        }
    }

    /// Maps a facelet-string character to its color, or `nil` if it is not a face color.
    static func color(for character: Character) -> Color? {
        switch character {
        case "U": return .U
        case "R": return .R
        case "F": return .F
        case "D": return .D
        case "L": return .L
        case "B": return .B
        default: return nil
        }
    }
}

/// The 96 facelet positions of a 4×4×4 cube: 16 per face, faces ordered `U`, `R`, `F`, `D`, `L`, `B`.
///
/// The raw value is the facelet index in the 96-character facelet string, so
/// `U1...U16` are `0...15`, `R1...R16` are `16...31`, and so on.
internal enum Facelet: UInt8, CaseIterable, Sendable {
    case U1 = 0, U2, U3, U4, U5, U6, U7, U8, U9, U10, U11, U12, U13, U14, U15, U16
    case R1 = 16, R2, R3, R4, R5, R6, R7, R8, R9, R10, R11, R12, R13, R14, R15, R16
    case F1 = 32, F2, F3, F4, F5, F6, F7, F8, F9, F10, F11, F12, F13, F14, F15, F16
    case D1 = 48, D2, D3, D4, D5, D6, D7, D8, D9, D10, D11, D12, D13, D14, D15, D16
    case L1 = 64, L2, L3, L4, L5, L6, L7, L8, L9, L10, L11, L12, L13, L14, L15, L16
    case B1 = 80, B2, B3, B4, B5, B6, B7, B8, B9, B10, B11, B12, B13, B14, B15, B16

    /// The number of facelets on a 4×4×4 cube.
    static let count = 96

    var index: Int {
        Int(rawValue)
    }

    init?(index: Int) {
        guard (0..<Self.count).contains(index) else {
            return nil
        }
        self.init(rawValue: UInt8(index))
    }

    /// The face (color) this facelet position belongs to.
    var face: Color {
        // Each face spans 16 consecutive facelets; `Color.allCases` is ordered U, R, F, D, L, B.
        Color.allCases[index / 16]
    }
}

/// Errors raised while converting a facelet string to its internal representation.
internal enum FaceletError: Error, Equatable {
    case invalidLength(expected: Int, actual: Int)
    case invalidCharacter(index: Int, character: Character)
    /// A wing-edge position holds two colors that no edge piece has.
    case unmatchedEdgeColors(index: Int, first: Character, second: Character)
    /// A corner position holds three colors that no corner cubie has
    /// (including a triplet with no U/D color, which no corner can have).
    case unmatchedCornerColors(index: Int, colors: String)
}

internal extension Facelet {
    /// Parses a 96-character facelet string into the internal color representation,
    /// where element `i` is the color of the facelet at index `i`.
    static func colors(from faceletString: String) throws -> [Color] {
        guard faceletString.count == Self.count else {
            throw FaceletError.invalidLength(expected: Self.count, actual: faceletString.count)
        }
        var colors: [Color] = []
        colors.reserveCapacity(Self.count)
        for (index, character) in faceletString.enumerated() {
            guard let color = Color.color(for: character) else {
                throw FaceletError.invalidCharacter(index: index, character: character)
            }
            colors.append(color)
        }
        return colors
    }

    /// Renders the internal color representation as a 96-character facelet string.
    static func string(from colors: [Color]) -> String {
        precondition(colors.count == Self.count, "Expected \(Self.count) colors, got \(colors.count)")
        return String(colors.map(\.character))
    }
}
