// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

/// Center3 coordinate: ud/fb/rl (35×35×12×2 = 29,400 states).
/// Phase 3 moves: 20 moves (move3std)
internal struct Center3 {
    internal var ud: [UInt8] = Array(repeating: 0, count: 8)
    internal var fb: [UInt8] = Array(repeating: 0, count: 8)
    internal var rl: [UInt8] = Array(repeating: 0, count: 8)
    internal var parity: UInt8 = 0

    // MARK: - Static Tables

    /// Move table: [29400][20] -> ct index
    nonisolated(unsafe) internal static var ctmove: [[Int]] = []

    /// Pruning table: [29400] -> depth (byte)
    nonisolated(unsafe) internal static var prun: [UInt8] = []

    /// Phase-3 move parity changes
    private static let pmove: [UInt8] = [
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1
    ]

    /// Mapping from 12 standard rl indices to 70 raw
    private static let rl2std: [Int] = [0, 9, 14, 23, 27, 28, 41, 42, 46, 55, 60, 69]
    nonisolated(unsafe) private static var std2rl: [Int] = [Int](repeating: 0, count: 70)

    // MARK: - Initialization

    internal init() {}

    /// Creates from CenterCube and edge parity
    internal init(cube: CubeState.CenterCube, eXcParity: Int) {
        set(cube: cube, eXcParity: eXcParity)
    }

    internal mutating func set(cube: CubeState.CenterCube, eXcParity: Int) {
        // Center parity from corner orientation
        let p1 = cube.ct[0] % 3 > cube.ct[8] % 3
        let p2 = cube.ct[8] % 3 > cube.ct[16] % 3
        let p3 = cube.ct[0] % 3 > cube.ct[16] % 3
        let parity = (p1 != p2) != p3 ? 0 : 1
        let parity8 = UInt8(parity)

        for i in 0..<8 {
            ud[i] = UInt8((cube.ct[i] / 3) ^ 1)
            fb[i] = UInt8((cube.ct[i + 8] / 3) ^ 1)
            rl[i] = UInt8((cube.ct[i + 16] / 3) ^ 1) ^ parity8
        }
        self.parity = parity8 ^ UInt8(eXcParity)
    }

    // MARK: - Raw Index Conversion

    /// Packed index: parity + 2 * (ud*35*12 + fb*12 + std2rl[rl])
    internal func getct() -> Int {
        var idx = 0
        var r = 4
        for i in (0..<7).reversed() where ud[i] != ud[7] {
            idx += Constants.cnk[i][r]
            r -= 1
        }
        idx *= 35
        r = 4
        for i in (0..<7).reversed() where fb[i] != fb[7] {
            idx += Constants.cnk[i][r]
            r -= 1
        }
        idx *= 12
        let check = fb[7] ^ ud[7]
        var idxrl = 0
        r = 4
        for i in (0..<8).reversed() where rl[i] != check {
            idxrl += Constants.cnk[i][r]
            r -= 1
        }
        return Int(parity) + 2 * (idx + Self.std2rl[idxrl])
    }

    internal mutating func setct(_ idx: Int) {
        parity = UInt8(idx & 1)
        var idx = idx >> 1
        var idxrl = Self.rl2std[idx % 12]
        idx /= 12
        var r = 4
        for i in (0..<8).reversed() {
            rl[i] = 0
            if idxrl >= Constants.cnk[i][r] {
                idxrl -= Constants.cnk[i][r]
                r -= 1
                rl[i] = 1
            }
        }
        var idxfb = idx % 35
        idx /= 35
        r = 4
        fb[7] = 0
        for i in (0..<7).reversed() {
            if idxfb >= Constants.cnk[i][r] {
                idxfb -= Constants.cnk[i][r]
                r -= 1
                fb[i] = 1
            } else {
                fb[i] = 0
            }
        }
        r = 4
        ud[7] = 0
        for i in (0..<7).reversed() {
            if idx >= Constants.cnk[i][r] {
                idx -= Constants.cnk[i][r]
                r -= 1
                ud[i] = 1
            } else {
                ud[i] = 0
            }
        }
    }

    // MARK: - Moves (Phase 3: 20 moves from move3std)

    internal mutating func move(_ i: Int) {
        parity ^= Self.pmove[i]
        switch i {
        case 0, 1, 2: // U, U2, U'
            Self.swap(&ud, 0, 1, 2, 3, i % 3)
        case 3: // R2
            Self.swap(&rl, 0, 1, 2, 3, 1)
        case 4, 5, 6: // F, F2, F'
            Self.swap(&fb, 0, 1, 2, 3, (i - 1) % 3)
        case 7, 8, 9: // D, D2, D'
            Self.swap(&ud, 4, 5, 6, 7, (i - 1) % 3)
        case 10: // L2
            Self.swap(&rl, 4, 5, 6, 7, 1)
        case 11, 12, 13: // B, B2, B'
            Self.swap(&fb, 4, 5, 6, 7, (i + 1) % 3)
        case 14: // u2
            Self.swap(&ud, 0, 1, 2, 3, 1)
            Self.swap(&rl, 0, 5, 4, 1, 1)
            Self.swap(&fb, 0, 5, 4, 1, 1)
        case 15: // r2
            Self.swap(&rl, 0, 1, 2, 3, 1)
            Self.swap(&fb, 1, 4, 7, 2, 1)
            Self.swap(&ud, 1, 6, 5, 2, 1)
        case 16: // f2
            Self.swap(&fb, 0, 1, 2, 3, 1)
            Self.swap(&ud, 3, 2, 5, 4, 1)
            Self.swap(&rl, 0, 3, 6, 5, 1)
        case 17: // d2
            Self.swap(&ud, 4, 5, 6, 7, 1)
            Self.swap(&rl, 3, 2, 7, 6, 1)
            Self.swap(&fb, 3, 2, 7, 6, 1)
        case 18: // l2
            Self.swap(&rl, 4, 5, 6, 7, 1)
            Self.swap(&fb, 0, 3, 6, 5, 1)
            Self.swap(&ud, 0, 3, 4, 7, 1)
        case 19: // b2
            Self.swap(&fb, 4, 5, 6, 7, 1)
            Self.swap(&ud, 0, 7, 6, 1, 1)
            Self.swap(&rl, 1, 4, 7, 2, 1)
        default:
            break
        }
    }

    // MARK: - Static Initialization (called by TableBuilder)

    internal static func initTables() {
        // Build std2rl lookup
        for i in 0..<12 {
            std2rl[rl2std[i]] = i
        }

        ctmove = [[Int]](repeating: [Int](repeating: 0, count: 20), count: 35 * 35 * 12 * 2)
        prun = [UInt8](repeating: 0xFF, count: 35 * 35 * 12 * 2)

        var c = Center3()

        // Move table
        for i in 0..<35 * 35 * 12 * 2 {
            for m in 0..<20 {
                c.setct(i)
                c.move(m)
                ctmove[i][m] = c.getct()
            }
        }

        // Pruning table
        prun[0] = 0
        var depth = 0
        var done = 1

        while done != 29400 {
            for i in 0..<29400 {
                if prun[i] != depth { continue }
                for m in 0..<17 { // Only outer moves for pruning
                    let next = ctmove[i][m]
                    if prun[next] == 0xFF {
                        prun[next] = UInt8(depth + 1)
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
