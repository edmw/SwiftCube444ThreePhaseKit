// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation

/// Internal cube state representation for the 4×4×4 solver.
/// Mirrors the TPR reference implementation (MIT, Chen Shuang).
internal enum CubeState {

    // MARK: - Move application utilities

    /// Applies a 4-cycle swap to a mutable array, matching `Util.swap` from the reference.
    /// - Parameters:
    ///   - arr: The array to modify.
    ///   - a, b, c, d: The four indices forming the cycle.
    ///   - key: 0 = clockwise (a←d←c←b←a), 1 = double (a↔c, b↔d), 2 = counter-clockwise (a←b←c←d←a).
    @inline(__always)
    static func swap(_ arr: inout [UInt8], _ a: Int, _ b: Int, _ c: Int, _ d: Int, _ key: Int) {
        switch key {
        case 0: // clockwise: a→b→c→d→a  (stored as a←d←c←b←a for in-place)
            let temp = arr[d]
            arr[d] = arr[c]
            arr[c] = arr[b]
            arr[b] = arr[a]
            arr[a] = temp
        case 1: // double: a↔c, b↔d
            arr.swapAt(a, c)
            arr.swapAt(b, d)
        default: // counter-clockwise: a→d→c→b→a (stored as a←b←c←d←a)
            let temp = arr[a]
            arr[a] = arr[b]
            arr[b] = arr[c]
            arr[c] = arr[d]
            arr[d] = temp
        }
    }

    /// Computes the permutation parity of an array (number of inversions mod 2).
    @inline(__always)
    static func parity(_ arr: [UInt8]) -> Int {
        var parity = 0
        for i in 0..<arr.count {
            for j in i..<arr.count where arr[i] > arr[j] {
                parity ^= 1
            }
        }
        return parity
    }

    // MARK: - CenterCube (24 X-centers)

    /// The 24 X-centers (inner 2×2 of each face), each holding a color 0..5 (U,R,F,D,L,B).
    /// In the solved state, centers 0..3 are U, 4..7 are D, 8..11 are F, 12..15 are B, 16..19 are R, 20..23 are L.
    internal struct CenterCube: Equatable, Sendable {
        var ct: [UInt8]

        /// Solved state.
        init() {
            ct = (0..<24).map { UInt8(Constants.centerFacelet[$0] / 16) }
        }

        /// Copy constructor.
        init(_ other: CenterCube) {
            self.ct = other.ct
        }

        /// Applies a canonical move (0..35) to the centers.
        mutating func move(_ m: Int) {
            let key = m % 3
            let face = m / 3
            switch face {
            case 0: // U
                CubeState.swap(&ct, 0, 1, 2, 3, key)
            case 1: // R
                CubeState.swap(&ct, 16, 17, 18, 19, key)
            case 2: // F
                CubeState.swap(&ct, 8, 9, 10, 11, key)
            case 3: // D
                CubeState.swap(&ct, 4, 5, 6, 7, key)
            case 4: // L
                CubeState.swap(&ct, 20, 21, 22, 23, key)
            case 5: // B
                CubeState.swap(&ct, 12, 13, 14, 15, key)
            case 6: // Uw
                CubeState.swap(&ct, 0, 1, 2, 3, key)
                CubeState.swap(&ct, 8, 20, 12, 16, key)
                CubeState.swap(&ct, 9, 21, 13, 17, key)
            case 7: // Rw
                CubeState.swap(&ct, 16, 17, 18, 19, key)
                CubeState.swap(&ct, 1, 15, 5, 9, key)
                CubeState.swap(&ct, 2, 12, 6, 10, key)
            case 8: // Fw
                CubeState.swap(&ct, 8, 9, 10, 11, key)
                CubeState.swap(&ct, 2, 19, 4, 21, key)
                CubeState.swap(&ct, 3, 16, 5, 22, key)
            case 9: // Dw
                CubeState.swap(&ct, 4, 5, 6, 7, key)
                CubeState.swap(&ct, 10, 18, 14, 22, key)
                CubeState.swap(&ct, 11, 19, 15, 23, key)
            case 10: // Lw
                CubeState.swap(&ct, 20, 21, 22, 23, key)
                CubeState.swap(&ct, 0, 8, 4, 14, key)
                CubeState.swap(&ct, 3, 11, 7, 13, key)
            case 11: // Bw
                CubeState.swap(&ct, 12, 13, 14, 15, key)
                CubeState.swap(&ct, 1, 20, 7, 18, key)
                CubeState.swap(&ct, 0, 23, 6, 17, key)
            default:
                break
            }
        }

        /// Fills the 3×3×3 facelet array (54 chars) with the center colors.
        /// The 6 centers of the 3×3 correspond to the 4×4 X-center groups (U,D,F,B,R,L).
        func fill333Facelet(_ facelet: inout [Character]) {
            // center333Map: [0, 4, 2, 1, 5, 3] maps 3×3 face (U,R,F,D,L,B) to 4×4 center group index
            for i in 0..<6 {
                let groupIdx = Constants.center333Map[i] * 4
                let color = ct[groupIdx]
                // All 4 centers in a group must have the same color in a valid 3×3 reduction state
                facelet[4 + i * 9] = Color(rawValue: color)!.character
            }
        }
    }

    // MARK: - EdgeCube (24 wing edges)

    /// The 24 wing edges, each holding an index 0..23 representing the edge piece and its orientation.
    /// ep[i] = piece*2 + orientation, where piece is 0..11 and orientation is 0 or 1.
    internal struct EdgeCube: Equatable, Sendable {
        var ep: [UInt8]

        // Parity flip per canonical move (0..35): 1 for Rw/Rw' and Lw/Lw', 0 otherwise.
        // Mirrors `EdgeCube.epmv` in the reference.
        private static let epmv: [UInt8] = [
            0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, // Ux1...Bx3 (0...17)
            1, 0, 1, 1, 0, 1, 1, 0, 1, 1, 0, 1, 1, 0, 1, 1, 0, 1,  // Uw1...Bw3 (18...35)
        ]

        // Mapping from 4×4 wing edge index to 3×3 facelet index.
        // Mirrors `EdgeCube.EdgeMap` in the reference.
        private static let edge333Map: [Int] = [
            19, 37, 46, 10, 52, 43, 25, 16, 21, 50, 48, 23,
            7, 3, 1, 5, 34, 30, 28, 32, 41, 39, 14, 12,
        ]

        // The two face colors of each of the 12 distinct 3×3 edge cubies.
        // Mirrors `EdgeCube.EdgeColor` in the reference.
        static let edge333Color: [[Int]] = [
            [2, 0], [4, 0], [5, 0], [1, 0], [5, 3], [4, 3],
            [2, 3], [1, 3], [2, 4], [5, 4], [5, 1], [2, 1],
        ]

        /// Solved state: ep[i] = i.
        init() {
            ep = (0..<24).map { UInt8($0) }
        }

        /// Copy constructor.
        init(_ other: EdgeCube) {
            self.ep = other.ep
        }

        /// Returns the permutation parity of the 24 wing cubies (mirrors the reference).
        func getParity() -> Int {
            CubeState.parity(ep)
        }

        /// Quick validity check mirroring `EdgeCube.checkEdge` in the reference: the first
        /// 12 wing positions must not repeat a piece across the two orientation halves
        /// (no `ep[j] == ep[i] + 12`), and an even number of them may be flipped.
        func checkEdge() -> Bool {
            var seen = 0
            var parity = false
            for i in 0..<12 {
                seen |= 1 << Int(ep[i])
                parity = parity != (Int(ep[i]) >= 12)
            }
            seen &= seen >> 12
            return seen == 0 && !parity
        }

        /// Applies a canonical move (0..35) to the wing edges.
        mutating func move(_ m: Int) {
            let key = m % 3
            let face = m / 3
            switch face {
            case 0: // U
                CubeState.swap(&ep, 0, 1, 2, 3, key)
                CubeState.swap(&ep, 12, 13, 14, 15, key)
            case 1: // R
                CubeState.swap(&ep, 11, 15, 10, 19, key)
                CubeState.swap(&ep, 23, 3, 22, 7, key)
            case 2: // F
                CubeState.swap(&ep, 0, 11, 6, 8, key)
                CubeState.swap(&ep, 12, 23, 18, 20, key)
            case 3: // D
                CubeState.swap(&ep, 4, 5, 6, 7, key)
                CubeState.swap(&ep, 16, 17, 18, 19, key)
            case 4: // L
                CubeState.swap(&ep, 1, 20, 5, 21, key)
                CubeState.swap(&ep, 13, 8, 17, 9, key)
            case 5: // B
                CubeState.swap(&ep, 2, 9, 4, 10, key)
                CubeState.swap(&ep, 14, 21, 16, 22, key)
            case 6: // Uw
                CubeState.swap(&ep, 0, 1, 2, 3, key)
                CubeState.swap(&ep, 12, 13, 14, 15, key)
                CubeState.swap(&ep, 9, 22, 11, 20, key)
            case 7: // Rw
                CubeState.swap(&ep, 11, 15, 10, 19, key)
                CubeState.swap(&ep, 23, 3, 22, 7, key)
                CubeState.swap(&ep, 2, 16, 6, 12, key)
            case 8: // Fw
                CubeState.swap(&ep, 0, 11, 6, 8, key)
                CubeState.swap(&ep, 12, 23, 18, 20, key)
                CubeState.swap(&ep, 3, 19, 5, 13, key)
            case 9: // Dw
                CubeState.swap(&ep, 4, 5, 6, 7, key)
                CubeState.swap(&ep, 16, 17, 18, 19, key)
                CubeState.swap(&ep, 8, 23, 10, 21, key)
            case 10: // Lw
                CubeState.swap(&ep, 1, 20, 5, 21, key)
                CubeState.swap(&ep, 13, 8, 17, 9, key)
                CubeState.swap(&ep, 14, 0, 18, 4, key)
            case 11: // Bw
                CubeState.swap(&ep, 2, 9, 4, 10, key)
                CubeState.swap(&ep, 14, 21, 16, 22, key)
                CubeState.swap(&ep, 7, 15, 1, 17, key)
            default:
                break
            }
        }

        /// Fills the 3×3×3 facelet array (54 chars) with the edge colors.
        func fill333Facelet(_ facelet: inout [Character]) {
            for i in 0..<24 {
                let piece = Int(ep[i] % 12)
                let orientation = Int(ep[i] / 12)
                let colors = Self.edge333Color[piece]
                let targetIdx = Self.edge333Map[i]
                facelet[targetIdx] = Color(rawValue: UInt8(colors[orientation]))!.character
            }
        }
    }

    // MARK: - CornerCube (8 corners)

    /// The 8 corners, each with a permutation (cp) and orientation (co).
    internal struct CornerCube: Equatable, Sendable {
        var cp: [UInt8] // corner permutation (0..7)
        var co: [UInt8] // corner orientation (0..2)

        // Parity flip per 18-move (0..17): odd moves flip parity.
        // Mirrors `CornerCube.cpmv` in the reference.
        private static let cpmv: [UInt8] = [
            1, 0, 1, 1, 0, 1, 1, 0, 1, 1, 0, 1, 1, 0, 1, 1, 0, 1
        ]

        // Precomputed move cubes for the 18 3×3 moves (U..B').
        private static let moveCubes: [CornerCube] = {
            var result: [CornerCube] = []
            // Base moves (clockwise)
            let baseMoves: [(cp: [UInt8], co: [UInt8])] = [
                ([3, 0, 1, 2, 4, 5, 6, 7], [0, 0, 0, 0, 0, 0, 0, 0]), // U
                ([4, 1, 2, 0, 7, 5, 6, 3], [2, 0, 0, 1, 1, 0, 0, 2]), // R
                ([1, 5, 2, 3, 0, 4, 6, 7], [1, 2, 0, 0, 2, 1, 0, 0]), // F
                ([0, 1, 2, 3, 5, 6, 7, 4], [0, 0, 0, 0, 0, 0, 0, 0]), // D
                ([0, 2, 6, 3, 4, 1, 5, 7], [0, 1, 2, 0, 0, 2, 1, 0]), // L
                ([0, 1, 3, 7, 4, 5, 2, 6], [0, 0, 1, 2, 0, 0, 2, 1]),  // B
            ]
            var cubes: [CornerCube] = []
            for (cp, co) in baseMoves {
                var c = CornerCube()
                c.cp = cp
                c.co = co
                cubes.append(c)
            }
            // Generate U2, U', R2, R', etc. by composition
            for base in 0..<6 {
                result.append(cubes[base]) // clockwise
                // double
                var double = CornerCube()
                CornerCube.multiply(cubes[base], cubes[base], &double)
                result.append(double)
                // counter-clockwise
                var prime = CornerCube()
                CornerCube.multiply(double, cubes[base], &prime)
                result.append(prime)
            }
            return result
        }()

        /// Solved state.
        init() {
            cp = [0, 1, 2, 3, 4, 5, 6, 7]
            co = [0, 0, 0, 0, 0, 0, 0, 0]
        }

        /// Copy constructor.
        init(_ other: CornerCube) {
            self.cp = other.cp
            self.co = other.co
        }

        /// Constructor with permutation index and twist index (for random generation).
        init(cperm: Int, twist: Int) {
            cp = [0, 1, 2, 3, 4, 5, 6, 7]
            co = [0, 0, 0, 0, 0, 0, 0, 0]
            setCPerm(cperm)
            setTwist(twist)
        }

        /// Returns the permutation parity of the corners.
        func getParity() -> Int {
            CubeState.parity(cp)
        }

        /// Sets the corner permutation from a Lehmer code index (0..40319).
        mutating func setCPerm(_ index: Int) {
            var idx = index
            var val = 0x76543210
            for i in 0..<7 {
                let p = Constants.fact[7 - i]
                var v = idx / p
                idx -= v * p
                v <<= 2
                cp[i] = UInt8((val >> v) & 0xF)
                let m = (1 << v) - 1
                val = (val & m) + ((val >> 4) & ~m)
            }
            cp[7] = UInt8(val)
        }

        /// Sets the corner orientations from a twist index (0..2186).
        mutating func setTwist(_ index: Int) {
            var idx = index
            var twst = 0
            for i in (0..<7).reversed() {
                co[i] = UInt8(idx % 3)
                twst += Int(co[i])
                idx /= 3
            }
            co[7] = UInt8((15 - twst) % 3)
        }

        /// Multiplies two corner cubes: `prod = a * b`.
        static func multiply(_ a: CornerCube, _ b: CornerCube, _ prod: inout CornerCube) {
            for corn in 0..<8 {
                prod.cp[corn] = a.cp[Int(b.cp[corn])]
                let oriA = a.co[Int(b.cp[corn])]
                let oriB = b.co[corn]
                var ori = oriA
                ori += (oriA < 3) ? oriB : 6 - oriB
                ori %= 3
                if (oriA >= 3) != (oriB >= 3) {
                    ori += 3
                }
                prod.co[corn] = ori
            }
        }

        /// Applies an 18-move (0..17) to the corners.
        mutating func move(_ m: Int) {
            var temp = CornerCube()
            CornerCube.multiply(self, Self.moveCubes[m], &temp)
            self = temp
        }

        // 3×3 facelet indices for the 8 corners (U/R/F, U/F/L, U/L/B, U/B/R, D/F/R, D/L/F, D/B/L, D/R/B).
        // Mirrors `CornerCube.cornerFacelet` in the reference.
        private static let corner333Facelet: [[Int]] = [
            [8, 9, 20], [6, 18, 38], [0, 36, 47], [2, 45, 11],
            [29, 26, 15], [27, 44, 24], [33, 53, 42], [35, 17, 51],
        ]

        // The three face colors of each corner cubie in solved state.
        // Mirrors `CornerCube.cornerFacelet` in the reference (U/R/F etc. divided by 9).
        static let cornerColors: [[Int]] = [
            [0, 1, 2], [0, 2, 4], [0, 4, 5], [0, 5, 1],
            [3, 2, 1], [3, 4, 2], [3, 5, 4], [3, 1, 5],
        ]

        /// Fills the 3×3×3 facelet array (54 chars) with the corner colors.
        func fill333Facelet(_ facelet: inout [Character]) {
            for corn in 0..<8 {
                let j = Int(cp[corn])
                let ori = Int(co[corn])
                for n in 0..<3 {
                    let colorIdx = Self.cornerColors[j][n]
                    facelet[Self.corner333Facelet[corn][(n + ori) % 3]] =
                        Color(rawValue: UInt8(colorIdx))!.character
                }
            }
        }
    }

    /// Records which piece kinds the facelet-string parser could not match.
    internal struct ParseFailure: OptionSet, Sendable {
        let rawValue: UInt8
        /// A wing-edge position had no matching edge piece.
        static let edge = ParseFailure(rawValue: 1)
        /// A corner position had no matching corner cubie.
        static let corner = ParseFailure(rawValue: 2)
    }

    // MARK: - FullCube (complete 4×4×4 state with lazy move buffer)

    /// Complete 4×4×4 cube state combining centers, edges, and corners.
    /// Uses a lazy move buffer: moves are recorded and applied on-demand when
    /// `getCenter()`, `getEdge()`, or `getCorner()` is called.
    internal struct FullCube: Equatable, Sendable {
        private var _center: CenterCube
        private var _edge: EdgeCube
        private var _corner: CornerCube

        /// Set by the facelet-string parser when a piece could not be matched
        /// (the parser then throws a hard `FaceletError`); checked by `isValid()`.
        var parseFailure: ParseFailure = []

        // Lazy move buffer
        private var moveBuffer: [UInt8] = []
        private var centerAvail = 0
        private var edgeAvail = 0
        private var cornerAvail = 0

        /// Returns the center cube (applies pending moves first).
        var center: CenterCube {
            mutating get { return getCenter() }
        }

        /// Returns the edge cube (applies pending moves first).
        var edge: EdgeCube {
            mutating get { return getEdge() }
        }

        /// Returns the corner cube (applies pending moves first).
        var corner: CornerCube {
            mutating get { return getCorner() }
        }

        /// Solved state.
        init() {
            _center = CenterCube()
            _edge = EdgeCube()
            _corner = CornerCube()
        }

        /// Copy constructor.
        init(_ other: FullCube) {
            var otherCopy = other
            self._center = otherCopy.center
            self._edge = otherCopy.edge
            self._corner = otherCopy.corner
            self.parseFailure = other.parseFailure
            self.moveBuffer = other.moveBuffer
            self.centerAvail = other.centerAvail
            self.edgeAvail = other.edgeAvail
            self.cornerAvail = other.cornerAvail
        }

        /// Constructs a cube from a 96-character facelet string.
        /// The facelet string uses the order U, R, F, D, L, B (16 chars each).
        init(faceletString: String) throws {
            self.init()
            let colors = try Facelet.colors(from: faceletString)

            // Centers: map facelet color to center piece
            for i in 0..<24 {
                let faceletIdx = Constants.centerFacelet[i]
                _center.ct[i] = UInt8(colors[faceletIdx].index)
            }

            // Edges: find which wing edge piece is at each position
            var firstEdgeFailure: FaceletError?
            for i in 0..<24 {
                let f1 = Constants.edgeFacelet[i][0]
                let f2 = Constants.edgeFacelet[i][1]
                let c1 = colors[f1].index
                let c2 = colors[f2].index
                // Find the edge piece (0..11) and orientation (0 or 1) that matches these
                // colors. The canonical encoding (used by `EdgeCube()` and `fill333Facelet`)
                // is `ep = orientation * 12 + piece`: positions holding orientation 0 store
                // `piece` (0...11), orientation 1 stores `12 + piece`.
                var matched = false
                for piece in 0..<12 {
                    let pieceColors = EdgeCube.edge333Color[piece]
                    if c1 == pieceColors[0] && c2 == pieceColors[1] {
                        _edge.ep[i] = UInt8(12 + piece)
                        matched = true
                        break
                    } else if c1 == pieceColors[1] && c2 == pieceColors[0] {
                        _edge.ep[i] = UInt8(piece)
                        matched = true
                        break
                    }
                }
                if !matched {
                    // Hard failure instead of a silent default: no edge piece has
                    // this color pair, so the string is not a legal cube state.
                    parseFailure.insert(.edge)
                    if firstEdgeFailure == nil {
                        firstEdgeFailure = .unmatchedEdgeColors(
                            index: i, first: colors[f1].character, second: colors[f2].character
                        )
                    }
                }
            }

            // Corners: determine permutation and orientation from facelet colors
            var firstCornerFailure: FaceletError?
            for i in 0..<8 {
                let facelets = Constants.cornerFacelet[i]
                // Find the U/D color to determine orientation; a corner cubie
                // always has exactly one U/D-colored sticker.
                var ori = 0
                var oriFound = false
                for o in 0..<3 {
                    let colorIdx = colors[facelets[o]].index
                    if colorIdx == 0 || colorIdx == 3 { // U or D
                        ori = o
                        oriFound = true
                        break
                    }
                }
                var matched = false
                if oriFound {
                    let col1 = colors[facelets[(ori + 1) % 3]].index
                    let col2 = colors[facelets[(ori + 2) % 3]].index
                    // Find which corner cubie (0..7) matches these two colors
                    for j in 0..<8 {
                        let cornerCols = CornerCube.cornerColors[j]
                        if col1 == cornerCols[1] && col2 == cornerCols[2] {
                            _corner.cp[i] = UInt8(j)
                            _corner.co[i] = UInt8(ori % 3)
                            matched = true
                            break
                        }
                    }
                }
                if !matched {
                    // Hard failure instead of a silent default (previously `ori`
                    // defaulted to 0 and an arbitrary cubie was assumed).
                    parseFailure.insert(.corner)
                    if firstCornerFailure == nil {
                        firstCornerFailure = .unmatchedCornerColors(
                            index: i, colors: String(facelets.map { colors[$0].character })
                        )
                    }
                }
            }

            // Throw one hard error naming the first unmatched piece.
            if let failure = firstEdgeFailure {
                throw failure
            }
            if let failure = firstCornerFailure {
                throw failure
            }
        }

        /// Records a move in the lazy buffer (does not apply immediately).
        mutating func move(_ m: Int) {
            moveBuffer.append(UInt8(m))
        }

        /// Applies all buffered moves to the center cube.
        mutating func getCenter() -> CenterCube {
            while centerAvail < moveBuffer.count {
                _center.move(Int(moveBuffer[centerAvail]))
                centerAvail += 1
            }
            return _center
        }

        /// Applies all buffered moves to the edge cube.
        mutating func getEdge() -> EdgeCube {
            while edgeAvail < moveBuffer.count {
                _edge.move(Int(moveBuffer[edgeAvail]))
                edgeAvail += 1
            }
            return _edge
        }

        /// Applies all buffered moves to the corner cube (using 18-move space).
        mutating func getCorner() -> CornerCube {
            while cornerAvail < moveBuffer.count {
                _corner.move(Int(moveBuffer[cornerAvail]) % 18)
                cornerAvail += 1
            }
            return _corner
        }

        /// Returns the combined permutation parity (edges + corners).
        func getParity() -> Int {
            // Need to apply pending moves first to get correct parity
            var temp = self
            _ = temp.getEdge()
            _ = temp.getCorner()
            return (temp.edge.getParity() + temp.corner.getParity()) % 2
        }

        /// Converts the 4×4×4 state to a 54-character 3×3×3 facelet string.
        /// Face order: U, R, F, D, L, B (9 chars each). Each piece group's
        /// `fill333Facelet` writes only its own stickers and performs no
        /// uniformity validation; the result is a well-formed 3×3 facelet
        /// string only for a valid (reducible) 4×4×4 state.
        func to333Facelet() -> String {
            var facelet = [Character](repeating: " ", count: 54)
            var temp = self
            temp.getEdge().fill333Facelet(&facelet)
            temp.getCenter().fill333Facelet(&facelet)
            temp.getCorner().fill333Facelet(&facelet)
            return String(facelet)
        }

        /// Converts the 4×4×4 state to a 96-character facelet string in U, R, F, D, L, B
        /// face order (16 facelets per face), mirroring `FullCube.toFacelet` in the reference.
        func toFaceletString() -> String {
            var facelet = [Character](repeating: " ", count: Facelet.count)
            var temp = self
            let center = temp.getCenter()
            let edge = temp.getEdge()
            let corner = temp.getCorner()
            for i in 0..<24 {
                facelet[Constants.centerFacelet[i]] =
                    Color(rawValue: center.ct[i])!.character
            }
            for i in 0..<24 {
                let j = Int(edge.ep[i])
                facelet[Constants.edgeFacelet[i][0]] =
                    Color(rawValue: UInt8(Constants.edgeFacelet[j][0] / 16))!.character
                facelet[Constants.edgeFacelet[i][1]] =
                    Color(rawValue: UInt8(Constants.edgeFacelet[j][1] / 16))!.character
            }
            for c in 0..<8 {
                let j = Int(corner.cp[c])
                let ori = Int(corner.co[c])
                for n in 0..<3 {
                    facelet[Constants.cornerFacelet[c][(n + ori) % 3]] =
                        Color(rawValue: UInt8(Constants.cornerFacelet[j][n] / 16))!.character
                }
            }
            return String(facelet)
        }
    }
}
