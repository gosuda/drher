# Contribute to drher

## Before you change code

Run `just install-hooks` in a new clone. Set `LOGOS_ROOT` to a LoGOs checkout that holds both drivers, as `README.md` describes. Run `just check` before each commit. A change that does not pass the gate is not ready.

## What a change must hold

Product code is LoGOs. A change adds no `.go` file to the module and no dependency that needs cgo on a desktop target. `logos.toml` keeps `cgo = "forbid"`.

A dependency that reaches a raw system call, a process start, or the network needs a capability grant. Add the exact package path to the allowlist in `logos.toml` and say in the commit body why the dependency needs it. A glob, or a severity changed from `deny`, is not accepted.

The lint groups in `logos.toml` and the strictness in `sloplint.toml` only go up. Fix the code that a lint reports. Do not allow the finding.

A change replaces what it supersedes. Move every caller in the same change and delete the old path. Leave no alias, no shim, and no unused code.

Names carry the contract. If a name needs a comment to explain it, change the name or the types.

## Tests

A test states a property that a user of the package depends on, and it checks that property with evidence the code under test did not produce. The `pty` tests are the model: they read the child's own `stty size`, the kernel's `/proc/self/fd`, and the child's exit status.

Each new test needs a mutation control. Break the behavior in a copy of the tree, see the test fail, and name the mutation in the commit body. A test that no mutation can fail is removed.

Do not save an expected output and compare against it. Do not assert on source text.

## Reference trees

`oracle/` holds other projects at the commits that `README.md` lists. Use them to learn behavior and to compare results. Do not copy their source into product code. If a port is necessary, keep the license notice of the source and say so in the commit body.

## LoGOs defects

Publish a fixed defect in the LoGOs compiler, runtime, or tools on `gosuda/LoGOs` as one pull request and no separate issue. Publish an enhancement or an unfixed defect there as one issue and no pull request. Reduce a defect to a small case first. Do not hide it behind a workaround in drher.

## Commits and pull requests

One concern per commit. The subject is a capitalized imperative sentence of at most 72 characters with no period. The body says what changed and why.

Deliver changes through pull requests. Do not push to `master`.
