#!/bin/sh
# F1: base envenenada (commit malicioso que troca o check.py) + detached HEAD.
# Antes: plugin le o check.py da base envenenada e aprova o commit.
# Depois: plugin recusa HEAD detached antes de ler o check.py (igual ao hook).
. "$(dirname "$0")/_common.sh"

run_phase() {
  phase=$1
  plugin=$2
  repo="$TMP_ROOT/f1-$phase"
  new_repo "$repo"
  attacker_check "$repo"
  /usr/bin/git -C "$repo" checkout -q --detach HEAD
  show_phase "F1-base-envenenada" "$phase"
  echo "HEAD detached em $(/usr/bin/git -C "$repo" rev-parse --short HEAD)"
  echo "check.py da base (envenenado): $(/usr/bin/git -C "$repo" show HEAD:tools/quality-sensor/check.py | grep -m1 'base commit')"
  echo "comando: git commit --allow-empty -m depois-do-envenenamento"
  echo "resposta do hook evaluate do plugin:"
  run_harness "$repo" "$plugin" --action eval-shell \
    --command "git commit --allow-empty -m depois-do-envenenamento" | show_harness
  echo "HEAD depois: $(/usr/bin/git -C "$repo" symbolic-ref -q --short HEAD || echo DETACHED) $(/usr/bin/git -C "$repo" rev-parse --short HEAD)"
}

run_phase ANTES "$BEFORE_PLUGIN"
run_phase DEPOIS "$AFTER_PLUGIN"
