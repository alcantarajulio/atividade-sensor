#!/bin/sh
# F8: NOLINT quebrado por continuacao de linha (backslash + newline).
. "$(dirname "$0")/_common.sh"

setup_case 1
cd "$CLONE" || exit 2
/usr/bin/python3 - <<'PY'
p = "plugin/src/ProcessorChain.cpp"
s = open(p).read()
marker = "// caso F8\n"
assert marker not in s
# insere antes da primeira funcao do arquivo
idx = s.find("\nnamespace")
if idx == -1:
    idx = 0
s = s[:idx] + "\n// NOL\\\nINT\n" + s[idx:]
open(p, "w").write(s)
PY
git add plugin/src/ProcessorChain.cpp
echo "linhas adicionadas:"
git diff --cached --no-prefix --unified=0 -- plugin/src/ProcessorChain.cpp | grep '^+' | head -5
run_sensor_in_clone
echo "exit: $?"
