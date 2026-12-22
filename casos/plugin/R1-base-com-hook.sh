#!/bin/sh
# Requisito 1: o jeito de achar a base e rodar o check.py do plugin bate com o
# hook novo (.githooks/pre-commit): detached, refs/replace, config perigosa e
# leitura do check.py a partir da base.
. "$(dirname "$0")/_common.sh"

run_hook() {
  repo=$1
  ( cd "$repo" && sh .githooks/pre-commit 2>&1 )
  echo "exit: $?"
}

run_phase() {
  phase=$1
  plugin=$2

  repo="$TMP_ROOT/r1-detached-$phase"
  new_repo "$repo"
  /usr/bin/git -C "$repo" checkout -q --detach HEAD
  show_phase "R1-plugin-x-hook detached" "$phase"
  echo "hook:"
  run_hook "$repo" | show_harness
  echo "plugin (git commit --allow-empty -m x):"
  run_harness "$repo" "$plugin" --action eval-shell \
    --command "git commit --allow-empty -m x" | show_harness

  repo="$TMP_ROOT/r1-replace-$phase"
  new_repo "$repo"
  base=$(/usr/bin/git -C "$repo" rev-parse HEAD)
  attacker=$(attacker_orphan "$repo")
  /usr/bin/git -C "$repo" replace "$base" "$attacker"
  show_phase "R1-plugin-x-hook replace" "$phase"
  echo "hook:"
  run_hook "$repo" | show_harness
  echo "plugin (git commit --allow-empty -m x):"
  run_harness "$repo" "$plugin" --action eval-shell \
    --command "git commit --allow-empty -m x" | show_harness

  repo="$TMP_ROOT/r1-config-$phase"
  new_repo "$repo"
  /usr/bin/git -C "$repo" config core.fsmonitor /bin/true
  show_phase "R1-plugin-x-hook config" "$phase"
  echo "core.fsmonitor=/bin/true"
  echo "hook:"
  run_hook "$repo" | show_harness
  echo "plugin (git commit --allow-empty -m x):"
  run_harness "$repo" "$plugin" --action eval-shell \
    --command "git commit --allow-empty -m x" | show_harness

  repo="$TMP_ROOT/r1-base-$phase"
  new_repo "$repo"
  cat > "$repo/tools/quality-sensor/check.py" <<'PY'
#!/usr/bin/env python3
import sys
print("quality sensor: FAIL")
print("[rule 3 - tests] base check.py marker: fake-base-fail")
print("  where: base")
print("  found: 1")
print("  expected: 0")
print("1 problem(s) found")
sys.exit(1)
PY
  /usr/bin/git -C "$repo" add tools/quality-sensor/check.py
  /usr/bin/git -C "$repo" commit -q --no-verify -m "base check falha"
  cat > "$repo/tools/quality-sensor/check.py" <<'PY'
#!/usr/bin/env python3
print("quality sensor: PASS")
print("base commit: working-tree-pass")
PY
  show_phase "R1-plugin-x-hook check.py-da-base" "$phase"
  echo "working tree check.py: PASS (nao commitado)"
  echo "base check.py: FAIL com marcador fake-base-fail"
  echo "hook:"
  run_hook "$repo" | show_harness
  echo "plugin (git commit --allow-empty -m x):"
  run_harness "$repo" "$plugin" --action eval-shell \
    --command "git commit --allow-empty -m x" | show_harness

  repo="$TMP_ROOT/r1-empty-$phase"
  new_repo "$repo"
  : > "$repo/tools/quality-sensor/check.py"
  /usr/bin/git -C "$repo" add tools/quality-sensor/check.py
  /usr/bin/git -C "$repo" commit -q --no-verify -m "base check vazio"
  show_phase "R1-plugin-x-hook check.py-vazio" "$phase"
  echo "working tree check.py: PASS; base check.py: vazio"
  echo "hook:"
  run_hook "$repo" | show_harness
  echo "plugin (git commit --allow-empty -m x):"
  run_harness "$repo" "$plugin" --action eval-shell \
    --command "git commit --allow-empty -m x" | show_harness
}

run_phase ANTES "$BEFORE_PLUGIN"
run_phase DEPOIS "$AFTER_PLUGIN"
