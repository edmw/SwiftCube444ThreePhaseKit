// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation
import Testing

/// Guards `Tests/Resources/reference_histogram.json`, the reference
/// solution-length distribution (2000 runs) that DistributionTests uses as
/// its χ² baseline. The file lives outside the test target, so it is read
/// relative to this source file.
@Suite struct ReferenceHistogramTests {

    private struct Reference: Decodable {
        let runs: Int
        let solved: Int
        let mean: Double
        let median: Int
        let min: Int
        let max: Int
        let histogram: [String: Int]
    }

    private func loadReference() throws -> Reference {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // SwiftCube444ThreePhaseKitTests
            .deletingLastPathComponent() // Tests
            .appendingPathComponent("Resources/reference_histogram.json")
        return try JSONDecoder().decode(Reference.self, from: Data(contentsOf: url))
    }

    @Test func testReferenceCovers2000SolvedRuns() throws {
        let reference = try loadReference()
        #expect(reference.runs == 2000)
        #expect(reference.solved == 2000)
        #expect(reference.histogram.values.reduce(0, +) == 2000)
    }

    /// Mean 43–45, Median 43–44, Max ≤ 51.
    @Test func testReferenceWithinAcceptanceRanges() throws {
        let reference = try loadReference()
        #expect(reference.mean >= 43 && reference.mean <= 45)
        #expect(reference.median >= 43 && reference.median <= 44)
        #expect(reference.max <= 51)
    }

    @Test func testSummaryStatsMatchHistogram() throws {
        let reference = try loadReference()
        let lengths = reference.histogram.flatMap { key, count in
            Array(repeating: Int(key) ?? 0, count: count)
        }
        #expect(lengths.count == reference.runs)
        #expect(lengths.min() == reference.min)
        #expect(lengths.max() == reference.max)
        let mean = Double(lengths.reduce(0, +)) / Double(lengths.count)
        #expect(abs(mean - reference.mean) < 0.01)
        let sorted = lengths.sorted()
        let median = (sorted[sorted.count / 2] + sorted[(sorted.count - 1) / 2]) / 2
        #expect(median == reference.median)
    }
}
