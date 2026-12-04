#!/usr/bin/env bash
#
# check-test-runner.sh — Selftest read-only de scripts/test-runner.sh y del
# guard require-db del Makefile.
#
# No usa Docker, no toca bases de datos y no escribe en el repo. Funciona desde
# el checkout principal o desde un worktree de ticket: el caso default de
# require-db se ejecuta desde scripts/ para no heredar el .ticket/env.mk del
# ticket. El runner crea logs en /tmp; este selftest elimina únicamente los
# paths que el propio runner reporta como "Full log:", validando primero el
# prefijo /tmp/odoo-test- y la ausencia de ".." antes de cualquier rm.
#
# Uso:
#   scripts/check-test-runner.sh

set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
RUNNER="$ROOT/scripts/test-runner.sh"
cd "$ROOT"

fails=0
OUT=""
RC=0

pass_case() { printf 'PASS [%s] rc=%s\n' "$1" "$2"; }

run_runner() { # <raw 0|1> <command>
  local raw=$1 cmd=$2
  if OUT=$(TEST_RUNNER_RAW="$raw" bash "$RUNNER" bash -c "$cmd" 2>&1); then
    RC=0
  else
    RC=$?
  fi
}

run_make() { # <make args...>
  if OUT=$(make -C "$ROOT" "$@" 2>&1); then
    RC=0
  else
    RC=$?
  fi
}

reported_log() { # <output> -> path reported by the runner, if any
  sed -n 's/^  Full log: //p' <<<"$1" | tail -n1
}

cleanup_reported_log() { # <output>
  local log
  log=$(reported_log "$1")
  [ -n "$log" ] || return 0
  case "$log" in
    /tmp/odoo-test-*.log)
      case "$log" in
        *..*)
          printf 'WARN: path inesperado, no se elimina: %s\n' "$log" >&2
          return 0
          ;;
      esac
      if [ -f "$log" ]; then
        rm -f -- "$log"
      fi
      ;;
    *)
      printf 'WARN: path inesperado, no se elimina: %s\n' "$log" >&2
      ;;
  esac
}

count_before_summary() { # <output> <needle>
  awk -v needle="$2" '
    /^SUMMARY$/ { exit }
    index($0, needle) { count++ }
    END { print count + 0 }
  ' <<<"$1"
}

assert_case() { # <name> <expected-rc> <out> <rc> [needle...]
  local name=$1 exp_rc=$2 out=$3 rc=$4
  shift 4
  local ok=1 needle
  if [ "$rc" -ne "$exp_rc" ]; then
    printf 'FAIL [%s] rc=%s, esperado=%s\n' "$name" "$rc" "$exp_rc"
    ok=0
  fi
  for needle in "$@"; do
    case "$needle" in
      '!'*)
        if grep -qF -- "${needle#!}" <<<"$out"; then
          printf 'FAIL [%s] no debía contener: %s\n' "$name" "${needle#!}"
          ok=0
        fi
        ;;
      *)
        if ! grep -qF -- "$needle" <<<"$out"; then
          printf 'FAIL [%s] falta: %s\n' "$name" "$needle"
          ok=0
        fi
        ;;
    esac
  done
  if [ "$ok" -eq 1 ]; then
    pass_case "$name" "$rc"
  else
    fails=$((fails + 1))
  fi
  cleanup_reported_log "$out"
}

# ---------------------------------------------------------------------------
# Result line (legacy) tiene prioridad
# ---------------------------------------------------------------------------
CMD_LEGACY_OK='echo "INFO db odoo.tests.result: 0 failed, 0 error(s) of 2 tests when loading database db"; exit 0'
CMD_LEGACY_ZERO='echo "INFO db odoo.tests.result: 0 failed, 0 error(s) of 0 tests when loading database db"; exit 0'

run_runner 0 "$CMD_LEGACY_OK"
assert_case legacy-result-2 0 "$OUT" "$RC" "Total:  2 tests" "All tests passed."

run_runner 0 "$CMD_LEGACY_ZERO"
assert_case legacy-result-0 1 "$OUT" "$RC" "Reason: no tests were run" "!All tests passed."

# La result line tiene prioridad sobre post-tests/stats.
CMD_RESULT_WINS_OK='echo "INFO db odoo.tests.result: 0 failed, 0 error(s) of 2 tests when loading database db"; echo "INFO db odoo.service.server: 0 post-tests in 0.1s"; exit 0'
CMD_RESULT_WINS_FAIL='echo "INFO db odoo.tests.result: 0 failed, 0 error(s) of 0 tests when loading database db"; echo "INFO db odoo.service.server: 2 post-tests in 0.1s"; exit 0'

run_runner 0 "$CMD_RESULT_WINS_OK"
assert_case result-priority-ok 0 "$OUT" "$RC" "Total:  2 tests" "All tests passed."

run_runner 0 "$CMD_RESULT_WINS_FAIL"
assert_case result-priority-zero 1 "$OUT" "$RC" "Reason: no tests were run" "!All tests passed."

# ---------------------------------------------------------------------------
# Sin result: post-tests manda; stats es fallback solo sin post-tests
# ---------------------------------------------------------------------------
CMD_POST_OK='echo "INFO db odoo.service.server: 2 post-tests in 0.12s, 9 queries"; exit 0'
CMD_POST_ZERO_STATS='echo "INFO db odoo.service.server: 0 post-tests in 0.01s, 0 queries"; echo "INFO db odoo.tests.stats: foo: 2 tests 0.10s 5 queries"; exit 0'
CMD_STATS_ONLY='echo "INFO db odoo.tests.stats: foo: 2 tests 0.10s 5 queries"; exit 0'
CMD_NO_SIGNALS='echo "INFO db nothing relevant"; exit 0'

run_runner 0 "$CMD_POST_OK"
assert_case post-tests-2 0 "$OUT" "$RC" "All tests passed."

run_runner 0 "$CMD_POST_ZERO_STATS"
assert_case post-tests-0-with-stats 1 "$OUT" "$RC" \
  "Reason: post-tests reported 0 tests" "!All tests passed."

run_runner 0 "$CMD_STATS_ONLY"
assert_case stats-only 0 "$OUT" "$RC" "foo: 2 tests" "All tests passed."

run_runner 0 "$CMD_NO_SIGNALS"
assert_case no-signals 1 "$OUT" "$RC" "Reason: no tests were run" "!All tests passed."

# ---------------------------------------------------------------------------
# Guardas de log y fallos de tests
# ---------------------------------------------------------------------------
CMD_INVALID='echo "WARNING db odoo.modules.loading: invalid module names, ignored: nope"; echo "INFO db odoo.service.server: 2 post-tests in 0.1s"; exit 0'
CMD_DBINIT='echo "ERROR db odoo.modules.registry: Failed to initialize database"; exit 0'
CMD_REGISTRY='echo "ERROR db odoo.modules.registry: Failed to load registry"; exit 0'
CMD_FAIL='echo "INFO db odoo.addons.foo.tests.test_bar: FAIL: test_baz"; echo "INFO db odoo.service.server: 1 post-tests in 0.1s"; exit 0'
CMD_RC_NONZERO='echo "ERROR db boom"; exit 3'

run_runner 0 "$CMD_INVALID"
assert_case invalid-module 1 "$OUT" "$RC" "Reason: Odoo reported invalid module names" "!All tests passed."

run_runner 0 "$CMD_DBINIT"
assert_case db-init-failure 1 "$OUT" "$RC" "Reason: Odoo could not initialize the database"

run_runner 0 "$CMD_REGISTRY"
assert_case registry-failure 1 "$OUT" "$RC" "Reason: Odoo could not load the registry"

run_runner 0 "$CMD_FAIL"
assert_case test-fail 1 "$OUT" "$RC" "Failed/Error details:" "!All tests passed."

run_runner 0 "$CMD_RC_NONZERO"
assert_case rc-nonzero 1 "$OUT" "$RC" "Odoo exited with code 3"

# ---------------------------------------------------------------------------
# Modo raw
# ---------------------------------------------------------------------------
run_runner 1 "$CMD_POST_OK"
assert_case raw-success 0 "$OUT" "$RC" "Mode: raw" "All tests passed."

run_runner 1 "$CMD_POST_ZERO_STATS"
assert_case raw-zero-with-stats 1 "$OUT" "$RC" \
  "Mode: raw" "Reason: post-tests reported 0 tests"

CMD_SENTINEL='echo "RAW_ONLY_SENTINEL"; echo "INFO db odoo.service.server: 2 post-tests in 0.12s"; exit 0'
run_runner 1 "$CMD_SENTINEL"
raw_out=$OUT
raw_rc=$RC
run_runner 0 "$CMD_SENTINEL"
filtered_out=$OUT
filtered_rc=$RC

raw_body=$(( $(count_before_summary "$raw_out" RAW_ONLY_SENTINEL) - 1 ))
filtered_body=$(( $(count_before_summary "$filtered_out" RAW_ONLY_SENTINEL) - 1 ))
if [ "$raw_rc" -eq 0 ] && [ "$filtered_rc" -eq 0 ] &&
  [ "$raw_body" -ge 1 ] && [ "$filtered_body" -eq 0 ]; then
  pass_case raw-preserves-hidden-line "$raw_rc"
else
  printf 'FAIL [raw-preserves-hidden-line] raw_rc=%s filtered_rc=%s raw_body=%s filtered_body=%s\n' \
    "$raw_rc" "$filtered_rc" "$raw_body" "$filtered_body"
  fails=$((fails + 1))
fi
cleanup_reported_log "$raw_out"
cleanup_reported_log "$filtered_out"

# ---------------------------------------------------------------------------
# 2000 DETAILS: sin SIGPIPE (141), imprime motivo y conserva el log
# ---------------------------------------------------------------------------
CMD_MANY_DETAILS='for i in $(seq 1 2000); do printf "INFO db odoo.addons.foo.tests.test_x: FAIL: test_%s\n" "$i"; done; echo "WARNING db odoo.modules.loading: invalid module names, ignored: nope"; echo "INFO db odoo.service.server: 2000 post-tests in 1.0s"; exit 0'

run_runner 0 "$CMD_MANY_DETAILS"
many_out=$OUT
many_rc=$RC
many_log=$(reported_log "$many_out")
many_ok=1
if [ "$many_rc" -ne 1 ]; then
  printf 'FAIL [many-details] rc=%s, esperado=1\n' "$many_rc"
  many_ok=0
fi
if [ "$many_rc" -eq 141 ]; then
  printf 'FAIL [many-details] rc=141 (SIGPIPE por pipefail)\n'
  many_ok=0
fi
if ! grep -qF "Reason: Odoo reported invalid module names" <<<"$many_out"; then
  printf 'FAIL [many-details] falta el motivo\n'
  many_ok=0
fi
if ! grep -qF "Full log:" <<<"$many_out"; then
  printf 'FAIL [many-details] falta "Full log:"\n'
  many_ok=0
fi
if [ -z "$many_log" ] || [ ! -f "$many_log" ]; then
  printf 'FAIL [many-details] el log reportado no existe antes del cleanup: %s\n' "$many_log"
  many_ok=0
fi
if [ "$many_ok" -eq 1 ]; then
  pass_case many-details 1
else
  fails=$((fails + 1))
fi
cleanup_reported_log "$many_out"

# ---------------------------------------------------------------------------
# require-db
# ---------------------------------------------------------------------------
# Desde scripts/ el -include .ticket/env.mk no encuentra el env del ticket, así
# que este caso prueba el default real aunque el selftest corra en un worktree.
if OUT=$(make -C "$ROOT/scripts" -f "$ROOT/Makefile" require-db 2>&1); then
  RC=0
else
  RC=$?
fi
assert_case require-db-default-outside-ticket 2 "$OUT" "$RC" "DB es obligatoria"

run_make require-db DB=odoo
assert_case require-db-cli 0 "$OUT" "$RC"

if OUT=$(DB=odoo make -C "$ROOT" require-db 2>&1); then
  RC=0
else
  RC=$?
fi
assert_case require-db-env 0 "$OUT" "$RC"

run_make require-db "DB="
assert_case require-db-empty 2 "$OUT" "$RC" "DB está vacía"

run_make require-db "DB=   "
assert_case require-db-blank 2 "$OUT" "$RC" "DB está vacía"

if OUT=$(TICKET_DB=t_fake make -C "$ROOT" require-db 2>&1); then
  RC=0
else
  RC=$?
fi
assert_case require-db-ticket 0 "$OUT" "$RC"

run_make -n test-raw DB=odoo MODULE=base
assert_case make-n-test-raw 0 "$OUT" "$RC" "TEST_RUNNER_RAW=1" "-d odoo"

# ---------------------------------------------------------------------------
# Resumen
# ---------------------------------------------------------------------------
echo "---"
if [ "$fails" -ne 0 ]; then
  printf '%d caso(s) fallaron.\n' "$fails" >&2
  exit 1
fi

printf 'Todos los casos del selftest pasaron.\n'
