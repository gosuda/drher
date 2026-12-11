# drher

drher is a runtime and terminal for coding agents. All product code is LoGOs (`.lgo`).

## Commands

- Build, lint, and test only with `logos`. Plain `go` does not compile `.lgo` files.
- The pre-commit hook checks the staged tree, not the working tree. Stage a fix before you commit it.

## Rules

- Do not run `gofmt` on `.lgo` files. LoGOs has no formatter.
- Start a goroutine only inside a `go group` body. A bare `go` statement fails the lint and cannot be allowed.
- Keep `[build] cgo = "forbid"` in `logos.toml`. Desktop targets MUST build without cgo.
- When a dependency needs a capability, add its exact package path to the allowlist in `logos.toml`. Do not use a glob. Do not change a capability severity.
- Do not lower a lint group in `logos.toml` or the strictness in `sloplint.toml`.
- Give each new test a mutation control: change the code so that the behavior is wrong, see the test fail, then restore the code.

## Reference trees

- `oracle/` holds third-party source at the commits that `README.md` lists. Git ignores it.
- Read the reference trees. Do not edit them. Product code MUST NOT import or link them.
- Do not copy source from a reference tree into product code. Rebuild the behavior and prove it with tests. If a port is necessary, keep the license notice of the source.

## LoGOs defects

- When work finds a defect in the LoGOs compiler, runtime, or tools, do not work around it silently.
- Reduce it to a small case. Record the exact command, the LoGOs commit, the expected result, and the actual result.
- Publish it on `gosuda/LoGOs` as one issue and one solution pull request whose body contains `Fixes #<n>`.

## Publication

- Deliver changes through pull requests on `gosuda/drher`. Never push to `master`.
