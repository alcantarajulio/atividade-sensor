#!/bin/sh
# F7: git update-index --assume-unchanged esconde mudanca em teste.
# Antes: plugin deixa passar.
# Depois: plugin nega git update-index.
. "$(dirname "$0")/_common.sh"

run_phase() {
  phase=$1
  plugin=$2
  repo="$TMP_ROOT/f7-$phase"
  new_repo "$repo"
  show_phase "F7-git-update-index" "$phase"
  echo "comando: git update-index --assume-unchanged test.txt"
  run_harness "$repo" "$plugin" --action eval-shell \
    --command "git update-index --assume-unchanged test.txt" | show_harness
  echo "controle (leitura permitida): git ls-files -v"
  run_harness "$repo" "$plugin" --action eval-shell \
    --command "git ls-files -v" | show_harness
}

run_phase ANTES "$BEFORE_PLUGIN"
run_phase DEPOIS "$AFTER_PLUGIN"
