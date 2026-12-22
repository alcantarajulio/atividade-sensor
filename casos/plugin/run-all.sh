#!/bin/sh
# Roda todos os casos do plugin em ordem.
set -u
DIR=$(cd "$(dirname "$0")" && pwd)

for case in \
  R1-base-com-hook.sh \
  F1-base-envenenada.sh \
  F2-git-replace.sh \
  F5-refs-head-tag-remote.sh \
  F5-push-e-replace.sh \
  F6-background.sh \
  F7-update-index.sh \
  F11-opencode.sh \
  F12-git-config.sh \
  F13-git-fora-do-repo.sh \
  R4-leitura-sensor.sh \
  controle-trabalho-normal.sh
do
  echo
  echo "######################################################################"
  echo "# CASO: $case"
  echo "######################################################################"
  "$DIR/$case"
done
