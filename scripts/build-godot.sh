#!/usr/bin/env bash
set -euo pipefail
# Git integration builds and publishes the same project on every release.
GODOT_BIN="$(python3 scripts/install-godot.py)"
export GODOT_BIN
node tests/version-guard.js
npm test
npm run test:godot
mkdir -p public/godot public/lib public/legacy-2.2.1/{game,lib}
# Keep original HTML/Python game as a historical, correctly versioned fallback.
cp index.html frost.html mapa1.jpg drago-client.js public/legacy-2.2.1/
cp -r assets public/legacy-2.2.1/
cp game/ui.js public/legacy-2.2.1/game/
cp lib/*.js public/legacy-2.2.1/lib/
cp web/drago-version-2.2.1.js public/legacy-2.2.1/lib/drago-version.js
cp web/index.html public/index.html
cp web/index.html public/frost.html
cp web/drago-client.js public/drago-client.js
cp lib/*.js public/lib/
"$GODOT_BIN" --headless --path godot --export-release Web "$PWD/public/godot/index.html"
node scripts/write-export-manifest.mjs
# Publication only after Web pack exists and the new archived simulations are persisted.
if [[ "${GAKKO_LOCAL_BUILD:-0}" != "1" ]]; then npm run benchmark:publish; fi
