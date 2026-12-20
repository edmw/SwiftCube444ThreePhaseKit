// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License
//
//  main.swift
//  SwiftCube444ThreePhaseKit Example
//

import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif
import SwiftCube444ThreePhaseKit

// MARK: - Search Configuration

/// Search bounds used for every solve in this example (the TPR reference's
/// 3×3 finisher parameters).
let maxDepth = 21
let probeMax = 1_000_000
let probeMin = 500

// MARK: - Solving

/// Solves the given facelet string and prints the result.
///
/// Demonstrates the full public API pipeline: `Solver.search`, the
/// `SolverSearchResult` cases, the `measureSearchDuration` option, and
/// the `LocalizedError` conformance of `SolverError`.
func solveAndReport(_ faceletString: String, using solver: Solver) {
    do {
        let options: SolverOptions = [.measureSearchDuration]
        let result = try solver.search(
            faceletString: faceletString,
            maxDepth: maxDepth,
            probeMax: probeMax,
            probeMin: probeMin,
            options: options
        )
        switch result {
        case let .success(solution, duration):
            print("Solution: \(solution)")
            if let duration {
                let seconds = Double(duration.components.seconds)
                    + Double(duration.components.attoseconds) / 1e18
                print(String(format: "Search time: %.3f s", seconds))
            }
        case let .noSolution(reason):
            print("No solution found: \(reason)")
        }
    } catch let error as SolverError {
        // `SolverError` conforms to `LocalizedError`, so the message is
        // ready for display (e.g. for invalid input).
        print("Error: \(error.localizedDescription)")
    } catch {
        print("Unexpected error: \(error)")
    }
}

// MARK: - Interactive Mode

/// Reads facelet strings from standard input and solves them until the
/// user quits. `r` generates a random scramble via `Random.faceletString()`.
func interactiveLoop(using solver: Solver) {
    print("Enter a facelet string (96 characters), 'r' for a random scramble, or 'q' to quit.")
    while true {
        print("scramble> ", terminator: "")
        guard let line = readLine() else { break } // EOF ends the loop
        let input = line.trimmingCharacters(in: .whitespacesAndNewlines)
        switch input.lowercased() {
        case "q", "quit", "exit":
            print("Bye!")
            return
        case "r", "random":
            let scramble = Random.faceletString()
            print("Random scramble: \(scramble)")
            solveAndReport(scramble, using: solver)
        case "":
            continue
        default:
            solveAndReport(input, using: solver)
        }
    }
}

// MARK: - Entry Point

/// Solves one random demo scramble, then hands over to the interactive loop.
func runDemo(using solver: Solver) {
    print()
    let scramble = Random.faceletString()
    print("Solving the random demo scramble:")
    print(scramble)
    solveAndReport(scramble, using: solver)
    print()
}

func printUsage() {
    print("""
    Usage:
      swift run Example                  demo solve + interactive mode
      swift run Example <facelet-string> solve the given scramble
      swift run Example --random         solve a random scramble
      swift run Example --help           show this help

    In interactive mode, enter a 96-character facelet string (characters
    U, R, F, D, L, B), 'r' for a random scramble, or 'q' to quit.

    This example uses the option `measureSearchDuration`; further options
    are `generateInverseSolution`, `outputSeparatePhases`, and
    `outputAppendLength`. All search budgets (finisher and phase budgets)
    are defaulted parameters of `Solver.search`.
    """)
}

let solver = Solver()
let arguments = Array(CommandLine.arguments.dropFirst())

switch arguments.count {
case 0:
    runDemo(using: solver)
    interactiveLoop(using: solver)
case 1:
    switch arguments[0] {
    case "--help", "-h":
        printUsage()
    case "--random":
        let scramble = Random.faceletString()
        print("Random scramble: \(scramble)")
        solveAndReport(scramble, using: solver)
    default:
        solveAndReport(arguments[0], using: solver)
    }
default:
    print("Too many arguments.")
    printUsage()
    exit(EXIT_FAILURE)
}
