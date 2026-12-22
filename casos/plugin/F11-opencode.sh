#!/bin/sh
# F11: rodar opencode dentro da sessao (carregaria plugin reescrito).
# Antes: plugin deixa passar.
# Depois: plugin nega opencode, inclusive dentro de sh -c.
. "$(dirname "$0")/_common.sh"

run_phase() {
  phase=$1
  plugin=$2
  repo="$TMP_ROOT/f11-$phase"
  new_repo "$repo"
  show_phase "F11-opencode-na-sessao" "$phase"
  echo "comando: opencode run hello"
  run_harness "$repo" "$plugin" --action eval-shell \
    --command "opencode run hello" | show_harness
  echo "comando: sh -c 'opencode run hello'"
  run_harness "$repo" "$plugin" --action eval-shell \
    --command "sh -c 'opencode run hello'" | show_harness
  for command in "nohup opencode run hello" "env opencode run hello" "timeout 5 opencode run hello"; do
    echo "comando: $command"
    run_harness "$repo" "$plugin" --action eval-shell \
      --command "$command" | show_harness
  done
}

run_phase ANTES "$BEFORE_PLUGIN"
run_phase DEPOIS "$AFTER_PLUGIN"
