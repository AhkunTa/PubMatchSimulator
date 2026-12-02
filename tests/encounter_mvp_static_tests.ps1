# Compatibility entry point: the old text-only checks are replaced by engine tests.
param([string]$GodotPath = $env:GODOT_PATH)
$ErrorActionPreference = "Stop"
$runner = Join-Path $PSScriptRoot "run_tests.py"
if ($GodotPath) {
    python $runner --godot $GodotPath
} else {
    python $runner
}
if ($LASTEXITCODE -ne 0) { throw "MVP Godot integration tests failed" }
