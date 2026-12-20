// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

/// Generators for random 4×4×4 cube states.
public enum Random {

    /// Returns a random, solvable 4×4×4 state as a 96-character facelet string,
    /// uniform over all legal states.
    ///
    /// The state is sampled uniformly across the three piece groups — the 24
    /// X-centers, the 8 corners, and the 24 wing edges — and is only returned
    /// once it passes the internal legality check (`CubeState.isValid()`), which
    /// enforces permutation parity, orientation invariants, and center color
    /// counts. Candidates are resampled until one is legal, so the result is
    /// always solvable.
    public static func faceletString() -> String {
        var rng = SystemRandomNumberGenerator()
        while true {
            let candidate = sample(using: &rng)
            if let cube = try? CubeState.FullCube(faceletString: candidate), cube.isValid() {
                return candidate
            }
        }
    }

    // MARK: - Sampling

    /// Samples a candidate facelet string uniformly from the color-consistent
    /// configurations; the parity invariant is enforced by `faceletString()`.
    private static func sample<R: RandomNumberGenerator>(using rng: inout R) -> String {
        var facelets = [Color](repeating: .U, count: Facelet.count)
        sampleCenters(into: &facelets, using: &rng)
        sampleCorners(into: &facelets, using: &rng)
        sampleWings(into: &facelets, using: &rng)
        return Facelet.string(from: facelets)
    }

    /// Samples the 24 X-centers: a uniform arrangement of the six colors, four
    /// copies each.
    private static func sampleCenters<R: RandomNumberGenerator>(
        into facelets: inout [Color],
        using rng: inout R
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

    /// Samples the 8 corners: a uniform permutation of the eight cubies plus
    /// orientations whose sum is 0 mod 3.
    private static func sampleCorners<R: RandomNumberGenerator>(
        into facelets: inout [Color],
        using rng: inout R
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

    /// Samples the 24 wing edges: a uniform permutation of the 24 wing cubies,
    /// mirroring `EdgeCube(Random)` and `FullCube.toFacelet` in the reference.
    private static func sampleWings<R: RandomNumberGenerator>(
        into facelets: inout [Color],
        using rng: inout R
    ) {
        var wings = Array(0..<24)
        shuffle(&wings, using: &rng)

        for (index, edgeFacelets) in Constants.edgeFacelet.enumerated() {
            let wing = wings[index]
            facelets[edgeFacelets[0]] = Color(rawValue: UInt8(Constants.edgeFacelet[wing][0] / 16))!
            facelets[edgeFacelets[1]] = Color(rawValue: UInt8(Constants.edgeFacelet[wing][1] / 16))!
        }
    }

    /// In-place Fisher–Yates shuffle.
    private static func shuffle<R: RandomNumberGenerator, T>(
        _ items: inout [T],
        using rng: inout R
    ) {
        guard items.count > 1 else { return }
        for i in stride(from: items.count - 1, through: 1, by: -1) {
            let j = Int.random(in: 0...i, using: &rng)
            let temp = items[i]
            items[i] = items[j]
            items[j] = temp
        }
    }
}
