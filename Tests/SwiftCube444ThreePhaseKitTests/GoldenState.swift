// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation

@testable import SwiftCube444ThreePhaseKit

/// Deterministic generator of legal 4×4×4 facelet states.
///
/// Mirrors the sampling of the public `Random.faceletString()` — uniform over
/// the 24 X-centers, the 8 corners, and the 24 wing edges, resampled until
/// `CubeState.isValid()` accepts the candidate — but draws from a fixed-seed
/// `SplitMix64`, so a given seed always yields the same state. This makes the
/// golden-vector scrambles reproducible across runs.
///
/// Move-reachable states would also be valid input — `CubeState.isValid()`
/// accepts all of them, because on a 4×4×4 there is no 3×3-style parity invariant
/// (wide turns break the corner/wing parity coupling). Sampling legal states
/// directly, like `Random`, keeps the golden vectors independent of the move
/// tables.
enum GoldenState {

    /// Returns the facelet string of the legal random state for `seed`.
    static func faceletString(seed: UInt64) -> String {
        var rng = SplitMix64(seed: seed)
        while true {
            let candidate = sample(using: &rng)
            if let cube = try? CubeState.FullCube(faceletString: candidate), cube.isValid() {
                return candidate
            }
        }
    }

    // MARK: - Sampling (mirrors `Random.swift`)

    private static func sample<R: RandomNumberGenerator>(using rng: inout R) -> String {
        var facelets = [Color](repeating: .U, count: Facelet.count)
        sampleCenters(into: &facelets, using: &rng)
        sampleCorners(into: &facelets, using: &rng)
        sampleWings(into: &facelets, using: &rng)
        return Facelet.string(from: facelets)
    }

    private static func sampleCenters<R: RandomNumberGenerator>(
        into facelets: inout [Color], using rng: inout R
    ) {
        var centers: [Color] = []
        centers.reserveCapacity(24)
        for color in Color.allCases {
            centers.append(contentsOf: repeatElement(color, count: 4))
        }
        shuffle(&centers, using: &rng)
        for (index, facelet) in Constants.centerFacelet.enumerated() {
            facelets[facelet] = centers[index]
        }
    }

    private static func sampleCorners<R: RandomNumberGenerator>(
        into facelets: inout [Color], using rng: inout R
    ) {
        var permutation = Array(0..<8)
        shuffle(&permutation, using: &rng)
        var orientations = [Int](repeating: 0, count: 8)
        var twist = 0
        for index in 0..<7 {
            orientations[index] = Int.random(in: 0..<3, using: &rng)
            twist += orientations[index]
        }
        orientations[7] = (3 - twist % 3) % 3
        for (index, cornerFacelets) in Constants.cornerFacelet.enumerated() {
            let colors = CubeState.CornerCube.cornerColors[permutation[index]]
            let ori = orientations[index]
            for n in 0..<3 {
                facelets[cornerFacelets[(ori + n) % 3]] = Color(index: colors[n])!
            }
        }
    }

    private static func sampleWings<R: RandomNumberGenerator>(
        into facelets: inout [Color], using rng: inout R
    ) {
        var wings = Array(0..<24)
        shuffle(&wings, using: &rng)
        for (index, edgeFacelets) in Constants.edgeFacelet.enumerated() {
            let wing = wings[index]
            facelets[edgeFacelets[0]] = Color(rawValue: UInt8(Constants.edgeFacelet[wing][0] / 16))!
            facelets[edgeFacelets[1]] = Color(rawValue: UInt8(Constants.edgeFacelet[wing][1] / 16))!
        }
    }

    /// In-place Fisher–Yates shuffle (mirrors `Random.shuffle`).
    private static func shuffle<R: RandomNumberGenerator, T>(
        _ items: inout [T], using rng: inout R
    ) {
        guard items.count > 1 else { return }
        for i in stride(from: items.count - 1, through: 1, by: -1) {
            let j = Int.random(in: 0...i, using: &rng)
            items.swapAt(i, j)
        }
    }

    // MARK: - Seeded RNG

    /// SplitMix64: a small, fast, well-distributed seeded RNG.
    private struct SplitMix64: RandomNumberGenerator {
        private var state: UInt64

        init(seed: UInt64) {
            state = seed
        }

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }
}
