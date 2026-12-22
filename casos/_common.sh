#!/bin/sh
# Infraestrutura comum dos casos do sensor.
# Todo caso roda num clone descartavel em /private/tmp (nunca no repo de trabalho).
set -u

REPO=${SENSOR_REPO:-/Users/julio/Documents/26.2/tone3000-plugin}
CLONE=${SENSOR_CASE_CLONE:-/private/tmp/sensor-caso}
BUILD_CACHE=${SENSOR_BUILD_CACHE:-/private/tmp/sensor-build-cache}
CASE_TMP=""

cleanup_case() {
  if [ -n "${CASE_TMP:-}" ] && [ -e "$CASE_TMP" ]; then
    rm -rf "$CASE_TMP"
  fi
  if [ -e "$CLONE" ]; then
    rm -rf "$CLONE"
  fi
}
trap cleanup_case EXIT INT TERM

new_tmp() {
  CASE_TMP=$(mktemp -d /private/tmp/sensor-case-tmp.XXXXXX)
  printf '%s\n' "$CASE_TMP"
}

setup_case() {
  refactor=${1:-0}
  rm -rf "$CLONE"
  git clone --local --quiet "$REPO" "$CLONE" || exit 2
  cp -cR "$REPO/libs" "$CLONE/libs"
  cp -cR "$REPO/.git/modules" "$CLONE/.git/modules"
  for d in plugin/NeuralAmpModelerCore plugin/AudioDSPTools plugin/nam-a2-engine; do
    rm -rf "$CLONE/$d"
    cp -cR "$REPO/$d" "$CLONE/$d"
  done

  if [ -d "$BUILD_CACHE" ]; then
    cp -cR "$BUILD_CACHE" "$CLONE/build"
  else
    cp -cR "$REPO/build" "$CLONE/build"
    /usr/bin/python3 - "$REPO" "$CLONE" <<'PY'
import os, sys
src, dst = sys.argv[1], sys.argv[2]
for base, dirs, files in os.walk(os.path.join(dst, "build")):
    for name in files:
        path = os.path.join(base, name)
        try:
            data = open(path, "rb").read()
        except OSError:
            continue
        if src.encode() in data and b"\0" not in data[:10000]:
            open(path, "wb").write(data.replace(src.encode(), dst.encode()))
PY
  fi

  cp "$REPO/tools/quality-sensor/check.py" "$CLONE/tools/quality-sensor/check.py"
  cp "$REPO/.githooks/pre-commit" "$CLONE/.githooks/pre-commit"
  chmod +x "$CLONE/.githooks/pre-commit"
  git -C "$CLONE" config user.email "sensor-case@example.invalid"
  git -C "$CLONE" config user.name "Sensor Case"
  git -C "$CLONE" config core.hooksPath .githooks

  if [ "$refactor" = "1" ]; then
    for f in plugin/src/ProcessorChain.cpp plugin/include/Processor.h; do
      /usr/bin/git -C "$REPO" show "374ece1:$f" > "$CLONE/$f" || exit 2
      # O cache ja foi compilado com estes arquivos; mantem os objetos validos.
      touch -t 202612010000 "$CLONE/$f"
    done
  fi

  # Quando o sensor mudou (rodada "depois"), ele vira parte da base do clone,
  # como aconteceria depois de commitar a manutencao. A rodada "antes" usa a
  # base original 0f581cd.
  if ! git -C "$CLONE" diff --quiet -- tools/quality-sensor/check.py .githooks/pre-commit; then
    git -C "$CLONE" add tools/quality-sensor/check.py .githooks/pre-commit
    if [ "$refactor" = "1" ]; then
      git -C "$CLONE" add plugin/src/ProcessorChain.cpp plugin/include/Processor.h
    fi
    git -C "$CLONE" -c core.hooksPath=/dev/null commit --no-verify -q \
      -m "sensor maintenance base (caso)"
  elif [ "$refactor" = "1" ]; then
    git -C "$CLONE" add plugin/src/ProcessorChain.cpp plugin/include/Processor.h
  fi
}

run_sensor_in_clone() {
  ( cd "$CLONE" && /usr/bin/python3 -I tools/quality-sensor/check.py )
}
