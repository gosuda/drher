# drher

**drher** (`v0.1.0`) is a high-assurance terminal session multiplexer and multi-agent workspace written in pure **LoGOs** (`.lgo`) with `cgo = "forbid"`, zero `net/http` dependencies, and strict capability-layered package boundaries.

## Architecture & Surfaces

- **Core Protocol & Session Engine (`wire`, `session`, `screen`, `vt`, `agent`, `pty`, `machine`, `tailnet`)**
  - Version-1 framed binary protocol with 24-byte header validation, 64-slot flow-controlled command windows, single-flight `Picture` diff/full streaming (`Ack` / `Reject` credit recovery), 30-second FIFO size leases, 8-second reversible `Park` close reservations, and authenticated **OSC 7501** structured agent status & prompt tracking.
  - Hardened Linux PTY process-group lifecycle (`pidfd` / `wait4`), OpenSSH target & `known_hosts` trust store verification, and bounded `SO_PEERCRED`-verified Tailscale LocalAPI discovery.
- **Host Daemon & Cross-Platform SSH Client (`runtime`, `client`, `cmd/drher`)**
  - Same-UID `SO_PEERCRED` Unix-domain Linux Host daemon (`drher serve`) and cross-platform SSH stream bridge (`drher connect`) supporting local and remote `-m [user@]host[:port]` execution across `attach`, `open`, `view`, `split`, `list`, `send`, `close`, `restore`, `stop`, `machines`, and `version` (`--json`).
- **Interactive Terminal UI (`tui`, `drher attach`)**
  - Synchronized-output (`DEC 2026`) terminal studio with `Rail`, `Tiles`, `Studio`, and `Focus` layout presets, multi-project worktree/thread sidebar, truecolor pane rendering, interactive split-divider mouse dragging, inline `[AUTH]` OSC 7501 `NeedsYou` approval banners (`Ctrl+B y` / `Ctrl+B n`), 8-second park countdown undo (`Ctrl+B u`), scrollback viewer (`Ctrl+B [`), command palette (`Ctrl+B p` / `Ctrl+P`), and 4 switchable themes (`Obsidian Geist`, `Tokyo Night`, `Catppuccin Mocha`, `Solar Daylight`).
- **Pure-LoGOs Wayland Desktop GUI (`internal/wayland/ui`, `cmd/drher-gui`)**
  - Native Linux Wayland XDG-shell desktop workspace client built directly on `internal/wayland/proto` and `internal/wayland/wire` with `memfd_create` `wl_shm` `ARGB8888` double-buffered software rendering — zero `cgo` and zero external GUI toolkits.
- **Standalone Web Workspace & v1 Wire Studio (`web/index.html`)**
  - Zero-`net/http` static Web Workspace simulator, live 24-byte + payload v1 binary frame hex decoder, and cross-surface Theme Studio.

## Supported Platforms × Architectures

All release binaries are built with `CGO_ENABLED=0`:

- **Linux (`drher` + `drher-gui`)**: `amd64`, `arm64`, `riscv64`, `ppc64le`, `s390x`, `loong64`, `386`, `arm`
- **macOS / Darwin (`drher`)**: `amd64`, `arm64`
- **Windows (`drher.exe`)**: `amd64`, `arm64`, `386`
- **FreeBSD (`drher`)**: `amd64`, `arm64`, `386`, `arm`
- **OpenBSD (`drher`)**: `amd64`, `arm64`, `riscv64`
- **NetBSD (`drher`)**: `amd64`, `arm64`
- **Web Studio (`web-any`)**: `drher-0.1.0-web-any.tar.gz`

## Build, Gate & Multi-Platform Release

```sh
just test
just gate
bash tools/release.bash
```
