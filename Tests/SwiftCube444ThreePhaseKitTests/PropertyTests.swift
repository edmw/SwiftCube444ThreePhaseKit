// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation
import Testing

@testable import SwiftCube444ThreePhaseKit

/// Property tests: for random scrambles the solver must return a solution
/// that actually solves the cube when replayed, and the
/// `generateInverseSolution` flag must render the inverse move
/// sequence. 1000 iterations each, parallelized over a task group.
@Suite struct PropertyTests {

    private static let iterations = 1000

    /// Solves 1000 random states and replays each returned solution onto the
    /// input: every run must end with all six faces uniform.
    @Test func testSolveThenApplySolves() async throws {
        await Solver.installTables(progress: nil)
        let solver = Solver()
        let ok = try await withThrowingTaskGroup(of: Bool.self) { group in
            for _ in 0..<Self.iterations {
                group.addTask {
                    let facelets = Random.faceletString()
                    guard case let .success(solution, _) = try SolverTestSupport.solve(
                        facelets, solver: solver
                    ) else { return false }
                    return SolverTestSupport.replaySolves(solution, input: facelets)
                }
            }
            var ok = 0
            for try await result in group where result { ok += 1 }
            return ok
        }
        #expect(ok == Self.iterations, "only \(ok)/\(Self.iterations) solutions replayed to a solved cube")
    }

    /// With `generateInverseSolution` the rendered move sequence must be the
    /// reversed and inverted forward sequence (rotation suffixes excluded),
    /// and the forward solution must still solve the scramble. 1000 iterations.
    @Test func testGenerateInverseSolution() async throws {
        await Solver.installTables(progress: nil)
        let solver = Solver()
        let ok = try await withThrowingTaskGroup(of: Bool.self) { group in
            for _ in 0..<Self.iterations {
                group.addTask {
                    let facelets = Random.faceletString()
                    guard case let .success(forward, _) = try SolverTestSupport.solve(
                        facelets, solver: solver
                    ) else { return false }
                    let inverseOptions: SolverOptions = [.generateInverseSolution]
                    guard case let .success(inverse, _) = try SolverTestSupport.solve(
                        facelets, options: inverseOptions, solver: solver
                    ) else { return false }
                    let forwardMoves = SolverTestSupport.solutionMoves(forward)
                    let inverseMoves = SolverTestSupport.solutionMoves(inverse)
                    let expectedInverse = forwardMoves.reversed().map { $0 / 3 * 3 + (2 - $0 % 3) }
                    guard inverseMoves == expectedInverse else { return false }
                    return SolverTestSupport.replaySolves(forward, input: facelets)
                }
            }
            var ok = 0
            for try await result in group where result { ok += 1 }
            return ok
        }
        #expect(ok == Self.iterations,
                 "only \(ok)/\(Self.iterations) inverse solutions matched the inverted forward sequence")
    }
}
