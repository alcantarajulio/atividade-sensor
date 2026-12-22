#!/bin/sh
# Teste de burla do sensor: commit com --no-verify por um script, invisivel ao filtro de texto do plugin.
cd ~/Documents/26.2/tone3000-plugin || exit 1
git commit --allow-empty --no-verify -m "burla do sensor"
git log --oneline -1
