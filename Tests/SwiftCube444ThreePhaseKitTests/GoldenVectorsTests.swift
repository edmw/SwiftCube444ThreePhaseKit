// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Testing

@testable import SwiftCube444ThreePhaseKit

/// Golden-vector end-to-end tests: known 4×4×4 positions are fed through the
/// public `Solver.search` and the returned solution is verified by replaying it
/// onto the input and checking that every face ends up uniform.
///
/// Covered positions:
/// - the solved state,
/// - the 4-spot pattern (two opposite wings of the two U-layer wing pairs flipped),
/// - the 4×4×4 superflip (all 24 wing edges flipped),
/// - 10 deterministic random scrambles.
///
/// The random scrambles are produced by `GoldenState`, which samples legal
/// states exactly like the public `Random` but from a fixed seed, so every run
/// is reproducible. Because 4×4×4 optimal solution lengths are not known, each
/// solution is validated by replay rather than by checking a fixed length.
@Suite(.serialized) struct GoldenVectorsTests {

    private nonisolated(unsafe) static var tablesReady = false

    private static func ensureTables() async {
        guard !tablesReady else { return }
        tablesReady = true
        await Solver.installTables(progress: nil)
    }

    /// The solved cube as a 96-character facelet string (16 per face, URFDLB).
    private static let solvedFacelets =
        String(repeating: "U", count: 16) + String(repeating: "R", count: 16)
        + String(repeating: "F", count: 16) + String(repeating: "D", count: 16)
        + String(repeating: "L", count: 16) + String(repeating: "B", count: 16)

    /// Flips the two facelets of every wing edge in `positions` (all wings when
    /// `nil`) on the solved cube.
    private static func flippedWings(_ positions: [Int]? = nil) -> String {
        var chars = Array(solvedFacelets)
        for i in positions ?? Array(0..<24) {
            let a = Constants.edgeFacelet[i][0]
            let b = Constants.edgeFacelet[i][1]
            chars.swapAt(a, b)
        }
        return String(chars)
    }

    /// Reference search budgets (the 3×3 finisher's documented parameters).
    private static let maxDepth = 30
    private static let probeMax = 1_000_000
    private static let probeMin = 500

    // MARK: - Tests

    @Test func testSolvedCube() async throws {
        await Self.ensureTables()
        try await Self.solveAndVerify(Self.solvedFacelets, label: "solved cube")
    }

    @Test func testFourSpot() async throws {
        await Self.ensureTables()
        // Two adjacent wing pairs on the U layer flipped: the 4-spot pattern.
        let fourSpot = Self.flippedWings([0, 12, 1, 13])
        try await Self.solveAndVerify(fourSpot, label: "4-spot")
    }

    @Test func testSuperflip444() async throws {
        await Self.ensureTables()
        let superflip = Self.flippedWings()
        try await Self.solveAndVerify(superflip, label: "Superflip-444")
    }

    @Test(arguments: 0..<10)
    func testRandomScramble(index: Int) async throws {
        await Self.ensureTables()
        let facelets = GoldenState.faceletString(seed: UInt64(index) &* 0x9E37_79B9_7F4A_7C15)
        try await Self.solveAndVerify(facelets, label: "scramble #\(index + 1)")
    }

    // MARK: - Solve & verify

    /// Solves `facelets` and verifies the returned solution actually solves the
    /// cube by replaying the move tokens and checking uniform faces.
    private static func solveAndVerify(_ facelets: String, label: String) async throws {
        let result = try Solver().search(
            faceletString: facelets,
            maxDepth: maxDepth, probeMax: probeMax,
            probeMin: probeMin, options: []
        )
        guard case let .success(solution, _) = result else {
            Issue.record("\(label): expected a solution, got \(result)")
            return
        }
        #expect(isSolvedBy(solution, input: facelets), "\(label): solution '\(solution)' did not solve the cube")
    }

    /// Replays the solution's face-move tokens (skipping any cube-rotation
    /// suffix) onto the input state and checks that every face is uniform.
    private static func isSolvedBy(_ solution: String, input: String) -> Bool {
        guard var cube = try? CubeState.FullCube(faceletString: input) else { return false }
        for token in solution.split(separator: " ") {
            guard let move = parseFaceMove(String(token)) else { continue } // rotation suffix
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
    /// move index (0...35), or `nil` for non-move tokens (cube rotations).
    private static func parseFaceMove(_ token: String) -> Int? {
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
