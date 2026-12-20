// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

/// Shared constants for the 4×4×4 three-phase (TPR) solver.
///
/// The data tables mirror the TPR reference implementation (MIT, Chen Shuang);
/// All facelet indices refer to the 96-facelet layout of
/// the `Facelet` enum (`U1...B16`, 16 facelets per face, faces ordered U, R, F, D, L, B).
internal enum Constants {

    // MARK: - Center / Edge / Corner facelet indices (4×4)

    /// Facelet indices of the 24 X-centers (the inner 2×2 of each face), ordered
    /// U, D, F, B, R, L — four centers per face.
    static let centerFacelet: [Int] = [
        5, 6, 10, 9, // U
        53, 54, 58, 57, // D
        37, 38, 42, 41, // F
        85, 86, 90, 89, // B
        21, 22, 26, 25, // R
        69, 70, 74, 73, // L
    ]

    /// Facelet index pairs of the 24 wing edges; the two facelets of an edge lie
    /// on different faces.
    static let edgeFacelet: [[Int]] = [
        [13, 33], [4, 65], [2, 81], [11, 17], [61, 94], [52, 78],
        [50, 46], [59, 30], [75, 40], [68, 87], [27, 88], [20, 39],
        [34, 14], [66, 8], [82, 1], [18, 7], [93, 62], [77, 56],
        [45, 49], [29, 55], [36, 71], [91, 72], [84, 23], [43, 24],
    ]

    /// Facelet index triples of the 8 corners; the three facelets of a corner lie
    /// on three different faces.
    static let cornerFacelet: [[Int]] = [
        [15, 16, 35], [12, 32, 67], [0, 64, 83], [3, 80, 19],
        [51, 47, 28], [48, 79, 44], [60, 95, 76], [63, 31, 92],
    ]

    // MARK: - 3×3 conversion mappings

    /// Maps each 3×3 face (in U, R, F, D, L, B order) to the index of its X-center
    /// group within `centerFacelet` (which is ordered U, D, F, B, R, L).
    static let center333Map: [Int] = [0, 4, 2, 1, 5, 3]

    /// 3×3 facelet index of each of the 24 wing edges, used by `to333Facelet()`.
    static let edge333Map: [Int] = [
        19, 37, 46, 10, 52, 43, 25, 16, 21, 50, 48, 23,
        7, 3, 1, 5, 34, 30, 28, 32, 41, 39, 14, 12,
    ]

    /// The two face colors (as `Color` indices) of each of the 12 distinct 3×3
    /// edge cubies.
    static let edge333Color: [[Int]] = [
        [2, 0], [4, 0], [5, 0], [1, 0], [5, 3], [4, 3],
        [2, 3], [1, 3], [2, 4], [5, 4], [5, 1], [2, 1],
    ]

    /// 3×3 facelet index triples of the 8 corners, used by `to333Facelet()`.
    static let corner333Facelet: [[Int]] = [
        [8, 9, 20], [6, 18, 38], [0, 36, 47], [2, 45, 11],
        [29, 26, 15], [27, 44, 24], [33, 53, 42], [35, 17, 51],
    ]

    // MARK: - Combinatorics

    /// `Cnk[25][25]`: binomial coefficients (Pascal's triangle), `cnk[n][k] = C(n, k)`.
    static let cnk: [[Int]] = {
        var table = Array(repeating: Array(repeating: 0, count: 25), count: 25)
        for n in 0..<25 {
            table[n][n] = 1
            table[n][0] = 1
        }
        for n in 1..<25 {
            for k in 1...n {
                table[n][k] = table[n - 1][k] + table[n - 1][k - 1]
            }
        }
        return table
    }()

    /// `fact[13]`: factorials, `fact[n] = n!` for `n` in `0...12`.
    static let fact: [Int] = {
        var table = Array(repeating: 1, count: 13)
        for n in 0..<12 {
            table[n + 1] = table[n] * (n + 1)
        }
        return table
    }()

    // MARK: - Rotation generators

    /// The four rotation generators of the 48-element center symmetry group,
    /// mirroring `Center1.rot(_:)` in the TPR reference. Each generator is a
    /// permutation of the 24 X-center positions, expressed as `position -> piece`:
    /// `generator[i]` is the X-center that ends up at position `i`. Applying a
    /// generator to a center state `ct` yields `newCT[i] = ct[generator[i]]`.
    static let rotGenerators: [[Int]] = [
        [2, 3, 0, 1, 6, 7, 4, 5, 12, 13, 14, 15, 8, 9, 10, 11, 20, 21, 22, 23, 16, 17, 18, 19],
        [8, 9, 10, 11, 14, 15, 12, 13, 4, 5, 6, 7, 2, 3, 0, 1, 19, 16, 17, 18, 21, 22, 23, 20],
        [1, 0, 3, 2, 5, 4, 7, 6, 9, 8, 11, 10, 13, 12, 15, 14, 21, 20, 23, 22, 17, 16, 19, 18],
        [11, 8, 9, 10, 15, 12, 13, 14, 19, 16, 17, 18, 21, 22, 23, 20, 2, 3, 0, 1, 4, 5, 6, 7],
    ]

    /// Maps a wide move, offset by `dx1` (27), to the rotation (symmetry index) it
    /// induces; used to convert moves into cube rotations when reconstructing a
    /// solution. See `FullCube.move2rot` in the TPR reference.
    static let move2rot: [Int] = [35, 1, 34, 2, 4, 6, 22, 5, 19]

    /// Rotation names for the 48 symmetry indices.
    static let rot2str: [String] = [
        "", "y2", "x", "x y2", "x2", "z2", "x'", "x' y2", "", "", "", "", "", "", "", "",
        "y z", "y' z'", "y2 z", "z'", "y' z", "y z'", "z", "z y2", "", "", "", "", "", "", "", "",
        "y' x'", "y x", "y'", "y", "y' x", "y x'", "y z2", "y' z2", "", "", "", "", "", "", "", "",
    ]

    // MARK: - Move constants

    /// Move names in the canonical 36-move order (`Ux1...Bw3`), padded to three
    /// characters for aligned output.
    static let move2str: [String] = [
        "U  ", "U2 ", "U' ", "R  ", "R2 ", "R' ", "F  ", "F2 ", "F' ",
        "D  ", "D2 ", "D' ", "L  ", "L2 ", "L' ", "B  ", "B2 ", "B' ",
        "Uw ", "Uw2", "Uw'", "Rw ", "Rw2", "Rw'", "Fw ", "Fw2", "Fw'",
        "Dw ", "Dw2", "Dw'", "Lw ", "Lw2", "Lw'", "Bw ", "Bw2", "Bw'",
    ]
}
