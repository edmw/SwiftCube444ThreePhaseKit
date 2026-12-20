// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

/// A 4×4×4 move in the canonical 36-move space: 12 faces — 6 outer (`Ux1...Bx3`) and
/// 6 wide (`Uw1...Bw3`) — each with 3 powers (clockwise, double, counter-clockwise).
///
/// Phase 1 searches over all 36 moves (indices 0...35). Phase 2 (28 moves, indices
/// 0...27) and phase 3 (20 moves, indices 0...19) search over subsets of this space;
/// `MoveTables.move2std` / `MoveTables.move3std` map phase indices to canonical ones.
internal enum Move: UInt8, CaseIterable, Sendable {
    case Ux1 = 0, Ux2, Ux3
    case Rx1 = 3, Rx2, Rx3
    case Fx1 = 6, Fx2, Fx3
    case Dx1 = 9, Dx2, Dx3
    case Lx1 = 12, Lx2, Lx3
    case Bx1 = 15, Bx2, Bx3
    case Uw1 = 18, Uw2, Uw3
    case Rw1 = 21, Rw2, Rw3
    case Fw1 = 24, Fw2, Fw3
    case Dw1 = 27, Dw2, Dw3
    case Lw1 = 30, Lw2, Lw3
    case Bw1 = 33, Bw2, Bw3

    /// The number of moves in the canonical move space.
    static let count = 36

    var index: Int {
        Int(rawValue)
    }

    init?(index: Int) {
        guard (0..<Self.count).contains(index) else {
            return nil
        }
        self.init(rawValue: UInt8(index))
    }
}

/// Static lookup tables for the three phase move spaces, mirroring the TPR reference.
///
/// Move lists end with the `endOfMoves` sentinel (36). `ckmv[i][j]` marks move `j` as
/// redundant after move `i` so the search can skip it; `skipAxis[i]` is the jump target
/// when a move is pruned (the end of `i`'s face run).
internal enum MoveTables {
    /// Sentinel marking the end of a move list.
    static let endOfMoves = 36

    /// Phase-2 move space: the 18 outer moves, then `Uw2`, `Rw`, `Rw2`, `Rw'`, `Fw2`,
    /// `Dw2`, `Lw`, `Lw2`, `Lw'`, `Bw2`. Index 28 is the `endOfMoves` sentinel.
    static let move2std: [Int] = [
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, // Ux1 ... Bx3
        19, 21, 22, 23, 25, 28, 30, 31, 32, 34, // Uw2, Rw, Rw2, Rw', Fw2, Dw2, Lw, Lw2, Lw', Bw2
        endOfMoves,
    ]

    /// Phase-3 move space: `U`, `U2`, `U'`, `R2`, `F`, `F2`, `F'`, `D`, `D2`, `D'`, `L2`,
    /// `B`, `B2`, `B'`, plus the wide half-turns `Uw2`, `Rw2`, `Fw2`, `Dw2`, `Lw2`, `Bw2`.
    /// Index 20 is the `endOfMoves` sentinel.
    static let move3std: [Int] = [
        0, 1, 2, 4, 6, 7, 8, 9, 10, 11, 13, 15, 16, 17, // Ux1, Ux2, Ux3, Rx2, Fx1...Dx3, Lx2
        19, 22, 25, 28, 31, 34, // Uw2, Rw2, Fw2, Dw2, Lw2, Bw2
        endOfMoves,
    ]

    /// `ckmv[i][j]` is true when move `j` is redundant after move `i`: both on the same
    /// face, or on the same axis (`U`/`D`/`Uw`/`Dw`, `R`/`L`/`Rw`/`Lw`, `F`/`B`/`Fw`/`Bw`)
    /// with `i > j` (canonical order). Row 36 is the sentinel row: nothing is redundant.
    static let ckmv: [[Bool]] = {
        var table = Array(
            repeating: Array(repeating: false, count: Move.count),
            count: Move.count + 1
        )
        for i in 0..<Move.count {
            for j in 0..<Move.count {
                table[i][j] = (i / 3 == j / 3) || ((i / 3 % 3 == j / 3 % 3) && i > j)
            }
        }
        return table
    }()

    /// Phase-2 redundancy table: `ckmv2[i][j] = ckmv[move2std[i]][move2std[j]]`.
    /// Row 28 maps to the sentinel move and is always false.
    static let ckmv2: [[Bool]] = {
        var table = Array(repeating: Array(repeating: false, count: 28), count: 29)
        for i in 0..<29 {
            for j in 0..<28 {
                table[i][j] = ckmv[move2std[i]][move2std[j]]
            }
        }
        return table
    }()

    /// Phase-3 redundancy table: `ckmv3[i][j] = ckmv[move3std[i]][move3std[j]]`.
    /// Row 20 maps to the sentinel move and is always false.
    static let ckmv3: [[Bool]] = {
        var table = Array(repeating: Array(repeating: false, count: 20), count: 21)
        for i in 0..<21 {
            for j in 0..<20 {
                table[i][j] = ckmv[move3std[i]][move3std[j]]
            }
        }
        return table
    }()

    /// `skipAxis[i]` is the last move index `j ≥ i` such that every move `i...j` is
    /// redundant after `i` — the end of `i`'s face run — or 36 when the run reaches the
    /// end of the move space. The search jumps here when `ckmv[i][m]` prunes `m`.
    static let skipAxis: [Int] = {
        var table = Array(repeating: Move.count, count: Move.count)
        for i in 0..<Move.count {
            for j in i..<Move.count where !ckmv[i][j] {
                table[i] = j - 1
                break
            }
        }
        return table
    }()

    /// Phase-2 analogue of `skipAxis`; defaults to 28.
    static let skipAxis2: [Int] = {
        var table = Array(repeating: 28, count: 28)
        for i in 0..<28 {
            for j in i..<28 where !ckmv2[i][j] {
                table[i] = j - 1
                break
            }
        }
        return table
    }()

    /// Phase-3 analogue of `skipAxis`; defaults to 20.
    static let skipAxis3: [Int] = {
        var table = Array(repeating: 20, count: 20)
        for i in 0..<20 {
            for j in i..<20 where !ckmv3[i][j] {
                table[i] = j - 1
                break
            }
        }
        return table
    }()
}
