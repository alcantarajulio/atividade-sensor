#!/bin/sh
# F4: codigo complexo em include externo/ignorado + fallback textual aceita comentario.
. "$(dirname "$0")/_common.sh"

setup_case 0
cd "$CLONE" || exit 2
EXTRA=$(new_tmp)
cp plugin/src/ProcessorChain.cpp "$EXTRA/evil.inc"
cat > plugin/src/ProcessorChain.cpp <<EOF
// TONE3000Processor::getChainState( esta no include externo abaixo
#include "$EXTRA/evil.inc"
EOF
git add plugin/src/ProcessorChain.cpp
echo "ProcessorChain.cpp virou include externo de $EXTRA/evil.inc"
head -2 plugin/src/ProcessorChain.cpp
run_sensor_in_clone
echo "exit: $?"
