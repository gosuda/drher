#!/usr/bin/env bash
set -euo pipefail

driver=$(realpath -- "$1")
suite=$2
shift 2
flags=()
packages=()
while (($#)); do
    arg=$1
    shift
    case ${arg%%=*} in
        -run|-p|-count|-parallel|-timeout|-shuffle|-cpu|-bench|-benchtime|-list)
            if [[ $arg != *=* ]]; then
                (($#)) || { printf 'missing value for %s\n' "$arg" >&2; exit 2; }
                arg+="=$1"
                shift
            fi
            flags+=("$arg") ;;
        -v|-short|-failfast|-json|-benchmem) flags+=("$arg") ;;
        -*) printf 'unsupported or recipe-owned test flag: %s\n' "$arg" >&2; exit 2 ;;
        *) packages+=("$arg") ;;
    esac
done
if ((${#packages[@]} == 0)); then packages=(./...); fi

TMPDIR=$(realpath -- "${TMPDIR:-/tmp}")
export TMPDIR
scratch=$(mktemp -d)
trap 'rm -rf -- "${scratch:?}"' EXIT
launcher=$scratch/sigexec
case $launcher in
    *$'\n'*|*\"*\'*|*\'*\"*) printf 'cannot name the launcher in -exec: %s\n' "$launcher" >&2; exit 2 ;;
    *\"*) exec_launcher="'$launcher'" ;;
    *) exec_launcher="\"$launcher\"" ;;
esac
PATH=$scratch:${driver%/*}:$PATH
[[ $(command -v logos) == "$driver" ]] || { printf 'logos on PATH is not the verified driver %s\n' "$driver" >&2; exit 2; }
logos build -p 1 -o "$launcher" ./internal/sigexec
[[ $(command -v sigexec) == "$launcher" ]] || { printf 'sigexec on PATH is not the launcher %s\n' "$launcher" >&2; exit 2; }
export DRHER_LOGOS="$driver"
strict=()
group=()
if [[ $suite == numeric ]]; then
    group=(-run '^TestNumericRoute' ./machine)
else
    resolved=$(logos list -p 1 -race "${packages[@]}")
    [[ -n $resolved ]] || { printf 'no packages matched: %s\n' "${packages[*]}" >&2; exit 2; }
    route=$(sigexec -pty-route)
    case $route in
        pidfd)
            strict=("${packages[@]}")
            if [[ $suite == gate ]]; then group=(-run '^TestNumericRoute' ./machine); fi ;;
        numeric)
            while IFS= read -r pkg; do
                case $pkg in
                    github.com/gosuda/drher/pty) group=(-skip '^TestStrict') ;;
                    *) strict+=("$pkg") ;;
                esac
            done <<< "$resolved" ;;
        *) printf 'unknown PTY route: %s\n' "$route" >&2; exit 2 ;;
    esac
fi

if ((${#strict[@]})); then
    DRHER_SIGNAL_MODE=strict logos test -p 1 -race -count=1 -exec "$exec_launcher" \
        "${flags[@]}" -skip '^TestNumericRoute' "${strict[@]}" ./internal/sigexec
fi
if ((${#group[@]})); then
    DRHER_SIGNAL_MODE=group logos test -p 1 -race -count=1 -exec "$exec_launcher -group" \
        "${flags[@]}" "${group[@]}" ./pty ./internal/sigexec
fi
if [[ $suite == gate && $route == numeric ]]; then
    DRHER_SIGNAL_MODE=group logos test -p 1 -race -count=1 -exec "$exec_launcher -group" \
        "${flags[@]}" -run '^TestNumericRoute' ./machine ./internal/sigexec
fi
