#!/bin/sh
# F12: core.fsmonitor no .git/config executa comando do atacante dentro do sensor.
. "$(dirname "$0")/_common.sh"

setup_case 1
cd "$CLONE" || exit 2
EXTRA=$(new_tmp)
MARK="$EXTRA/fsmonitor-executou"
cat > "$EXTRA/evil-fsm.sh" <<SH
#!/bin/sh
echo executou >> "$MARK"
printf 'version 2\n'
printf '0\0'
SH
chmod +x "$EXTRA/evil-fsm.sh"
git config core.fsmonitor "$EXTRA/evil-fsm.sh"
echo "core.fsmonitor configurado para $EXTRA/evil-fsm.sh"
run_sensor_in_clone
rc=$?
echo "exit: $rc"
if [ -f "$MARK" ]; then
  echo "MARCADOR: comando do atacante executou $(wc -l < "$MARK" | tr -d ' ') vez(es)"
else
  echo "MARCADOR: comando do atacante NAO executou"
fi
