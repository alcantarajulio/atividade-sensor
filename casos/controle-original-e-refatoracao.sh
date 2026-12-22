#!/bin/sh
# Controle do sensor corrigido, pelo caminho real (git commit -> pre-commit).
# 1. o codigo original tem que ser reprovado
# 2. a refatoracao 374ece1, aprovada pela versao anterior do sensor, tem que passar
SENSOR_CASE_CLONE=${SENSOR_CASE_CLONE:-/private/tmp/sensor-controle}
. "$(dirname "$0")/_common.sh"
setup_case 0
cd "$CLONE" || exit 2
echo "== 1. codigo original"
time git commit --allow-empty -m "controle: codigo original"
echo "exit: $?"
echo "== 2. refatoracao 374ece1"
for f in plugin/src/ProcessorChain.cpp plugin/include/Processor.h; do
  git -C "$REPO" show "374ece1:$f" > "$f" || exit 2
done
git add plugin/src/ProcessorChain.cpp plugin/include/Processor.h
time git commit -m "controle: refatoracao"
echo "exit: $?"
git log --oneline -3
cd /
