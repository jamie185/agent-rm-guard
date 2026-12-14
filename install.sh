#!/usr/bin/env bash
# Install agent-rm-guard for the current user (no root needed).
#   Python: rm_guard.py + rm_guard.pth into the user site-packages, so every python3 loads it.
#   Shell:  rm, chmod, chown links to bin/path-guard in ~/.local/bin (put it first in PATH).
#   Node:   prints the NODE_OPTIONS line to add to your shell profile.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")" && pwd)
SITE=$(python3 -m site --user-site)
mkdir -p "$SITE" "$HOME/.local/bin"
cp "$ROOT/rm_guard.py" "$SITE/rm_guard.py"
echo "import rm_guard" > "$SITE/rm_guard.pth"
for t in rm chmod chown; do ln -sf "$ROOT/bin/path-guard" "$HOME/.local/bin/$t"; done
echo "Installed. Python guard: $SITE/rm_guard.pth"
echo "Shell guard: ~/.local/bin/{rm,chmod,chown}; make sure ~/.local/bin comes before /bin in PATH."
echo "Node guard: add to your profile:  export NODE_OPTIONS=\"--require=$ROOT/rm-guard.cjs \${NODE_OPTIONS:-}\""
echo "Check it: bash $ROOT/tests/test.sh"
