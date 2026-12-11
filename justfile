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
        "$driver" test -race -count=1 ./...
    done

slop:
    sloplint check

install-hooks:
    git config core.hooksPath .githooks
