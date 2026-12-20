// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation

/// Center1 coordinate: 24 centers reduced to 8 U/D centers (binary 24-bit with 8 ones).
/// C(24,8) = 735,471 raw states → 15,582 symmetry classes under 48 cube symmetries.
internal struct Center1: Equatable {
    // Raw data: 24 bytes, 8 ones (U/D centers), 16 zeros (other centers)
    internal var ct: [UInt8] = Array(repeating: 0, count: 24)

    // MARK: - Static Tables (populated by TableBuilder)

    /// Move table: [15582][36] -> packed sym*64 + move
    nonisolated(unsafe) internal static var ctsmv: [[Int]] = []

    /// Pruning table: [15582] -> depth (0-10)
    nonisolated(unsafe) internal static var csprun: [UInt8] = []

    /// Symmetry multiplication table: [48][48] -> 48
    nonisolated(unsafe) internal static var symmult: [[Int]] = []

    /// Symmetry-conjugate move: [48][36] -> 36
    nonisolated(unsafe) internal static var symmove: [[Int]] = []

    /// Symmetry inverses: [48] -> 48
    nonisolated(unsafe) internal static var syminv: [Int] = []

    /// Finished state for each symmetry: [48] -> raw index
    nonisolated(unsafe) internal static var finish: [Int] = []

    /// Symmetry index for phase-1 finish case 0 -> case 12869 (Fw Bw')
    nonisolated(unsafe) internal static var finishSymUD: Int = 0

    /// Symmetry index for phase-1 finish case 12869 -> case 735470 (Uw Dw')
    nonisolated(unsafe) internal static var finishSymFB: Int = 0

    /// Symmetry index for phase-1 finish case 735470 -> case 0 (no moves)
    nonisolated(unsafe) internal static var finishSymRL: Int = 0

    /// Lock for thread-safe initialization
    private static let symInitLock = NSLock()

    /// Raw index -> packed sym*64 + symInv (or -1 if not representative)
    nonisolated(unsafe) internal static var raw2sym: [Int] = []

    /// Representative raw index for each symmetry class: [15582] -> raw
    nonisolated(unsafe) internal static var sym2raw: [Int] = []

    // MARK: - Initialization

    /// Creates a solved Center1 (first 8 centers are U/D)
    internal init() {
        for i in 0..<8 {
            ct[i] = 1
        }
        for i in 8..<24 {
            ct[i] = 0
        }
    }

    /// Creates from CenterCube and URF face mapping
    internal init(cube: CubeState.CenterCube, urf: Int) {
        for i in 0..<24 {
            ct[i] = (cube.ct[i] % 3 == urf) ? 1 : 0
        }
    }

    /// Copy constructor
    internal init(_ other: Center1) {
        ct = other.ct
    }

    /// Creates from raw center array
    internal init(_ ct: [UInt8]) {
        self.ct = ct
    }

    // MARK: - Raw Index Conversion (Combinatorial Number System)

    /// Converts current state to raw combinatorial index (0..735470)
    internal func get() -> Int {
        var idx = 0
        var r = 8
        for i in (0..<24).reversed() where ct[i] == 1 {
            idx += Constants.cnk[i][r]
            r -= 1
        }
        return idx
    }

    /// Sets state from raw combinatorial index
    internal mutating func set(_ idx: Int) {
        var idx = idx
        var r = 8
        for i in (0..<24).reversed() {
            ct[i] = 0
            if idx >= Constants.cnk[i][r] {
                idx -= Constants.cnk[i][r]
                r -= 1
                ct[i] = 1
            }
        }
    }

    /// Copies state from another Center1
    internal mutating func set(_ other: Center1) {
        for i in 0..<24 {
            ct[i] = other.ct[i]
        }
    }

    // MARK: - Symmetry

    /// Returns packed symmetry index: `symClass * 64 + symInv`
    internal func getsym() -> Int {
        let raw = get()
        let packed = Self.raw2sym[raw]
        return packed
    }

    /// Returns symmetry class index (0..15581) or -1 if not found
    internal static func raw2symIndex(_ n: Int) -> Int {
        // Binary search in sym2raw
        var lo = 0
        var hi = sym2raw.count - 1
        while lo <= hi {
            let mid = (lo + hi) >> 1
            if sym2raw[mid] < n {
                lo = mid + 1
            } else if sym2raw[mid] > n {
                hi = mid - 1
            } else {
                return mid
            }
        }
        return -1
    }

    // MARK: - Moves

    /// Applies a move (0..35) to this Center1
    internal mutating func move(_ m: Int) {
        let key = m % 3
        let face = m / 3

        switch face {
        case 0: // U
            Self.swap(&ct, 0, 1, 2, 3, key)
        case 1: // R
            Self.swap(&ct, 16, 17, 18, 19, key)
        case 2: // F
            Self.swap(&ct, 8, 9, 10, 11, key)
        case 3: // D
            Self.swap(&ct, 4, 5, 6, 7, key)
        case 4: // L
            Self.swap(&ct, 20, 21, 22, 23, key)
        case 5: // B
            Self.swap(&ct, 12, 13, 14, 15, key)
        case 6: // u (wide U)
            Self.swap(&ct, 0, 1, 2, 3, key)
            Self.swap(&ct, 8, 20, 12, 16, key)
            Self.swap(&ct, 9, 21, 13, 17, key)
        case 7: // r (wide R)
            Self.swap(&ct, 16, 17, 18, 19, key)
            Self.swap(&ct, 1, 15, 5, 9, key)
            Self.swap(&ct, 2, 12, 6, 10, key)
        case 8: // f (wide F)
            Self.swap(&ct, 8, 9, 10, 11, key)
            Self.swap(&ct, 2, 19, 4, 21, key)
            Self.swap(&ct, 3, 16, 5, 22, key)
        case 9: // d (wide D)
            Self.swap(&ct, 4, 5, 6, 7, key)
            Self.swap(&ct, 10, 18, 14, 22, key)
            Self.swap(&ct, 11, 19, 15, 23, key)
        case 10: // l (wide L)
            Self.swap(&ct, 20, 21, 22, 23, key)
            Self.swap(&ct, 0, 8, 4, 14, key)
            Self.swap(&ct, 3, 11, 7, 13, key)
        case 11: // b (wide B)
            Self.swap(&ct, 12, 13, 14, 15, key)
            Self.swap(&ct, 1, 20, 7, 18, key)
            Self.swap(&ct, 0, 23, 6, 17, key)
        default:
            break
        }
    }

    // MARK: - Cube Rotations (for symmetry generation)

    /// Applies a cube rotation (0..3) for symmetry group generation
    /// Uses WIDE moves (indices 18-35) matching Java reference exactly
    /// 0: y2 (Uw2 + Dw2), 1: x (Rw + Lw'), 2: z (explicit swap), 3: y (Uw + Dw' + Fw + Bw')
    internal mutating func rot(_ r: Int) {
        switch r {
        case 0:
            // y2: Uw2 + Dw2 (wide moves: indices 19, 28)
            move(19) // Uw2
            move(28) // Dw2
        case 1:
            // x: Rw + Lw' (wide moves: indices 21, 32)
            move(21) // Rw
            move(32) // Lw'
        case 2:
            // z: explicit swap (same as Java)
            Self.swap(&ct, 0, 3, 1, 2, 1)
            Self.swap(&ct, 8, 11, 9, 10, 1)
            Self.swap(&ct, 4, 7, 5, 6, 1)
            Self.swap(&ct, 12, 15, 13, 14, 1)
            Self.swap(&ct, 16, 19, 21, 22, 1)
            Self.swap(&ct, 17, 18, 20, 23, 1)
        case 3:
            // y: Uw + Dw' + Fw + Bw' (wide moves: indices 18, 29, 24, 35)
            move(18) // Uw
            move(29) // Dw'
            move(24) // Fw
            move(35) // Bw'
        default:
            break
        }
    }

    /// Applies multiple cube rotations for symmetry index
    internal mutating func rotate(_ r: Int) {
        var r = r
        var j = 0
        while r > 0 {
            rot(0)
            if j % 2 == 1 { rot(1) }
            if j % 8 == 7 { rot(2) }
            if j % 16 == 15 { rot(3) }
            r -= 1
            j += 1
        }
    }

    // MARK: - Static Initialization (called by TableBuilder)

    /// Initializes symmetry group tables (symmult, symmove, syminv, finish)
    /// Uses the marked cube (24 distinct centers) for correct group theory,
    /// and rotate() for symmetry application to match tests.
    internal static func initSym() {
        symInitLock.lock()
        defer { symInitLock.unlock() }

        // Skip if already initialized
        if !symmult.isEmpty { return }

        // Initialize static arrays to correct sizes
        symmult = [[Int]](repeating: [Int](repeating: 0, count: 48), count: 48)
        symmove = [[Int]](repeating: [Int](repeating: 0, count: 36), count: 48)
        syminv = [Int](repeating: 0, count: 48)
        finish = [Int](repeating: 0, count: 48)

        // Step 1: Generate all 48 symmetry states on the marked cube using rotate()
        var marked = Center1()
        for i in 0..<24 { marked.ct[i] = UInt8(i) }

        var symStates: [Center1] = []
        symStates.reserveCapacity(48)
        for i in 0..<48 {
            var s = Center1(marked.ct)
            s.rotate(i)
            symStates.append(s)
        }

        // Verify all 48 states are distinct
        var seen = Set<String>()
        for s in 0..<48 {
            let key = symStates[s].ct.map { String($0) }.joined(separator: ",")
            seen.insert(key)
        }
        if seen.count != 48 {
            fatalError("rotate() produced only \(seen.count) distinct symmetries")
        }

        // Step 2: Compute permutation for each symmetry: perm[s][src] = dest
        // where value from source position `src` ends up at destination `dest`.
        var perm: [[Int]] = Array(repeating: [Int](repeating: 0, count: 24), count: 48)
        for s in 0..<48 {
            for src in 0..<24 {
                var found = false
                for dest in 0..<24 where symStates[s].ct[dest] == UInt8(src) {
                    perm[s][src] = dest
                    found = true
                    break
                }
                if !found {
                    fatalError("perm[\(s)][\(src)] not found - symStates[\(s)] not a permutation")
                }
            }
        }

        // Verify perm[0] is identity and all perms are distinct from identity
        for i in 0..<24 where perm[0][i] != i {
            fatalError("perm[0] not identity at \(i): \(perm[0][i])")
        }
        for s in 1..<48 {
            var isIdentity = true
            for i in 0..<24 where perm[s][i] != i {
                isIdentity = false
                break
            }
            if isIdentity {
                fatalError("perm[\(s)] is identity (should be distinct from perm[0])")
            }
        }

        // Step 3: Build symmult by permutation composition: perm[c] = perm[a] ∘ perm[b]
        // This means: apply symmetry b first, then symmetry a (G_a * G_b = G_c).
        for a in 0..<48 {
            for b in 0..<48 {
                // Compute composition perm_a ∘ perm_b
                var comp = [Int](repeating: 0, count: 24)
                for i in 0..<24 {
                    comp[i] = perm[a][perm[b][i]]
                }
                // Find c where perm[c] == comp
                var found = false
                for c in 0..<48 {
                    var match = true
                    for i in 0..<24 where perm[c][i] != comp[i] {
                        match = false
                        break
                    }
                    if match {
                        // Debug: for b=0, comp = perm[a], so match must be c=a
                        if b == 0 {
                            if c != a {
                                fatalError(
                                    "Right identity failed: symmult[\(a)][0] = \(c), expected \(a). " +
                                    "comp=\(comp), perm[a]=\(perm[a])"
                                )
                            }
                        }
                        if a == 0 {
                            if c != b {
                                fatalError("Left identity failed: symmult[0][\(b)] = \(c), expected \(b)")
                            }
                        }
                        symmult[a][b] = c
                        if c == 0 {
                            syminv[a] = b
                        }
                        found = true
                        break
                    }
                }
                if !found {
                    fatalError("No matching permutation for symmult[\(a)][\(b)]. comp=\(comp)")
                }
            }
        }

        // The composition above yields symmult[a][b] = G_a ∘ G_b, but every use site
        // (and the Java/C references) expects the opposite-group convention
        // symmult[i][j] = k with G_k = G_j ∘ G_i. Transpose to match.
        var transposed = [[Int]](repeating: [Int](repeating: 0, count: 48), count: 48)
        for a in 0..<48 {
            for b in 0..<48 {
                transposed[b][a] = symmult[a][b]
            }
        }
        symmult = transposed

        // Step 4: Build symmove using the marked cube and rotate() (Java port method)
        // This ensures the conjugate move relation holds on the marked cube,
        // which guarantees it holds on all states (group-theoretic relation).
        // Relation: move(m) ∘ G_s = G_s ∘ move(m2)  where m2 = symmove[s][m]
        // On marked cube: G_s = rotate(s)
        let e = Center1(marked.ct)  // marked cube (24 distinct)
        for s in 0..<48 {
            // Apply G_s⁻¹ to marked to get the state for left side
            var c = Center1(e.ct)
            c.rotate(syminv[s])
            for m in 0..<36 {
                // Left side: move(m) then G_s
                var d = Center1(c.ct)
                d.move(m)
                d.rotate(s)
                // Right side: find m2 such that G_s then move(m2) gives same result
                for m2 in 0..<36 {
                    var f = Center1(e.ct)
                    f.move(m2)
                    if f.equals(d) {
                        symmove[s][m] = m2
                        break
                    }
                }
            }
        }

        // Step 5: Build finish table using marked cube and generator progression (Java port method)
        // finish[syminv[i]] = state after applying symmetry i to solved state
        let solved = Center1()
        var c = Center1(solved.ct)
        for i in 0..<48 {
            finish[syminv[i]] = c.get()
            c.rot(0)
            if i % 2 == 1 { c.rot(1) }
            if i % 8 == 7 { c.rot(2) }
            if i % 16 == 15 { c.rot(3) }
        }

        // Phase-1 to phase-2 symmetry transition after the finishing moves,
        // mirroring the explicit assignments in `Search.init2` of the reference.
        //   finish[sym] == 0       -> append Fw Bw', carry sym 19
        //   finish[sym] == 12869   -> append Uw Dw', carry sym 34
        //   finish[sym] == 735470  -> no finishing moves, carry sym 0
        finishSymUD = 19
        finishSymFB = 34
        finishSymRL = 0
    }

    /// Initializes symmetry class representatives (sym2raw, raw2sym)
    /// Uses the generator progression (same as original Java reference).
    internal static func initSym2Raw() {
        var c = Center1()
        var occ = [UInt32](repeating: 0, count: 735471 / 32 + 1)
        var count = 0
        raw2sym = [Int](repeating: -1, count: 735471)
        sym2raw = [Int](repeating: 0, count: 15582)

        for i in 0..<735471 {
            let word = i >> 5
            let bit = i & 0x1f
            if (occ[word] & (1 << bit)) == 0 {
                c.set(i)
                for j in 0..<48 {
                    let idx = c.get()
                    occ[idx >> 5] |= (1 << (idx & 0x1f))
                    raw2sym[idx] = count << 6 | syminv[j]
                    c.rot(0)
                    if j % 2 == 1 { c.rot(1) }
                    if j % 8 == 7 { c.rot(2) }
                    if j % 16 == 15 { c.rot(3) }
                }
                sym2raw[count] = i
                count += 1
            }
        }
        assert(count == 15582, "Expected 15582 symmetry classes, got \(count)")
    }

    /// Builds move table: ctsmv[symClass][move] = packed sym*64 + symInv
    internal static func createMoveTable() {
        ctsmv = [[Int]](repeating: [Int](repeating: 0, count: 36), count: 15582)
        var c = Center1()
        var d = Center1()

        for i in 0..<15582 {
            d.set(sym2raw[i])
            for m in 0..<36 {
                c = Center1(d.ct)
                c.move(m)
                ctsmv[i][m] = c.getsym()
            }
        }
    }

    /// Builds pruning table (BFS from solved state)
    internal static func createPrun() {
        csprun = [UInt8](repeating: 0xFF, count: 15582)
        csprun[0] = 0
        var depth = 0
        var done = 1

        while done != 15582 {
            let inv = depth > 4
            let select = inv ? 0xFF : UInt8(depth)
            let check = inv ? UInt8(depth) : 0xFF
            depth += 1

            // Use all 36 moves for the pruning table to ensure the symmetry-reduced
            // graph is fully connected. This makes the heuristic admissible (never
            // overestimates) for the phase-1 search which uses only 27 moves.
            for i in 0..<15582 {
                if csprun[i] != select { continue }
                for m in 0..<36 {
                    let idx = ctsmv[i][m] >> 6
                    if csprun[idx] != check { continue }
                    done += 1
                    if inv {
                        csprun[i] = UInt8(depth)
                        break
                    } else {
                        csprun[idx] = UInt8(depth)
                    }
                }
            }

            // Safety guard: the diameter of the Center1 graph is < 20; if we exceed
            // this something is wrong with the move/symmetry tables.
            if depth > 30 {
                fatalError("Center1 pruning table BFS did not converge (depth=\(depth), done=\(done)/15582)")
            }
        }
    }

    // MARK: - Helpers

    /// Swaps 4 elements in array according to key (0=CW, 1=Half, 2=CCW)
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

    /// Equality check
    internal func equals(_ other: Center1) -> Bool {
        return ct == other.ct
    }
}
