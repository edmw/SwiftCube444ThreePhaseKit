// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

/// Phase 1 of the three-phase (TPR) search: an IDA\* over the `Center1` coordinate.
///
/// Mirrors `Search.search1` / `Search.init2` of the MIT-licensed `TPR-4x4x4-Solver`
/// reference. The search walks the symmetry-reduced center
/// space and, whenever it reaches a solved `Center1` state within the remaining
/// depth, materialises the full cube, appends the symmetry "finishing" moves, and
/// scores the candidate with `value = length1 + ctprun[phase2]`. Candidates are kept
/// in a max-heap that retains only the `maxCandidates` (500) best of up to
/// `maxSolutions` (10 000) collected solutions.
internal struct Phase1Search {

    /// Default maximum number of phase-1 solutions collected before the search stops.
    static let maxSolutions = 10_000

    /// Default number of best candidates retained (the phase-2 attempt budget).
    static let maxCandidates = 500

    /// A phase-1 solution candidate.
    struct Candidate {
        /// Cube state after the phase-1 moves and any finishing moves.
        var cube: CubeState.FullCube
        /// Phase-1 move sequence (canonical moves 0...35), including finishing moves.
        var moves: [Int]
        /// `length1 + ctprun[phase2]` — lower bound on the total solution length.
        var value: Int
        /// Number of phase-1 moves before the optional finishing moves.
        var length1: Int
        /// Whether two finishing moves were appended.
        var add1: Bool
        /// Symmetry index after the finishing step.
        var sym: Int
    }

    /// The phase-1 target length (IDA\* depth). Set by the orchestrator before each run.
    private(set) var length1 = 0

    /// The input cube whose center state phase 1 solves (move buffer expected empty).
    private let cube: CubeState.FullCube

    /// Scratch buffer for the current phase-1 move path.
    private var move1: [Int]

    /// Max-heap of the best candidates (root holds the largest `value`, i.e. the worst).
    private var candidates: [Candidate] = []

    /// Total number of solutions collected so far (drives the stop condition).
    private var collected = 0

    /// Effective solution budget for this run (default: `Phase1Search.maxSolutions`).
    private var maxSolutions: Int

    /// Effective beam width for this run (default: `Phase1Search.maxCandidates`).
    private var maxCandidates: Int

    /// Creates a phase-1 search for the given cube.
    ///
    /// - Parameters:
    ///   - cube: The cube to solve. Its move buffer is expected to be empty
    ///     (the state set directly), so phase-1 moves are the only buffered moves.
    ///   - maxSolutions: Solution budget; defaults to `Phase1Search.maxSolutions`.
    ///   - maxCandidates: Beam width; defaults to `Phase1Search.maxCandidates`.
    init(cube: CubeState.FullCube,
         maxSolutions: Int = Phase1Search.maxSolutions,
         maxCandidates: Int = Phase1Search.maxCandidates) {
        self.cube = cube
        self.maxSolutions = maxSolutions
        self.maxCandidates = maxCandidates
        // Phase-1 depth is bounded by the maximum Center1 pruning distance (8);
        // two extra slots hold the finishing moves.
        move1 = [Int](repeating: 0, count: 17)
    }

    /// Runs the full phase-1 search and returns the best candidates.
    ///
    /// Mirrors the phase-1 portion of `Search.doSearch` in the reference: the three
    /// center orientations (U/D, R/L, F/B color groups) are tried at increasing
    /// phase-1 lengths, starting at the minimum pruning distance, until the
    /// `maxSolutions` budget is exhausted.
    ///
    /// - Parameters:
    ///   - cube: The cube to solve (move buffer expected empty).
    ///   - maxSolutions: Solution budget; defaults to `Phase1Search.maxSolutions`.
    ///   - maxCandidates: Beam width; defaults to `Phase1Search.maxCandidates`.
    /// - Returns: Up to `maxCandidates` candidates, ordered by `value` ascending.
    static func search(cube: CubeState.FullCube,
                       maxSolutions: Int = Phase1Search.maxSolutions,
                       maxCandidates: Int = Phase1Search.maxCandidates) -> [Candidate] {
        var search = Phase1Search(cube: cube, maxSolutions: maxSolutions, maxCandidates: maxCandidates)
        var probe = cube
        let center = probe.getCenter()
        let ud = Center1(cube: center, urf: 0).getsym()
        let fb = Center1(cube: center, urf: 1).getsym()
        let rl = Center1(cube: center, urf: 2).getsym()
        let udprun = Int(Center1.csprun[ud >> 6])
        let fbprun = Int(Center1.csprun[fb >> 6])
        let rlprun = Int(Center1.csprun[rl >> 6])

        var length1 = min(min(udprun, fbprun), rlprun)
        while length1 < 100 {
            search.setLength1(length1)
            // Order and short-circuiting match the reference: rl, ud, fb.
            if (rlprun <= length1 && search.search1(ct: rl >> 6, sym: rl & 0x3f, maxl: length1, lm: -1, depth: 0))
                || (udprun <= length1 && search.search1(ct: ud >> 6, sym: ud & 0x3f, maxl: length1, lm: -1, depth: 0))
                || (fbprun <= length1 && search.search1(ct: fb >> 6, sym: fb & 0x3f, maxl: length1, lm: -1, depth: 0)) {
                break
            }
            length1 += 1
        }
        return search.solutions()
    }

    /// Sets the phase-1 target length for subsequent `search1` runs.
    mutating func setLength1(_ n: Int) {
        length1 = n
    }

    /// Whether the solution budget has been exhausted.
    var isComplete: Bool {
        collected >= maxSolutions
    }

    // MARK: - IDA* Search

    /// Runs the IDA\* recursion from a symmetry state.
    ///
    /// Mirrors `Search.search1` in the reference. Returns `true` once `maxSolutions`
    /// solutions have been collected, signalling the caller to stop.
    ///
    /// - Parameters:
    ///   - ct: Current `Center1` symmetry class (0...15581).
    ///   - sym: Symmetry mapping the current state to its class representative (0...47).
    ///   - maxl: Remaining depth.
    ///   - lm: Previous move axis (or -1 at the root); used to skip same-axis moves.
    ///   - depth: Current depth into `move1`.
    @discardableResult
    mutating func search1(ct: Int, sym: Int, maxl: Int, lm: Int, depth: Int) -> Bool {
        // The buffer holds the Center1 max pruning distance (8) plus the two
        // finishing moves, with headroom; trap instead of overflowing if the
        // invariant is ever violated.
        precondition(depth < move1.count, "phase-1 depth \(depth) exceeds the move buffer (\(move1.count))")
        // At low depths, collect solutions when reaching the phase-1 goal (ct == 0).
        if ct == 0 && maxl < 5 {
            return maxl == 0 && collect(sym: sym)
        }
        var axis = 0
        while axis < 27 {
            // Skip the previous axis and its two opposites on the same rotation axis.
            if axis == lm || axis == lm - 9 || axis == lm - 18 {
                axis += 3
                continue
            }
            for power in 0..<3 {
                let m = axis + power
                let ctx = Center1.ctsmv[ct][Center1.symmove[sym][m]]
                let prun = Int(Center1.csprun[ctx >> 6])
                if prun >= maxl {
                    if prun > maxl {
                        break
                    }
                    continue
                }
                let symx = Center1.symmult[sym][ctx & 0x3f]
                move1[depth] = m
                if search1(ct: ctx >> 6, sym: symx, maxl: maxl - 1, lm: axis, depth: depth + 1) {
                    return true
                }
            }
            axis += 3
        }
        return false
    }

    // MARK: - Solution Collection

    /// Materialises a collected solution, mirroring `Search.init2`.
    ///
    /// Replays the phase-1 path on a copy of the input cube, applies the symmetry
    /// finishing moves, scores the candidate with the phase-2 pruning value, and pushes
    /// it into the best-of-`maxCandidates` heap. Returns `true` at `maxSolutions`.
    private mutating func collect(sym: Int) -> Bool {
        var phase1Cube = cube
        for i in 0..<length1 {
            phase1Cube.move(move1[i])
        }

        // Apply the finishing moves selected by the symmetry, mirroring `Search.init2`.
        var add1 = false
        var symOut = sym
        switch Center1.finish[sym] {
        case 0:
            phase1Cube.move(24) // Fw
            phase1Cube.move(35) // Bw'
            move1[length1] = 24
            move1[length1 + 1] = 35
            add1 = true
            symOut = Center1.finishSymUD
        case 12_869:
            phase1Cube.move(18) // Uw
            phase1Cube.move(29) // Dw'
            move1[length1] = 18
            move1[length1 + 1] = 29
            add1 = true
            symOut = Center1.finishSymFB
        case 735_470:
            add1 = false
            symOut = Center1.finishSymRL
        default:
            break
        }

        let ct2 = Center2(cube: phase1Cube.getCenter(), edgeParity: phase1Cube.getEdge().getParity())
        if !ct2.isValid() {
            return false
        }

        let s2ct = ct2.getct()
        let s2rl = ct2.getrl()
        let ctp = Int(Center2.ctprun[s2ct * 70 + s2rl])

        collected += 1
        let totalLength1 = length1 + (add1 ? 2 : 0)
        let moves = Array(move1[0..<totalLength1])
        // Mirrors `Search.init2` in the reference: `value` and `length1` count the
        // phase-1 moves only; the two finishing moves are carried in `moves`
        // (and in the cube) but are not scored.
        push(Candidate(
            cube: phase1Cube,
            moves: moves,
            value: ctp + length1,
            length1: length1,
            add1: add1,
            sym: symOut
        ))
        return collected == maxSolutions
    }

    // MARK: - Best-of-N Max-Heap

    /// Pushes a candidate, keeping only the `maxCandidates` smallest values.
    ///
    /// The heap is a max-heap keyed by `value`, so the root is the worst retained
    /// candidate. A new candidate displaces the root only when it is strictly better.
    private mutating func push(_ candidate: Candidate) {
        if candidates.count < maxCandidates {
            candidates.append(candidate)
            siftUp(candidates.count - 1)
        } else if candidate.value < candidates[0].value {
            candidates[0] = candidate
            siftDown(0)
        }
    }

    private mutating func siftUp(_ start: Int) {
        var i = start
        while i > 0 {
            let parent = (i - 1) / 2
            if candidates[i].value <= candidates[parent].value {
                break
            }
            candidates.swapAt(i, parent)
            i = parent
        }
    }

    private mutating func siftDown(_ start: Int) {
        var i = start
        let count = candidates.count
        while true {
            let left = 2 * i + 1
            let right = 2 * i + 2
            var largest = i
            if left < count && candidates[left].value > candidates[largest].value {
                largest = left
            }
            if right < count && candidates[right].value > candidates[largest].value {
                largest = right
            }
            if largest == i {
                break
            }
            candidates.swapAt(i, largest)
            i = largest
        }
    }

    /// The retained candidates, ordered by `value` ascending (best first).
    func solutions() -> [Candidate] {
        candidates.sorted { $0.value < $1.value }
    }
}
