# Reproduction notes

[Plan](README.md) · [Reviewed tree](https://github.com/gosuda/drher/tree/5282631841a8dc6f325d1783b76e4e9ceacf0896)

Run each block in a **fresh Bash process** at the repository root on Linux. The scripts use temporary directories. The Python snippets use Python 3.11 or later through `uv` offline. The cancellation check uses GNU `timeout`. The inventory uses `rg`. These one-time experiments refer to the reviewed revision. Permanent tests should check behavior without parsing source text.

| Check | Observed on the reviewed tree | What the result establishes |
|---|---|---|
| [Tagged tests](#tagged-tests) | 14 test names, 1 matches | Selection by the recipe filter |
| [Probe installation](#probe-installation) | A, B, B with a shared path and A, B, A with private paths | A new installation can replace the executable between launches |
| [Witness validation](#witness-validation) | Both malformed constants and a mixed diagnostic returned success | Acceptance behavior of the Bash driver with a stand-in |
| [Witness cancellation](#witness-cancellation) | Exit 130 near the end of a 1.5 s helper's run | Delay in the interrupted process group |
| [Whole frame seeds](#whole-frame-seeds) | 66 blocks, 53 complete frames longer than 24 bytes, 0 of those 53 seeded whole | Coverage of the prefix loop |
| [Linux PTY](#linux-pty) | 0 rows and columns before sizing, short write then EAGAIN under pressure | Kernel behavior independently of drher |

## Tagged tests

The count below reconstructs the old encoder-only filter. [PR #53](https://github.com/gosuda/drher/pull/53) removed it. The script counts names and does not invoke the live parity suite.

Inspect the [original recipe](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/justfile#L90-L95) alongside this count. The 14 names are the functions defined in the four tagged VT test files. Unrelated untagged tests in the same package are outside this count.

```bash
set -euo pipefail
rg --no-filename '^func Test' vt/*parity_test.lgo |
  awk -F'[ (]' '{n++; selected += ($2 == "TestEncodeParityWithGhostty")} END {print n, selected, n-selected}'
```

## Probe installation

This block reads the cache setup and install commands from that revision, skips the checkout verification and uses a temporary directory for all writes. The substitute installer writes a two-line marker program to the requested location. No Zig compilation occurs.

```bash
#!/usr/bin/env bash
# Run from the root of gosuda/drher at 5282631. Test the shell recipe's install path only.
set -euo pipefail
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/bin" "$work/A/tools/ghostty-probe" "$work/B/tools/ghostty-probe"
sed -n '56p;58p;67,79p' justfile > "$work/install"
cat > "$work/bin/zig" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
test "$1" = build && test "$2" = --prefix
mkdir -p "$3/bin"
printf '#!/bin/sh\necho %s\n' "$BUILD" > "$3/bin/pending"
chmod +x "$3/bin/pending"
mv "$3/bin/pending" "$3/bin/ghostty-probe"
EOF
chmod +x "$work/bin/zig"
export PATH="$work/bin:$PATH" XDG_CACHE_HOME="$work/cache"
for policy in shared private; do
  cp "$work/install" "$work/run"
  if [[ $policy == private ]]; then
    sed -i '/env -C/i scratch="$(mktemp -d)"' "$work/run"
    sed -i 's|$cache/out|$scratch/out|g' "$work/run"
  fi
  (
    cd "$work/A"
    export BUILD=A
    source "$work/run"
    a=$("$DRHER_GHOSTTY_PROBE")
    b=$(
      cd "$work/B"
      export BUILD=B
      source "$work/run"
      "$DRHER_GHOSTTY_PROBE"
    )
    after=$("$DRHER_GHOSTTY_PROBE")
    printf '%s prefix: A before=%s, B=%s, A after=%s\n' "$policy" "$a" "$b" "$after"
    [[ "$a$b" == AB ]]
    if [[ $policy == private ]]; then [[ $after == A ]]; else [[ $after == B ]]; fi
  )
done
```

## Witness validation

Run the checked-in [driver](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/tools/model.bash#L160-L215) against a temporary, synthetic configuration. The TLC replacement counts invocations and emits controlled diagnostics. No state space is explored. Each two-call result is one positive run and one witness run.

| Case | Calls observed | Exit observed | Required behavior |
|---|---:|---:|---|
| baseline | 2 | 0 | Accept |
| mixed | 2 | 0 | Reject the extra parser error |
| malformed | 2 | 0 | Reject before any call |
| block | 2 | 0 | Reject before any call |
| missing | 0 | 1 | Reject before any call |

```bash
#!/usr/bin/env bash
# Run from the root of drher. This exercises the model driver with a test double.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
root=$PWD
mkdir -p "$work/bin" "$work/model"
export PATH="$work/bin:$PATH" COUNT="$work/calls"
cat >"$work/bin/tlc" <<'MOCK'
#!/usr/bin/env bash
set -eu
echo called >> "$COUNT"
case "$*" in
  *witness-*)
    echo "Error: Invariant NotSeen is violated."
    if [[ "$CASE" == mixed ]]; then echo "Error: Parsing or semantic analysis failed."; fi
    exit 12 ;;
  *) exit 0 ;;
esac
MOCK
chmod +x "$work/bin/tlc"
cd "$work"
printf "SPECIFICATION Spec\nCONSTANT N = 1\n" >model/Case.cfg
printf '%s\n' '---- MODULE Case ----' 'CONSTANT N' 'VARIABLE x' 'Spec == x = N /\ [][UNCHANGED x]_x' 'NotSeen == x # N' '====' >model/Case.tla
for CASE in baseline mixed malformed block missing; do
    export CASE
    : >"$COUNT"
    prelude='CONSTANT N = 1'
    case "$CASE" in
        malformed) prelude='CONSTANT N = 1 INVARIANT Other' ;;
        block) prelude=$'CONSTANTS\n    N = 1 INVARIANT Other' ;;
        missing) prelude='CONSTANT N =' ;;
    esac
    printf 'SPECIFICATION Spec\n%s\nINVARIANT NotSeen\n' "$prelude" >model/Case.witness
    rc=0
    bash "$root/tools/model.bash" Case >out 2>&1 || rc=$?
    printf '%-11s calls=%d exit=%d %s\n' "$CASE" "$(wc -l <"$COUNT")" "$rc" "$(tail -1 out)"
done
```

## Witness cancellation

The first pass runs an unchanged copy of the driver. The second changes only the timeout mode in that temporary copy. The signal targets the process group created by the experiment. Both exited 130. In a paired trial the driver took 1.46 seconds and the foreground control took 0.02 seconds. Use the helper's readiness and lifetime to interpret the result. Do not require exact timing on another machine.

```bash
#!/usr/bin/env bash
set -euo pipefail
uv run --offline --no-project python - <<'PY'
from pathlib import Path
from tempfile import TemporaryDirectory
import os
import signal
import subprocess
import time

source: Path = Path("tools/model.bash").resolve()
with TemporaryDirectory() as folder:
    root: Path = Path(folder)
    model: Path = root / "model"
    model.mkdir()
    for suffix in ("cfg","tla"):
        (model / f"Example.{suffix}").touch()
    (model / "Example.witness").write_text("SPECIFICATION Spec\nINVARIANT Witness\n")
    helper: Path = root / "tlc"
    helper.write_text("""#!/bin/bash
case "$*" in
    *witness-*) touch "$STARTED"; exec sleep 1.5 ;;
    *) exit 0 ;;
esac
""")
    helper.chmod(0o700)
    flag: Path = root / "ready"
    for foreground in (False, True):
        flag.unlink(missing_ok=True)
        driver: Path = root / "driver.bash"
        code: str = source.read_text()
        if foreground:
            code = code.replace('timeout "$WITNESS_TIMEOUT"', 'timeout --foreground "$WITNESS_TIMEOUT"')
        driver.write_text(code)
        env: dict[str,str] = {**os.environ, "PATH":f"{root}:{os.environ['PATH']}", "STARTED":str(flag),"TMPDIR":folder}
        with subprocess.Popen(["bash", str(driver)], cwd=root, env=env, start_new_session=True,
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE) as proc:
            for _ in range(300):
                if flag.exists() or proc.poll() is not None:
                    break
                time.sleep(.01)
            assert flag.exists()
            time.sleep(.05)
            t0: float = time.monotonic()
            os.killpg(proc.pid, signal.SIGINT)
            proc.communicate(timeout=4)
            print(f"foreground={foreground} exit={proc.returncode} elapsed={time.monotonic()-t0:.3f}s")
PY
```

## Whole frame seeds

This recomputes the stride using the [documented blocks](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/docs/protocol/vectors.md#L6-L18) and the [seed loop](https://github.com/gosuda/drher/blob/5282631841a8dc6f325d1783b76e4e9ceacf0896/wire/property_test.lgo#L643-L656). Equality of length fields does not imply the record is valid. Negative fixtures belong in this count too.

```bash
uv run --offline --no-project python - <<'PY'
from pathlib import Path
import re

data: str = Path("docs/protocol/vectors.md").read_text()
groups: dict[str, bytes] = {
    name: bytes.fromhex(block)
    for name, block in re.findall(
        r"^- ([A-Z]+[0-9]+):[^\n]*\n\n```text\n([\da-fA-F \n]+)\n```", data, re.M
    )
}
whole: list[int] = [
    len(b) for b in groups.values()
    if int.from_bytes(b[:4], "little") == len(b) > 24
]
print(len(groups), len(whole), sum(n % (n // 7 + 1) == 0 for n in whole))
PY
```

Expected count at this revision is 66 blocks, 53 complete bodies by declared length and 0 such bodies reached at full length.

## Linux PTY

On Linux 6.18.64, stty reported 0 rows and 0 columns for a fresh pair. When the parent initialized 37 rows and 103 columns, the first report was 37 and 103. Resizing either pair to 23 by 77 changed the next report as expected. In raw mode with no slave reader, a 65,536-byte nonblocking write accepted 11,776 bytes in one trial and 13,824 in another. The next attempt returned EAGAIN. The accepted byte count is machine-specific. Tests should check short progress and blocking without assuming a fixed buffer capacity.

This probe uses the standard library and stty. It makes no calls to the drher PTY package.

```bash
uv run --no-project --offline python - <<'PY'
import os
import subprocess
import termios
import tty

def geometry(shape: tuple[int, int] | None) -> None:
    master, slave = os.openpty()
    try:
        if shape is not None:
            termios.tcsetwinsize(master, shape)
        for stage in ("initial", "resized"):
            if stage == "resized":
                termios.tcsetwinsize(master, (23, 77))
            line = subprocess.check_output(
                ["/usr/bin/stty", "size"], stdin=slave, text=True, timeout=2
            )
            print(f"{shape} {stage} {line.strip()}")
    finally:
        os.close(slave)
        os.close(master)

def pressure() -> None:
    master, slave = os.openpty()
    try:
        tty.setraw(slave)
        os.set_blocking(master, False)
        pending = memoryview(bytes(65536))
        for _ in range(10):
            if not pending:
                break
            try:
                accepted = os.write(master, pending)
            except BlockingIOError as error:
                print(f"blocked {error.errno}")
                break
            print(f"accepted {accepted}")
            pending = pending[accepted:]
    finally:
        os.close(slave)
        os.close(master)

geometry(None)
geometry((37, 103))
pressure()
PY
```
