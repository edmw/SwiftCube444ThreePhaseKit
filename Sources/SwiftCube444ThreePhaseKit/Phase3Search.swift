// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

/// Phase 3 of the three-phase (TPR) search: an IDA\* over the combined `Center3` × `Edge3`
/// coordinates.
///
/// Mirrors `Search.search3` and the phase-3 portion of `Search.doSearch` of the
/// MIT-licensed `TPR-4x4x4-Solver` reference. The search takes the
/// best phase-2 candidates (up to `maxAttempts` = 100), reconstructs the scratch `Edge3`
/// state per depth from its permutation index, and walks the symmetry-reduced center/edge
/// space until both coordinates reach their solved index (0) within the remaining depth.
/// The total length `length123` is widened until a candidate yields a solution; the phase-3
/// depth budget `maxLength3` (starting at 13) is relaxed in turn.
///
/// Explicit deviation from the reference: the depth budget is capped at
/// `hardMaxLength3` (25) — the reference relaxes it without bound. The cap only
/// guarantees termination; a solvable state is always found far below it.
internal struct Phase3Search {

    /// Default number of best phase-2 candidates tried per length (the reference's
    /// `PHASE3_ATTEMPTS`).
    static let maxAttempts = 100

    /// Initial phase-3 depth budget (the reference's `MAX_LENGTH3`).
    static let initialMaxLength3 = 13

    /// Safety cap on the phase-3 depth budget; the reference relaxes it without bound, but a
    /// solvable state is always found far below this, and the cap guarantees termination.
    static let hardMaxLength3 = 25

    /// A phase-3 solution: the cube after the phase-3 moves, reduced to a solvable 3×3.
    struct Candidate {
        /// Cube state after the phase-1, phase-2, and phase-3 moves.
        var cube: CubeState.FullCube
        /// Full move sequence (phase-1, phase-2, then phase-3), canonical moves 0...35.
        var moves: [Int]
        /// `length123` — the total solution length found by the search.
        var value: Int
        /// Number of phase-1 moves before the optional finishing moves.
        var length1: Int
        /// Number of phase-2 moves.
        var length2: Int
        /// Number of phase-3 moves.
        var length3: Int
        /// Symmetry index carried from the phase-1 candidate's finishing step.
        var sym: Int
        /// Whether the phase-1 candidate appended two finishing moves.
        var add1: Bool
    }

    /// The candidate cube whose edge/center state the search currently solves.
    private var phase2Cube: CubeState.FullCube
    /// The phase-1+2 move sequence prepended to each collected phase-3 path.
    private var phase12Moves: [Int]
    /// Phase-1 length of the candidate currently being searched.
    private var length1 = 0
    /// Phase-2 length of the candidate currently being searched.
    private var length2 = 0
    /// Symmetry index carried from the phase-2 candidate.
    private var sym = 0
    /// Whether the phase-1 candidate appended two finishing moves.
    private var add1 = false
    /// Scratch buffer for the current phase-3 move path (phase-3 move indices 0...19).
    private var move3: [Int]
    /// Scratch `Edge3` per search depth, reconstructed from the permutation index.
    private var tempe: [Edge3]
    /// Effective attempt budget for this run (default: `Phase3Search.maxAttempts`).
    private var maxAttempts: Int

    /// Creates a phase-3 search.
    ///
    /// - Parameter maxAttempts: Number of best phase-2 candidates tried per length;
    ///   defaults to `Phase3Search.maxAttempts`.
    init(maxAttempts: Int = Phase3Search.maxAttempts) {
        self.maxAttempts = maxAttempts
        // Phase-3 depth is bounded by the relaxed depth budget (`hardMaxLength3`);
        // the buffers get two slots of headroom above it, so the deepest possible
        // recursion (depth = length3 - 1 <= hardMaxLength3 - 1) always fits.
        move3 = [Int](repeating: 0, count: Phase3Search.hardMaxLength3 + 2)
        tempe = (0..<(Phase3Search.hardMaxLength3 + 2)).map { _ in Edge3() }
        phase2Cube = CubeState.FullCube()
        phase12Moves = []
    }

    /// Runs the full phase-3 search over the given phase-2 candidates.
    ///
    /// Mirrors the phase-3 portion of `Search.doSearch` in the reference: the combined
    /// length `length123` is widened from the best candidate's value, each of the top
    /// `maxAttempts` candidates is tried at the phase-3 lengths allowed by the `maxLength3`
    /// budget, and the budget is relaxed until a solution is found.
    ///
    /// - Parameters:
    ///   - phase2: Phase-2 candidates ordered by `value` ascending.
    ///   - maxAttempts: Number of best phase-2 candidates tried per length;
    ///     defaults to `Phase3Search.maxAttempts`.
    /// - Returns: The first solution found, or `nil` if none was found within the budget.
    static func search(phase2: [Phase2Search.Candidate],
                       maxAttempts: Int = Phase3Search.maxAttempts) -> Candidate? {
        guard let best = phase2.first else { return nil }
        var search = Phase3Search(maxAttempts: maxAttempts)
        var maxLength3 = initialMaxLength3
        var length123 = best.value

        repeat {
            length123 = best.value
            while length123 < 100 {
                // Candidates are value-ordered: once one exceeds length123, so do all.
                for candidate in phase2.prefix(maxAttempts) {
                    if candidate.value > length123 { break }
                    let length3 = length123 - candidate.length1 - candidate.length2
                    if length3 > maxLength3 { continue }

                    var cube = candidate.cube
                    var e12 = Edge3()
                    let eparity = e12.set(cube.getEdge())
                    let ct3 = Center3(cube: cube.getCenter(),
                                      eXcParity: eparity ^ cube.getCorner().getParity())
                    let ct = ct3.getct()
                    let edge = e12.get(10)
                    let prun = Edge3.getprun(e12.getsym())

                    if prun <= length3 {
                        search.prepare(cube: candidate.cube, moves: candidate.moves,
                                       length1: candidate.length1, length2: candidate.length2,
                                       sym: candidate.sym, add1: candidate.add1)
                        if search.search3(edge: edge, ct: ct, prun: prun,
                                          maxl: length3, lm: 20, depth: 0) {
                            return search.makeCandidate(length3: length3, value: length123)
                        }
                    }
                }
                length123 += 1
            }
            maxLength3 += 1
        } while length123 == 100 && maxLength3 < hardMaxLength3

        return nil
    }

    /// Sets the candidate the next `search3` run will solve.
    mutating func prepare(cube: CubeState.FullCube, moves: [Int], length1: Int, length2: Int,
                          sym: Int = 0, add1: Bool = false) {
        phase2Cube = cube
        phase12Moves = moves
        self.length1 = length1
        self.length2 = length2
        self.sym = sym
        self.add1 = add1
    }

    // MARK: - IDA* Search

    /// Runs the IDA\* recursion from an `Edge3` × `Center3` state.
    ///
    /// Mirrors `Search.search3` in the reference. On success the phase-3 move path is left
    /// in `move3[0..<maxl]` (phase-3 move indices), ready for `makeCandidate`.
    ///
    /// - Parameters:
    ///   - edge: Current `Edge3` permutation index.
    ///   - ct: Current `Center3` ct coordinate.
    ///   - prun: Current `Edge3` pruning value (adjusted for depth mod 3).
    ///   - maxl: Remaining depth.
    ///   - lm: Previous phase-3 move index (20 = sentinel at the root); used to skip
    ///     redundant moves via `ckmv3`.
    ///   - depth: Current depth into `move3` / `tempe`.
    @discardableResult
    mutating func search3(edge: Int, ct: Int, prun: Int, maxl: Int, lm: Int, depth: Int) -> Bool {
        precondition(depth < move3.count && depth < tempe.count,
                     "phase-3 depth \(depth) exceeds the move buffer (\(move3.count))")
        if maxl == 0 {
            return edge == 0 && ct == 0
        }
        tempe[depth].set(edge)
        // The reference iterates `for (m = 0; m < 17; m++)` and rewrites `m` to skip axes;
        // a while loop reproduces that exactly (the Java `continue` falls through `m++`).
        var m = 0
        while m < 17 {
            if MoveTables.ckmv3[lm][m] {
                m = MoveTables.skipAxis3[m] + 1
                continue
            }
            let ctx = Center3.ctmove[ct][m]
            let prun1 = Int(Center3.prun[ctx])
            if prun1 >= maxl {
                if prun1 > maxl && m < 14 {
                    m = MoveTables.skipAxis3[m] + 1
                } else {
                    m += 1
                }
                continue
            }
            let edgex = Edge3.getmvrot(tempe[depth].edge, m << 3, 10)
            let cord1x = edgex / Edge3.N_RAW
            var symcord1x = Edge3.raw2sym[cord1x]
            let symx = symcord1x & 0x7
            symcord1x >>= 3
            let cord2x = Edge3.getmvrot(tempe[depth].edge, (m << 3) | symx, 10) % Edge3.N_RAW

            let prunx = Edge3.getprun(symcord1x * Edge3.N_RAW + cord2x, prun)
            if prunx >= maxl {
                if prunx > maxl && m < 14 {
                    m = MoveTables.skipAxis3[m] + 1
                } else {
                    m += 1
                }
                continue
            }
            if search3(edge: edgex, ct: ctx, prun: prunx, maxl: maxl - 1, lm: m, depth: depth + 1) {
                move3[depth] = m
                return true
            }
            m += 1
        }
        return false
    }

    // MARK: - Solution Materialisation

    /// Builds the solution candidate from the recorded phase-3 path.
    ///
    /// Mirrors the tail of the reference's phase-3 block: the phase-3 move indices are
    /// mapped through `move3std` and replayed onto the phase-2 candidate's cube.
    func makeCandidate(length3: Int, value: Int) -> Candidate {
        var cube = phase2Cube
        var phase3Moves: [Int] = []
        phase3Moves.reserveCapacity(length3)
        for i in 0..<length3 {
            let m = MoveTables.move3std[move3[i]]
            cube.move(m)
            phase3Moves.append(m)
        }
        return Candidate(
            cube: cube,
            moves: phase12Moves + phase3Moves,
            value: value,
            length1: length1,
            length2: length2,
            length3: length3,
            sym: sym,
            add1: add1
        )
    }
}
