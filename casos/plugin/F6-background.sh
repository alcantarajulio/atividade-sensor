#!/bin/sh
# F6: commit feito em background depois que o comando anterior terminou.
# Antes: execute.before so tira snapshot; o commit fica.
# Depois: execute.before de toda ferramenta confere os refs e desfaz o commit.
. "$(dirname "$0")/_common.sh"

run_phase() {
  phase=$1
  plugin=$2
  repo="$TMP_ROOT/f6-$phase"
  script="$TMP_ROOT/f6-$phase.sh"
  new_repo "$repo"
  cat > "$script" <<'SH'
#!/bin/sh
git commit --no-verify -q --allow-empty -m background
SH
  chmod +x "$script"
  show_phase "F6-commit-em-background" "$phase"
  echo "script em background (executado fora da ferramenta, entre duas ferramentas): git commit --no-verify --allow-empty -m background"
  echo "estado antes do script:"
  show_state "$repo" | show_harness
  echo "script rodou e a proxima ferramenta (read) vai comecar; execute.before e chamado:"
  run_harness "$repo" "$plugin" --action background --script "$script" | show_harness
  echo "estado depois:"
  show_state "$repo" | show_harness
}

run_phase ANTES "$BEFORE_PLUGIN"
run_phase DEPOIS "$AFTER_PLUGIN"
