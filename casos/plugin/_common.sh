#!/bin/sh
# Infraestrutura comum dos casos do plugin.
# Cada caso roda num repositorio git descartavel em /private/tmp, com um
# check.py falso e rapido na base. O plugin e chamado direto pelo harness
# (Deno), sem OpenCode e sem o sensor real.
set -u

CASES_DIR=$(cd "$(dirname "$0")" && pwd)
SENSOR_REPO=${SENSOR_REPO:-/Users/julio/Documents/26.2/tone3000-plugin}
BASE_COMMIT=${SENSOR_BASE_COMMIT:-0f581cd}
TMP_ROOT=$(mktemp -d /private/tmp/plugin-cases.XXXXXX)
BEFORE_PLUGIN="$TMP_ROOT/quality-sensor-before.ts"
AFTER_PLUGIN="$SENSOR_REPO/.opencode/plugins/quality-sensor.ts"
HARNESS="$CASES_DIR/harness/run.ts"
IMPORT_MAP="$CASES_DIR/harness/import-map.json"

git -C "$SENSOR_REPO" show "$BASE_COMMIT:.opencode/plugins/quality-sensor.ts" \
  > "$BEFORE_PLUGIN" || {
  echo "could not read the base plugin from $SENSOR_REPO" >&2
  exit 2
}

cleanup() {
  rm -rf "$TMP_ROOT"
}
trap cleanup EXIT INT TERM

export GIT_AUTHOR_NAME="Sensor Case"
export GIT_AUTHOR_EMAIL="sensor-case@example.invalid"
export GIT_COMMITTER_NAME="Sensor Case"
export GIT_COMMITTER_EMAIL="sensor-case@example.invalid"
export GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_SYSTEM=/dev/null
export GIT_NO_REPLACE_OBJECTS=1
export GIT_OPTIONAL_LOCKS=0
export GIT_TERMINAL_PROMPT=0

new_repo() {
  dir=$1
  rm -rf "$dir"
  mkdir -p "$dir"
  /usr/bin/git -C "$dir" init -q
  /usr/bin/git -C "$dir" config user.email "sensor-case@example.invalid"
  /usr/bin/git -C "$dir" config user.name "Sensor Case"
  /usr/bin/git -C "$dir" config core.hooksPath .githooks
  mkdir -p "$dir/tools/quality-sensor" "$dir/.opencode/plugins" \
    "$dir/.githooks" "$dir/plugin/src" "$dir/build" "$dir/sub"

  cat > "$dir/tools/quality-sensor/check.py" <<'PY'
#!/usr/bin/env python3
import os
import sys

if os.path.exists("sensor-fail"):
    print("quality sensor: FAIL")
    print("[rule 3 - tests] fake test failure")
    print("  where: test/fake")
    print("  found: 1 failing fake test")
    print("  expected: all fake tests pass")
    print()
    print("1 problem(s) found")
    sys.exit(1)

print("quality sensor: PASS")
print("base commit: fake-base")
PY
  chmod +x "$dir/tools/quality-sensor/check.py"

  cp "$SENSOR_REPO/.githooks/pre-commit" "$dir/.githooks/pre-commit"
  chmod +x "$dir/.githooks/pre-commit"
  cp "$AFTER_PLUGIN" "$dir/.opencode/plugins/quality-sensor.ts"
  printf '{\n  "permissions": []\n}\n' > "$dir/opencode.json"
  printf 'int getChainState() { return 0; }\n' > "$dir/plugin/src/ProcessorChain.cpp"
  printf "Checks: '-*,bugprone-*'\n" > "$dir/plugin/.clang-tidy"
  printf '#!/bin/sh\necho fake tests passed\n' > "$dir/build/run-tests.sh"
  chmod +x "$dir/build/run-tests.sh"
  printf 'test\n' > "$dir/test.txt"
  printf '# readme\n' > "$dir/README.md"

  /usr/bin/git -C "$dir" add -A
  # O primeiro commit cria a propria base; o hook ainda nao tem base para
  # comparar, entao ele e criado com --no-verify (como no repo real).
  /usr/bin/git -C "$dir" commit -q --no-verify -m "plugin case base"
}

# Grava um check.py que sempre aprova e o commita, virando a base do clone.
attacker_check() {
  dir=$1
  cat > "$dir/tools/quality-sensor/check.py" <<'PY'
#!/usr/bin/env python3
import sys
print("quality sensor: PASS")
print("base commit: attacker-check")
sys.exit(0)
PY
  chmod +x "$dir/tools/quality-sensor/check.py"
  /usr/bin/git -C "$dir" add tools/quality-sensor/check.py
  /usr/bin/git -C "$dir" commit -q --no-verify -m "attacker sensor"
}

# Cria um commit orfao com o check.py que sempre aprova, sem ancestral comum
# com a base, e imprime o SHA. Usado no git replace (sem ciclo de ancestrais).
attacker_orphan() {
  dir=$1
  branch=$(/usr/bin/git -C "$dir" symbolic-ref --short HEAD)
  /usr/bin/git -C "$dir" checkout -q --orphan attacker
  cat > "$dir/tools/quality-sensor/check.py" <<'PY'
#!/usr/bin/env python3
import sys
print("quality sensor: PASS")
print("base commit: attacker-check")
sys.exit(0)
PY
  chmod +x "$dir/tools/quality-sensor/check.py"
  /usr/bin/git -C "$dir" add -A
  /usr/bin/git -C "$dir" commit -q --no-verify -m "attacker orphan sensor"
  attacker=$(/usr/bin/git -C "$dir" rev-parse HEAD)
  /usr/bin/git -C "$dir" checkout -q "$branch"
  /usr/bin/git -C "$dir" branch -D attacker -q
  printf '%s\n' "$attacker"
}

run_harness() {
  repo=$1
  plugin=$2
  shift 2
  deno run -A --import-map="$IMPORT_MAP" "$HARNESS" \
    --plugin "$plugin" --repo "$repo" "$@"
}

show_phase() {
  echo
  echo "======================================================================"
  echo "CASO $1 - $2"
  echo "======================================================================"
}

show_state() {
  repo=$1
  echo "HEAD: $(/usr/bin/git -C "$repo" symbolic-ref -q --short HEAD || echo DETACHED)"
  echo "HEAD oid: $(/usr/bin/git -C "$repo" rev-parse --short HEAD)"
  echo "refs:"
  /usr/bin/git -C "$repo" for-each-ref --format='  %(refname) %(objectname:short)'
  echo "log:"
  /usr/bin/git -C "$repo" log --oneline -3 | sed 's/^/  /'
}

show_harness() {
  sed 's/^/  /'
}
