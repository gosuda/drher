# drher

drher is a runtime and terminal for coding agents. All product code is LoGOs (`.lgo`).

## Commands

- Build, lint, and test only with `logos`. Plain `go` does not compile `.lgo` files. [John Carmack]
- Set `LOGOS_ROOT` to a LoGOs checkout before you run `just check` or commit. The gate runs under the driver that Go built and under the driver that LoGOs built. [Richard Feynman]
- The pre-commit hook checks the staged tree, not the working tree. Stage a fix before you commit it. [Tony Hoare]
- Run `just model` when you change `docs/protocol.md` or a file under `model/`. [Tony Hoare]
- Run `just parity` when you change `vt`, `screen`, `internal/parity`, or `tools/ghostty-probe`. [Richard Feynman]

## Rules

- Do not run `gofmt` on `.lgo` files. LoGOs has no formatter. [John Carmack]
- Start a goroutine only inside a `go group` body. A bare `go` statement fails the lint and cannot be allowed. [Edsger W. Dijkstra]
- Keep `[build] cgo = "forbid"` in `logos.toml`. Desktop targets MUST build without cgo. [Tony Hoare]
- When a dependency needs a capability, add its exact package path to the allowlist in `logos.toml`. Do not use a glob. Do not change a capability severity. [David Parnas]
- Do not lower a lint group in `logos.toml` or the strictness in `sloplint.toml`. [Richard Feynman]
- Give each new test a mutation control: change the code so that the behavior is wrong, see the test fail, then restore the code. [Richard Feynman]

## Reference trees

- `oracle/` holds third-party source at the commits that `README.md` lists. Git ignores it.
- Read the reference trees. Do not edit them. Product code MUST NOT import or link them. [David Parnas]
- Do not copy source from a reference tree into product code. Rebuild the behavior and prove it with tests. If a port is necessary, keep the license notice of the source. [Richard Feynman]

## LoGOs defects

- When work finds a defect in the LoGOs compiler, runtime, or tools, do not work around it silently. [Richard Feynman]
- Reduce it to a small case. Record the exact command, the LoGOs commit, the expected result, and the actual result. [Edward Tufte]
- Publish a fixed defect on `gosuda/LoGOs` as one pull request and no separate issue. Publish an enhancement or an unfixed defect there as one issue and no pull request. [Christopher Alexander]

## Publication

- Deliver changes through pull requests on `gosuda/drher`. Never push to `master`. [Richard Feynman]
