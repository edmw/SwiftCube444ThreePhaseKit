# ``SwiftCube444ThreePhaseKit``

An efficient Swift implementation of Chen Shuang's three-phase reduction algorithm for solving the 4×4×4 Rubik's Cube (Revenge Cube), finished by a 3×3×3 two-phase solver.

## Overview

SwiftCube444ThreePhaseKit solves any solvable scramble of the 4×4×4 Rubik's Cube and is suitable for integration into iOS, macOS, tvOS, and watchOS projects.

All coordinate, move, and pruning tables are generated lazily on first use; the package ships no binary data files. The generated tables occupy about 34 MB of memory (measured as the RSS delta of table generation in a Release build).

Licensed under the **MIT License**.

## Usage

```swift
let solver = Solver()
let result = try! solver.search(
    faceletString: Random.faceletString(),
    maxDepth: 21,
    probeMax: 1_000_000,
    probeMin: 500,
    phase1MaxSolutions: 10_000,
    phase1BeamWidth: 500,
    phase2MaxCandidates: 100,
    phase3MaxAttempts: 100,
    options: []
)

switch result {
case .success(let solution, let duration):
    print(solution)
case .noSolution(let reason):
    print("No solution found: \(reason)")
}
```

`search` throws a `SolverError` if the facelet string is malformed or describes an unsolvable cube state. `Random.faceletString()` returns a random, solvable cube state as a facelet string.

The facelet string is a 96-character string, where any character represents one sticker on the 4×4×4 cube: 16 stickers per face, faces ordered U, R, F, D, L, B, each read row-major as seen looking at the face. The characters U, R, F, D, L, and B correspond to the Upper, Right, Front, Down, Left, and Back faces. A completely solved cube is `"UUUUUUUUUUUUUUUURRRRRRRRRRRRRRRRFFFFFFFFFFFFFFFFDDDDDDDDDDDDDDDDLLLLLLLLLLLLLLLLBBBBBBBBBBBBBBBB"`.

The solution is expressed in Singmaster notation extended with wide turns: **U**, **R**, **F**, **D**, **L**, **B** (outer layer) and **Uw**, **Rw**, **Fw**, **Dw**, **Lw**, **Bw** (two layers), each with optional `'` or `2` modifier, applied left to right. Because the 4×4×4 centers have no fixed orientation, the solution may end with a whole-cube rotation (for example `y2`).

See the package README for parameters, performance numbers, and the documented API differences from `SwiftCube333TwoPhaseKit`.

## Topics

### Articles

- <doc:HowTheThreePhaseSearchWorks>

### Solver

- ``Solver``
- ``SolverOptions``

### Search Results and Errors

- ``SolverSearchResult``
- ``SolverError``

### Utilities

- ``Random``
