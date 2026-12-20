// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Testing

@testable import SwiftCube444ThreePhaseKit
import SwiftCube333TwoPhaseKit

/// End-to-end tests for the orchestrator: a full solve must replay to the
/// solved cube, and no-solution reasons must propagate to the caller.
@Suite(.serialized) struct BeamOrchestratorTests {

    private nonisolated(unsafe) static var tablesReady = false

    private static func ensureTables() async {
        guard !tablesReady else { return }
        tablesReady = true
        // Use the thread-safe TableStore to avoid races with other test suites
        TableStore.ensureTables()
    }

    /// Checks whether a cube state is solved up to a whole-cube rotation:
    /// every face must be a single uniform color.
    private static func isUniformFaces(_ cube: CubeState.FullCube) -> Bool {
        let facelet = cube.to333Facelet()
        // 3x3 facelet string is 54 chars: 9 per face in URFDLB order.
        for face in 0..<6 {
            let start = face * 9
            let first = facelet[facelet.index(facelet.startIndex, offsetBy: start)]
            for k in 1..<9 {
                let idx = facelet.index(facelet.startIndex, offsetBy: start + k)
                if facelet[idx] != first { return false }
            }
        }
        return true
    }

    @Test func fullSolveReplaysToSolvedCube() async throws {
        await Self.ensureTables()

        var scramble = CubeState.FullCube()
        scramble.move(21) // Rw
        scramble.move(24) // Fw

        let orchestrator = BeamOrchestrator()
        let solution = try orchestrator.doSearch(cube: scramble)

        var replay = scramble
        for m in solution.moves {
            replay.move(m)
        }

        var solved = CubeState.FullCube()
        #expect(replay.getCenter() == solved.getCenter())
        #expect(replay.getEdge() == solved.getEdge())
        #expect(replay.getCorner() == solved.getCorner())
        #expect(Self.isUniformFaces(replay))
    }

    // MARK: - No-solution reason propagation

    @Test func finisherReasonIsMappedToPublicReason() {
        #expect(BeamOrchestrator.mapFinisherReason(.maxDepthLimitReached) == .maxDepthLimitReached)
        #expect(BeamOrchestrator.mapFinisherReason(.maxProbeLimitExceeded) == .maxProbeLimitExceeded)
    }

    @Test func noSolutionCarriesReasonThroughDoSearch() async throws {
        await Self.ensureTables()

        var scramble = CubeState.FullCube()
        scramble.move(21) // Rw
        scramble.move(24) // Fw

        // A finisher that reports "probe limit exceeded" must surface as
        // .noSolution(reason: .maxProbeLimitExceeded), not a generic .noSolution.
        let orchestrator = BeamOrchestrator { _ in
            throw BeamOrchestrator.BeamOrchestratorError.noSolution(reason: .maxProbeLimitExceeded)
        }
        let error = Self.thrownOrchestratorError { try orchestrator.doSearch(cube: scramble) }
        #expect(error == .noSolution(reason: .maxProbeLimitExceeded))
    }

    /// The `BeamOrchestratorError` thrown by `body`, or `nil` if it returned.
    private static func thrownOrchestratorError(
        _ body: () throws -> BeamOrchestrator.Solution
    ) -> BeamOrchestrator.BeamOrchestratorError? {
        do {
            _ = try body()
            return nil
        } catch let error as BeamOrchestrator.BeamOrchestratorError {
            return error
        } catch {
            return nil
        }
    }
}
