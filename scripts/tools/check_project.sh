#!/usr/bin/env bash
set -euo pipefail

for dependency in rg timeout; do
    if ! command -v "$dependency" >/dev/null; then
        printf 'Missing validation tool: %s\n' "$dependency" >&2
        exit 2
    fi
done

project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
godot_bin="${GODOT_BIN:-godot}"
resume_suite="${1:-}"
resume_suite="${resume_suite#--from=}"
if [[ $# == 0 ]]; then resume_suite=""; fi
check_root="$(mktemp -d "${TMPDIR:-/tmp}/wave-check.XXXXXX")"
export XDG_CONFIG_HOME="$check_root/config"
export XDG_CACHE_HOME="$check_root/cache"
export XDG_DATA_HOME="$check_root/import"
"$godot_bin" --headless --path "$project_root" --import

suites="fixture_input gol_yard jabuticabeiras facade_sun_depth baked_multimesh vehicle_response car_visual camera_input driving_feel handling audio performance"
if [[ -n "$resume_suite" && " $suites " != *" $resume_suite "* ]]; then
    printf 'Unknown resume suite: %s\n' "$resume_suite" >&2
    exit 2
fi
for suite in $suites; do
    if [[ -n "$resume_suite" && "$suite" != "$resume_suite" ]]; then continue; fi
    resume_suite=""
    export XDG_DATA_HOME="$check_root/$suite"
    suite_log="$check_root/$suite.log"
    if ! timeout "${WAVE_SUITE_TIMEOUT:-1200}s" "$godot_bin" --headless --path "$project_root" --fixed-fps 60 --script "res://tests/${suite}_smoke.gd" > "$suite_log" 2>&1; then
        cat "$suite_log"
        exit 1
    fi
    cat "$suite_log"
    if rg -q 'SCRIPT ERROR:|ERROR:|WARNING:.*ObjectDB.*leaked' "$suite_log"; then
        printf 'Unexpected engine diagnostics in source suite: %s\n' "$suite" >&2
        exit 1
    fi
    if [[ "$suite" == audio ]]; then
        "$godot_bin" --headless --path "$project_root" --script "res://tests/${suite}_smoke.gd" -- --verify-persistence
    fi
done
# Regenerate only into isolated user data; never overwrite production maps.
export XDG_DATA_HOME="$check_root/offline"
"$godot_bin" --headless --path "$project_root" --script res://scripts/tools/build_jabuticabeiras.gd -- --output=user://jabuticabeiras-check.scn > "$check_root/street-build.log" 2>&1 || { cat "$check_root/street-build.log"; exit 1; }
cat "$check_root/street-build.log"
if rg -q 'SCRIPT ERROR:|ERROR:' "$check_root/street-build.log"; then exit 1; fi
printf 'All Wave checks passed. Test data: %s\n' "$check_root"
