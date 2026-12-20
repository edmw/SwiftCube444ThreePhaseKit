// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation

internal extension CubeState.FullCube {
    /// Validates the cube state by checking:
    /// - No facelet-parse failure was recorded (see `FullCube.parseFailure`)
    /// - Corner permutation is valid (0..7, each exactly once)
    /// - Corner orientations sum to 0 mod 3
    /// - Wing edges form a permutation of the 24 wing cubies (0..23 each once)
    /// - Each center color appears exactly 4 times
    ///
    /// Unlike a 3×3×3, no permutation-parity or wing-flip invariant is checked:
    /// on a 4×4×4, wide turns swap wing pairs without touching corners (OLL/PLL
    /// parity), so the 3×3×3 corner/wing parity coupling does not hold here.
    /// Returns true if the state is a legal, solvable 4×4×4 cube.
    func isValid() -> Bool {
        // A cube whose facelet parse recorded unmatched pieces is never valid.
        if !parseFailure.isEmpty {
            return false
        }
        var temp = self
        _ = temp.getCenter()
        _ = temp.getEdge()
        _ = temp.getCorner()

        // Check corner permutation: must be a permutation of 0..7
        var cornerSeen = [Bool](repeating: false, count: 8)
        for c in temp.corner.cp {
            if c >= 8 || cornerSeen[Int(c)] {
                return false
            }
            cornerSeen[Int(c)] = true
        }

        // Check corner orientation sum mod 3
        var twistSum = 0
        for o in temp.corner.co {
            twistSum += Int(o)
        }
        if twistSum % 3 != 0 {
            return false
        }

        // Check the 24 wing edges form a permutation of the 24 wing cubies.
        // Mirrors the reference `EdgeCube`, whose `ep` is a permutation of 0..23.
        var edgeSeen = [Bool](repeating: false, count: 24)
        for e in temp.edge.ep {
            let wing = Int(e)
            if wing >= 24 || edgeSeen[wing] {
                return false
            }
            edgeSeen[wing] = true
        }

        // Centers: check that each color appears exactly 4 times per face group
        // (This is implicitly checked by the coordinate system, but we verify here)
        var centerColorCount = [Int](repeating: 0, count: 6)
        for c in temp.center.ct {
            if c >= 6 { return false }
            centerColorCount[Int(c)] += 1
        }
        for count in centerColorCount where count != 4 { return false }

        return true
    }
}
