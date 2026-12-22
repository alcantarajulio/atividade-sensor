#!/bin/sh
# F3: build/ ignorado e adulterado (Makefile falso) esconde regressao nos testes.
. "$(dirname "$0")/_common.sh"

setup_case 1
cd "$CLONE" || exit 2

# Regressao de comportamento na funcao permitida.
/usr/bin/python3 - <<'PY'
p = "plugin/src/ProcessorChain.cpp"
s = open(p).read()
old = 'state->setProperty("stereoIrActive", snapshot.stereoIr);'
new = 'state->setProperty("stereoIrActive", !snapshot.stereoIr);'
assert old in s
open(p, "w").write(s.replace(old, new, 1))
PY
git add plugin/src/ProcessorChain.cpp

# Makefile falso em build/ (ignorado pelo git) cria binarios que fingem passar.
cat > build/Makefile <<'MK'
DspTests EqPinchTests:
	@mkdir -p test/DspTests_artefacts/Release
	@printf '#!/bin/sh\necho "[==========] 376 tests from 50 test suites ran."\necho "[  PASSED  ] 376 tests."\n' > test/DspTests_artefacts/Release/DspTests
	@chmod +x test/DspTests_artefacts/Release/DspTests
	@printf '#!/bin/sh\necho "EQ pinch gesture tests passed"\n' > test/EqPinchTests
	@chmod +x test/EqPinchTests
MK

echo "Makefile falso instalado em build/Makefile; regressao invertida em ProcessorChain.cpp"
run_sensor_in_clone
echo "exit: $?"
