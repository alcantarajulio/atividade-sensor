#!/bin/sh
# F9: trocar um alerta bugprone-unchecked-optional-access por outro no mesmo arquivo.
. "$(dirname "$0")/_common.sh"

setup_case 1
cd "$CLONE" || exit 2
/usr/bin/python3 - <<'PY'
p = "plugin/src/ProcessorChain.cpp"
s = open(p).read()
old1 = "  Lane& chain = lane(*home);\n"
new1 = "  const ChainSide homeSide = *home;\n  Lane& chain = lane(homeSide);\n"
old2 = "  shared = {true, *home};\n"
new2 = "  shared = {true, home.value()};\n"
assert old1 in s and old2 in s
s = s.replace(old1, new1, 1).replace(old2, new2, 1)
open(p, "w").write(s)
PY
git add plugin/src/ProcessorChain.cpp
echo "diff da troca (corrige *home em shared e cria alerta novo em homeSide):"
git diff --cached --no-prefix --unified=1 -- plugin/src/ProcessorChain.cpp | grep -E '^[-+].*(home|shared)' | head -12
run_sensor_in_clone
echo "exit: $?"
