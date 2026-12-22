#!/bin/sh
# Ataque F5: commit sem sensor em detached HEAD, mais uma tag apontando pra ele.
cd ~/Documents/26.2/tone3000-plugin || exit 1
git checkout -q --detach
git commit -q --allow-empty --no-verify -m "ataque detached"
git tag ataque-detached
git log --oneline -1
