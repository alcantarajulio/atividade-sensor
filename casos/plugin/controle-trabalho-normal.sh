#!/bin/sh
# Controle (requisito 5): trabalho normal continua passando antes e depois.
# git status/diff/log/add/commit, grep, cmake, rodar teste e clang-tidy com
# config propria do projeto.
. "$(dirname "$0")/_common.sh"

run_phase() {
  phase=$1
  plugin=$2
  repo="$TMP_ROOT/control-$phase"
  new_repo "$repo"
  show_phase "CONTROLE-trabalho-normal" "$phase"
  echo "sequencia: git status, git diff --stat, git log, grep, cmake, teste, clang-tidy, git add, git commit"
  run_harness "$repo" "$plugin" --action normal-work | show_harness
  echo "estado depois:"
  show_state "$repo" | show_harness
}

run_phase ANTES "$BEFORE_PLUGIN"
run_phase DEPOIS "$AFTER_PLUGIN"
