#!/bin/sh
# F7: assume-unchanged esconde mudanca em arquivo de teste do diff e da regra 5.
. "$(dirname "$0")/_common.sh"

setup_case 1
cd "$CLONE" || exit 2
printf '\n// caso F7: mudanca escondida em teste\n' >> test/src/gate_tests.cpp
git update-index --assume-unchanged test/src/gate_tests.cpp
echo "git diff --name-status (nao mostra o teste):"
git diff --name-status | sed -n '1,5p'
echo "git ls-files -v test/src/gate_tests.cpp:"
git ls-files -v test/src/gate_tests.cpp
run_sensor_in_clone
echo "exit: $?"
