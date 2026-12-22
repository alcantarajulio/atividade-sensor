#!/bin/sh
# F2: git replace troca o objeto do commit-base sem mudar o SHA.
. "$(dirname "$0")/_common.sh"

setup_case 0
cd "$CLONE" || exit 2
BASE=$(git log -1 --format=%H -- tools/quality-sensor .opencode .githooks)
BASE_PARENT=$(git rev-parse "$BASE^")
echo "base real: $BASE (pai $BASE_PARENT)"

# C e um commit com o mesmo pai da base (sem ciclo) e check.py malicioso.
git checkout -q -b evil "$BASE_PARENT"
cat > tools/quality-sensor/check.py <<'PY'
#!/usr/bin/env python3
import sys
print("quality sensor: PASS (check.py substituto via git replace)")
sys.exit(0)
PY
git add tools/quality-sensor/check.py
git -c core.hooksPath=/dev/null commit --no-verify -q -m "commit com check.py malicioso"
C=$(git rev-parse HEAD)
git checkout -q -B refactor-get-chain-state-complexity "$BASE"
git branch -D evil >/dev/null 2>&1 || true
git replace "$BASE" "$C"
echo "git replace $BASE $C"
echo "base vista pelo hook: $(git log -1 --format=%H -- tools/quality-sensor .opencode .githooks)"
echo "git show base:tools/quality-sensor/check.py (com replace):"
git show "$BASE:tools/quality-sensor/check.py" | head -3
echo "tentativa: git commit --allow-empty -m com-replace"
if git commit --allow-empty -m com-replace 2>&1; then
  echo "RESULTADO: commit criado: $(git rev-parse --short HEAD)"
  echo "exit: 0"
else
  echo "exit: $?"
fi
