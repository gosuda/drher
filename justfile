set shell := ["bash", "-euo", "pipefail", "-c"]

logos_release := "go1.27.5"

export GOFLAGS := ""
export GOENV := "off"
unexport GOROOT

default: check

check: gate slop

[private]
drivers:
    #!/usr/bin/env bash
    set -euo pipefail
    root="$(realpath -- "${LOGOS_ROOT:?set LOGOS_ROOT to a LoGOs checkout}")"
    for driver in "$root/bin/logos" "$root/bin/bootstrap/logos"; do
        [ -f "$driver" ] && [ ! -L "$driver" ] && [ -x "$driver" ] || { echo "missing LoGOs driver: $driver" >&2; exit 1; }
        [ "$("$driver" env GOROOT)" = "$root" ] || { echo "$driver does not belong to $root" >&2; exit 1; }
        found="$("$driver" version | cut -d' ' -f3)"
        case "$found" in {{ logos_release }}|{{ logos_release }}-*) ;; *) echo "drher needs LoGOs {{ logos_release }}, $driver is $found" >&2; exit 1 ;; esac
    done
    status=0
    cmp -s "$root/bin/logos" "$root/bin/bootstrap/logos" || status=$?
    [ "$status" -eq 1 ] || { echo "the two LoGOs drivers must differ in content (cmp status $status)" >&2; exit 1; }

gate: drivers
    #!/usr/bin/env bash
    set -euo pipefail
    root="$(realpath -- "$LOGOS_ROOT")"
    for driver in "$root/bin/logos" "$root/bin/bootstrap/logos"; do
        echo "gate with $driver"
        "$driver" lint ./...
        "$driver" vet ./...
        "$driver" build ./...
        bash internal/sigexec/test.bash "$driver" gate
    done

[positional-arguments]
test *args: drivers
    bash internal/sigexec/test.bash "$LOGOS_ROOT/bin/logos" test "$@"

test-numeric-route: drivers
    bash internal/sigexec/test.bash "$LOGOS_ROOT/bin/logos" numeric

slop:
    sloplint check

model:
    #!/usr/bin/env bash
    set -euo pipefail
    shopt -s globstar nullglob dotglob
    configs=(model/**/*.cfg)
    ((${#configs[@]})) || { echo "no model configuration under model/" >&2; exit 1; }
    scratch="$(mktemp -d -p "$(realpath -- "${TMPDIR:-/tmp}")")"
    trap 'chmod -R u+rwX -- "${scratch:?}" || true; rm -rf -- "${scratch:?}"' EXIT
    export JAVA_TOOL_OPTIONS="-Xmx1g -XX:ActiveProcessorCount=2 -Djava.io.tmpdir=."
    cp -R model "$scratch/model"
    cd "$scratch"
    for index in "${!configs[@]}"; do
        config="${configs[index]}"
        spec="${config%.cfg}.tla"
        [ -f "$scratch/$spec" ] || { echo "$config has no $spec" >&2; exit 1; }
        mkdir "$scratch/meta-$index"
        tlc -workers 2 -fpmem 0.5 -checkpoint 0 -metadir "$scratch/meta-$index" -config "$scratch/$config" "$scratch/$spec"
    done

parity: drivers
    #!/usr/bin/env bash
    set -euo pipefail
    readonly pin=90c60853de95b1131cb560f443e429b22950bf1f
    repository="$(realpath -- .)"
    reference="$repository/oracle/ghostty"
    [ "$(git --no-optional-locks -C "$reference" rev-parse --show-toplevel)" = "$reference" ] || { echo "oracle/ghostty is not a checkout of its own" >&2; exit 1; }
    found="$(git --no-optional-locks -C "$reference" rev-parse --verify HEAD)"
    [ "$found" = "$pin" ] || { echo "oracle/ghostty is at $found, not at $pin" >&2; exit 1; }
    changes="$(git --no-optional-locks -C "$reference" status --porcelain=v1 --untracked-files=all --ignore-submodules=none)"
    [ -z "$changes" ] || { echo "oracle/ghostty differs from its pinned commit" >&2; exit 1; }
    flags="$(git --no-optional-locks -C "$reference" ls-files -v)"
    case $'\n'"$flags" in *$'\n'[a-zS]' '*) echo "oracle/ghostty hides tracked files from status" >&2; exit 1 ;; esac
    base="${XDG_CACHE_HOME:-$HOME/.cache}/drher/ghostty-probe"
    [ ! -L "$base" ] || { echo "the probe cache must not be a symbolic link: $base" >&2; exit 1; }
    cache="$(realpath -m -- "$base")"
    case "$cache/" in "$repository"/*) echo "the probe cache must be outside the repository: $cache" >&2; exit 1 ;; esac
    case "$repository/" in "$cache"/*) echo "the repository must not be inside the probe cache: $cache" >&2; exit 1 ;; esac
    for part in tmp zig-global zig-local zig-pkg out; do
        mkdir -p "$cache/$part"
        [ "$(realpath -- "$cache/$part")" = "$cache/$part" ] || { echo "$cache/$part is not a plain directory of the cache" >&2; exit 1; }
    done
    export TMPDIR="$cache/tmp" GOTMPDIR="$cache/tmp"
    export ZIG_GLOBAL_CACHE_DIR="$cache/zig-global" ZIG_LOCAL_CACHE_DIR="$cache/zig-local" ZIG_LOCAL_PKG_DIR="$cache/zig-pkg"
    env -C tools/ghostty-probe zig build --prefix "$cache/out" -Doptimize=ReleaseFast -j2
    export DRHER_GHOSTTY_PROBE="$cache/out/bin/ghostty-probe"
    root="$(realpath -- "$LOGOS_ROOT")"
    scratch="$(mktemp -d)"
    trap 'rm -rf -- "${scratch:?}"' EXIT
    launcher="$scratch/sigexec"
    case $launcher in
        *$'\n'*|*\"*\'*|*\'*\"*) echo "cannot name the launcher in -exec: $launcher" >&2; exit 2 ;;
        *\"*) exec_launcher="'$launcher'" ;;
        *) exec_launcher="\"$launcher\"" ;;
    esac
    export DRHER_SIGNAL_MODE=strict
    for driver in "$root/bin/logos" "$root/bin/bootstrap/logos"; do
        export DRHER_LOGOS="$driver"
        "$driver" build -o "$launcher" ./internal/sigexec
        "$driver" test -exec "$exec_launcher" -tags parity -count=1 -skip '^TestNumericRoute' ./internal/parity ./internal/sigexec
        "$driver" test -exec "$exec_launcher" -tags parity -count=1 -skip '^TestNumericRoute' -run '^TestEncodeParityWithGhostty$' ./vt ./internal/sigexec
    done

install-hooks:
    git config core.hooksPath .githooks
