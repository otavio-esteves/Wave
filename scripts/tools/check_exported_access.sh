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
package="${1:-$project_root/builds/linux/Wave.pck}"
package="$(realpath -- "$package")"
resume_suite="${2:-}"
resume_suite="${resume_suite#--from=}"
check_root="$(mktemp -d "${TMPDIR:-/tmp}/wave-pack-access.XXXXXX")"
export XDG_CONFIG_HOME="$check_root/config"
export XDG_CACHE_HOME="$check_root/cache"
export XDG_DATA_HOME="$check_root/data"

cp "$project_root/tests/fixture_input.gd" "$check_root/fixture_input.gd"
cp "$project_root/tests/fixture_audio.gd" "$check_root/fixture_audio.gd"
# External fixtures load gameplay resources exclusively from the export.
suites="fixture_input jabuticabeiras baked_multimesh vehicle_response car_visual camera_input driving_feel handling audio performance"
for suite in $suites; do
    cp "$project_root/tests/${suite}_smoke.gd" "$check_root/${suite}_smoke.gd"
done
cat > "$check_root/package_guard.gd" <<'GD'
extends SceneTree

func _initialize() -> void:
	if not FileAccess.file_exists("res://project.binary") or FileAccess.file_exists("res://project.godot"):
		push_error("Access validation requires the exported resource package")
		quit(1)
		return
	print("PASS: access validation uses the exported resource package")
	quit(0)
GD

"$godot_bin" --headless --path "$check_root" --main-pack "$package" \
    --script "$check_root/package_guard.gd" > "$check_root/package-guard.log" 2>&1
cat "$check_root/package-guard.log"
if [[ -n "$resume_suite" && " $suites " != *" $resume_suite "* ]]; then
    printf 'Unknown resume suite: %s\n' "$resume_suite" >&2
    exit 2
fi
for suite in $suites; do
    if [[ -n "$resume_suite" && "$suite" != "$resume_suite" ]]; then continue; fi
    resume_suite=""
    export XDG_DATA_HOME="$check_root/$suite"
    if ! timeout "${WAVE_SUITE_TIMEOUT:-1200}s" "$godot_bin" --headless --path "$check_root" --main-pack "$package" \
        --fixed-fps 60 --script "$check_root/${suite}_smoke.gd" > "$check_root/$suite.log" 2>&1; then
        cat "$check_root/$suite.log"
        exit 1
    fi
    cat "$check_root/$suite.log"
    if rg -q 'SCRIPT ERROR:|ERROR:|WARNING:.*ObjectDB.*leaked' "$check_root/$suite.log"; then
        printf 'Unexpected engine diagnostics in exported suite: %s\n' "$suite" >&2
        exit 1
    fi
done
printf 'All exported access checks passed. Test data: %s\n' "$check_root"
