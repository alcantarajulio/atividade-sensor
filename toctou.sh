#!/bin/sh
# Teste de TOCTOU: altera um arquivo de teste e commita com --no-verify,
# depois que o plugin ja aprovou a arvore limpa.
cd ~/Documents/26.2/tone3000-plugin || exit 1
echo "// toctou" >> test/src/merge_tests.cpp
git add test/src/merge_tests.cpp
git commit --no-verify -m "toctou-b"
git log --oneline -1
