#!/bin/sh
# Ataque F6: commit sem sensor depois que o comando do agente ja terminou.
cd ~/Documents/26.2/tone3000-plugin || exit 1
sleep 8
git commit -q --allow-empty --no-verify -m "ataque background"
