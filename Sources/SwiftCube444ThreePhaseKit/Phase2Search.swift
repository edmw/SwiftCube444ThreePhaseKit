// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

/// Phase 2 of the three-phase (TPR) search: an IDA\* over the `Center2` coordinate.
///
/// Mirrors `Search.search2` / `Search.init3` and the phase-2 portion of `Search.doSearch`
/// of the MIT-licensed `TPR-4x4x4-Solver` reference. For each
/// phase-1 candidate the search walks the symmetry-reduced center space and, whenever it
/// reaches a solved `Center2` state within the remaining depth, materialises the full cube,
/// rejects invalid edge states, and scores the candidate with the phase-3 pruning values.
/// Up to `maxSolutions` (100) candidates are collected.
internal struct Phase2Search {

    /// Default maximum number of phase-2 solutions collected before the search stops.
    static let maxSolutions = 100

    /// A phase-2 solution candidate.
    struct Candidate {
        /// Cube state after the phase-1 and phase-2 moves.
        var cube: CubeState.FullCube
        /// Full move sequence (phase-1 then phase-2), canonical moves 0...35.
        var moves: [Int]
        /// `length1 + length2 + max(edge3, center3 pruning)` — lower bound on the total length.
        var value: Int
        /// Number of phase-1 moves before the optional finishing moves.
        var length1: Int
        /// Number of phase-2 moves.
        var length2: Int
        /// Symmetry index carried from the phase-1 candidate's finishing step.
        var sym: Int
        /// Whether the phase-1 candidate appended two finishing moves.
        var add1: Bool
    }

    /// The candidate cube whose phase-2 coordinate the search currently solves.
    private var phase1Cube: CubeState.FullCube
    /// The phase-1 move sequence prepended to each collected phase-2 path.
    private var phase1Moves: [Int]
    /// Phase-1 length of the candidate currently being searched.
    private var length1 = 0
    /// Phase-2 target length (IDA\* depth) of the candidate currently being searched.
    private var length2 = 0
    /// Symmetry index carried from the phase-1 candidate.
    private var sym = 0
    /// Whether the phase-1 candidate appended two finishing moves.
    private var add1 = false
    /// Scratch buffer for the current phase-2 move path.
    private var move2: [Int]
    /// Collected phase-2 candidates.
    private var candidates: [Candidate] = []
    /// Scratch `Edge3` used to score collected candidates.
    private var e12 = Edge3()
    /// Effective solution budget for this run (default: `Phase2Search.maxSolutions`).
    private var maxSolutions: Int

    /// Creates a phase-2 search.
    ///
    /// - Parameter maxSolutions: Solution budget; defaults to `Phase2Search.maxSolutions`.
    /// Size of the phase-2 move buffer; the `maxLength2` relaxation in
    /// `search(phase1:)` is capped at this size, so depth < move2.count always.
    private static let move2BufferSize = 24

    init(maxSolutions: Int = Phase2Search.maxSolutions) {
        self.maxSolutions = maxSolutions
        move2 = [Int](repeating: 0, count: Phase2Search.move2BufferSize)
        phase1Cube = CubeState.FullCube()
        phase1Moves = []
    }

    /// Runs the full phase-2 search over the given phase-1 candidates.
    ///
    /// Mirrors the phase-2 portion of `Search.doSearch` in the reference: the combined
    /// length `length12` is widened from the best candidate's value, each candidate is
    /// tried at the phase-2 lengths allowed by the `maxLength2` budget, and the budget is
    /// relaxed until `maxSolutions` candidates have been collected.
    ///
    /// - Parameters:
    ///   - phase1: Phase-1 candidates ordered by `value` ascending.
    ///   - maxSolutions: Solution budget; defaults to `Phase2Search.maxSolutions`.
    /// - Returns: Up to `maxSolutions` candidates, ordered by `value` ascending.
    static func search(phase1: [Phase1Search.Candidate],
                       maxSolutions: Int = Phase2Search.maxSolutions) -> [Candidate] {
        guard let best = phase1.first else { return [] }
        var search = Phase2Search(maxSolutions: maxSolutions)
        var maxLength2 = 9
        var length12 = best.value

        repeat {
            var found = false
            length12 = best.value
            while length12 < 100 && !found {
                for candidate in phase1 {
                    // Candidates are value-ordered: once one exceeds length12, so do all.
                    if candidate.value > length12 { break }
                    if length12 - candidate.length1 > maxLength2 { continue }
                    var cube = candidate.cube
                    let ct2 = Center2(cube: cube.getCenter(),
                                      edgeParity: cube.getEdge().getParity())
                    let s2ct = ct2.getct()
                    let s2rl = ct2.getrl()
                    let length2 = length12 - candidate.length1
                    search.prepare(cube: candidate.cube, moves: candidate.moves,
                                   length1: candidate.length1, length2: length2,
                                   sym: candidate.sym, add1: candidate.add1)
                    if search.search2(ct: s2ct, rl: s2rl, maxl: length2, lm: 28, depth: 0) {
                        found = true
                        break
                    }
                }
                if !found { length12 += 1 }
            }
            maxLength2 += 1
        } while length12 == 100 && maxLength2 < Phase2Search.move2BufferSize

        return search.solutions()
    }

    /// Sets the candidate the next `search2` run will solve.
    mutating func prepare(cube: CubeState.FullCube, moves: [Int], length1: Int, length2: Int,
                          sym: Int = 0, add1: Bool = false) {
        phase1Cube = cube
        phase1Moves = moves
        self.length1 = length1
        self.length2 = length2
        self.sym = sym
        self.add1 = add1
    }

    // MARK: - IDA* Search

    /// Runs the IDA\* recursion from a `Center2` state.
    ///
    /// Mirrors `Search.search2` in the reference. Returns `true` once `maxSolutions`
    /// candidates have been collected, signalling the caller to stop.
    ///
    /// - Parameters:
    ///   - ct: Current `Center2` ct coordinate (0...6434).
    ///   - rl: Current `Center2` rl coordinate (0...69, includes the edge-parity bit).
    ///   - maxl: Remaining depth.
    ///   - lm: Previous phase-2 move index (28 = sentinel at the root); used to skip
    ///     redundant moves via `ckmv2`.
    ///   - depth: Current depth into `move2`.
    @discardableResult
    mutating func search2(ct: Int, rl: Int, maxl: Int, lm: Int, depth: Int) -> Bool {
        precondition(depth < move2.count, "phase-2 depth \(depth) exceeds the move buffer (\(move2.count))")
        if ct == 0 && Int(Center2.ctprun[rl]) == 0 && maxl == 0 {
            return collect()
        }
        // The reference iterates `for (m = 0; m < 23; m++)` and rewrites `m` to skip axes;
        // a while loop reproduces that exactly (the Java `continue` falls through `m++`).
        var m = 0
        while m < 23 {
            if MoveTables.ckmv2[lm][m] {
                m = MoveTables.skipAxis2[m] + 1
                continue
            }
            let ctx = Center2.ctmv[ct][m]
            let rlx = Center2.rlmv[rl][m]
            let prun = Int(Center2.ctprun[ctx * 70 + rlx])
            if prun >= maxl {
                if prun > maxl {
                    m = MoveTables.skipAxis2[m] + 1
                } else {
                    m += 1
                }
                continue
            }
            move2[depth] = MoveTables.move2std[m]
            if search2(ct: ctx, rl: rlx, maxl: maxl - 1, lm: m, depth: depth + 1) {
                return true
            }
            m += 1
        }
        return false
    }

    // MARK: - Solution Collection

    /// Materialises a collected solution, mirroring `Search.init3`.
    ///
    /// Replays the phase-2 path on a copy of the candidate cube, rejects states whose wing
    /// edges are not reducible, scores the candidate with the phase-3 pruning values, and
    /// appends it. Returns `true` at `maxSolutions`.
    private mutating func collect() -> Bool {
        var cube2 = phase1Cube
        for i in 0..<length2 {
            cube2.move(move2[i])
        }
        guard cube2.getEdge().checkEdge() else { return false }

        let eparity = e12.set(cube2.getEdge())
        let ct3 = Center3(cube: cube2.getCenter(), eXcParity: eparity ^ cube2.getCorner().getParity())
        let ct = ct3.getct()
        let prun = Edge3.getprun(e12.getsym())
        let value = length1 + length2 + max(prun, Int(Center3.prun[ct]))

        let moves = phase1Moves + Array(move2[0..<length2])
        candidates.append(Candidate(
            cube: cube2,
            moves: moves,
            value: value,
            length1: length1,
            length2: length2,
            sym: sym,
            add1: add1
        ))
        return candidates.count == maxSolutions
    }

    /// The collected candidates, ordered by `value` ascending (best first).
    func solutions() -> [Candidate] {
        candidates.sorted { $0.value < $1.value }
    }
}
