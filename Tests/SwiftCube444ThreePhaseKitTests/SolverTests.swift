// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Testing

@testable import SwiftCube444ThreePhaseKit

/// Tests for the public `Solver` facade: input validation, lazy/exlicit table
/// installation, output options, and thread safety under concurrent searches.
///
/// The solved cube is the search input: it is the one position whose 96-character
/// facelet string is trivial to spell out, and it exercises the full pipeline.
/// Whether a returned solution actually solves the cube is the orchestrator's
/// responsibility and is covered by `BeamOrchestratorProbeTests`.
@Suite(.serialized) struct SolverTests {

    /// The solved cube as a 96-character facelet string (16 per face, URFDLB).
    private static let solvedFacelets =
        String(repeating: "U", count: 16) + String(repeating: "R", count: 16)
        + String(repeating: "F", count: 16) + String(repeating: "D", count: 16)
        + String(repeating: "L", count: 16) + String(repeating: "B", count: 16)

    /// Reference search budgets (the 3×3 finisher's documented parameters).
    private static let maxDepth = 30
    private static let probeMax = 1_000_000
    private static let probeMin = 500

    // MARK: - Solving

    @Test func solvedCubeSolves() async throws {
        await Solver.installTables(progress: nil)
        let result = try Solver().search(
            faceletString: Self.solvedFacelets,
            maxDepth: Self.maxDepth,
            probeMax: Self.probeMax,
            probeMin: Self.probeMin,
            options: []
        )
        guard case let .success(solution, duration) = result else {
            Issue.record("Expected a solution, got \(result)")
            return
        }
        // Without `measureSearchDuration` the duration is not reported.
        #expect(duration == nil)
        // The solved cube needs no moves, so the empty solution is valid here:
        // the phase-1 finishing moves are folded into the rotation suffix, which
        // is empty for an already-canonical solved state. Verify by replay.
        #expect(Self.replaySolves(solution, input: Self.solvedFacelets))
    }

    // MARK: - Validation

    @Test func invalidFaceletStringThrows() throws {
        let solver = Solver()
        // Wrong length: reported with expected/actual lengths, as in the sibling kits.
        #expect(Self.thrownError {
            try solver.search(
                faceletString: "too short",
                maxDepth: Self.maxDepth, probeMax: Self.probeMax,
                probeMin: Self.probeMin, options: []
            )
        } == .invalidFaceletStringLength(expected: 96, actual: 9))
        // Invalid character: reported with a description, as in the sibling kits.
        #expect(Self.thrownError {
            try solver.search(
                faceletString: String(repeating: "X", count: 96),
                maxDepth: Self.maxDepth, probeMax: Self.probeMax,
                probeMin: Self.probeMin, options: []
            )
        } == .invalidFaceletString("invalid character 'X' at index 0"))
    }

    @Test func invalidCubeStateThrows() throws {
        var facelets = Array(Self.solvedFacelets)
        // Recolor one center: the centers no longer hold four of each color.
        let centerIndex = Constants.centerFacelet[0]
        facelets[centerIndex] = facelets[centerIndex] == "U" ? "R" : "U"
        let error = Self.thrownError {
            try Solver().search(
                faceletString: String(facelets),
                maxDepth: Self.maxDepth, probeMax: Self.probeMax,
                probeMin: Self.probeMin, options: []
            )
        }
        #expect(error == .invalidCubeState)
    }

    @Test func impossibleColorSetsThrowInsteadOfSilentDefault() throws {
        // Regression test for V-06: physically impossible sticker sets must be
        // a hard parse error, not silently defaulted and answered with .success.
        let solver = Solver()

        func errorFor(_ facelets: [Character]) -> SolverError? {
            Self.thrownError {
                try solver.search(
                    faceletString: String(facelets),
                    maxDepth: Self.maxDepth, probeMax: Self.probeMax,
                    probeMin: Self.probeMin, options: []
                )
            }
        }

        // Wing position with two U stickers: no edge piece has the color pair "UU".
        var wingUU = Array(Self.solvedFacelets)
        wingUU[Constants.edgeFacelet[0][0]] = "U"
        wingUU[Constants.edgeFacelet[0][1]] = "U"
        #expect(errorFor(wingUU) == .invalidFaceletString("unmatched edge colors 'UU' at index 0"))

        // Wing position "UD": no edge piece has that pair either.
        var wingUD = Array(Self.solvedFacelets)
        wingUD[Constants.edgeFacelet[0][0]] = "U"
        wingUD[Constants.edgeFacelet[0][1]] = "D"
        #expect(errorFor(wingUD) == .invalidFaceletString("unmatched edge colors 'UD' at index 0"))

        // Corner "UUR": no corner cubie has two U stickers.
        let cf = Constants.cornerFacelet[0]
        var cornerUUR = Array(Self.solvedFacelets)
        cornerUUR[cf[0]] = "U"
        cornerUUR[cf[1]] = "U"
        cornerUUR[cf[2]] = "R"
        #expect(errorFor(cornerUUR) == .invalidFaceletString("unmatched corner colors 'UUR' at index 0"))

        // Corner "RFR": no U/D sticker, which every corner cubie must have.
        var cornerRFR = Array(Self.solvedFacelets)
        cornerRFR[cf[0]] = "R"
        cornerRFR[cf[1]] = "F"
        cornerRFR[cf[2]] = "R"
        #expect(errorFor(cornerRFR) == .invalidFaceletString("unmatched corner colors 'RFR' at index 0"))
    }

    @Test func parseFailureFlagsMakeCubeInvalid() {
        // isValid() must reject any cube carrying parse-failure flags.
        var cube = CubeState.FullCube()
        #expect(cube.isValid())
        cube.parseFailure = [.edge]
        #expect(!cube.isValid())
        cube.parseFailure = [.corner]
        #expect(!cube.isValid())
        cube.parseFailure = [.edge, .corner]
        #expect(!cube.isValid())
    }

    // MARK: - No-solution reason

    @Test func noSolutionCarriesMappedFinisherReason() async throws {
        await Solver.installTables(progress: nil)
        // A scrambled state whose reduced 3×3 needs moves: with maxDepth 0 the
        // 3×3 finisher reports maxDepthLimitReached, which must surface as
        // .noSolution(reason: .maxDepthLimitReached) — not a generic reason.
        let result = try Solver().search(
            faceletString: GoldenState.faceletString(seed: 42),
            maxDepth: 0,
            probeMax: Self.probeMax,
            probeMin: Self.probeMin,
            options: []
        )
        guard case let .noSolution(reason) = result else {
            Issue.record("Expected .noSolution, got \(result)")
            return
        }
        #expect(reason == .maxDepthLimitReached)
    }

    @Test func measureSearchDurationReportsDuration() async throws {
        await Solver.installTables(progress: nil)
        let options: SolverOptions = [.measureSearchDuration]
        let result = try Solver().search(
            faceletString: Self.solvedFacelets,
            maxDepth: Self.maxDepth,
            probeMax: Self.probeMax,
            probeMin: Self.probeMin,
            options: options
        )
        guard case let .success(_, duration) = result else {
            Issue.record("Expected a solution, got \(result)")
            return
        }
        #expect(duration != nil)
        #expect(duration! >= .zero)
    }

    // MARK: - Thread safety

    @Test func parallelSearchesSucceed() async throws {
        await Solver.installTables(progress: nil)
        let solver = Solver()
        var successes = 0
        try await withThrowingTaskGroup(of: SolverSearchResult.self) { group in
            for _ in 0..<100 {
                group.addTask {
                    try solver.search(
                        faceletString: Self.solvedFacelets,
                        maxDepth: Self.maxDepth,
                        probeMax: Self.probeMax,
                        probeMin: Self.probeMin,
                        options: []
                    )
                }
            }
            for try await result in group {
                if case .success = result {
                    successes += 1
                }
            }
        }
        #expect(successes == 100)
    }

    @Test func installTablesIsIdempotent() async throws {
        // Repeated and concurrent installs are no-ops after the first build.
        await Solver.installTables(progress: nil)
        await Solver.installTables(progress: nil)
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<16 {
                group.addTask { await Solver.installTables(progress: nil) }
            }
            await group.waitForAll()
        }
        let result = try Solver().search(
            faceletString: Self.solvedFacelets,
            maxDepth: Self.maxDepth, probeMax: Self.probeMax,
            probeMin: Self.probeMin, options: []
        )
        guard case .success = result else {
            Issue.record("Expected a solution, got \(result)")
            return
        }
    }

    // MARK: - Output options

    @Test func outputOptionsShapeSolution() async throws {
        await Solver.installTables(progress: nil)
        let solver = Solver()

        func solve(_ options: SolverOptions) throws -> String {
            let result = try solver.search(
                faceletString: Self.solvedFacelets,
                maxDepth: Self.maxDepth, probeMax: Self.probeMax,
                probeMin: Self.probeMin, options: options
            )
            guard case let .success(solution, _) = result else {
                throw SolverError.solverError("expected success, got \(result)")
            }
            return solution
        }

        // appendLength adds a "(Nf)" suffix counting the move tokens.
        let withLength: SolverOptions = [.outputAppendLength]
        let lengthSolution = try solve(withLength)
        let forwardMoves = try solve([]).split(separator: " ").compactMap {
            Self.parseMoveToken(String($0))
        }
        #expect(lengthSolution.contains("(\(forwardMoves.count)f)"))

        // separatePhases inserts a "." phase separator.
        let separate: SolverOptions = [.outputSeparatePhases]
        #expect(try solve(separate).split(separator: " ").contains("."))

        // generateInverseSolution reverses and inverts the move sequence.
        let inverse: SolverOptions = [.generateInverseSolution]
        let inverseMoves = try solve(inverse).split(separator: " ").compactMap {
            Self.parseMoveToken(String($0))
        }
        #expect(inverseMoves == forwardMoves.reversed().map { $0 / 3 * 3 + (2 - $0 % 3) })
    }

    // MARK: - Helpers

    /// The `SolverError` thrown by `body`, or `nil` if it returns without throwing.
    private static func thrownError(
        _ body: () throws -> SolverSearchResult
    ) -> SolverError? {
        do {
            _ = try body()
            return nil
        } catch let error as SolverError {
            return error
        } catch {
            return nil
        }
    }

    /// Replays the solution's face-move tokens (skipping any cube-rotation
    /// suffix) onto the input state and checks that every face is uniform.
    private static func replaySolves(_ solution: String, input: String) -> Bool {
        guard var cube = try? CubeState.FullCube(faceletString: input) else { return false }
        for token in solution.split(separator: " ") {
            guard let move = parseMoveToken(String(token)) else { continue } // rotation suffix
            cube.move(move)
        }
        let facelet = cube.toFaceletString()
        for face in 0..<6 {
            let start = facelet.index(facelet.startIndex, offsetBy: face * 16)
            let first = facelet[start]
            for k in 1..<16 where facelet[facelet.index(start, offsetBy: k)] != first { return false }
        }
        return true
    }

    /// Parses a 4×4×4 Singmaster token (`U`, `R2`, `Fw'`, ...) into a canonical
    /// move index (0...35), or `nil` for non-move tokens (rotations, separators,
    /// length suffixes).
    private static func parseMoveToken(_ token: String) -> Int? {
        let baseFaces: [Character: Int] = ["U": 0, "R": 1, "F": 2, "D": 3, "L": 4, "B": 5]
        guard let first = token.first, let base = baseFaces[first] else { return nil }
        var rest = token.dropFirst()
        var wide = false
        if rest.first == "w" {
            wide = true
            rest = rest.dropFirst()
        }
        let power: Int
        switch rest.first {
        case nil: power = 0
        case "2": power = 1
        case "'": power = 2
        default: return nil
        }
        return (base + (wide ? 6 : 0)) * 3 + power
    }
}
