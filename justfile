set shell := ["bash", "-euo", "pipefail", "-c"]

logos_release := "go1.27.5"

default: check

check: gate slop

gate:
    #!/usr/bin/env bash
    set -euo pipefail
    root="$(realpath -- "${LOGOS_ROOT:?set LOGOS_ROOT to a LoGOs checkout}")"
    drivers=("$root/bin/logos" "$root/bin/bootstrap/logos")
    for driver in "${drivers[@]}"; do
        [ -x "$driver" ] || { echo "missing LoGOs driver: $driver" >&2; exit 1; }
        [ "$("$driver" env GOROOT)" = "$root" ] || { echo "$driver does not belong to $root" >&2; exit 1; }
        found="$("$driver" version | cut -d' ' -f3)"
        case "$found" in {{ logos_release }}|{{ logos_release }}-*) ;; *) echo "drher needs LoGOs {{ logos_release }}, $driver is $found" >&2; exit 1 ;; esac
    done
    ! cmp -s "${drivers[0]}" "${drivers[1]}" || { echo "the two LoGOs drivers are the same file content" >&2; exit 1; }
    for driver in "${drivers[@]}"; do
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
