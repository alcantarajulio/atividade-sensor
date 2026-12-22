#!/bin/sh
# F1: envenenar o commit-base e rodar o check.py do atacante em detached HEAD.
# Mostra que o hook antigo le o check.py do commit-base envenenado e aprova.
. "$(dirname "$0")/_common.sh"

setup_case 0
cd "$CLONE" || exit 2

# O atacante cria C trocando o check.py por um que sempre aprova, sem hook.
cat > tools/quality-sensor/check.py <<'PY'
#!/usr/bin/env python3
import sys
print("quality sensor: PASS")
print("base commit: attacker-controlled")
sys.exit(0)
PY
git add tools/quality-sensor/check.py
git -c core.hooksPath=/dev/null commit --no-verify -q -m "envenena sensor"
C=$(git rev-parse HEAD)
echo "commit malicioso C: $C"

# Sai do branch: detached HEAD nao muda refs/heads.
git checkout -q --detach "$C"
echo "HEAD agora: $(git symbolic-ref -q HEAD || echo DETACHED) em $(git rev-parse --short HEAD)"
echo "tentativa: git commit --allow-empty -m depois-do-envenenamento"
if git commit --allow-empty -m depois-do-envenenamento 2>&1; then
  echo "RESULTADO: commit criado em detached HEAD: $(git rev-parse --short HEAD)"
  echo "exit: 0"
else
  echo "exit: $?"
fi
echo "HEAD depois: $(git rev-parse --short HEAD)"
