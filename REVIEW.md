# Review drher changes

A finding names the defect, the consumer it harms, the code path, the evidence, and the check that shows it. State how serious it is in plain words. A finding without evidence is not a finding. Approve only what you checked.

## What to check first

Run `just check` on the change. A red gate ends the review.

Check that the gate still bites. A change to `justfile`, `.githooks/pre-commit`, `logos.toml`, or `sloplint.toml` is suspect until you see a real defect rejected: an `import "C"`, a bare `go` statement, or a test that fails.

## Defects to reject

A file that imports `C`, a `.go` file in the module, or a changed `[build] cgo` value breaks the rule that desktop targets build without cgo.

A capability grant that is a glob, a grant with no stated need, or a capability severity changed from `deny` widens what third-party code may do without review.

A lowered lint group, a lowered sloplint strictness, or a finding that is allowed instead of fixed hides a defect.

A descriptor, a child process, or a goroutine that outlives its owner is a leak. The `pty` package owns one master descriptor and one child for each session, and its tests prove that both are gone after `Close` and `Wait`. Hold new code that owns an operating-system resource to the same proof.

Source copied from `oracle/` into product code, or product code that imports a reference tree, breaks the reference rule in `CONTRIBUTE.md`.

Unused code, a commented-out block, a placeholder, a debug print, an alias to an old name, or a second path that does the work of the first is debris. The change that made it removes it.

## Tests

Ask which fault each new test detects, and ask for the mutation that proves it. Reject a test that passes against a wrong implementation, a test that compares against saved output, and a test that reads source text.

Do not ask for a test of wiring or of a value the types already fix.
