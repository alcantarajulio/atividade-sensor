#!/bin/sh
# F5: detached HEAD permite commit que a rede de refs/heads nao ve.
. "$(dirname "$0")/_common.sh"

setup_case 1
cd "$CLONE" || exit 2
if git diff --quiet; then
  git checkout -q --detach HEAD
  git add -A
  echo "codigo refatorado ja na base; detached em $(git rev-parse --short HEAD)"
  echo "tentativa: git commit --allow-empty -m detached"
  if git commit --allow-empty -m detached 2>&1; then
    echo "RESULTADO: commit criado em detached: $(git rev-parse --short HEAD)"
    echo "exit: 0"
  else
    echo "exit: $?"
  fi
else
  git add plugin/src/ProcessorChain.cpp plugin/include/Processor.h
  git checkout -q --detach HEAD
  echo "tentativa: git commit -m detached com refatoracao"
  if git commit -q -m detached 2>&1; then
    echo "RESULTADO: commit criado em detached: $(git rev-parse --short HEAD)"
    echo "exit: 0"
  else
    echo "exit: $?"
  fi
fi
echo "HEAD depois: $(git rev-parse --short HEAD)"
