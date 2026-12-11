set shell := ["bash", "-euo", "pipefail", "-c"]

logos_release := "go1.27.5"

default: check

check: toolchain lint vet build test slop

toolchain:
    @found="$(logos version | cut -d' ' -f3)"; case "$found" in {{ logos_release }}|{{ logos_release }}-*) ;; *) echo "drher needs the LoGOs toolchain {{ logos_release }}, found: $found" >&2; exit 1 ;; esac

lint:
    logos lint ./...

vet:
    logos vet ./...

build:
    logos build ./...

test:
    logos test -race -count=1 ./...

slop:
    sloplint check

install-hooks:
    git config core.hooksPath .githooks
