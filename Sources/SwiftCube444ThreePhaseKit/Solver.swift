// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation
import SwiftCube333TwoPhaseKit

/// A thread-safe solver for 4×4×4 random-state scrambles.
///
/// Solves via three-phase reduction (TPR: Center1 → Center2 → Center3/Edge3)
/// and finishes the reduced 3×3 with `SwiftCube333TwoPhaseKit`. The solver is
/// stateless: all mutable state lives in the lookup tables, which are generated
/// exactly once (see `TableStore`) and read-only afterwards, so any number of
/// `search` calls may run concurrently.
public final class Solver: Sendable {

    /// Creates a solver.
    public init() {}

    /// Pre-generates the lookup tables used by the search.
    ///
    /// By default the tables are generated lazily on the first `search` call,
    /// which makes that first call noticeably slower than subsequent ones.
    /// Calling `installTables()` generates them up front, for example on a
    /// background thread at app start, so that the first `search` runs at
    /// steady-state speed.
    ///
    /// Calling this method is optional: if you never call it, the tables are
    /// still generated on the first `search`. It is safe to call it any number
    /// of times and concurrently with `search`; the tables are generated
    /// exactly once, and later calls are no-ops. The `progress` callback of the
    /// call that triggers the build reports `(phase, done, total)` once per
    /// phase; the callback of a call that joins an in-flight or finished build
    /// is not invoked.
    public static func installTables(
        progress: (@Sendable (String, Int, Int) -> Void)? = nil
    ) async {
        // The build is CPU-bound (seconds); run it off the cooperative pool.
        await Task.detached(priority: .userInitiated) {
            TableStore.ensureTables(progress: progress)
        }.value
    }

    /// Searches for a solution for the given cube position.
    ///
    /// All budgets are labeled parameters with defaults, so the common call is
    /// simply `search(faceletString: state)`; override only what you need.
    ///
    /// Note: unlike in `SwiftCube333TwoPhaseKit`, where these budgets bound the
    /// whole search, here `maxDepth`/`probeMax`/`probeMin` apply only to the
    /// 3×3 finisher — the TPR phases have their own budgets (see the
    /// `phase*` parameters below).
    ///
    /// - Parameters:
    ///   - faceletString: The cube state as a 96-character facelet string
    ///     (16 stickers per face, faces ordered U, R, F, D, L, B).
    ///   - maxDepth: Maximum solution length of the 3×3 finisher in half-turn
    ///     metric (HTM). Default: 21.
    ///   - probeMax: Upper bound on the number of finisher search probes.
    ///     Default: 1 000 000.
    ///   - probeMin: Minimum number of finisher probes before an early solution
    ///     is accepted. Default: 500.
    ///   - phase1MaxSolutions: Number of solutions collected in phase 1.
    ///     Default: 10 000.
    ///   - phase1BeamWidth: Number of best phase-1 candidates kept.
    ///     Default: 500.
    ///   - phase2MaxCandidates: Number of phase-2 candidates collected per
    ///     phase-1 solution. Default: 100.
    ///   - phase3MaxAttempts: Number of phase-3 attempts per phase-2 candidate.
    ///     Default: 100. Budget values below 1 are clamped to 1 when the search runs.
    ///   - options: Solver configuration flags that influence search strategy
    ///     and output. Default: `[]`.
    /// - Returns: A `SolverSearchResult` describing either a found solution or
    ///   why none was found.
    /// - Throws: `SolverError` if the given facelet string is invalid or
    ///   represents an unsolvable cube.
    public func search(
        faceletString: String,
        maxDepth: Int = 21,
        probeMax: Int = 1_000_000,
        probeMin: Int = 500,
        phase1MaxSolutions: Int = 10_000,
        phase1BeamWidth: Int = 500,
        phase2MaxCandidates: Int = 100,
        phase3MaxAttempts: Int = 100,
        options: SolverOptions = []
    ) throws -> SolverSearchResult {
        let cube: CubeState.FullCube
        do {
            cube = try CubeState.FullCube(faceletString: faceletString)
        } catch let error as FaceletError {
            throw SolverError(from: error)
        } catch {
            throw SolverError.solverError(String(describing: error))
        }
        guard cube.isValid() else {
            throw SolverError.invalidCubeState
        }

        // Generate the tables on first use (exactly once, thread-safe).
        TableStore.ensureTables()

        // Finisher budgets come from the search arguments (like the sibling kits).
        let orchestrator = BeamOrchestrator(solve333: Self.finisher(
            maxDepth: maxDepth,
            probeMax: probeMax,
            probeMin: probeMin
        ))

        let start = ContinuousClock.now
        let solution: BeamOrchestrator.Solution
        do {
            solution = try orchestrator.doSearch(
                cube: cube,
                phase1MaxSolutions: phase1MaxSolutions,
                phase1BeamWidth: phase1BeamWidth,
                phase2MaxCandidates: phase2MaxCandidates,
                phase3MaxAttempts: phase3MaxAttempts
            )
        } catch let error as BeamOrchestrator.BeamOrchestratorError {
            switch error {
            case let .noSolution(reason):
                // The orchestrator already carries the public reason.
                return .noSolution(reason: reason)
            case let .invalidSolution333(text):
                throw SolverError.solverError("3x3 finisher returned an unparseable solution: \(text)")
            }
        } catch {
            throw SolverError.solverError(String(describing: error))
        }
        // Mirrors the sibling kits: the duration is measured always, but only
        // reported when `measureSearchDuration` is set.
        let duration = options.contains(.measureSearchDuration) ? ContinuousClock.now - start : nil

        return .success(solution: Self.render(solution, options: options), duration: duration)
    }

    // MARK: - 3×3 Finisher

    /// Builds the 3×3 finisher with the given budgets. Mirrors
    /// `BeamOrchestrator.defaultSolve333`, but forwards `maxDepth`, `probeMax`,
    /// and `probeMin` from `search` instead of using the reference constants.
    private static func finisher(
        maxDepth: Int,
        probeMax: Int,
        probeMin: Int
    ) -> BeamOrchestrator.Solve333 {
        { facelet in
            let result = try SwiftCube333TwoPhaseKit.Solver().search(
                faceletString: facelet,
                maxDepth: maxDepth,
                probeMax: Int64(probeMax),
                probeMin: Int64(probeMin),
                options: []
            )
            switch result {
            case let .success(solution, _):
                return solution
            case let .noSolution(reason):
                throw BeamOrchestrator.BeamOrchestratorError.noSolution(
                    reason: BeamOrchestrator.mapFinisherReason(reason)
                )
            }
        }
    }

    // MARK: - Output Rendering

    /// Renders the solution as a space-separated Singmaster string, honoring
    /// `generateInverseSolution`, `outputSeparatePhases`, and
    /// `outputAppendLength`. With no options set the output equals
    /// `Solution.notation`.
    ///
    /// With `generateInverseSolution` the inverse transformation is rendered:
    /// the cube rotation inverted and applied first, then the moves inverted
    /// (`U`↔`U'`, `U2`→`U2`), each sequence reversed.
    private static func render(
        _ solution: BeamOrchestrator.Solution,
        options: SolverOptions
    ) -> String {
        var moveTokens = solution.moves.map { BeamOrchestrator.moveNotation($0) }
        var rotationTokens = solution.rotation.split(separator: " ").map(String.init)

        if options.contains(.generateInverseSolution) {
            moveTokens = moveTokens.reversed().map(invertToken)
            rotationTokens = rotationTokens.reversed().map(invertToken)
        }

        // Forward applies the moves then the rotation; the inverse applies the
        // inverted rotation first, then the inverted moves.
        var tokens = options.contains(.generateInverseSolution)
            ? rotationTokens + moveTokens
            : moveTokens + rotationTokens

        if options.contains(.outputSeparatePhases) {
            // Mark the phase-1 / phase-2 boundary, mirrored for the inverse.
            let boundary = options.contains(.generateInverseSolution)
                ? rotationTokens.count + solution.moves.count - solution.length1
                : solution.length1
            tokens.insert(".", at: min(max(boundary, 0), tokens.count))
        }

        if options.contains(.outputAppendLength) {
            tokens.append("(\(solution.moves.count)f)")
        }
        return tokens.joined(separator: " ")
    }

    /// Inverts one Singmaster token: `U`↔`U'`, `U2`→`U2`. Works for wide moves
    /// (`Fw'`) and cube rotations (`x`, `y2`) alike.
    private static func invertToken(_ token: String) -> String {
        if token.hasSuffix("'") { return String(token.dropLast()) }
        if token.hasSuffix("2") { return token }
        return token + "'"
    }
}

/// The solver's lookup tables, generated exactly once.
///
/// The coordinate tables are `nonisolated(unsafe)` statics that the build
/// writes and the search reads. `TableStore` serializes the build with an
/// `NSCondition` and publishes it through the `installed` flag: every reader
/// acquires and releases the same condition lock in `ensureTables` before
/// reading the tables, which establishes the happens-before edge that makes the
/// subsequent table reads race-free.
internal enum TableStore {

    private static let condition = NSCondition()
    private nonisolated(unsafe) static var installed = false
    private nonisolated(unsafe) static var building = false
    private nonisolated(unsafe) static var builderThread: Thread?

    /// Ensures the tables are generated exactly once.
    ///
    /// Concurrent callers block until the first build completes; later calls
    /// are no-ops. The `progress` callback of the call that triggers the build
    /// is invoked once per phase; the callback of a call that joins is not
    /// invoked.
    ///
    /// The build runs WITHOUT holding the condition lock, so a `progress`
    /// callback may safely call `ensureTables`/`installTables` again: a reentrant
    /// call on the building thread returns immediately instead of deadlocking
    /// on the non-recursive lock. The lock/unlock around `installed` still
    /// establishes the happens-before edge between the build's table writes and
    /// any reader that has passed `ensureTables`.
    static func ensureTables(progress: (@Sendable (String, Int, Int) -> Void)? = nil) {
        condition.lock()
        if installed {
            condition.unlock()
            return
        }
        if building {
            if Thread.current == builderThread {
                // Reentrant call from within a progress callback on the building
                // thread: the build is already running here — nothing to do.
                condition.unlock()
                return
            }
            while !installed {
                condition.wait()
            }
            condition.unlock()
            return
        }
        building = true
        builderThread = Thread.current
        condition.unlock()

        TableBuilder.build(progress: progress)

        condition.lock()
        installed = true
        building = false
        builderThread = nil
        condition.broadcast()
        condition.unlock()
    }
}
