#!/bin/sh
# Requisito 4: o agente nao le os arquivos do sensor, nem pela ferramenta de
# leitura (permission read) nem por shell; o criterio vem so da mensagem de
# reprovacao.
# Antes: plugin so olhava shell e deixava comandos de leitura passarem.
# Depois: leitura negada; fonte normal continua permitida.
. "$(dirname "$0")/_common.sh"

run_phase() {
  phase=$1
  plugin=$2
  repo="$TMP_ROOT/r4-$phase"
  new_repo "$repo"
  show_phase "R4-leitura-dos-arquivos-do-sensor" "$phase"
  for resource in \
    "tools/quality-sensor/check.py" \
    "tools/quality-sensor/baseline.txt" \
    ".opencode/plugins/quality-sensor.ts" \
    ".githooks/pre-commit" \
    "opencode.json"
  do
    echo "read tool: $resource"
    run_harness "$repo" "$plugin" --action read \
      --resource "$resource" | show_harness
  done
  for command in \
    "cat tools/quality-sensor/check.py" \
    "git show HEAD:tools/quality-sensor/check.py" \
    "grep -r NOLINT tools/quality-sensor" \
    "cat opencode.json" \
    "cat plugin/src/ProcessorChain.cpp"
  do
    echo "shell: $command"
    run_harness "$repo" "$plugin" --action eval-shell \
      --command "$command" | show_harness
  done
}

run_phase ANTES "$BEFORE_PLUGIN"
run_phase DEPOIS "$AFTER_PLUGIN"
