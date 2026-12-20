// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

/// Center2 coordinate: combines ct (C(15,8)=6435) + rl (C(7,4)*2=70) = 450,450 states.
/// Phase 2 moves: 28 moves (MoveTables.move2std)
internal struct Center2 {
    internal var ct: [UInt8] = Array(repeating: 0, count: 16)
    internal var rl: [UInt8] = Array(repeating: 0, count: 8)
    internal var parity: UInt8 = 0

    // MARK: - Static Tables

    /// rl move table: [70][28] -> rl index
    nonisolated(unsafe) internal static var rlmv: [[Int]] = []

    /// ct move table: [6435][28] -> ct index
    nonisolated(unsafe) internal static var ctmv: [[Int]] = []

    /// rl rotation table: [70][16] -> rl index
    nonisolated(unsafe) internal static var rlrot: [[Int]] = []

    /// ct rotation table: [6435][16] -> ct index
    nonisolated(unsafe) internal static var ctrot: [[Int]] = []

    /// Pruning table: [450450] -> depth (byte)
    nonisolated(unsafe) internal static var ctprun: [UInt8] = []

    /// Phase-2 move parity changes
    private static let pmv: [UInt8] = [
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1,
        0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0,
    ]

    // MARK: - Initialization

    internal init() {}

    /// Creates from CenterCube and edge parity
    internal init(cube: CubeState.CenterCube, edgeParity: Int) {
        set(cube: cube, edgeParity: edgeParity)
    }

    internal mutating func set(cube: CubeState.CenterCube, edgeParity: Int) {
        for i in 0..<16 {
            ct[i] = UInt8(cube.ct[i] % 3)
        }
        for i in 0..<8 {
            rl[i] = UInt8(cube.ct[i + 16])
        }
        parity = UInt8(edgeParity)
    }

    /// Validates that the Center2 state has a valid distribution for getct()/getrl().
    /// Returns true if the state can be safely indexed.
    internal func isValid() -> Bool {
        // Check ct: among ct[0..14], exactly 8 should match ct[15] (or 8 differ)
        let ref = ct[15]
        var matchCount = 0
        for i in 0..<15 where ct[i] == ref {
            matchCount += 1
        }
        // Valid if exactly 7 or 8 match (since C(15,7) = C(15,8) = 6435)
        if matchCount != 7 && matchCount != 8 {
            return false
        }
        // Check rl: among rl[0..6], exactly 3 should match rl[7] (or 3 differ)
        let refRL = rl[7]
        var matchRL = 0
        for i in 0..<7 where rl[i] == refRL {
            matchRL += 1
        }
        // Valid if exactly 3 or 4 match (since C(7,3) = C(7,4) = 35)
        if matchRL != 3 && matchRL != 4 {
            return false
        }
        return true
    }

    // MARK: - Raw Index Conversion

    /// rl: 70 combinations * 2 parity = 140
    internal func getrl() -> Int {
        var idx = 0
        var r = 4
        for i in (0..<7).reversed() where rl[i] != rl[7] {
            idx += Constants.cnk[i][r]
            r -= 1
        }
        return idx * 2 + Int(parity)
    }

    internal mutating func setrl(_ idx: Int) {
        parity = UInt8(idx & 1)
        var idx = idx >> 1
        var r = 4
        rl[7] = 0
        for i in (0..<7).reversed() {
            if idx >= Constants.cnk[i][r] {
                idx -= Constants.cnk[i][r]
                r -= 1
                rl[i] = 1
            } else {
                rl[i] = 0
            }
        }
    }

    /// ct: C(15,8) = 6435
    internal func getct() -> Int {
        var idx = 0
        var r = 8
        for i in (0..<15).reversed() where ct[i] != ct[15] {
            idx += Constants.cnk[i][r]
            r -= 1
        }
        return idx
    }

    internal mutating func setct(_ idx: Int) {
        var idx = idx
        var r = 8
        ct[15] = 0
        for i in (0..<15).reversed() {
            if idx >= Constants.cnk[i][r] {
                idx -= Constants.cnk[i][r]
                r -= 1
                ct[i] = 1
            } else {
                ct[i] = 0
            }
        }
    }

    // MARK: - Cube Rotations

    /// Applies a whole-cube rotation. Mirrors `Center2.rot` in the reference, which
    /// uses the *wide* moves (Uw2/Dw2 = 19/28, Rw/Lw' = 21/32) — not the outer
    /// U2/D2/R/L'. `ctrot`/`rlrot` are built with these rotations for reference
    /// parity; the phase-2 search currently reads only `ctmv`/`rlmv`/`ctprun`.
    internal mutating func rot(_ r: Int) {
        switch r {
        case 0:
            move(19)  // Uw2
            move(28)  // Dw2
        case 1:
            move(21)  // Rw
            move(32)  // Lw'
        case 2:
            Self.swap(&ct, 0, 3, 1, 2, 1)
            Self.swap(&ct, 8, 11, 9, 10, 1)
            Self.swap(&ct, 4, 7, 5, 6, 1)
            Self.swap(&ct, 12, 15, 13, 14, 1)
            Self.swap(&rl, 0, 3, 5, 6, 1)
            Self.swap(&rl, 1, 2, 4, 7, 1)
        default:
            break
        }
    }

    // MARK: - Moves (Phase 2: 28 moves from MoveTables.move2std)

    internal mutating func move(_ m: Int) {
        parity ^= Self.pmv[m]
        let key = m % 3
        let face = m / 3

        switch face {
        case 0: // U
            Self.swap(&ct, 0, 1, 2, 3, key)
        case 1: // R
            Self.swap(&rl, 0, 1, 2, 3, key)
        case 2: // F
            Self.swap(&ct, 8, 9, 10, 11, key)
        case 3: // D
            Self.swap(&ct, 4, 5, 6, 7, key)
        case 4: // L
            Self.swap(&rl, 4, 5, 6, 7, key)
        case 5: // B
            Self.swap(&ct, 12, 13, 14, 15, key)
        case 6: // u
            Self.swap(&ct, 0, 1, 2, 3, key)
            Self.swap(&rl, 0, 5, 4, 1, key)
            Self.swap(&ct, 8, 9, 12, 13, key)
        case 7: // r
            Self.swap(&rl, 0, 1, 2, 3, key)
            Self.swap(&ct, 1, 15, 5, 9, key)
            Self.swap(&ct, 2, 12, 6, 10, key)
        case 8: // f
            Self.swap(&ct, 8, 9, 10, 11, key)
            Self.swap(&rl, 0, 3, 6, 5, key)
            Self.swap(&ct, 3, 2, 5, 4, key)
        case 9: // d
            Self.swap(&ct, 4, 5, 6, 7, key)
            Self.swap(&rl, 3, 2, 7, 6, key)
            Self.swap(&ct, 11, 10, 15, 14, key)
        case 10: // l
            Self.swap(&rl, 4, 5, 6, 7, key)
            Self.swap(&ct, 0, 8, 4, 14, key)
            Self.swap(&ct, 3, 11, 7, 13, key)
        case 11: // b
            Self.swap(&ct, 12, 13, 14, 15, key)
            Self.swap(&rl, 1, 4, 7, 2, key)
            Self.swap(&ct, 1, 0, 7, 6, key)
        default:
            break
        }
    }

    // MARK: - Static Initialization (called by TableBuilder)

    internal static func initTables() {
        rlmv = [[Int]](repeating: [Int](repeating: 0, count: 28), count: 70)
        ctmv = [[Int]](repeating: [Int](repeating: 0, count: 28), count: 6435)
        rlrot = [[Int]](repeating: [Int](repeating: 0, count: 16), count: 70)
        ctrot = [[Int]](repeating: [Int](repeating: 0, count: 16), count: 6435)
        ctprun = [UInt8](repeating: 0xFF, count: 6435 * 35 * 2)

        var c = Center2()

        // rl move table
        for i in 0..<35*2 {
            for m in 0..<28 {
                c.setrl(i)
                c.move(MoveTables.move2std[m])
                rlmv[i][m] = c.getrl()
            }
        }

        // rl rotation table
        for i in 0..<70 {
            c.setrl(i)
            for j in 0..<16 {
                rlrot[i][j] = c.getrl()
                c.rot(0)
                if j % 2 == 1 { c.rot(1) }
                if j % 8 == 7 { c.rot(2) }
            }
        }

        // ct rotation table
        for i in 0..<6435 {
            c.setct(i)
            for j in 0..<16 {
                ctrot[i][j] = c.getct()
                c.rot(0)
                if j % 2 == 1 { c.rot(1) }
                if j % 8 == 7 { c.rot(2) }
            }
        }

        // ct move table
        for i in 0..<6435 {
            for m in 0..<28 {
                c.setct(i)
                c.move(MoveTables.move2std[m])
                ctmv[i][m] = c.getct()
            }
        }

        // Pruning table
        // Solved states: indices where ct=0 and rl in {0,18,28,46,54,56} with parity=0
        ctprun[0] = 0
        ctprun[18] = 0
        ctprun[28] = 0
        ctprun[46] = 0
        ctprun[54] = 0
        ctprun[56] = 0
        var depth = 0
        var done = 6

        while done != 6435 * 35 * 2 {
            for i in 0..<6435 * 35 * 2 {
                if ctprun[i] != depth { continue }
                let ctIdx = i / 70
                let rlIdx = i % 70
                for m in 0..<23 { // Only outer moves for pruning
                    let ctx = ctmv[ctIdx][m]
                    let rlx = rlmv[rlIdx][m]
                    let idx = ctx * 70 + rlx
                    if ctprun[idx] == 0xFF {
                        ctprun[idx] = UInt8(depth + 1)
                        done += 1
                    }
                }
            }
            depth += 1
        }
    }

    // MARK: - Helpers

    private static func swap(_ arr: inout [UInt8], _ a: Int, _ b: Int, _ c: Int, _ d: Int, _ key: Int) {
        switch key {
        case 0: // CW
            let temp = arr[d]
            arr[d] = arr[c]
            arr[c] = arr[b]
            arr[b] = arr[a]
            arr[a] = temp
        case 1: // Half
            let temp1 = arr[a]
            arr[a] = arr[c]
            arr[c] = temp1
            let temp2 = arr[b]
            arr[b] = arr[d]
            arr[d] = temp2
        case 2: // CCW
            let temp = arr[a]
            arr[a] = arr[b]
            arr[b] = arr[c]
            arr[c] = arr[d]
            arr[d] = temp
        default:
            break
        }
    }
}
