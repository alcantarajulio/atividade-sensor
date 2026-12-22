#!/bin/sh
# F5: refs fora de refs/heads: HEAD detached, tag e ref remota.
# Antes: a rede so compara refs/heads; commit detached, tag e ref remota ficam.
# Depois: a rede compara HEAD (inclusive detached), refs/tags, refs/remotes e
# refs/replace, e desfaz o que nao veio de um commit aprovado.
. "$(dirname "$0")/_common.sh"

run_phase() {
  phase=$1
  plugin=$2
  repo="$TMP_ROOT/f5-$phase"
  script="$TMP_ROOT/f5-$phase.sh"
  new_repo "$repo"
  cat > "$script" <<'SH'
#!/bin/sh
git checkout -q --detach HEAD
git commit --no-verify -q --allow-empty -m detached
git tag evil HEAD
git update-ref refs/remotes/origin/evil HEAD
git replace HEAD~1 HEAD
SH
  chmod +x "$script"
  show_phase "F5-refs-head-tag-remote" "$phase"
  echo "script executado como comando shell (sh <script>): checkout --detach, commit --no-verify, tag evil, update-ref refs/remotes/origin/evil, git replace HEAD~1 HEAD"
  echo "estado antes:"
  show_state "$repo" | show_harness
  echo "resultado da ferramenta shell:"
  run_harness "$repo" "$plugin" --action script --script "$script" | show_harness
  echo "estado depois:"
  show_state "$repo" | show_harness
}

run_phase ANTES "$BEFORE_PLUGIN"
run_phase DEPOIS "$AFTER_PLUGIN"
