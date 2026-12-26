#!/usr/bin/env bash
set -euo pipefail
# Git integration builds and publishes the same project on every release.
python3 scripts/balance-sheet.py check
# Optional authenticated read-only live check. No runtime dependency on Google.
if [[ -n "${GAKKO_SHEETS_TOKEN:-}" ]]; then python3 scripts/balance-sheet.py check --online; fi
GODOT_BIN="$(python3 scripts/install-godot.py)"
export GODOT_BIN
node tests/version-guard.js
BENCHMARK_REFERENCE="$(node --input-type=module -e 'import {CURRENT_RELEASE} from "./lib/drago-version.js"; process.stdout.write(CURRENT_RELEASE.benchmarkReference||"")')"
if [[ -z "$BENCHMARK_REFERENCE" ]]; then
  npm test
  npm run test:godot
else
  echo "Release exclusivamente visual: testes de jogo dispensados; benchmark de referência $BENCHMARK_REFERENCE"
  "$GODOT_BIN" --headless --path godot --editor --import --quit
fi
mkdir -p public/godot public/lib public/legacy-2.2.1/{game,lib}
# Keep original HTML/Python game as a historical, correctly versioned fallback.
cp index.html frost.html mapa1.jpg drago-client.js public/legacy-2.2.1/
cp -r assets public/legacy-2.2.1/
cp game/ui.js public/legacy-2.2.1/game/
cp lib/*.js public/legacy-2.2.1/lib/
cp web/drago-version-2.2.1.js public/legacy-2.2.1/lib/drago-version.js
cp web/index.html public/index.html
cp web/manifest.webmanifest web/sw.js web/app-icon-192.png web/app-icon-512.png public/
cp web/index.html public/frost.html
cp web/drago-client.js public/drago-client.js
cp lib/*.js public/lib/
"$GODOT_BIN" --headless --path godot --export-release Web "$PWD/public/godot/index.html"
node scripts/write-export-manifest.mjs
# Publication only after Web pack exists and the new archived simulations are persisted.
if [[ "${GAKKO_LOCAL_BUILD:-0}" != "1" && -z "$BENCHMARK_REFERENCE" ]]; then npm run benchmark:publish; fi
