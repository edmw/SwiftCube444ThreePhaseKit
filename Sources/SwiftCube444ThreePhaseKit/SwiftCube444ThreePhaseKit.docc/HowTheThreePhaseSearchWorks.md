# How the Three-Phase Search Works

How the solver in this package finds solutions: the three-phase reduction (TPR) idea, the cube coordinates it searches in, and the pruning and symmetry techniques that keep the search fast.

## Overview

A scrambled 4×4×4 Rubik's Cube has about 7.4 × 10⁴⁵ reachable states. Exploring that space move by move is infeasible; the three-phase reduction makes the problem tractable by splitting it into stages that are searched separately, each over a much smaller coordinate:

- **Phase 1** groups the 24 X-centers into their three opposite-face pairs (U/D, R/L, F/B).
- **Phase 2** refines the center arrangement and fixes the edge parity bit.
- **Phase 3** solves the wing edges and the remaining center coordinate together, leaving a state that reduces to a solvable 3×3×3.
- **The 3×3 finisher** solves that reduced 3×3×3 with the two-phase algorithm of `SwiftCube333TwoPhaseKit`.

Each phase is searched with iterative deepening (IDA\*) and admissible pruning tables; the phases are chained by a beam that keeps only the most promising candidates. The 4×4×4 parity cases (OLL/PLL parity) need no special handling — the edge parity bit and the full wing permutation are part of the phase-2/3 coordinates.

## Cube Coordinates

The search never looks at the 96 stickers directly. It works with four coordinate groups:

| Coordinate | Describes | Number of values |
| --- | --- | --- |
| `Center1` | X-center classes under the 48 cube symmetries | 15 582 symmetry classes |
| `Center2` | Center ct (C(15, 8) = 6 435) × rl (C(7, 4) × 2 = 70, incl. the edge-parity bit) | 450 450 |
| `Center3` | ud/fb/rl center groups (35 × 35 × 12 × 2) | 29 400 |
| `Edge3` | Wing-edge permutation, symmetry-reduced (1 538 classes × 20 160 raw) | 31 005 888 pruning entries |

All 36 moves (6 outer + 6 wide faces × 3 turn strengths) form the canonical move space; phases 2 and 3 search reduced move subsets that preserve the invariants solved by the earlier phases.

## Phase 1: Center Orientation Classes

Phase 1 searches for a move sequence that solves `Center1`, an IDA\* over the 15 582 symmetry classes with the `csprun` pruning table (max depth 10). Whenever a solved `Center1` state is reached, the full cube is materialised, up to two symmetry "finishing" moves are appended, and the candidate is scored with `length1 +` the phase-2 pruning value. Up to `phase1MaxSolutions` (10 000) solutions are collected; a max-heap keeps the best `phase1BeamWidth` (500).

## Phase 2: Center Refinement and Edge Parity

For each retained phase-1 candidate, phase 2 searches `Center2` with a reduced move set and the `ctprun` pruning table. Candidates whose wing edges are not reducible are rejected; up to `phase2MaxCandidates` (100) are kept.

## Phase 3: Wing Edges and Remaining Centers

Phase 3 takes the best phase-2 candidates (up to `phase3MaxAttempts`, 100) and searches the combined `Center3` × `Edge3` space until both coordinates reach index 0. The total length is widened step by step; the phase-3 depth budget starts at 13 and is relaxed (capped at 25 to guarantee termination).

## The 3×3 Finisher

After phase 3 the cube reduces to a solvable 3×3×3, solved by `SwiftCube333TwoPhaseKit` with the `maxDepth`, `probeMax`, and `probeMin` parameters of ``Solver/search(faceletString:maxDepth:probeMax:probeMin:phase1MaxSolutions:phase1BeamWidth:phase2MaxCandidates:phase3MaxAttempts:options:)``.

## Why the Search Is Fast

- **Admissible pruning** turns each phase into a guided walk towards its goal.
- **Symmetry reduction** (48 cube symmetries) shrinks the coordinate tables and the branching factor.
- **Beam chaining between phases** and **iterative deepening** find short solutions first.

All coordinate, move, and pruning tables are generated lazily on first use.
