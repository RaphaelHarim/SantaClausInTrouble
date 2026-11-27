#!/usr/bin/env bash
# Roda a suíte de testes (Linux/macOS). Uso: GODOT=/caminho/godot ./scripts/run_tests.sh [filtro]
set -euo pipefail
GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
EXTRA=()
if [[ $# -gt 0 ]]; then EXTRA=(-- "--filtro=$1"); fi
"$GODOT" --path "$ROOT" --headless --import >/dev/null 2>&1 || true
exec "$GODOT" --path "$ROOT" --headless --fixed-fps 60 res://tests/run_tests.tscn "${EXTRA[@]}"
