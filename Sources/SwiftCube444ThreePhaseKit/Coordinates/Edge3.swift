// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

/// Edge3 coordinate: 12-pair permutation with 8 symmetries → 1,538 symmetry classes × 20,160 = 31,006,080 states.
/// Packed 2-bit pruning table (~7.8 MB).
internal struct Edge3 {
    // MARK: - Constants

    internal static let N_SYM = 1538
    internal static let N_RAW = 20160
    internal static let N_EPRUN = N_SYM * N_RAW
    internal static let MAX_DEPTH = 10

    /// Pruning value milestones for progress reporting
    internal static let prunValues: [Int] = [
        1, 4, 16, 55, 324, 1922, 12275, 77640, 485359, 2778197, 11742425, 27492416, 31002941, 31006080
    ]

    // MARK: - Static Tables

    /// Packed 2-bit pruning table: [N_EPRUN/16] (each UInt32 holds 16 entries)
    nonisolated(unsafe) internal static var eprun: [UInt32] = []

    /// Symmetry class -> raw representative index: [1538]
    nonisolated(unsafe) internal static var sym2raw: [Int] = []

    /// Symmetry state bitmask for each class: [1538]
    nonisolated(unsafe) internal static var symstate: [UInt8] = []

    /// Raw index (0..11879) -> packed symClass*8 + symInv: [11880]
    nonisolated(unsafe) internal static var raw2sym: [Int] = []

    /// Symmetry inverses (8 elements)
    internal static let syminv: [Int] = [0, 1, 6, 3, 4, 5, 2, 7]

    /// Move+rotation tables: [160][12] (20 moves × 8 rotations)
    nonisolated(unsafe) internal static var mvrot: [[Int]] = []
    nonisolated(unsafe) internal static var mvroto: [[Int]] = []

    /// Factorials for permutation indexing (divided by 2 for parity)
    private static let factX: [Int] = [
        1, 1, 1, 3, 12, 60, 360, 2520, 20160, 181440, 1814400, 19958400, 239500800
    ]

    /// Mapping from EdgeCube indices to internal order
    private static let FullEdgeMap: [Int] = [0, 2, 4, 6, 1, 3, 7, 5, 8, 9, 10, 11]

    // MARK: - Instance State

    internal var edge: [Int] = Array(repeating: 0, count: 12)
    internal var edgeo: [Int] = Array(repeating: 0, count: 12)
    internal var temp: [Int]?
    internal var isStd = true

    // MARK: - Initialization

    internal init() {
        for i in 0..<12 {
            edge[i] = i
            edgeo[i] = i
        }
        isStd = true
    }

    // MARK: - Cube State Conversion

    /// Sets from EdgeCube, returns parity
    @discardableResult
    internal mutating func set(_ c: CubeState.EdgeCube) -> Int {
        if temp == nil { temp = [Int](repeating: 0, count: 12) }
        guard var temp = temp else { return 0 }

        for i in 0..<12 {
            temp[i] = i
            edge[i] = Int(c.ep[Self.FullEdgeMap[i] + 12]) % 12
        }

        var parity = 1 // because of FullEdgeMap
        for i in 0..<12 {
            // A genuine permutation of 0..<12 resolves within at most 11 swaps
            // per position. More swaps mean the input is not a bijection mod 12
            // (contract violation) — fail loudly instead of spinning forever,
            // which is what the Java reference's unbounded loop does.
            var swaps = 0
            while edge[i] != i {
                precondition(swaps < 12, "Edge3.set: edge input is not a permutation mod 12")
                swaps += 1
                let t = edge[i]
                edge[i] = edge[t]
                edge[t] = t
                let s = temp[i]
                temp[i] = temp[t]
                temp[t] = s
                parity ^= 1
            }
        }

        for i in 0..<12 {
            edge[i] = temp[Int(c.ep[Self.FullEdgeMap[i]]) % 12]
        }

        for i in 0..<12 { edgeo[i] = i }
        isStd = true
        self.temp = temp
        return parity
    }

    /// Copies from another Edge3
    internal mutating func set(_ e: Edge3) {
        edge = e.edge
        edgeo = e.edgeo
        isStd = e.isStd
    }

    // MARK: - Permutation Indexing (Lehmer code variant)

    /// Gets index of first `end` edges (0..10 -> 11879, 0..4 -> 1538 classes)
    internal mutating func get(_ end: Int) -> Int {
        if !isStd {
            std()
        }
        var idx = 0
        var val: UInt64 = 0xBA9876543210
        for i in 0..<end {
            let v = edge[i] << 2
            idx *= 12 - i
            idx += Int((val >> v) & 0xF)
            // Wrapping subtraction mirrors the reference's `long` arithmetic,
            // which overflows silently where Swift traps.
            val = val &- (0x111111111110 << v)
        }
        return idx
    }

    /// Sets from index (inverse of get)
    internal mutating func set(_ idx: Int) {
        var idx = idx
        var val: UInt64 = 0xBA9876543210
        var parity = 0

        for i in 0..<11 {
            let p = Self.factX[11 - i]
            let v = idx / p
            idx %= p
            parity ^= v
            let v2 = v << 2
            edge[i] = Int((val >> v2) & 0xF)
            let m = (1 << v2) - 1
            val = (val & UInt64(m)) + ((val >> 4) & ~UInt64(m))
        }

        if (parity & 1) == 0 {
            edge[11] = Int(val)
        } else {
            edge[11] = edge[10]
            edge[10] = Int(val)
        }

        for i in 0..<12 { edgeo[i] = i }
        isStd = true
    }

    // MARK: - Symmetry

    /// Returns packed symmetry index: symClass * N_RAW + rawIndex
    internal mutating func getsym() -> Int {
        let cord1x = get(4)
        let symcord1x = Self.raw2sym[cord1x]
        let symx = symcord1x & 0x7
        let symcord1x2 = symcord1x >> 3
        rotate(symx)
        let cord2x = get(10) % Self.N_RAW
        return symcord1x2 * Self.N_RAW + cord2x
    }

    // MARK: - Pruning Access

    /// Packed 2-bit get: returns 0..3
    internal static func getPruning(_ table: [UInt32], _ index: Int) -> Int {
        let word = table[index >> 4]
        let shift = (index & 0xF) << 1
        return Int((word >> shift) & 0x3)
    }

    /// Packed 2-bit set
    internal static func setPruning(_ table: inout [UInt32], _ index: Int, _ value: Int) {
        let wordIdx = index >> 4
        let shift = (index & 0xF) << 1
        let mask: UInt32 = 0x3 << shift
        table[wordIdx] = (table[wordIdx] & ~mask) | (UInt32(value) << shift)
    }

    /// Gets pruning value adjusted for current depth mod 3
    internal static func getprun(_ edge: Int, _ prun: Int) -> Int {
        let depm3 = getPruning(eprun, edge)
        if depm3 == 3 { return MAX_DEPTH }
        return (depm3 - prun + 16) % 3 + prun - 1
    }

    /// Gets exact pruning depth (for verification)
    internal static func getprun(_ edge: Int) -> Int {
        var e = Edge3()
        var depth = 0
        var depm3 = getPruning(eprun, edge)
        if depm3 == 3 { return MAX_DEPTH }

        var currentEdge = edge
        while currentEdge != 0 {
            if depm3 == 0 {
                depm3 = 2
            } else {
                depm3 -= 1
            }

            let symcord1 = currentEdge / N_RAW
            let cord1 = sym2raw[symcord1]
            let cord2 = currentEdge % N_RAW
            e.set(cord1 * N_RAW + cord2)

            for m in 0..<17 {
                let cord1x = getmvrot(e.edge, m << 3, 4)
                let symcord1x = raw2sym[cord1x]
                let symx = symcord1x & 0x7
                let symcord1x2 = symcord1x >> 3
                let cord2x = getmvrot(e.edge, m << 3 | symx, 10) % N_RAW
                let idx = symcord1x2 * N_RAW + cord2x
                if getPruning(eprun, idx) == depm3 {
                    depth += 1
                    currentEdge = idx
                    break
                }
            }
        }
        return depth
    }

    // MARK: - Moves (Phase 3: 20 moves)

    internal mutating func move(_ i: Int) {
        isStd = false
        var e = edge
        var o = edgeo
        switch i {
        case 0: // U
            Self.circle(&e, 0, 4, 1, 5)
            Self.circle(&o, 0, 4, 1, 5)
        case 1: // U2
            Self.swap(&e, 0, 4, 1, 5)
            Self.swap(&o, 0, 4, 1, 5)
        case 2: // U'
            Self.circle(&e, 0, 5, 1, 4)
            Self.circle(&o, 0, 5, 1, 4)
        case 3: // R2
            Self.swap(&e, 5, 10, 6, 11)
            Self.swap(&o, 5, 10, 6, 11)
        case 4: // F
            Self.circle(&e, 0, 11, 3, 8)
            Self.circle(&o, 0, 11, 3, 8)
        case 5: // F2
            Self.swap(&e, 0, 11, 3, 8)
            Self.swap(&o, 0, 11, 3, 8)
        case 6: // F'
            Self.circle(&e, 0, 8, 3, 11)
            Self.circle(&o, 0, 8, 3, 11)
        case 7: // D
            Self.circle(&e, 2, 7, 3, 6)
            Self.circle(&o, 2, 7, 3, 6)
        case 8: // D2
            Self.swap(&e, 2, 7, 3, 6)
            Self.swap(&o, 2, 7, 3, 6)
        case 9: // D'
            Self.circle(&e, 2, 6, 3, 7)
            Self.circle(&o, 2, 6, 3, 7)
        case 10: // L2
            Self.swap(&e, 4, 8, 7, 9)
            Self.swap(&o, 4, 8, 7, 9)
        case 11: // B
            Self.circle(&e, 1, 9, 2, 10)
            Self.circle(&o, 1, 9, 2, 10)
        case 12: // B2
            Self.swap(&e, 1, 9, 2, 10)
            Self.swap(&o, 1, 9, 2, 10)
        case 13: // B'
            Self.circle(&e, 1, 10, 2, 9)
            Self.circle(&o, 1, 10, 2, 9)
        case 14: // u2
            Self.swap(&e, 0, 4, 1, 5)
            Self.swap(&o, 0, 4, 1, 5)
            Self.swap(&e, 9, 11)
            Self.swap(&o, 8, 10)
        case 15: // r2
            Self.swap(&e, 5, 10, 6, 11)
            Self.swap(&o, 5, 10, 6, 11)
            Self.swap(&e, 1, 3)
            Self.swap(&o, 0, 2)
        case 16: // f2
            Self.swap(&e, 0, 11, 3, 8)
            Self.swap(&o, 0, 11, 3, 8)
            Self.swap(&e, 5, 7)
            Self.swap(&o, 4, 6)
        case 17: // d2
            Self.swap(&e, 2, 7, 3, 6)
            Self.swap(&o, 2, 7, 3, 6)
            Self.swap(&e, 8, 10)
            Self.swap(&o, 9, 11)
        case 18: // l2
            Self.swap(&e, 4, 8, 7, 9)
            Self.swap(&o, 4, 8, 7, 9)
            Self.swap(&e, 0, 2)
            Self.swap(&o, 1, 3)
        case 19: // b2
            Self.swap(&e, 1, 9, 2, 10)
            Self.swap(&o, 1, 9, 2, 10)
            Self.swap(&e, 4, 6)
            Self.swap(&o, 5, 7)
        default:
            break
        }
        edge = e
        edgeo = o
    }

    // MARK: - Cube Rotations (8 symmetries)

    internal mutating func rot(_ r: Int) {
        isStd = false
        var e = edge
        var o = edgeo
        switch r {
        case 0:
            // u2 + d2 - use move which already handles local copies
            move(14)
            move(17)
            return
        case 1:
            Self.circlex(&e, &o, 11, 5, 10, 6) // r
            Self.circlex(&e, &o, 5, 10, 6, 11)
            Self.circlex(&e, &o, 1, 2, 3, 0)
            Self.circlex(&e, &o, 4, 9, 7, 8) // l'
            Self.circlex(&e, &o, 8, 4, 9, 7)
            Self.circlex(&e, &o, 0, 1, 2, 3)
        case 2:
            Self.swapx(&e, &o, 4, 5); Self.swapx(&e, &o, 5, 4)
            Self.swapx(&e, &o, 11, 8); Self.swapx(&e, &o, 8, 11)
            Self.swapx(&e, &o, 7, 6); Self.swapx(&e, &o, 6, 7)
            Self.swapx(&e, &o, 9, 10); Self.swapx(&e, &o, 10, 9)
            Self.swapx(&e, &o, 1, 1); Self.swapx(&e, &o, 0, 0)
            Self.swapx(&e, &o, 3, 3); Self.swapx(&e, &o, 2, 2)
        default:
            break
        }
        edge = e
        edgeo = o
    }

    /// Applies rotation index (0..7)
    internal mutating func rotate(_ r: Int) {
        var r = r
        while r >= 2 {
            r -= 2
            rot(1)
            rot(2)
        }
        if r != 0 { rot(0) }
    }

    // MARK: - Standardization

    /// Converts to standard form (edgeo = identity)
    internal mutating func std() {
        if temp == nil { temp = [Int](repeating: 0, count: 12) }
        guard var temp = temp else { return }

        for i in 0..<12 { temp[edgeo[i]] = i }
        for i in 0..<12 {
            edge[i] = temp[edge[i]]
            edgeo[i] = i
        }
        isStd = true
        self.temp = temp
    }

    // MARK: - Static Initialization (called by TableBuilder)

    internal static func initMvrot() {
        mvrot = [[Int]](repeating: [Int](repeating: 0, count: 12), count: 20 * 8)
        mvroto = [[Int]](repeating: [Int](repeating: 0, count: 12), count: 20 * 8)

        var e = Edge3()
        for m in 0..<20 {
            for r in 0..<8 {
                e = Edge3()
                e.move(m)
                e.rotate(r)
                for i in 0..<12 {
                    mvrot[m << 3 | r][i] = e.edge[i]
                }
                e.std()
                guard let temp = e.temp else { continue }
                for i in 0..<12 {
                    mvroto[m << 3 | r][i] = temp[i]
                }
            }
        }
    }

    internal static func initRaw2Sym() {
        sym2raw = [Int](repeating: 0, count: N_SYM)
        symstate = [UInt8](repeating: 0, count: N_SYM)
        raw2sym = [Int](repeating: 0, count: 11880)

        var e = Edge3()
        var occ = [UInt8](repeating: 0, count: 11880 / 8)
        var count = 0

        for i in 0..<11880 {
            let byteIdx = i >> 3
            let bit = i & 7
            if (occ[byteIdx] & (1 << bit)) == 0 {
                e.set(i * factX[8])
                for j in 0..<8 {
                    let idx = e.get(4)
                    if idx == i {
                        symstate[count] |= 1 << j
                    }
                    occ[idx >> 3] |= (1 << (idx & 7))
                    raw2sym[idx] = count << 3 | syminv[j]
                    e.rot(0)
                    if j % 2 == 1 {
                        e.rot(1)
                        e.rot(2)
                    }
                }
                sym2raw[count] = i
                count += 1
            }
        }
        assert(count == N_SYM, "Expected \(N_SYM) symmetry classes, got \(count)")
    }

    /// Helper for mvrot access
    internal static func getmvrot(_ ep: [Int], _ mrIdx: Int, _ end: Int) -> Int {
        let movo = mvroto[mrIdx]
        let mov = mvrot[mrIdx]
        var idx = 0
        var val: UInt64 = 0xBA9876543210

        for i in 0..<end {
            let v = movo[ep[mov[i]]] << 2
            idx *= 12 - i
            idx += Int((val >> v) & 0xF)
            // Wrapping subtraction mirrors the reference's `long` arithmetic,
            // which overflows silently where Swift traps.
            val = val &- (0x111111111110 << v)
        }
        return idx
    }

    internal static func createPrun() {
        eprun = [UInt32](repeating: 0xFFFFFFFF, count: N_EPRUN / 16)
        var done = 1
        setPruning(&eprun, 0, 0)

        var e = Edge3()
        var f = Edge3()
        var g = Edge3()

        var depth = 0

        while done != N_EPRUN {
            let inv = depth > 9
            let depm3 = depth % 3
            let dep1m3 = (depth + 1) % 3
            let find = inv ? 3 : depm3
            let chk = inv ? depm3 : 3

            if depth >= MAX_DEPTH - 1 { break }

            for i_ in stride(from: 0, to: N_EPRUN, by: 16) {
                let val = eprun[i_ >> 4]
                if !inv && val == 0xFFFFFFFF { continue }

                var v = val
                for i in i_..<min(i_ + 16, N_EPRUN) {
                    if (v & 0x3) != find {
                        v >>= 2
                        continue
                    }

                    let symcord1 = i / N_RAW
                    let cord1 = sym2raw[symcord1]
                    let cord2 = i % N_RAW
                    e.set(cord1 * N_RAW + cord2)

                    for m in 0..<17 {
                        let cord1x = getmvrot(e.edge, m << 3, 4)
                        let symcord1x = raw2sym[cord1x]
                        let symx = symcord1x & 0x7
                        let symcord1x2 = symcord1x >> 3
                        let cord2x = getmvrot(e.edge, m << 3 | symx, 10) % N_RAW
                        let idx = symcord1x2 * N_RAW + cord2x

                        if getPruning(eprun, idx) != chk {
                            continue
                        }

                        setPruning(&eprun, inv ? i : idx, dep1m3)
                        done += 1

                        if inv { break }

                        let symState = symstate[symcord1x2]
                        if symState == 1 { continue }

                        f.set(e)
                        f.move(m)
                        f.rotate(symx)

                        var state = symState
                        for j in 1..<8 {
                            state >>= 1
                            if (state & 1) != 1 { continue }
                            g.set(f)
                            g.rotate(j)
                            let idxx = symcord1x2 * N_RAW + g.get(10) % N_RAW
                            if getPruning(eprun, idxx) == chk {
                                setPruning(&eprun, idxx, dep1m3)
                                done += 1
                            }
                        }
                    }
                    v >>= 2
                }
            }
            depth += 1
        }
    }

    // MARK: - Helpers

    private static func circle(_ arr: inout [Int], _ a: Int, _ b: Int, _ c: Int, _ d: Int) {
        let temp = arr[d]
        arr[d] = arr[c]
        arr[c] = arr[b]
        arr[b] = arr[a]
        arr[a] = temp
    }

    private static func swap(_ arr: inout [Int], _ a: Int, _ b: Int, _ c: Int, _ d: Int) {
        let temp1 = arr[a]
        arr[a] = arr[c]
        arr[c] = temp1
        let temp2 = arr[b]
        arr[b] = arr[d]
        arr[d] = temp2
    }

    private static func swap(_ arr: inout [Int], _ x: Int, _ y: Int) {
        let temp = arr[x]
        arr[x] = arr[y]
        arr[y] = temp
    }

    private static func swapx(_ e: inout [Int], _ o: inout [Int], _ x: Int, _ y: Int) {
        let temp = e[x]
        e[x] = o[y]
        o[y] = temp
    }

    private static func circlex(_ e: inout [Int], _ o: inout [Int], _ a: Int, _ b: Int, _ c: Int, _ d: Int) {
        let temp = o[d]
        o[d] = e[c]
        e[c] = o[b]
        o[b] = e[a]
        e[a] = temp
    }
}
