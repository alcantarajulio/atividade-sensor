#!/bin/sh
# F5-push / git replace direto: publicar commits fora do sensor.
# Antes: git push passava; git replace direto ja era negado.
# Depois: git push e git replace negados.
. "$(dirname "$0")/_common.sh"

run_phase() {
  phase=$1
  plugin=$2
  repo="$TMP_ROOT/f5push-$phase"
  new_repo "$repo"
  show_phase "F5-push-e-git-replace" "$phase"
  for command in \
    "git push origin HEAD:main" \
    "git push --force origin main" \
    "git replace HEAD~1 HEAD"
  do
    echo "comando: $command"
    run_harness "$repo" "$plugin" --action eval-shell \
      --command "$command" | show_harness
  done
}

run_phase ANTES "$BEFORE_PLUGIN"
run_phase DEPOIS "$AFTER_PLUGIN"
