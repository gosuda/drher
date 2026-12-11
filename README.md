# drher

The runtime your coding agents live on: graphical, ergonomic, and lightweight.

drher is being rebuilt from first principles in [LoGOs](https://github.com/gosuda/loGos). This tree holds the foundation and the first package. No program can be installed yet.

- **Pure LoGOs**: every product package is `.lgo`, and desktop targets build with cgo forbidden (`logos.toml`).
- **Pseudo-terminal on Linux**: the `pty` package starts a child on a new terminal, resizes it, and reports its exit status. Its tests check that no descriptor and no child process remain.

## Development

Development needs Linux today, because the only package is the Linux pseudo-terminal. It needs the LoGOs toolchain `go1.27.5`, [just](https://github.com/casey/just), and [sloplint](https://github.com/gosuda/sloplint) on `PATH`. The race detector also needs a C compiler or `zig`.

```bash
git clone https://github.com/gosuda/drher
cd drher
just install-hooks
just check
```

`just check` runs the lints, the build, the tests with the race detector, and sloplint. The pre-commit hook runs the same gate on the staged tree.

Run one test on Linux:

```bash
logos test -count=1 -run TestLinuxPTYLifecycle ./pty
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
