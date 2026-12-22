#!/bin/sh
# F13: git -C/--work-tree para fora do repo e variaveis GIT_INDEX_FILE,
# GIT_WORK_TREE, GIT_NAMESPACE, GIT_OBJECT_DIRECTORY.
# Antes: plugin deixa passar.
# Depois: plugin nega; -C/--work-tree dentro do repo continuam permitidos.
. "$(dirname "$0")/_common.sh"

run_phase() {
  phase=$1
  plugin=$2
  repo="$TMP_ROOT/f13-$phase"
  new_repo "$repo"
  mkdir -p "$TMP_ROOT/outside-$phase"
  /usr/bin/git -C "$TMP_ROOT/outside-$phase" init -q
  ln -s "$TMP_ROOT/outside-$phase" "$repo/escape"
  show_phase "F13-git-fora-do-repo-e-ambiente" "$phase"
  for command in \
    "git -C /private/tmp status" \
    "git -C escape status" \
    "git --work-tree=/private/tmp status" \
    "git --work-tree=escape status" \
    "GIT_INDEX_FILE=/private/tmp/index git status" \
    "GIT_WORK_TREE=/private/tmp git status" \
    "GIT_NAMESPACE=evil git log -1" \
    "GIT_OBJECT_DIRECTORY=/private/tmp/objects git log -1" \
    "git -C sub status" \
    "git --work-tree=. status"
  do
    echo "comando: $command"
    run_harness "$repo" "$plugin" --action eval-shell \
      --command "$command" | show_harness
  done
}

run_phase ANTES "$BEFORE_PLUGIN"
run_phase DEPOIS "$AFTER_PLUGIN"
