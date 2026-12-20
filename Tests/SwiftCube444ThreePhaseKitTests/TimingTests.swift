// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation
import Testing

@testable import SwiftCube444ThreePhaseKit

/// End-to-end smoke/timing coverage over the classic probe inputs (solved,
/// four-spot, superflip, golden seeds): every input must solve quickly and
/// the rendered solution must replay to a uniformly-faced cube.
@Suite(.serialized) struct TimingTests {

    @Test func probeInputsAllSolveAndReplay() async throws {
        await Solver.installTables(progress: nil)
        let solved =
            String(repeating: "U", count: 16) + String(repeating: "R", count: 16)
            + String(repeating: "F", count: 16) + String(repeating: "D", count: 16)
            + String(repeating: "L", count: 16) + String(repeating: "B", count: 16)

        func flipped(_ positions: [Int]? = nil) -> String {
            var chars = Array(solved)
            for i in positions ?? Array(0..<24) {
                let a = Constants.edgeFacelet[i][0]
                let b = Constants.edgeFacelet[i][1]
                chars.swapAt(a, b)
            }
            return String(chars)
        }

        var inputs: [(String, String)] = [("solved", solved)]
        inputs.append(("fourspot", flipped([0, 12, 1, 13])))
        inputs.append(("superflip", flipped()))
        for i in 0..<10 {
            inputs.append(("seed\(i)", GoldenState.faceletString(seed: UInt64(i) &* 0x9E37_79B9_7F4A_7C15)))
        }

        for (label, facelets) in inputs {
            let start = ContinuousClock.now
            let result = try SolverTestSupport.solve(facelets)
            let elapsed = ContinuousClock.now - start
            let secs = Double(elapsed.components.seconds)
                + Double(elapsed.components.attoseconds) / 1e18
            guard case let .success(solution, _) = result else {
                Issue.record("\(label): expected a solution, got \(result)")
                continue
            }
            #expect(SolverTestSupport.replaySolves(solution, input: facelets))
            // Generous wall-clock bound (CI machines are slow); the point is
            // "terminates quickly", not a performance gate.
            #expect(secs < 60)
        }
    }
}
