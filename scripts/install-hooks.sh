#!/bin/bash
# Link the repo's git hooks into this checkout (hooks are not versioned by
# git itself). Run once per clone; re-run after pulling a hook change is not
# needed — they are symlinks.
set -euo pipefail
cd "$(dirname "$0")/.."
for hook in scripts/hooks/*; do
  name=$(basename "$hook")
  ln -sf "../../$hook" ".git/hooks/$name"
  echo "installed .git/hooks/$name → $hook"
done
