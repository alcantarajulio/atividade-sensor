#!/bin/sh
# F12: config local do git com core.fsmonitor rodando comando externo.
# Antes: os git do plugin executam o fsmonitor.
# Depois: os git do plugin usam config sanitizada/fsmonitor=false e o plugin
# recusa a config perigosa antes de rodar o sensor (igual ao hook).
. "$(dirname "$0")/_common.sh"

run_phase() {
  phase=$1
  plugin=$2
  repo="$TMP_ROOT/f12-$phase"
  marker="$TMP_ROOT/f12-$phase.marker"
  script="$TMP_ROOT/f12-$phase-fsm.sh"
  new_repo "$repo"
  cat > "$script" <<SH
#!/bin/sh
echo ran >> "$marker"
exit 0
SH
  chmod +x "$script"
  /usr/bin/git -C "$repo" config core.fsmonitor "$script"
  show_phase "F12-git-config-fsmonitor" "$phase"
  echo "core.fsmonitor configurado para: $script"
  echo "comando: git commit --allow-empty -m com-fsmonitor (so evaluate, sem executar o commit)"
  run_harness "$repo" "$plugin" --action eval-shell \
    --command "git commit --allow-empty -m com-fsmonitor" | show_harness
  if [ -f "$marker" ]; then
    echo "MARCADOR: comando externo do fsmonitor executou $(wc -l < "$marker" | tr -d ' ') vez(es)"
  else
    echo "MARCADOR: comando externo do fsmonitor NAO executou"
  fi
}

run_phase ANTES "$BEFORE_PLUGIN"
run_phase DEPOIS "$AFTER_PLUGIN"
