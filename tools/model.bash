#!/usr/bin/env bash
set -euo pipefail
shopt -s globstar nullglob dotglob

scratch=""
active_pid=""
drain_failed=0

group_state() {
    ps -e -o pgid= -o stat= | awk -v pgid="$1" '
        NF != 2 {
            busybox_nice = NF == 3 && length($2) == 1 && $3 ~ /^[N<]$/
            if (!busybox_nice) exit 1
        }
        $1 !~ /^[0-9]+$/ || $2 !~ /^[ADIKLOPRSTUWXZtx][A-Zjlps+<>-]*(\/[0-9]+)?$/ { exit 1 }
        $1 == pgid {
            found = 1
            if ($2 !~ /^[ZXx]/) live = 1
        }
        END {
            if (!NR) exit 1
            print live ? "live" : (found ? "dead" : "absent")
        }
    '
}

wait_for_group_drain() (
    export -f group_state
    timeout -s KILL 5s bash -o pipefail -s -- "$1" <<'DRAIN'
        pgid=$1
        while :; do
            if ! error=$(LC_ALL=C kill -0 -- "-$pgid" 2>&1); then
                [[ $error == *"No such process" ]] && exit 0
                exit 1
            fi
            state=$(group_state "$pgid") || exit 1
            [[ $state == dead ]] && exit 0
            sleep 0.05 || exit 1
        done
DRAIN
)

process_group_state() {
    local pgid="$1" error
    if kill -0 -- "-$pgid" 2>/dev/null; then
        return 0
    fi
    error=$(LC_ALL=C kill -0 -- "-$pgid" 2>&1) || true
    if [[ $error == *"No such process"* ]]; then
        return 1
    fi
    return 2
}

stop_active_job() {
    local sig="$1"
    if [ -z "$active_pid" ]; then
        return 0
    fi
    local pgid="$active_pid"
    local term_grace_ticks=20 tick state status
    kill -s "$sig" -- "-$pgid" 2>/dev/null || true
    if [ "$sig" != TERM ]; then
        kill -s TERM -- "-$pgid" 2>/dev/null || true
    fi
    for ((tick = 0; tick <= term_grace_ticks; tick++)); do
        process_group_state "$pgid"
        state=$?
        if ((state == 2)); then
            break
        fi
        if ((state == 1)); then
            active_pid=""
            return 0
        fi
        if ((tick == term_grace_ticks)); then
            kill -s KILL -- "-$pgid" 2>/dev/null || true
            wait_for_group_drain "$pgid"
            status=$?
            if ((status == 0)); then
                active_pid=""
                return 0
            fi
            if ((status == 137)); then
                drain_failed=1
                printf 'model error: process group %s did not drain after KILL\n' "$pgid" >&2
                return 1
            fi
            break
        fi
        if ! sleep 0.05; then
            kill -s KILL -- "-$pgid" 2>/dev/null || true
            break
        fi
    done
    drain_failed=1
    printf 'model error: cannot observe live members of process group %s\n' "$pgid" >&2
    return 1
}

cleanup() {
    trap '' INT TERM
    if [ "$drain_failed" -eq 0 ]; then
        stop_active_job TERM || drain_failed=1
    fi
    if [ "$drain_failed" -ne 0 ]; then
        if [ -n "$scratch" ]; then
            printf 'model error: retaining scratch %s\n' "$scratch" >&2
        fi
        exit 1
    fi
    if [ -n "$scratch" ]; then
        chmod -R u+rwX -- "$scratch" || true
        rm -rf -- "${scratch:?}"
    fi
}

on_signal() {
    local sig="$1"
    local code="$2"
    trap '' INT TERM
    if ! stop_active_job "$sig"; then
        exit 1
    fi
    exit "$code"
}

trap cleanup EXIT
trap 'on_signal INT 130' INT
trap 'on_signal TERM 143' TERM

readonly WITNESS_TIMEOUT="${DRHER_WITNESS_TIMEOUT:-600s}"
readonly INVARIANT_EXIT=12
readonly ACTION_PROPERTY_EXIT=13

die() {
    printf 'model error: %s\n' "$*" >&2
    exit 1
}

run_job() {
    set -m
    (
        cd "$scratch"
        exec "$@" </dev/null
    ) &
    active_pid=$!
    set +m
    local status=0
    wait "$active_pid" || status=$?
    if ! stop_active_job TERM; then
        return 1
    fi
    return "$status"
}

[ -d model ] || die "model/ not found; run this from the repository root"

declare -a all_configs=(model/**/*.cfg)
declare -a selected_configs=()
declare -A wanted=() matches=()
for arg in "$@"; do
    if [[ ! $arg =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
        die "unknown model name: $arg"
    fi
    wanted["$arg"]=1
done
if ((${#all_configs[@]} == 0)); then
    die "no model configuration under model/"
fi
if ((${#wanted[@]} == 0)); then
    selected_configs=("${all_configs[@]}")
    for witness_file in model/**/*.witness; do
        pair="${witness_file%.witness}.cfg"
        [ -f "$pair" ] || die "$witness_file has no $pair (missing configuration pair)"
    done
else
    for cfg in "${all_configs[@]}"; do
        stem="${cfg##*/}"
        stem="${stem%.cfg}"
        if [ -n "${wanted[$stem]:-}" ]; then
            selected_configs+=("$cfg")
            matches["$stem"]=$(( ${matches[$stem]:-0} + 1 ))
        fi
    done
    for name in "$@"; do
        if [ -z "${matches[$name]:-}" ]; then
            die "unknown model: $name"
        fi
        if [ "${matches[$name]}" -ne 1 ]; then
            die "ambiguous model: $name"
        fi
    done
fi

scratch="$(mktemp -d -p "$(realpath -- "${TMPDIR:-/tmp}")")"
export JAVA_TOOL_OPTIONS="-Xmx1g -XX:ActiveProcessorCount=2 -Djava.io.tmpdir=."
cp -R model "$scratch/model"
manifest="$scratch/witness-manifest.txt"
: >"$manifest"

in_constants=0
const_count=0
close_constants() {
    if ((in_constants && const_count == 0)); then
        die "$witness_file:$lineno: CONSTANTS block has no entries"
    fi
    in_constants=0
}

declare -A seen_checks=()
prelude=""
witness_total=0
index=0
for cfg in "${selected_configs[@]}"; do
    base="${cfg%.cfg}"
    spec="${base}.tla"
    [ -f "$spec" ] || die "$cfg has no $spec"
    witness_file="${base}.witness"
    [ -f "$witness_file" ] || die "$cfg has no $witness_file (missing witness pair)"
    stem="${cfg##*/}"
    stem="${stem%.cfg}"
    prelude=""
    seen_checks=()
    spec_count=0
    file_checks=0
    in_constants=0
    const_count=0
    lineno=0
    in_checks=0
    while IFS= read -r line || [ -n "$line" ]; do
        lineno=$((lineno + 1))
        if [[ $line =~ ^[[:space:]]*$ ]] || [[ $line =~ ^[[:space:]]*\\\* ]]; then
            if ((in_checks == 0)); then
                prelude+="$line"$'\n'
            fi
            continue
        fi
        if [[ $line =~ ^(INVARIANT|PROPERTY)[[:space:]]+([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*$ ]]; then
            kind="${BASH_REMATCH[1]}"
            cname="${BASH_REMATCH[2]}"
            if ((in_checks == 0)); then
                close_constants
                in_checks=1
            fi
            key="$kind:$cname"
            if [ -n "${seen_checks[$key]:-}" ]; then
                die "$witness_file:$lineno: duplicate check $kind $cname"
            fi
            seen_checks["$key"]=1
            file_checks=$((file_checks + 1))
            witness_total=$((witness_total + 1))
            gen_rel="${cfg%/*}/witness-$index-$kind-$cname.cfg"
            if [ -e "$scratch/$gen_rel" ] || [ -L "$scratch/$gen_rel" ]; then
                die "generated witness configuration collides with existing file: $gen_rel"
            fi
            cat >"$scratch/$gen_rel" <<EOF
${prelude}${kind} ${cname}
EOF
            printf '%s\t%s\t%s\t%s\n' "$index" "$kind" "$cname" "$gen_rel" >>"$manifest"
            continue
        fi
        if ((in_checks)); then
            die "$witness_file:$lineno: unsupported declaration in witness checks: $line"
        fi
        if [[ $line =~ ^SPECIFICATION[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*$ ]]; then
            close_constants
            spec_count=$((spec_count + 1))
        elif [[ $line =~ ^CONSTANTS[[:space:]]*$ ]]; then
            close_constants
            in_constants=1
            const_count=0
        elif [[ $line =~ ^CONSTANT[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*=[[:space:]]*(TRUE|FALSE|[0-9]+)[[:space:]]*$ ]] ||
            [[ $line =~ ^VIEW[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*$ ]]; then
            close_constants
        elif ((in_constants)) && [[ $line =~ ^[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*=[[:space:]]*(TRUE|FALSE|[0-9]+)[[:space:]]*$ ]]; then
            const_count=$((const_count + 1))
        else
            die "$witness_file:$lineno: unsupported declaration in witness prelude: $line"
        fi
        prelude+="$line"$'\n'
    done <"$scratch/$witness_file"
    close_constants
    if ((spec_count != 1)); then
        die "$witness_file: expected exactly one SPECIFICATION in the prelude, found $spec_count"
    fi
    if ((file_checks == 0)); then
        die "$witness_file: no witness checks"
    fi
    index=$((index + 1))
done

index=0
for cfg in "${selected_configs[@]}"; do
    spec="${cfg%.cfg}.tla"
    mkdir "$scratch/meta-$index"
    if ! run_job tlc -workers 2 -fpmem 0.5 -checkpoint 0 -metadir "$scratch/meta-$index" -config "$scratch/$cfg" "$scratch/$spec"; then
        die "positive model failed: $cfg"
    fi
    index=$((index + 1))
done

declare -a error_lines=()
run_count=0
while IFS=$'\t' read -r cfg_index kind cname gen_rel; do
    run_count=$((run_count + 1))
    cfg="${selected_configs[cfg_index]}"
    stem="${cfg##*/}"
    stem="${stem%.cfg}"
    module="${cfg%.cfg}Witness.tla"
    if [ ! -f "$scratch/$module" ]; then
        module="${cfg%.cfg}.tla"
    fi
    meta="$scratch/wmeta-$run_count"
    log="$scratch/witness-$run_count.log"
    mkdir "$meta"
    if run_job timeout -k 5s --foreground "$WITNESS_TIMEOUT" tlc -workers 2 -fpmem 0.5 -checkpoint 0 -metadir "$meta" -config "$scratch/$gen_rel" "$scratch/$module" >"$log" 2>&1; then
        rc=0
    else
        rc=$?
    fi
    mapfile -t error_lines < <(grep -E '^Error:' -- "$log" || true)
    has_parse_diag=0
    if grep -Eq '^(\*\*\*Parse Error\*\*\*|Semantic errors:|Lexical error )' -- "$log"; then
        has_parse_diag=1
    fi
    if [ "$kind" = INVARIANT ]; then
        want_rc=$INVARIANT_EXIT
        expected="Error: Invariant $cname is violated. or Error: Invariant $cname is violated by the initial state:"
    else
        want_rc=$ACTION_PROPERTY_EXIT
        expected="Error: Action property $cname is violated."
    fi
    accepted=0
    if [ "$rc" = "$want_rc" ] && ((has_parse_diag == 0)); then
        if [ "$kind" = INVARIANT ]; then
            if [ "${#error_lines[@]}" -eq 1 ] && [ "${error_lines[0]}" = "Error: Invariant $cname is violated by the initial state:" ]; then
                accepted=1
            elif [ "${#error_lines[@]}" -eq 1 ] && [ "${error_lines[0]}" = "Error: Invariant $cname is violated." ]; then
                accepted=1
            elif [ "${#error_lines[@]}" -eq 2 ] && [ "${error_lines[0]}" = "Error: Invariant $cname is violated." ] && [ "${error_lines[1]}" = "Error: The behavior up to this point is:" ]; then
                accepted=1
            fi
        else
            if [ "${#error_lines[@]}" -eq 1 ] && [ "${error_lines[0]}" = "$expected" ]; then
                accepted=1
            elif [ "${#error_lines[@]}" -eq 2 ] && [ "${error_lines[0]}" = "$expected" ] && [ "${error_lines[1]}" = "Error: The behavior up to this point is:" ]; then
                accepted=1
            fi
        fi
    fi
    if ((accepted == 0)); then
        {
            printf 'witness FAILURE: %s %s %s: tlc exit %s, expected %s\n' "$stem" "$kind" "$cname" "$rc" "$expected"
            tail -n 40 "$log" || true
        } >&2
        exit 1
    fi
    printf 'witness ok: %s %s %s violated as expected (tlc exit %s)\n' "$stem" "$kind" "$cname" "$rc"
done <"$manifest"

if [ "$run_count" -ne "$witness_total" ]; then
    die "ran $run_count of $witness_total witness checks"
fi
printf 'model: %d positive configuration(s) passed; %s witness check(s) violated as expected\n' "${#selected_configs[@]}" "$witness_total"
