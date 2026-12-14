# drher

The runtime your coding agents live on: graphical, ergonomic, and lightweight.

drher is being rebuilt from first principles in [LoGOs](https://github.com/gosuda/loGos). This tree holds the foundation and the first package. No program can be installed yet.

- **Pure LoGOs**: every product package is `.lgo`, and desktop targets build with cgo forbidden (`logos.toml`).
- **Pseudo-terminal on Linux**: the `pty` package starts a child on a new terminal, resizes it, and reports its exit status. Its tests check that no descriptor and no child process remain.

## Development

Development needs Linux today, because the only package is the Linux pseudo-terminal. It needs a [LoGOs](https://github.com/gosuda/LoGOs) checkout at `go1.27.5` that holds both drivers: `bin/logos`, which Go builds (`cd src && ./make.bash`), and `bin/bootstrap/logos`, which LoGOs builds (`./bin/logos build -O=3 -o ./bin/bootstrap/logos cmd/go`). Set `LOGOS_ROOT` to that checkout. It also needs [just](https://github.com/casey/just) and [sloplint](https://github.com/gosuda/sloplint) on `PATH`. The race detector also needs a C compiler or `zig`.

```bash
git clone https://github.com/gosuda/drher
cd drher
export LOGOS_ROOT=/path/to/LoGOs
just install-hooks
just check
```

A commit from a program that does not carry your shell environment needs the path in the repository: `git config drher.logosRoot /path/to/LoGOs`. The hook reads it when `LOGOS_ROOT` is not set.

`just check` runs the lints, the build, and the tests with the race detector under each of the two drivers, then sloplint. It stops when a driver is missing or when both are the same file. The pre-commit hook runs the same gate on the staged tree.

The gate requires every `.lgo` or `.go` file of the module to build in at least one gate configuration; it does not judge names that start with `_` or `.`, `testdata` directories, nested modules or `oracle/`.

Two more checks run on demand. `just model` checks the protocol model under `model/` with TLC; it needs Java and the `tlc` command. `just parity` builds the probe under `tools/ghostty-probe` with zig 0.17.x, starting at 0.17.1 and checks a corpus of terminal behavior against the live Ghostty reference tree; it needs `oracle/ghostty` at its pinned commit, and it keeps its caches outside the repository.

Use `just test` to run project tests through the signal filter. It forwards only these flags: `-run`, `-p`, `-count`, `-parallel`, `-timeout`, `-shuffle`, `-cpu`, `-bench`, `-benchtime`, `-list`, `-v`, `-short`, `-failfast`, `-json` and `-benchmem`. It refuses every other flag, such as `-tags` or `-cover`. Package names can precede or follow the flags. With no package names, the recipe selects all packages. It refuses a selection that matches no package, and a temporary directory whose path holds a newline or both quote characters. It always sets `-race`, `-exec` and `-skip`, and always includes the filter self-check.

On Linux 5.3 and later, the recipe probes whether a pidfd can address a process group. If it can, ordinary PTY tests run under the strict filter. Otherwise only the PTY tests and their self-check use the group filter. Run `just test-numeric-route` to exercise the numeric route even on a newer kernel. For example, to run one lifecycle test:

```bash
just test -run '^TestLinuxPTYLifecycle$' ./pty
```

### Reference trees

drher compares its behavior with other terminals and agent runtimes. Their source lives in `oracle/`, which Git ignores. Fetch each tree at the commit below:

| Directory | Source | Commit |
|---|---|---|
| `oracle/herdr` | https://github.com/herdrdev/herdr | `fc0f99a5c54e40e60270c4f91c20ebaef03bb924` |
| `oracle/herdr-core` | https://github.com/herdrdev/herdr-core | `bbfde5cda38d4a10dc871dad796d4b10265ce00c` |
| `oracle/herdr-app` | https://github.com/herdrdev/herdr-app | `8fbd830d97137177d53f3383130c37193491cdd6` |
| `oracle/ghostty` | https://github.com/ghostty-org/ghostty | `90c60853de95b1131cb560f443e429b22950bf1f` |

```bash
git clone https://github.com/herdrdev/herdr oracle/herdr
git -C oracle/herdr checkout --detach fc0f99a5c54e40e60270c4f91c20ebaef03bb924
```

### Contributing

Read [CONTRIBUTE.md](CONTRIBUTE.md) before you change code, and [REVIEW.md](REVIEW.md) before you review.

## License

[Apache License 2.0](LICENSE)
