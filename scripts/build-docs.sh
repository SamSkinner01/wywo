#!/bin/zsh
# Regenerates the developer docs' API reference (docs/site/dev/api.js) from Core's public declarations and
# their doc comments. Run it after changing Core's public API, and commit the result.
set -euo pipefail
cd "$(dirname "$0")/.."
(cd Core && swift package dump-symbol-graph --minimum-access-level public >/dev/null)
python3 -I scripts/docs-api.py Core/.build/out/symbolgraph/Core.symbols.json docs/site/dev/api.js
