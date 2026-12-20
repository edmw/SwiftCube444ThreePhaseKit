// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

import Foundation
import Testing

@testable import SwiftCube444ThreePhaseKit

@Suite struct DirectoryStructureTests {

    @Test func testKitModuleDirectoriesExist() {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let kitSources = packageRoot.appendingPathComponent("Sources/SwiftCube444ThreePhaseKit")
        // Feature directories: only the layered model/coordinate/table groups
        // get their own folder; the API and search types sit at the kit root
        // (same flat layout as SwiftCube333TwoPhaseKit).
        let expectedDirs = [
            "Coordinates",
            "Data",
            "Model",
        ]
        let expectedFiles = [
            "Solver.swift",
            "SolverOptions.swift",
            "SolverSearchResult.swift",
            "SolverError.swift",
            "Random.swift",
            "BeamOrchestrator.swift",
            "Phase1Search.swift",
            "Phase2Search.swift",
            "Phase3Search.swift",
            "SwiftCube444ThreePhaseKit.swift",
        ]
        let fileManager = FileManager.default
        for name in expectedDirs {
            let path = kitSources.appendingPathComponent(name).path
            var isDirectory: ObjCBool = false
            let exists = fileManager.fileExists(atPath: path, isDirectory: &isDirectory)
            #expect(exists && isDirectory.boolValue, "Missing directory: \(name)")
        }
        for name in expectedFiles {
            let path = kitSources.appendingPathComponent(name).path
            #expect(fileManager.fileExists(atPath: path), "Missing file: \(name)")
        }
    }
}
