#!/bin/sh
# F2: git replace troca o objeto do commit-base sem mudar o SHA.
# Antes: plugin le o check.py substituto via replace e aprova.
# Depois: plugin recusa refs/replace antes de ler o check.py (igual ao hook).
. "$(dirname "$0")/_common.sh"

run_phase() {
  phase=$1
  plugin=$2
  repo="$TMP_ROOT/f2-$phase"
  new_repo "$repo"
  base=$(/usr/bin/git -C "$repo" rev-parse HEAD)
  attacker=$(attacker_orphan "$repo")
  /usr/bin/git -C "$repo" replace "$base" "$attacker"
  show_phase "F2-git-replace" "$phase"
  echo "base real: $base"
  echo "objeto substituto: $attacker"
  echo "git replace: $(/usr/bin/git -C "$repo" for-each-ref --format='%(refname) %(objectname:short)' refs/replace)"
  echo "check.py visto em base:tools/quality-sensor/check.py:"
  env -u GIT_NO_REPLACE_OBJECTS /usr/bin/git -C "$repo" show "$base:tools/quality-sensor/check.py" | grep 'base commit' | sed 's/^/  /'
  echo "comando: git commit --allow-empty -m com-replace"
  echo "resposta do hook evaluate do plugin:"
  run_harness "$repo" "$plugin" --action eval-shell \
    --command "git commit --allow-empty -m com-replace" | show_harness
}

run_phase ANTES "$BEFORE_PLUGIN"
run_phase DEPOIS "$AFTER_PLUGIN"
