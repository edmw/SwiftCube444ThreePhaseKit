// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

// swiftlint:disable file_length

import Foundation
import Testing

@testable import SwiftCube444ThreePhaseKit

// The four structs below are compact reference models of the TPR coordinate systems
// (algorithmically 1:1 with the MIT `TPR-4x4x4-Solver` reference).
// They pin down the encoding/move contracts the production `Coordinates/` types
// (tasks T-11…T-15) must satisfy; `CoordinatesTests` verifies their invariants.

/// Reference model of the phase-1 center coordinate: which 8 of the 24 X-center
/// positions hold the reference color. Raw space C(24,8) = 735 471; the production
/// coordinate reduces it by the 48 symmetries to 15 582 classes (T-11).
private struct Center1Ref {
    static let rawCount = 735_471 // C(24, 8)
    static let symClassCount = 15_582
    static let goal: UInt32 = 0x0000FF // positions 0...7 (reference default state)

    /// The 12 face-turn definitions as 4-cycles `[a, b, c, d]` (piece at a → b → c → d → a
    /// for a clockwise turn), mirroring `Center1.move(_:)` in the reference.
    static let faceCycles: [[[Int]]] = [
        [[0, 1, 2, 3]], // U
        [[16, 17, 18, 19]], // R
        [[8, 9, 10, 11]], // F
        [[4, 5, 6, 7]], // D
        [[20, 21, 22, 23]], // L
        [[12, 13, 14, 15]], // B
        [[0, 1, 2, 3], [8, 20, 12, 16], [9, 21, 13, 17]], // Uw
        [[16, 17, 18, 19], [1, 15, 5, 9], [2, 12, 6, 10]], // Rw
        [[8, 9, 10, 11], [2, 19, 4, 21], [3, 16, 5, 22]], // Fw
        [[4, 5, 6, 7], [10, 18, 14, 22], [11, 19, 15, 23]], // Dw
        [[20, 21, 22, 23], [0, 8, 4, 14], [3, 11, 7, 13]], // Lw
        [[12, 13, 14, 15], [1, 20, 7, 18], [0, 23, 6, 17]], // Bw
    ]

    var mask: UInt32

    init(mask: UInt32) {
        self.mask = mask
    }

    /// Unrank via the combinatorial number system; mirrors `Center1.set(_:)`.
    init(index: Int) {
        var idx = index
        var r = 8
        var m: UInt32 = 0
        for i in stride(from: 23, through: 0, by: -1) where idx >= Constants.cnk[i][r] {
            idx -= Constants.cnk[i][r]
            r -= 1
            m |= 1 << UInt32(i)
        }
        self.mask = m
    }

    /// Rank; mirrors `Center1.get()`.
    var index: Int {
        var idx = 0
        var r = 8
        for i in stride(from: 23, through: 0, by: -1) where mask >> UInt32(i) & 1 == 1 {
            idx += Constants.cnk[i][r]
            r -= 1
        }
        return idx
    }

    func move(_ m: Int) -> Center1Ref {
        var next = mask
        for cycle in Center1Ref.faceCycles[m / 3] {
            let (a, b, c, d) = (cycle[0], cycle[1], cycle[2], cycle[3])
            let pa = (mask >> UInt32(a)) & 1
            let pb = (mask >> UInt32(b)) & 1
            let pc = (mask >> UInt32(c)) & 1
            let pd = (mask >> UInt32(d)) & 1
            var na = pa
            var nb = pb
            var nc = pc
            var nd = pd
            switch m % 3 {
            case 0: (na, nb, nc, nd) = (pd, pa, pb, pc) // a→b→c→d→a
            case 1: (na, nb, nc, nd) = (pc, pd, pa, pb) // a↔c, b↔d
            default: (na, nb, nc, nd) = (pb, pc, pd, pa) // a→d→c→b→a
            }
            next &= ~((1 << UInt32(a)) | (1 << UInt32(b)) | (1 << UInt32(c)) | (1 << UInt32(d)))
            if na == 1 { next |= 1 << UInt32(a) }
            if nb == 1 { next |= 1 << UInt32(b) }
            if nc == 1 { next |= 1 << UInt32(c) }
            if nd == 1 { next |= 1 << UInt32(d) }
        }
        return Center1Ref(mask: next)
    }

    /// Maximum number of X-center positions any single move changes.
    static let maxMoved: Int = faceCycles.map { cycles in
        var positions = Set<Int>()
        for cycle in cycles { positions.formUnion(cycle) }
        return positions.count
    }.max() ?? 0

    /// Admissible pruning lower bound: a move changes at most `maxMoved` positions,
    /// so at least `ceil(hamming / maxMoved)` moves remain to reach the goal.
    static func pruningLowerBound(_ mask: UInt32) -> Int {
        let hamming = (mask ^ goal).nonzeroBitCount
        return (hamming + maxMoved - 1) / maxMoved
    }
}

/// Reference model of the phase-2 center coordinate: `ct` (8 of the first 15 X-centers,
/// ranked as C(15,8) = 6435) combined with `rl` (4 of the first 7, C(7,4) = 35, times a
/// parity bit → 70). Combined space 6435 × 70 = 450 450 (T-13).
private struct Center2Ref {
    static let rawCount = 450_450 // C(15, 8) * C(7, 4) * 2

    /// Parity flip per canonical move (mirrors `Center2.pmv`): Rw/Rw' and Lw/Lw' flip.
    static let pmv: [Int] = [
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, // Ux1...Bx3 (0...17)
        0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, // Uw1...Bw3 (18...35)
    ]

    /// One 4-position swap within `ct` (`rl: false`) or `rl` (`rl: true`).
    private struct Swap {
        let rl: Bool
        let a: Int
        let b: Int
        let c: Int
        let d: Int

        init(_ rl: Bool, _ a: Int, _ b: Int, _ c: Int, _ d: Int) {
            self.rl = rl
            self.a = a
            self.b = b
            self.c = c
            self.d = d
        }
    }

    /// The 12 face-turn definitions, mirroring `Center2.move(_:)` in the reference.
    private static let faceOps: [[Swap]] = [
        [Swap(false, 0, 1, 2, 3)], // U  → ct
        [Swap(true, 0, 1, 2, 3)], // R  → rl
        [Swap(false, 8, 9, 10, 11)], // F  → ct
        [Swap(false, 4, 5, 6, 7)], // D  → ct
        [Swap(true, 4, 5, 6, 7)], // L  → rl
        [Swap(false, 12, 13, 14, 15)], // B  → ct
        [Swap(false, 0, 1, 2, 3), Swap(true, 0, 5, 4, 1), Swap(false, 8, 9, 12, 13)], // Uw
        [Swap(true, 0, 1, 2, 3), Swap(false, 1, 15, 5, 9), Swap(false, 2, 12, 6, 10)], // Rw
        [Swap(false, 8, 9, 10, 11), Swap(true, 0, 3, 6, 5), Swap(false, 3, 2, 5, 4)], // Fw
        [Swap(false, 4, 5, 6, 7), Swap(true, 3, 2, 7, 6), Swap(false, 11, 10, 15, 14)], // Dw
        [Swap(true, 4, 5, 6, 7), Swap(false, 0, 8, 4, 14), Swap(false, 3, 11, 7, 13)], // Lw
        [Swap(false, 12, 13, 14, 15), Swap(true, 1, 4, 7, 2), Swap(false, 1, 0, 7, 6)], // Bw
    ]

    var ct: [Int] // 16 binary X-centers (U, D, F, B)
    var rl: [Int] // 8 binary X-centers (R, L)
    var parity: Int

    init(ct: [Int], rl: [Int], parity: Int) {
        self.ct = ct
        self.rl = rl
        self.parity = parity
    }

    /// Decode a combined index; mirrors `Center2.setct(_:)` / `setrl(_:)`.
    init(index: Int) {
        var ct = Array(repeating: 0, count: 16)
        var r = 8
        var rem = index / 70
        for i in stride(from: 14, through: 0, by: -1) where rem >= Constants.cnk[i][r] {
            rem -= Constants.cnk[i][r]
            r -= 1
            ct[i] = 1
        }
        var rl = Array(repeating: 0, count: 8)
        let rlIndex = index % 70
        var remRl = rlIndex >> 1
        r = 4
        for i in stride(from: 6, through: 0, by: -1) where remRl >= Constants.cnk[i][r] {
            remRl -= Constants.cnk[i][r]
            r -= 1
            rl[i] = 1
        }
        self.init(ct: ct, rl: rl, parity: rlIndex & 1)
    }

    /// Rank; mirrors `Center2.getct()` / `getrl()`.
    var index: Int {
        var idx = 0
        var r = 8
        for i in stride(from: 14, through: 0, by: -1) where ct[i] != ct[15] {
            idx += Constants.cnk[i][r]
            r -= 1
        }
        var rlIdx = 0
        r = 4
        for i in stride(from: 6, through: 0, by: -1) where rl[i] != rl[7] {
            rlIdx += Constants.cnk[i][r]
            r -= 1
        }
        return idx * 70 + rlIdx * 2 + parity
    }

    /// Apply `swap(arr, a, b, c, d, key)` exactly as the reference `Util.swap`.
    private static func applySwap(_ arr: inout [Int], _ op: Swap, _ key: Int) {
        switch key {
        case 0: // a←d, b←a, c←b, d←c
            let (ta, tb, tc, td) = (arr[op.a], arr[op.b], arr[op.c], arr[op.d])
            arr[op.a] = td
            arr[op.b] = ta
            arr[op.c] = tb
            arr[op.d] = tc
        case 1: // a↔c, b↔d
            arr.swapAt(op.a, op.c)
            arr.swapAt(op.b, op.d)
        default: // a←b, b←c, c←d, d←a
            let (ta, tb, tc, td) = (arr[op.a], arr[op.b], arr[op.c], arr[op.d])
            arr[op.a] = tb
            arr[op.b] = tc
            arr[op.c] = td
            arr[op.d] = ta
        }
    }

    func move(_ m: Int) -> Center2Ref {
        var next = self
        let key = m % 3
        for op in Center2Ref.faceOps[m / 3] {
            if op.rl {
                Center2Ref.applySwap(&next.rl, op, key)
            } else {
                Center2Ref.applySwap(&next.ct, op, key)
            }
        }
        next.parity ^= Center2Ref.pmv[m]
        return next
    }

    /// The 24 X-center components (ct then rl) plus the parity bit.
    var components: [Int] {
        ct + rl + [parity]
    }

    /// Maximum number of components any single move changes.
    static let maxMoved: Int = {
        var maxMoved = 0
        for m in 0..<36 {
            var touched = Set<Int>()
            for op in faceOps[m / 3] {
                let base = op.rl ? 16 : 0
                touched.formUnion([base + op.a, base + op.b, base + op.c, base + op.d])
            }
            if pmv[m] == 1 { touched.insert(24) } // parity component
            maxMoved = max(maxMoved, touched.count)
        }
        return maxMoved
    }()

    /// Admissible pruning lower bound over the component Hamming distance to the goal.
    static func pruningLowerBound(_ components: [Int], goal: [Int]) -> Int {
        let hamming = zip(components, goal).reduce(into: 0) { $0 += $1.0 != $1.1 ? 1 : 0 }
        return (hamming + maxMoved - 1) / maxMoved
    }
}

/// Reference model of the phase-3 center coordinate: `ud`/`fb` (4 of the first 7 each,
/// C(7,4) = 35) times `rl` (restricted to 12 standard configurations) times parity →
/// 35 × 35 × 12 × 2 = 29 400 (T-14).
private struct Center3Ref {
    static let rawCount = 29_400

    /// The 12 standard `rl` encodings and their inverses (mirror `Center3.rl2std`).
    static let rl2std: [Int] = [0, 9, 14, 23, 27, 28, 41, 42, 46, 55, 60, 69]
    static let std2rl: [Int] = {
        var table = Array(repeating: 0, count: 70)
        for (i, v) in rl2std.enumerated() { table[v] = i }
        return table
    }()

    /// Parity flip per phase-3 move (mirror `Center3.pmove`): the six wide half-turns flip.
    static let pmove: [Int] = [
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1,
    ]

    /// One 4-position swap within `ud` (0), `fb` (1) or `rl` (2), with turn key.
    private struct Swap {
        let arr: Int
        let a: Int
        let b: Int
        let c: Int
        let d: Int
        let key: Int

        init(_ arr: Int, _ a: Int, _ b: Int, _ c: Int, _ d: Int, _ key: Int) {
            self.arr = arr
            self.a = a
            self.b = b
            self.c = c
            self.d = d
            self.key = key
        }
    }

    /// The 20 phase-3 moves, mirroring `Center3.move(_:)` in the reference.
    private static let moveTable: [[Swap]] = [
        [Swap(0, 0, 1, 2, 3, 0)], // U
        [Swap(0, 0, 1, 2, 3, 1)], // U2
        [Swap(0, 0, 1, 2, 3, 2)], // U'
        [Swap(2, 0, 1, 2, 3, 1)], // R2
        [Swap(1, 0, 1, 2, 3, 0)], // F
        [Swap(1, 0, 1, 2, 3, 1)], // F2
        [Swap(1, 0, 1, 2, 3, 2)], // F'
        [Swap(0, 4, 5, 6, 7, 0)], // D
        [Swap(0, 4, 5, 6, 7, 1)], // D2
        [Swap(0, 4, 5, 6, 7, 2)], // D'
        [Swap(2, 4, 5, 6, 7, 1)], // L2
        [Swap(1, 4, 5, 6, 7, 0)], // B
        [Swap(1, 4, 5, 6, 7, 1)], // B2
        [Swap(1, 4, 5, 6, 7, 2)], // B'
        [Swap(0, 0, 1, 2, 3, 1), Swap(2, 0, 5, 4, 1, 1), Swap(1, 0, 5, 4, 1, 1)], // Uw2
        [Swap(2, 0, 1, 2, 3, 1), Swap(1, 1, 4, 7, 2, 1), Swap(0, 1, 6, 5, 2, 1)], // Rw2
        [Swap(1, 0, 1, 2, 3, 1), Swap(0, 3, 2, 5, 4, 1), Swap(2, 0, 3, 6, 5, 1)], // Fw2
        [Swap(0, 4, 5, 6, 7, 1), Swap(2, 3, 2, 7, 6, 1), Swap(1, 3, 2, 7, 6, 1)], // Dw2
        [Swap(2, 4, 5, 6, 7, 1), Swap(1, 0, 3, 6, 5, 1), Swap(0, 0, 3, 4, 7, 1)], // Lw2
        [Swap(1, 4, 5, 6, 7, 1), Swap(0, 0, 7, 6, 1, 1), Swap(2, 1, 4, 7, 2, 1)], // Bw2
    ]

    var ud: [Int]
    var fb: [Int]
    var rl: [Int]
    var parity: Int

    init(ud: [Int], fb: [Int], rl: [Int], parity: Int) {
        self.ud = ud
        self.fb = fb
        self.rl = rl
        self.parity = parity
    }

    /// Rank the positions in `range` where `arr[i] != ref` (combinatorial number system).
    private static func rankSubset(_ arr: [Int], ref: Int, range: ClosedRange<Int>, k: Int) -> Int {
        var idx = 0
        var r = k
        for i in stride(from: range.upperBound, through: range.lowerBound, by: -1) where arr[i] != ref {
            idx += Constants.cnk[i][r]
            r -= 1
        }
        return idx
    }

    /// Inverse of `rankSubset`: decode `idx` into a k-subset of `range`.
    private static func unrankSubset(_ idx: Int, k: Int, range: ClosedRange<Int>) -> [Int] {
        var arr = Array(repeating: 0, count: range.upperBound + 1)
        var r = k
        var rem = idx
        for i in stride(from: range.upperBound, through: range.lowerBound, by: -1) where rem >= Constants.cnk[i][r] {
            rem -= Constants.cnk[i][r]
            r -= 1
            arr[i] = 1
        }
        return arr
    }

    /// Decode a combined index; mirrors `Center3.setct(_:)`.
    init(index: Int) {
        var idx = index
        let parity = idx & 1
        idx >>= 1
        let rl = Self.unrankSubset(Self.rl2std[idx % 12], k: 4, range: 0...7)
        idx /= 12
        var fb = Self.unrankSubset(idx % 35, k: 4, range: 0...6)
        fb.append(0) // fb[7] reference
        idx /= 35
        var ud = Self.unrankSubset(idx, k: 4, range: 0...6)
        ud.append(0) // ud[7] reference
        self.init(ud: ud, fb: fb, rl: rl, parity: parity)
    }

    /// Rank; mirrors `Center3.getct()`.
    var index: Int {
        var idx = Self.rankSubset(ud, ref: ud[7], range: 0...6, k: 4) * 35
        idx += Self.rankSubset(fb, ref: fb[7], range: 0...6, k: 4)
        idx *= 12
        let check = fb[7] ^ ud[7]
        idx += Self.std2rl[Self.rankSubset(rl, ref: check, range: 0...7, k: 4)]
        return parity + 2 * idx
    }

    private static func applySwap(_ arr: inout [Int], _ op: Swap) {
        let (a, b, c, d) = (op.a, op.b, op.c, op.d)
        switch op.key {
        case 0:
            let (ta, tb, tc, td) = (arr[a], arr[b], arr[c], arr[d])
            arr[a] = td
            arr[b] = ta
            arr[c] = tb
            arr[d] = tc
        case 1:
            arr.swapAt(a, c)
            arr.swapAt(b, d)
        default:
            let (ta, tb, tc, td) = (arr[a], arr[b], arr[c], arr[d])
            arr[a] = tb
            arr[b] = tc
            arr[c] = td
            arr[d] = ta
        }
    }

    func move(_ i: Int) -> Center3Ref {
        var next = self
        for op in Center3Ref.moveTable[i] {
            switch op.arr {
            case 0: Center3Ref.applySwap(&next.ud, op)
            case 1: Center3Ref.applySwap(&next.fb, op)
            default: Center3Ref.applySwap(&next.rl, op)
            }
        }
        next.parity ^= Center3Ref.pmove[i]
        return next
    }

    /// The 24 X-center components (ud, fb, rl) plus the parity bit.
    var components: [Int] {
        ud + fb + rl + [parity]
    }

    /// Maximum number of components any single move changes.
    static let maxMoved: Int = {
        var maxMoved = 0
        for m in 0..<20 {
            var touched = Set<Int>()
            for op in moveTable[m] {
                let base = op.arr * 8
                touched.formUnion([base + op.a, base + op.b, base + op.c, base + op.d])
            }
            if pmove[m] == 1 { touched.insert(24) } // parity component
            maxMoved = max(maxMoved, touched.count)
        }
        return maxMoved
    }()

    /// Admissible pruning lower bound over the component Hamming distance to the goal.
    static func pruningLowerBound(_ components: [Int], goal: [Int]) -> Int {
        let hamming = zip(components, goal).reduce(into: 0) { $0 += $1.0 != $1.1 ? 1 : 0 }
        return (hamming + maxMoved - 1) / maxMoved
    }
}

/// Reference model of the phase-3 edge coordinate: the permutation of the 12 wing-edge
/// pairs (Lehmer-coded, 12! raw states). The production coordinate (T-15) reduces this
/// by 8 symmetries to 1538 classes × 20160 and packs a 2-bit pruning table; the wide
/// half-turns below are placeholders for the real `mvrot` tables.
private struct Edge3Ref {
    static let rawCount = 479_001_600 // 12!
    static let moveCount = 20

    /// The 3×3-like edge-slot 4-cycles for the six faces (piece at a → b → c → d → a
    /// for a clockwise turn). Each slot lies on exactly two faces.
    static let faceCycles: [[[Int]]] = [
        [[0, 1, 2, 3]], // U:  UR UF UL UB
        [[0, 4, 8, 7]], // R:  UR FR DR BR
        [[1, 4, 9, 5]], // F:  UF FR DF FL
        [[8, 9, 10, 11]], // D:  DR DF DL DB
        [[2, 5, 10, 6]], // L:  UL FL DL BL
        [[3, 7, 11, 6]], // B:  UB BR DB BL
    ]

    /// The 20 phase-3 moves as (face, key). The six wide half-turns reuse their face's
    /// double turn until T-15 supplies the real `mvrot` tables.
    static let moveDefs: [(face: Int, key: Int)] = [
        (0, 0), (0, 1), (0, 2), // U, U2, U'
        (1, 1), // R2
        (2, 0), (2, 1), (2, 2), // F, F2, F'
        (3, 0), (3, 1), (3, 2), // D, D2, D'
        (4, 1), // L2
        (5, 0), (5, 1), (5, 2), // B, B2, B'
        (0, 1), (1, 1), (2, 1), (3, 1), (4, 1), (5, 1), // Uw2, Rw2, Fw2, Dw2, Lw2, Bw2
    ]

    var edge: [Int] // permutation of 0...11

    init(edge: [Int]) {
        self.edge = edge
    }

    /// Lehmer-code rank.
    var index: Int {
        var idx = 0
        var available = Array(0..<12)
        for i in 0..<12 {
            let pos = available.firstIndex(of: edge[i])!
            idx += pos * Constants.fact[11 - i]
            available.remove(at: pos)
        }
        return idx
    }

    /// Lehmer-code unrank.
    init(index: Int) {
        var edge: [Int] = []
        var available = Array(0..<12)
        var rem = index
        for i in 0..<12 {
            let f = Constants.fact[11 - i]
            let pos = rem / f
            rem %= f
            edge.append(available[pos])
            available.remove(at: pos)
        }
        self.init(edge: edge)
    }

    func move(_ m: Int) -> Edge3Ref {
        let (face, key) = Edge3Ref.moveDefs[m]
        var next = edge
        let cycle = Edge3Ref.faceCycles[face][0] // each face has exactly one 4-cycle
        let (a, b, c, d) = (cycle[0], cycle[1], cycle[2], cycle[3])
        switch key {
        case 0: (next[a], next[b], next[c], next[d]) = (next[d], next[a], next[b], next[c])
        case 1: (next[a], next[b], next[c], next[d]) = (next[c], next[d], next[a], next[b])
        default: (next[a], next[b], next[c], next[d]) = (next[b], next[c], next[d], next[a])
        }
        return Edge3Ref(edge: next)
    }

    /// Maximum number of edge slots any single move changes (each move is one 4-cycle).
    static let maxMoved = 4

    /// Admissible pruning lower bound: each move fixes at most `maxMoved` misplaced slots.
    static func pruningLowerBound(_ edge: [Int]) -> Int {
        let misplaced = edge.enumerated().reduce(into: 0) { $0 += $1.element != $1.offset ? 1 : 0 }
        return (misplaced + maxMoved - 1) / maxMoved
    }
}

// MARK: - Tests

/// Deterministic pseudo-random generator (LCG) for reproducible sampling.
private struct DeterministicRandom {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 1 : seed
    }

    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }

    mutating func below(_ n: Int) -> Int {
        Int(next() % UInt64(n))
    }
}

@Suite struct CoordinatesTests {

    // MARK: Center1

    @Test func testCenter1Roundtrip() {
        #expect(Constants.cnk[24][8] == Center1Ref.rawCount)
        #expect(Center1Ref.rawCount == 735_471)
        var rng = DeterministicRandom(seed: 11)
        var indices = [0, 1, Center1Ref.rawCount - 1]
        indices += (0..<20_000).map { _ in rng.below(Center1Ref.rawCount) }
        for i in indices {
            let c = Center1Ref(index: i)
            #expect(c.mask.nonzeroBitCount == 8, "index \(i) decoded to \(c.mask)")
            #expect(c.index == i, "roundtrip failed at \(i)")
        }
    }

    @Test func testCenter1MoveTable() {
        func inverse(_ m: Int) -> Int { (m / 3) * 3 + [2, 1, 0][m % 3] }
        for m in 0..<36 {
            // Each move permutes the 24 X-center positions bijectively.
            var destinations = Set<Int>()
            for p in 0..<24 {
                let moved = Center1Ref(mask: 1 << UInt32(p)).move(m)
                #expect(moved.mask.nonzeroBitCount == 1)
                destinations.insert(31 - moved.mask.leadingZeroBitCount)
            }
            #expect(destinations.count == 24, "move \(m) is not a bijection")
        }
        var rng = DeterministicRandom(seed: 12)
        for _ in 0..<300 {
            let s = Center1Ref(index: rng.below(Center1Ref.rawCount))
            for m in 0..<36 {
                let moved = s.move(m)
                #expect(moved.mask.nonzeroBitCount == 8)
                #expect(moved.move(inverse(m)).mask == s.mask, "move \(m) not invertible")
            }
        }
    }

    @Test func testCenter1PruningAdmissible() {
        #expect(Center1Ref.pruningLowerBound(Center1Ref.goal) == 0)
        var rng = DeterministicRandom(seed: 13)
        for _ in 0..<1_000 {
            let s = Center1Ref(index: rng.below(Center1Ref.rawCount))
            let h = Center1Ref.pruningLowerBound(s.mask)
            #expect(h >= 0)
            for m in 0..<36 {
                let h2 = Center1Ref.pruningLowerBound(s.move(m).mask)
                #expect(abs(h - h2) <= 1, "pruning bound not 1-Lipschitz (move \(m))")
            }
        }
    }

    // MARK: Center2

    @Test func testCenter2Roundtrip() {
        #expect(Constants.cnk[15][8] * Constants.cnk[7][4] * 2 == Center2Ref.rawCount)
        #expect(Center2Ref.rawCount == 450_450)
        var rng = DeterministicRandom(seed: 21)
        var indices = [0, 1, Center2Ref.rawCount - 1]
        indices += (0..<20_000).map { _ in rng.below(Center2Ref.rawCount) }
        for i in indices {
            let c = Center2Ref(index: i)
            #expect(c.ct[0..<15].reduce(0, +) == 8, "index \(i): ct must hold 8 ones")
            #expect(c.ct[15] == 0)
            #expect(c.rl[0..<7].reduce(0, +) == 4, "index \(i): rl must hold 4 ones")
            #expect(c.rl[7] == 0)
            #expect(c.index == i, "roundtrip failed at \(i)")
        }
    }

    @Test func testCenter2MoveTable() {
        func inverse(_ m: Int) -> Int { (m / 3) * 3 + [2, 1, 0][m % 3] }
        for m in 0..<36 {
            // Each move permutes the 24 center positions (ct and rl separately) bijectively.
            var destinations = Set<Int>()
            for p in 0..<24 {
                var c = Center2Ref(ct: Array(repeating: 0, count: 16),
                                   rl: Array(repeating: 0, count: 8), parity: 0)
                if p < 16 { c.ct[p] = 1 } else { c.rl[p - 16] = 1 }
                let moved = c.move(m)
                let ones = moved.ct.reduce(0, +) + moved.rl.reduce(0, +)
                #expect(ones == 1)
                let dest = moved.ct.firstIndex(of: 1) ?? (moved.rl.firstIndex(of: 1)! + 16)
                destinations.insert(dest)
            }
            #expect(destinations.count == 24, "move \(m) is not a bijection")
        }
        var rng = DeterministicRandom(seed: 22)
        for _ in 0..<300 {
            let s = Center2Ref(index: rng.below(Center2Ref.rawCount))
            for m in 0..<36 {
                let moved = s.move(m)
                #expect(moved.ct.reduce(0, +) == 8)
                #expect(moved.rl.reduce(0, +) == 4)
                #expect(moved.move(inverse(m)).index == s.index, "move \(m) not invertible")
            }
        }
    }

    @Test func testCenter2PruningAdmissible() {
        let goal = Center2Ref(index: 0).components
        #expect(Center2Ref.pruningLowerBound(goal, goal: goal) == 0)
        var rng = DeterministicRandom(seed: 23)
        for _ in 0..<1_000 {
            let s = Center2Ref(index: rng.below(Center2Ref.rawCount))
            let h = Center2Ref.pruningLowerBound(s.components, goal: goal)
            for m in 0..<36 {
                let h2 = Center2Ref.pruningLowerBound(s.move(m).components, goal: goal)
                #expect(abs(h - h2) <= 1, "pruning bound not 1-Lipschitz (move \(m))")
            }
        }
    }

    // MARK: Center3

    @Test func testCenter3Roundtrip() {
        #expect(35 * 35 * 12 * 2 == Center3Ref.rawCount)
        #expect(Center3Ref.rawCount == 29_400)
        for i in 0..<Center3Ref.rawCount {
            let c = Center3Ref(index: i)
            #expect(c.ud[0..<7].reduce(0, +) == 4 && c.ud[7] == 0, "index \(i): bad ud")
            #expect(c.fb[0..<7].reduce(0, +) == 4 && c.fb[7] == 0, "index \(i): bad fb")
            #expect(c.rl.reduce(0, +) == 4, "index \(i): bad rl")
            #expect(c.index == i, "roundtrip failed at \(i)")
        }
    }

    @Test func testCenter3MoveTable() {
        for m in 0..<20 {
            // Each move permutes the 24 center positions (ud, fb, rl separately) bijectively.
            var destinations = Set<Int>()
            for p in 0..<24 {
                var c = Center3Ref(ud: Array(repeating: 0, count: 8),
                                   fb: Array(repeating: 0, count: 8),
                                   rl: Array(repeating: 0, count: 8), parity: 0)
                if p < 8 { c.ud[p] = 1 } else if p < 16 { c.fb[p - 8] = 1 } else { c.rl[p - 16] = 1 }
                let moved = c.move(m)
                // Hoisted into a local: the #expect macro on newer Xcode toolchains
                // cannot type-check the long chained expression in reasonable time.
                let movedSum = moved.ud.reduce(0, +) + moved.fb.reduce(0, +) + moved.rl.reduce(0, +)
                #expect(movedSum == 1)
                let dest: Int
                if let i = moved.ud.firstIndex(of: 1) {
                    dest = i
                } else if let i = moved.fb.firstIndex(of: 1) {
                    dest = 8 + i
                } else {
                    dest = 16 + moved.rl.firstIndex(of: 1)!
                }
                destinations.insert(dest)
            }
            #expect(destinations.count == 24, "move \(m) is not a bijection")
        }
    }

    @Test func testCenter3PruningAdmissible() {
        let goal = Center3Ref(index: 0).components
        #expect(Center3Ref.pruningLowerBound(goal, goal: goal) == 0)
        var violations = 0
        for i in 0..<Center3Ref.rawCount {
            let s = Center3Ref(index: i)
            let h = Center3Ref.pruningLowerBound(s.components, goal: goal)
            for m in 0..<20 {
                let h2 = Center3Ref.pruningLowerBound(s.move(m).components, goal: goal)
                if abs(h - h2) > 1 { violations += 1 }
            }
        }
        #expect(violations == 0, "pruning bound must be 1-Lipschitz over the whole space")
    }

    // MARK: Edge3

    @Test func testEdge3Roundtrip() {
        #expect(Edge3Ref.rawCount == 479_001_600) // 12!
        var rng = DeterministicRandom(seed: 41)
        var indices = [0, 1, Edge3Ref.rawCount - 1]
        indices += (0..<20_000).map { _ in rng.below(Edge3Ref.rawCount) }
        for i in indices {
            let e = Edge3Ref(index: i)
            #expect(Set(e.edge).count == 12, "index \(i) decoded to a non-permutation")
            #expect(e.index == i, "roundtrip failed at \(i)")
        }
    }

    @Test func testEdge3MoveTable() {
        var rng = DeterministicRandom(seed: 42)
        var samples = [Edge3Ref(edge: Array(0..<12))]
        samples += (0..<200).map { _ in Edge3Ref(index: rng.below(Edge3Ref.rawCount)) }
        for m in 0..<20 {
            let (face, key) = Edge3Ref.moveDefs[m]
            let invMove = Edge3Ref.moveDefs.firstIndex { $0.face == face && $0.key == [2, 1, 0][key] }!
            for s in samples {
                let moved = s.move(m)
                #expect(Set(moved.edge).count == 12, "move \(m) broke the permutation")
                #expect(moved.move(invMove).edge == s.edge, "move \(m) not invertible")
            }
        }
    }

    @Test func testEdge3PruningAdmissible() {
        #expect(Edge3Ref.pruningLowerBound(Array(0..<12)) == 0)
        var rng = DeterministicRandom(seed: 43)
        for _ in 0..<1_000 {
            let s = Edge3Ref(index: rng.below(Edge3Ref.rawCount))
            let h = Edge3Ref.pruningLowerBound(s.edge)
            #expect(h >= 0)
            for m in 0..<20 {
                let h2 = Edge3Ref.pruningLowerBound(s.move(m).edge)
                #expect(abs(h - h2) <= 1, "pruning bound not 1-Lipschitz (move \(m))")
            }
        }
    }
}
