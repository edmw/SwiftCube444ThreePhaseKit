// SwiftCube444ThreePhaseKit | Michael Baumgärtner | © 2026 | All rights reserved | MIT License

/// Orchestrates the generation of all solver tables in dependency order.
///
/// Build order (the phase contract):
///
/// 1. `"Cnk"` — binomial coefficient table (`Constants.cnk`).
/// 2. `"Center1-sym"` — Center1 symmetry group tables and `raw2sym`/`sym2raw`.
/// 3. `"Center1-move"` — Center1 move table (`Center1.ctsmv`).
/// 4. `"Center1-prune"` — Center1 pruning table (`Center1.csprun`).
/// 5. `"Center2"` — Center2 move, rotation and pruning tables.
/// 6. `"Center3"` — Center3 move and pruning tables.
/// 7. `"Edge3-mvrot"` — Edge3 move+rotation tables (`Edge3.mvrot`/`mvroto`).
/// 8. `"Edge3-sym"` — Edge3 symmetry tables (`Edge3.sym2raw`/`raw2sym`/`symstate`).
/// 9. `"Edge3-prune"` — Edge3 packed pruning table (`Edge3.eprun`).
///
/// Each phase depends on all preceding phases; the order must not change.
internal enum TableBuilder {

    /// Progress callback: receives the phase name, the cumulative work units
    /// completed so far, and the total work units of the whole build.
    typealias ProgressHandler = (_ phase: String, _ done: Int, _ total: Int) -> Void

    /// The phase contract, in build order.
    static let phaseContract: [String] = [
        "Cnk",
        "Center1-sym",
        "Center1-move",
        "Center1-prune",
        "Center2",
        "Center3",
        "Edge3-mvrot",
        "Edge3-sym",
        "Edge3-prune",
    ]

    /// One phase of the build: its contract name, the work units it contributes,
    /// and the code that performs the phase.
    struct Step {
        let phase: String
        let work: Int
        let run: () -> Void

        init(phase: String, work: Int, run: @escaping () -> Void) {
            self.phase = phase
            self.work = work
            self.run = run
        }
    }

    /// The default steps: the real table generation, in build order.
    ///
    /// `work` is the number of coordinate states the phase processes or produces;
    /// it weights the progress callback so the dominant phases (notably
    /// `"Edge3-prune"`) dominate the reported progress.
    static func defaultSteps() -> [Step] {
        [
            Step(phase: "Cnk", work: 25 * 25, run: buildCnk),
            Step(phase: "Center1-sym", work: 735_471, run: buildCenter1Sym),
            Step(phase: "Center1-move", work: 15_582, run: Center1.createMoveTable),
            Step(phase: "Center1-prune", work: 15_582, run: Center1.createPrun),
            Step(phase: "Center2", work: 450_450, run: Center2.initTables),
            Step(phase: "Center3", work: 29_400, run: Center3.initTables),
            Step(phase: "Edge3-mvrot", work: 160, run: Edge3.initMvrot),
            Step(phase: "Edge3-sym", work: 11_880, run: Edge3.initRaw2Sym),
            Step(phase: "Edge3-prune", work: Edge3.N_EPRUN, run: Edge3.createPrun),
        ]
    }

    /// Builds all tables in dependency order.
    ///
    /// - Parameters:
    ///   - progress: Invoked once per phase upon completion, with the phase name,
    ///     the cumulative work units completed (`done`, monotonically
    ///     non-decreasing), and the total work units of the whole build
    ///     (`total`). The final invocation has `done == total`.
    ///   - steps: The steps to run; defaults to `defaultSteps()`. Tests may inject
    ///     stub steps to verify the contract without generating tables.
    static func build(progress: ProgressHandler? = nil, steps: [Step]? = nil) {
        let steps = steps ?? defaultSteps()
        let total = steps.reduce(0) { $0 + $1.work }
        var done = 0
        for step in steps {
            step.run()
            done += step.work
            progress?(step.phase, done, total)
        }
    }

    // MARK: - Phases

    /// `"Cnk"`: materializes the binomial coefficient table (`Constants.cnk` is a
    /// lazy `static let`) and spot-checks the values the coordinate spaces rely on.
    static func buildCnk() {
        _ = Constants.cnk
        precondition(Constants.cnk[24][8] == 735_471, "C(24,8) must be 735471")
        precondition(Constants.cnk[15][8] == 6_435, "C(15,8) must be 6435")
        precondition(Constants.cnk[7][4] == 35, "C(7,4) must be 35")
    }

    /// `"Center1-sym"`: symmetry group tables (`symmult`, `symmove`, `syminv`,
    /// `finish`), then the class representatives (`sym2raw`, `raw2sym`).
    static func buildCenter1Sym() {
        Center1.initSym()
        Center1.initSym2Raw()
    }
}
