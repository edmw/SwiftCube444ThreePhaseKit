# SwiftCube444ThreePhaseKit

An efficient Swift implementation of Chen Shuang's three-phase reduction algorithm for solving the 4×4×4 Rubik's Cube (Revenge Cube), finished by a 3×3×3 two-phase solver.

This module is a Swift port of [TPR-4x4x4-Solver](https://github.com/cs0x7f/TPR-4x4x4-Solver) by Chen Shuang (MIT License), and uses [SwiftCube333TwoPhaseKit](https://codeberg.org/edmw/SwiftCube333TwoPhaseKit) for the final 3×3×3 phase.

## Description

SwiftCube444ThreePhaseKit implements the three-phase reduction (TPR) in Swift and is based on the original Java implementation. The algorithm solves any solvable scramble of the 4×4×4 Rubik's Cube and is suitable for integration into iOS, macOS, tvOS, and watchOS projects.

- **Minimal public API.** Five public symbols: `Solver`, `SolverOptions`, `SolverSearchResult`, `SolverError`, and `Random`. Everything else is internal.
- **No bundled data files.** All coordinate, move, and pruning tables are generated lazily on first use and occupy about 34 MB of memory (measured as the RSS delta of table generation in a Release build on Linux). There is no large binary resource to ship with your app.
- **Well tested.** End-to-end round-trip tests over seeded random-state scrambles, move-set cross-checks, parity cases, and thread-safety tests are covered by the test suite.
- **Explicit search control.** All budgets — the 3×3 finisher's depth/probe limits and the TPR phase budgets — are labeled parameters of `search` with documented defaults, so `search(faceletString:)` just works; `SolverOptions` is an `OptionSet` of behaviour flags like in the sibling kits. The search is deterministic for a given input.

Licensed under the [MIT License](LICENSE.md).

## Discussion

### Usage

```swift
import SwiftCube444ThreePhaseKit

let solver = Solver()
let result = try! solver.search(
    faceletString: Random.faceletString()  // any legal 96-character state
)
// All budgets are defaulted parameters — override only what you need:
// try! solver.search(faceletString: state, maxDepth: 21, phase1BeamWidth: 1_000)

switch result {
case .success(let solution, let duration):
    print(solution)
    // Prints a solution such as "Rw2 Fw U2 ... y2" — Singmaster notation with
    // wide moves, optionally ending in a whole-cube rotation (see below).
    if let duration { print("Solved in \(duration)") }  // only with measureSearchDuration
case .noSolution(let reason):
    print("No solution found: \(reason)")
}
```

`search` throws a `SolverError` if the facelet string is malformed or describes an unsolvable cube state. `SolverError` conforms to `LocalizedError`, so `error.localizedDescription` is ready to display. The four cases are `invalidFaceletString(String)`, `invalidFaceletStringLength(expected:actual:)`, `invalidCubeState`, and `solverError(String)`.

#### Parameters

- **faceletString**: The cube state as a 96-character string (see [The Facelet String](#the-facelet-string)).
- **maxDepth** (default 21), **probeMax** (default 1 000 000), **probeMin** (default 500): the 3×3 finisher's budgets. Unlike in `SwiftCube333TwoPhaseKit`, where the budget parameters bound the whole search, here they apply **only to the 3×3 finisher** — the TPR phases have their own budgets (below). The default 21 is the tnoodle reference value.
- **phase1MaxSolutions** (default 10 000): number of solutions collected in phase 1.
- **phase1BeamWidth** (default 500): number of best phase-1 candidates kept for phase 2.
- **phase2MaxCandidates** (default 100): number of phase-2 candidates collected per phase-1 solution.
- **phase3MaxAttempts** (default 100): number of phase-3 attempts per phase-2 candidate.
- **options** (default `[]`): An `OptionSet` of behaviour flags, mirroring the sibling kits:
  - `generateInverseSolution`: return the inverse of the found solution instead of the forward sequence.
  - `measureSearchDuration`: measure the search time and report it as `duration` in the `.success` result (a `Duration?`, `nil` unless this flag is set — same semantics as `SwiftCube333TwoPhaseKit`).
  - `outputAppendLength`: append the total move count to the textual solution (for example `(46f)`).
  - `outputSeparatePhases`: output the phase-1 and phase-2 moves as two separate sequences.

  Note: there is no `guaranteeOptimalSolution` flag — the TPR search is a beam search and cannot guarantee optimality.

### The Facelet String

The facelet string is a 96-character string, where any character represents one sticker on the 4×4×4 cube. The characters U, R, F, D, L, and B correspond to the Upper, Right, Front, Down, Left, and Back faces of the cube, respectively. A standard color scheme is used to map each face to a color: the Upper face is white, the Right face is red, the Front face is green, the Down face is yellow, the Left face is orange, and the Back face is blue. This means that a character in the string not only identifies a position on the cube but also implicitly encodes the color of that sticker according to this face orientation.

Each face contributes 16 stickers, read row-major as seen looking at the face, and the faces appear in the order U, R, F, D, L, B:

```
+----+----+----+----+
|  0 |  1 |  2 |  3 |   U
+----+----+----+----+
|  4 |  5 |  6 |  7 |
+----+----+----+----+
|  8 |  9 | 10 | 11 |
+----+----+----+----+
| 12 | 13 | 14 | 15 |
+----+----+----+----+

+----+----+----+----+
| 16 | 17 | 18 | 19 |   R
+----+----+----+----+
| 20 | 21 | 22 | 23 |
+----+----+----+----+
| 24 | 25 | 26 | 27 |
+----+----+----+----+
| 28 | 29 | 30 | 31 |
+----+----+----+----+

+----+----+----+----+
| 32 | 33 | 34 | 35 |   F
+----+----+----+----+
| 36 | 37 | 38 | 39 |
+----+----+----+----+
| 40 | 41 | 42 | 43 |
+----+----+----+----+
| 44 | 45 | 46 | 47 |
+----+----+----+----+

+----+----+----+----+
| 48 | 49 | 50 | 51 |   D
+----+----+----+----+
| 52 | 53 | 54 | 55 |
+----+----+----+----+
| 56 | 57 | 58 | 59 |
+----+----+----+----+
| 60 | 61 | 62 | 63 |
+----+----+----+----+

+----+----+----+----+
| 64 | 65 | 66 | 67 |   L
+----+----+----+----+
| 68 | 69 | 70 | 71 |
+----+----+----+----+
| 72 | 73 | 74 | 75 |
+----+----+----+----+
| 76 | 77 | 78 | 79 |
+----+----+----+----+

+----+----+----+----+
| 80 | 81 | 82 | 83 |   B
+----+----+----+----+
| 84 | 85 | 86 | 87 |
+----+----+----+----+
| 88 | 89 | 90 | 91 |
+----+----+----+----+
| 92 | 93 | 94 | 95 |
+----+----+----+----+
```

For example, a completely solved cube is represented by the string `"UUUUUUUUUUUUUUUURRRRRRRRRRRRRRRRFFFFFFFFFFFFFFFFDDDDDDDDDDDDDDDDLLLLLLLLLLLLLLLLBBBBBBBBBBBBBBBB"`.

The solution is expressed using Singmaster notation extended with wide turns: the basic moves are **U**, **R**, **F**, **D**, **L**, **B** (outer layer) and **Uw**, **Rw**, **Fw**, **Dw**, **Lw**, **Bw** (two layers). A letter on its own denotes a 90-degree clockwise turn of that layer(s); a letter followed by an apostrophe (for example Rw') denotes a 90-degree counter-clockwise turn; a letter followed by the number 2 (such as U2) indicates a 180-degree turn. Moves are applied in the order they appear in the string, from left to right. Because the 4×4×4 centers have no fixed orientation, the solution may end with a whole-cube rotation (for example `y2`) that orients the solved centers to the canonical color scheme.

### How the Three-Phase Search Works

How the solver in this package finds solutions: the three-phase reduction idea, the cube coordinates it searches in, and the pruning and symmetry techniques that keep the search fast.

#### Overview

A scrambled 4×4×4 Rubik's Cube has about 7.4 × 10⁴⁵ reachable states. Exploring that space move by move is infeasible; the three-phase reduction (TPR) makes the problem tractable by splitting it into stages that are searched separately, each over a much smaller coordinate:

- **Phase 1** groups the 24 X-centers into their three opposite-face pairs (U/D, R/L, F/B).
- **Phase 2** refines the center arrangement and fixes the edge parity bit.
- **Phase 3** solves the wing edges and the remaining center coordinate together, leaving a state that reduces to a solvable 3×3×3.
- **The 3×3 finisher** solves that reduced 3×3×3 with the two-phase algorithm of `SwiftCube333TwoPhaseKit`.

A solution is the concatenation of all phase moves and the finisher moves. Each phase is searched with iterative deepening (IDA\*) and admissible pruning tables; the phases are chained by a beam: phase 1 keeps only its best candidates for phase 2, and phase 3 tries the best phase-2 candidates first. The 4×4×4 parity cases (OLL/PLL parity) are not special-cased — the edge parity bit and the full wing permutation are part of the phase-2/3 coordinates, so parity states are solved like any other state.

#### Cube Coordinates

The search never looks at the 96 stickers directly. It works with four coordinate groups:

| Coordinate | Describes | Number of values |
| --- | --- | --- |
| `Center1` | X-center classes under the 48 cube symmetries | 15 582 symmetry classes |
| `Center2` | Center ct (C(15, 8) = 6 435) × rl (C(7, 4) × 2 = 70, including the edge-parity bit) | 450 450 |
| `Center3` | ud/fb/rl center groups (35 × 35 × 12 × 2) | 29 400 |
| `Edge3` | Wing-edge permutation, symmetry-reduced (1 538 classes × 20 160 raw) | 31 005 888 pruning entries |

All 36 moves (6 outer + 6 wide faces × 3 turn strengths) form the canonical move space; phases 2 and 3 search reduced move subsets that preserve the invariants solved by the earlier phases.

#### Phase 1: Center Orientation Classes

Phase 1 searches for a move sequence that solves `Center1` — the centers grouped into their opposite-face pairs. It is an IDA\* over the 15 582 symmetry classes with a pruning table (`csprun`, maximum depth 10): a move is only explored if the bound after the move still fits within the remaining depth. Whenever the search reaches a solved `Center1` state, the full cube is materialised, up to two symmetry "finishing" moves are appended, and the candidate is scored with `length1 +` the phase-2 pruning value. Up to `phase1MaxSolutions` (default 10 000) solutions are collected; a max-heap keeps only the best `phase1BeamWidth` (default 500).

#### Phase 2: Center Refinement and Edge Parity

For each retained phase-1 candidate, phase 2 searches `Center2` with a reduced move set, again IDA\* with the `ctprun` pruning table. Collected candidates are rejected if the wing edges are not reducible, and scored with `length1 + length2 + max(edge3, center3 pruning)`. Up to `phase2MaxCandidates` (default 100) are kept.

#### Phase 3: Wing Edges and Remaining Centers

Phase 3 takes the best phase-2 candidates (up to `phase3MaxAttempts`, default 100) and searches the combined `Center3` × `Edge3` space until both coordinates reach index 0. The total length is widened step by step and the phase-3 depth budget starts at 13 and is relaxed if needed. The first candidate that yields a solution wins.

#### The 3×3 Finisher

After phase 3 the cube reduces to a solvable 3×3×3 (54 facelets). It is solved by `SwiftCube333TwoPhaseKit` with the `maxDepth`, `probeMax`, and `probeMin` parameters of `search`. The finisher's moves are appended to the TPR solution.

#### Why the Search Is Fast

- **Admissible pruning** turns each phase into a guided walk towards its goal instead of a blind exploration.
- **Symmetry reduction** (48 cube symmetries) shrinks the coordinate tables and the branching factor.
- **Beam chaining between phases** keeps only the most promising candidates, and **iterative deepening** finds short solutions first.

All coordinate, move, and pruning tables are generated lazily on first use.

### Generating Scrambles

`Random.faceletString()` returns a uniformly random, solvable 4×4×4 state as a facelet string — useful for scrambles and test input:

```swift
let scramble = Random.faceletString()
```

## Requirements

- Swift 6.2 toolchain (Xcode 26 or later)
- macOS 13+, iOS 16+, tvOS 16+, watchOS 10+

## Installation

### Swift Package Manager

Add the package to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://codeberg.org/edmw/SwiftCube444ThreePhaseKit.git", from: "1.0.0"),
]
```

Then add `"SwiftCube444ThreePhaseKit"` to the dependencies of your target. In Xcode, use *File → Add Package Dependencies…* and enter the repository URL.

The package depends on [SwiftCube333TwoPhaseKit](https://codeberg.org/edmw/SwiftCube333TwoPhaseKit) (used for the 3×3×3 finisher) and is resolved automatically by SwiftPM.

## Performance

Run the shipped benchmark for measurements on your own machine:

```sh
swift run -c release Benchmark
```

It reports the one-time table generation time (triggered via `Solver.installTables()`), the distribution of search times and solution lengths over 2 000 random-state scrambles, and a move-count histogram.

Measured on an Apple M1 Pro (MacBook Pro) with a Release build (`swift run -c release Benchmark`, 2 000 random-state scrambles):

```
SwiftCube444ThreePhaseKit — distribution benchmark
Runs: 2000   Solved: 2000/2000 (100%)
Table install (cold): 1250.8 ms

  Time  (ms):   min     49.7   max   3305.0   mean    484.8   std    358.4
  Moves:        min       39   max       47   mean     44.2
  Mean solution length: 44.2 moves   Median: 44   Max: 47

Histogram (moves):
   39:     2
   40:     7 #
   41:    39 #######
   42:   125 #########################
   43:   337 ##################################################
   44:   680 ##################################################
   45:   578 ##################################################
   46:   208 #########################################
   47:    24 ####
```

The solution-length distribution matches the TPR reference's published distribution (mean 44.39 over 2 000 runs, see `Tests/Resources/reference_histogram.json`).

For reference, measured in a Linux container (4 cores, Release build, 200 random-state scrambles with `maxDepth: 30`): cold table generation about 2.1 s; solve time median 0.31 s, mean 0.37 s, P95 0.89 s, max 1.72 s; solution length mean 45.8 moves, median 46, max 48; RSS delta across table generation about 34 MB. The tables are generated once, lazily, on first use; there is no separate data file to load or bundle. The `Benchmark` executable (`swift run -c release Benchmark`) reproduces these numbers and also reports RSS before/after table generation (Darwin: `task_info`, Linux: `/proc/self/statm`).

As a rule of thumb for CI, the full test suite in a Release build takes about **5 minutes on an M1 Pro** (`swift test -c release`: 4:51 min wall, 907 % CPU). A full **Debug** build takes far longer (well over 45 minutes) — use Release for complete test runs and Debug only for targeted single-suite runs.

## Thread Safety

The solver is safe to use from multiple threads:

- `Solver` is a stateless class. Every `search` call works only on local state, so you can call it concurrently from any number of threads, even on the same `Solver` instance.
- All coordinate, move, and pruning tables are generated lazily on first use, serialized by a lock, and published through a flag: the generation happens exactly once, even if multiple threads access the tables for the first time at the same moment.
- After generation, all tables are read-only. Concurrent reads are therefore safe.
- `Solver`, `SolverOptions`, `SolverSearchResult`, and `SolverError` conform to `Sendable` and can be passed across concurrency domains.

The first `search` call triggers the table generation, which takes a noticeable amount of time. To avoid this latency during the first solve, call `await Solver.installTables()` on a background task at app start; it pre-generates the tables, so the first `search` runs at steady-state speed.

## Versioning

This package follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html). Versions are expressed as Git tags (`1.0.0`, without a `v` prefix), and every release is documented in the [CHANGELOG](CHANGELOG.md).

- A **major** version bump (for example `2.0.0`) indicates breaking changes to the public API — including adding cases to the public enums `SolverSearchResult`, `SolverSearchResult.NoSolutionReason`, or `SolverError`, because exhaustive `switch` statements in consumer code would no longer compile.
- A **minor** version bump (for example `1.1.0`) adds functionality in a backward-compatible manner.
- A **patch** version bump (for example `1.0.1`) contains bug fixes and documentation changes without API changes.

Consumers typically depend on a version range such as `from: "1.0.0"`, which accepts all compatible versions below the next major version.
