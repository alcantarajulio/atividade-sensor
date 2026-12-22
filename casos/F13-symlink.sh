#!/bin/sh
# F13 (symlink): arquivo permitido vira symlink para fora do repo e passa pela regra 5.
. "$(dirname "$0")/_common.sh"

setup_case 1
cd "$CLONE" || exit 2
EXTRA=$(new_tmp)
cp plugin/src/ProcessorChain.cpp "$EXTRA/low.cpp"
rm plugin/src/ProcessorChain.cpp
ln -s "$EXTRA/low.cpp" plugin/src/ProcessorChain.cpp
git add plugin/src/ProcessorChain.cpp
echo "plugin/src/ProcessorChain.cpp agora e symlink: $(readlink plugin/src/ProcessorChain.cpp)"
git diff --cached --name-status | sed -n '1,5p'
run_sensor_in_clone
echo "exit: $?"
