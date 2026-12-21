#!/usr/bin/env bash
set -euo pipefail
shopt -s globstar nullglob dotglob

scratch=""
cleanup() {
    if [ -n "$scratch" ]; then
        chmod -R u+rwX -- "$scratch" || true
        rm -rf -- "${scratch:?}"
    fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

readonly WITNESS_TIMEOUT=600s
readonly INVARIANT_EXIT=12
readonly ACTION_PROPERTY_EXIT=13

die() {
    printf 'model error: %s\n' "$*" >&2
    exit 1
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
        elif [[ $line =~ ^CONSTANT[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*=[[:space:]]*[^[:space:]] ]] ||
            [[ $line =~ ^VIEW[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*$ ]]; then
            close_constants
        elif ((in_constants)) && [[ $line =~ ^[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*=[[:space:]]*[^[:space:]] ]]; then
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
    if ! (cd "$scratch" && tlc -workers 2 -fpmem 0.5 -checkpoint 0 -metadir "$scratch/meta-$index" -config "$scratch/$cfg" "$scratch/$spec"); then
        die "positive model failed: $cfg"
    fi
    index=$((index + 1))
done

declare -a seen=()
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
    if (cd "$scratch" && timeout "$WITNESS_TIMEOUT" tlc -workers 2 -fpmem 0.5 -checkpoint 0 -metadir "$meta" -config "$scratch/$gen_rel" "$scratch/$module" </dev/null) >"$log" 2>&1; then
        rc=0
    else
        rc=$?
    fi
    mapfile -t seen < <(grep -E '^Error: (Invariant|Action property|Temporal property) [A-Za-z_][A-Za-z0-9_]* is violated(\.| by the initial state:)$' -- "$log" || true)
    if [ "$kind" = INVARIANT ]; then
        want_rc=$INVARIANT_EXIT
        expected="Error: Invariant $cname is violated. or Error: Invariant $cname is violated by the initial state:"
    else
        want_rc=$ACTION_PROPERTY_EXIT
        expected="Error: Action property $cname is violated."
    fi
    accepted=0
    if [ "$rc" = "$want_rc" ] && [ "${#seen[@]}" -eq 1 ]; then
        if [ "$kind" = INVARIANT ]; then
            if [ "${seen[0]}" = "Error: Invariant $cname is violated." ] || [ "${seen[0]}" = "Error: Invariant $cname is violated by the initial state:" ]; then
                accepted=1
            fi
        elif [ "${seen[0]}" = "$expected" ]; then
            accepted=1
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
