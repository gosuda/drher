# Verification gates

[Plan](README.md) · [Evidence](experiments.md)

First make the test selection observable. Keep the build caches shared and the executable private. Use the existing driver for the model checks.

## G1 Run all tagged VT tests

**P1 · Inventory**

[PR #53](https://github.com/gosuda/drher/pull/53) merged the fix for [G1](https://github.com/gosuda/drher/issues/14). At the original review, the [parity recipe](https://github.com/gosuda/drher/blob/63ff874bf5f434b7640a3c9475bcc9fc2b38b0ab/justfile#L89-L95) now runs the entire VT package with both drivers. The PR author reports that all 14 tagged tests passed on each driver and that the page arithmetic test caught a deliberate style-capacity change.

The [parity recipe](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/justfile#L89-L95) selected only the VT encoder test. The [ordinary gate](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/sigexec/test.bash#L65-L76) omitted the tag. The [screen comparator](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/parity/dump.lgo#L59-L64) excludes page records.

Run `rg -n '^func Test' vt/*parity_test.lgo` to inspect the inventory. Of 14 tagged VT tests, six [page tests](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_pages_parity_test.lgo#L48-L81), four [split tests](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_split_parity_test.lgo#L44-L68) and three [packing tests](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_packing_parity_test.lgo#L78-L94) fell outside the original recipe filter. They cover 4,000 layout queries and [two runs of 300 generated programs](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_pages_parity_test.lgo#L298-L326). Some generated programs may be discarded under the stated policy.

Keep the tagged VT invocation free of an encoder-only filter. Run the full tagged VT suite with both drivers. Preserve the launcher and fresh counts. Record named completions. Change a page row count for width 81 in isolation, require the live comparison to fail and restore the calculation before rerunning the gate.

This also addresses the [review on PR 11](https://github.com/gosuda/drher/pull/11#discussion_r5000529808).

## G2 Isolate the probe executable for each run

**P1 · Experiment**

The [installer](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/justfile#L67-L82) uses a shared output path. The harness [starts fresh processes](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/parity/process.lgo#L17-L30) throughout each run. Two overlapping worktrees can therefore use different executables in a single parity run.

The [installation experiment](experiments.md#probe-installation) ran the recipe's cache and install lines in two temporary directories with one cache root. A marker installer stood in for Zig. Worktree A launched marker A. B installed and launched B. Running A's saved path again returned B. A private install prefix yielded A, B, A. This checks pathname reuse only.

Create the existing scratch directory and cleanup trap before the Zig build. Use its private prefix for installation and the probe environment. Retain the compilation caches. Test two worktrees with a common cache home. Failing B must leave A's executable usable. The shared prefix is the mutation control.

## G3 Require each expected page query exactly once

**P2 · Source**

The [layout check](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_pages_parity_test.lgo#L60-L116) computes expectations from the probe's own keys and checks totals. The [producer](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/tools/ghostty-probe/src/main.zig#L109-L121) promises all 1,024 widths, 16 source widths cloned to each target, and counts 0 through 4,096. A valid width-80 record can replace width 81 without changing the total or breaking the arithmetic comparison.

Track each expected key once and validate arity before indexing. Test a controlled probe which emits width 80 twice in place of 81. Retain acceptance of reordered complete sets when order is immaterial. Restore the total-only check to verify that the duplicate slips through.

## G4 Count only parity checks that ran

**P2 · Source**

The [comparison loop](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/parity/script_test.lgo#L268-L292) assigns credit from every declared check. A one-step script with a predicate at zero-based index 1 never calls that predicate yet earns credit. An [empty script](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/parity/script_test.lgo#L228-L238) bypasses the reset. The [generator](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/parity/program_test.lgo#L245-L248) normally targets the last step. No missed seed was established.

Reset accounting before dispatch and reject every nonexistent step. Extend the [credit test](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/parity/program_test.lgo#L706-L731) with a valid and an unreachable predicate for the same family, then an empty script on the same probe. Reinstating unconditional credit must fail the check.

## G5 Bound probe shutdown after EOF

**P2 · Source**

[Page tests](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/vt/terminal_pages_parity_test.lgo#L194-L207) pass the test context. [Close](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/parity/process.lgo#L77-L80) waits for the child before cancellation. A stalled child can consume the package timeout. The [standalone runner](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/parity/run.lgo#L58-L83) already bounds process duration and output.

Give page calls local deadlines. Preserve graceful EOF, then cancel and reap a stalled child. Test a disposable helper which replies once and stays alive after EOF. Confirm its exit before starting a healthy probe. Removing the deadline should fail this check within a separate test watchdog.

## G6 Reject extra declarations in witness constants

**P1 · Experiment**

The [witness contract](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/models.md#L37-L43) requires a malformed prelude to fail before the first TLC invocation. Both [constant matchers](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/tools/model.bash#L134-L150) stop checking at the first nonblank value character. In the [driver experiment](experiments.md#witness-validation), `CONSTANT N = 1 INVARIANT Other` reached the stand-in twice. The indented form under `CONSTANTS` did too. An empty right side stopped with zero calls as expected.

Define the complete value grammar the witness files support. The current files use decimal and Boolean literals. Anchor both forms to the full line and reject any extra declaration before generating the manifest. Keep the existing positive configurations unchanged. Test both malformed forms with a call counter, then parse all 12 current configurations with their 345 witness checks. Restore the prefix matcher for just one form to prove that each case detects the error.

## G7 Reject mixed TLC error diagnostics

**P1 · Experiment**

The [witness verdict](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/tools/model.bash#L185-L213) counts lines that already match a violation pattern. A stand-in emitted the expected invariant violation and an additional parsing error, then exited 12. The [driver reported success](experiments.md#witness-validation). The [witness contract](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/models.md#L37-L43) says that a parser error fails the check. This experiment tests the driver's acceptance rule. It does not establish that TLC itself emits this combination.

Classify diagnostics from actual TLC 2.19 output. Keep valid trace context, including the initial-state form. Reject a parse failure or a second independent error even when the intended name, class and exit code match. Repeat for an action property with exit 13, duplicate violations, a wrong class, timeouts and clean trace controls. Return to counting only violation matches as the mutation.

## G8 Forward cancellation to the active model job

**P2 · Experiment**

The [shell traps](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/tools/model.bash#L5-L18) wait for the [foreground command](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/tools/model.bash#L182-L190) to return. GNU `timeout` normally puts the witness in another process group. After a group interrupt, the [sleeping stand-in](experiments.md#witness-cancellation) ran for roughly the rest of its 1.5 seconds before the driver exited 130. This reproduces the delay discussed on [PR 9](https://github.com/gosuda/drher/pull/9#discussion_r4998158326).

Give the driver explicit ownership of the running job. Forward INT and TERM to that job, wait for the job to exit, and only then remove its scratch directory. Preserve the 600-second witness timeout and bound termination if a helper disregards TERM. The foreground comparison in the experiment is a timing control. It alone does not cover descendants.

Use a helper that records readiness and spawns a child. Interrupt during the positive run and during a witness. Check prompt exit with status 130 or 143, no remaining descendants and no scratch tree. Exercise timeout separately with a short test limit. Suppress forwarding and require the liveness assertion to fail within an independent watchdog.

## G9 Compile both Linux targets in the review gate

**P3 · Design**

The [import matrix](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/internal/boundary/boundary_test.lgo#L281-L310) checks source selection for Linux amd64 and arm64. The [build gate](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/justfile#L28-L42) builds for the current target. A type error confined to the other architecture can survive that combination. There is no checked-in Actions workflow at this revision. External job coverage is unknown.

Publish a check for the exact reviewed SHA. On a Linux runner that meets the [process and toolchain prerequisites](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/README.md#L10-L26), run `just check` with the two distinct drivers. For each driver, compile the product packages for both Linux targets with cgo disabled. Label cross-builds separately from native race tests. On affected changes require the parity or model job, including changes to their runners. Keep the job selection and required results visible together.

Insert a type mismatch in an arm64-only file that still passes package listing. Require the arm64 build to fail. Omit one requested job in a second trial and make the aggregate result fail. Reuse the existing recipes for their respective checks.
