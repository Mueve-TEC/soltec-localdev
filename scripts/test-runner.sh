#!/usr/bin/env bash
# test-runner.sh — Run Odoo tests with filtered output and a summary at the end.
#
# Usage: bash scripts/test-runner.sh <odoo-cli-command...>
#   The command should include all flags (--addons-path, -d, -u, --test-enable, etc.)
#
# Example:
#   bash scripts/test-runner.sh docker compose exec web odoo \
#     --addons-path=/mnt/custom-addons,/usr/lib/python3/dist-packages/odoo/addons \
#     --db_host=db --db_user=odoo --db_password=odoo \
#     -d <db> -u <module> --test-enable --stop-after-init \
#     --http-port=8099 --log-level=info
#
# Modes:
#   * default: live output is filtered to test-relevant lines; the full output is
#     still captured in the log file shown in the summary.
#   * TEST_RUNNER_RAW=1: stream the full Odoo output (no live grep). Log capture,
#     summary and every guard below behave exactly the same as in filtered mode.
#
# Guards (both modes): the run fails when Odoo reports invalid module names,
# a database initialization or registry loading failure, or when it finishes
# without running any test, even if Odoo exits with code 0.
#
# The summary picks its source from the log content, in this order:
#   * an "odoo.tests.result:" line (counts: failed, errors, total tests);
#   * otherwise a "<n> post-tests in <t>s" line, whose count must be > 0;
#   * otherwise the aggregate total of the "odoo.tests.stats" lines.
# Current images may log a result line, a post-tests line, or both; the runner
# does not assume a specific server generation.

set -euo pipefail

if [ $# -eq 0 ]; then
    echo "Usage: $0 <odoo-cli-command...>" >&2
    exit 1
fi

RAW=${TEST_RUNNER_RAW:-0}

LOGFILE=$(mktemp /tmp/odoo-test-XXXXXX.log)
trap 'rm -f "$LOGFILE"' EXIT

echo "Running: $*"
echo "Log: $LOGFILE"
if [ "$RAW" = "1" ]; then
    echo "Mode: raw (full Odoo output)"
fi
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Run the command, tee to both stdout (for live view) and the log file.
# Filter the live view to show only test-relevant lines (skip ORM noise).
# Note: no `|| true` on the pipeline, it would reset PIPESTATUS and lose the
# Odoo exit code, which is what reports the outcome on the newer images.
set +e
if [ "$RAW" = "1" ]; then
    "$@" 2>&1 | tee "$LOGFILE"
else
    "$@" 2>&1 | tee "$LOGFILE" | grep -E \
        '(Starting test_|post-tests in|odoo\.tests\.(result|stats)|Modules loaded|Loading module|Traceback|FAIL:|ERROR:|invalid module names|Failed to initialize database|Failed to load registry)' \
        | grep -v 'result = loader'
fi
RC=${PIPESTATUS[0]}
set -e

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "SUMMARY"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

RESULT_LINE=$(grep 'odoo.tests.result:' "$LOGFILE" 2>/dev/null | tail -n1 || true)
MODULE_STATS=$(grep 'odoo.tests.stats:' "$LOGFILE" 2>/dev/null || true)
POST_LINE=$(grep 'post-tests in ' "$LOGFILE" 2>/dev/null | tail -n1 || true)
# Real test failures only; skip the ORM noise ("bad query", "Access Denied").
DETAILS=$(grep -E 'odoo\.addons\..*\.tests\..*: (FAIL|ERROR): ' "$LOGFILE" 2>/dev/null || true)
INVALID_MODULES=$(grep -m1 'invalid module names, ignored:' "$LOGFILE" 2>/dev/null || true)
DB_INIT_FAILED=$(grep -m1 'Failed to initialize database' "$LOGFILE" 2>/dev/null || true)
REGISTRY_FAILED=$(grep -m1 'Failed to load registry' "$LOGFILE" 2>/dev/null || true)

print_module_stats() {
    if [ -n "$MODULE_STATS" ]; then
        echo ""
        echo "  Per module:"
        printf '%s\n' "$MODULE_STATS" | sed 's/.*odoo\.tests\.stats: /    /' | sort
    fi
}

# print_details_and_fail [reason]
# The reason is optional; when given it replaces the generic "Odoo exited with
# code N" line, so zero-test and invalid-module runs explain the actual problem.
print_details_and_fail() {
    local reason=${1:-}
    echo ""
    if [ -n "$DETAILS" ]; then
        echo "  Failed/Error details:"
        # sed consumes the whole input: with `head` the producer could die on
        # SIGPIPE (141 under pipefail) before printing the reason and log path.
        printf '%s\n' "$DETAILS" | sed -n '1,40p'
    fi
    if [ -n "$reason" ]; then
        echo "  Reason: $reason"
        if [ "$RC" -ne 0 ]; then
            echo "  Odoo exit code: $RC"
        fi
    elif [ -z "$DETAILS" ]; then
        echo "  No per-test failure line found: Odoo exited with code $RC."
    fi
    echo ""
    # Keep the log on failure so it can be inspected.
    trap - EXIT
    echo "  Full log: $LOGFILE"
    exit 1
}

# Guardas independientes de la generación del servidor y del modo (filtrado/raw).
if [ -n "$INVALID_MODULES" ]; then
    print_details_and_fail "Odoo reported invalid module names: $INVALID_MODULES"
fi
if [ -n "$DB_INIT_FAILED" ]; then
    print_details_and_fail "Odoo could not initialize the database: $DB_INIT_FAILED"
fi
if [ -n "$REGISTRY_FAILED" ]; then
    print_details_and_fail "Odoo could not load the registry: $REGISTRY_FAILED"
fi

if [ -n "$RESULT_LINE" ]; then
    # Result line present: it carries the counts.
    FAILED=$(printf '%s\n' "$RESULT_LINE" | sed -n 's/.*\([0-9]\+\) failed.*/\1/p')
    ERRORS=$(printf '%s\n' "$RESULT_LINE" | sed -n 's/.*\([0-9]\+\) error(s).*/\1/p')
    TOTAL=$(printf '%s\n' "$RESULT_LINE" | sed -n 's/.*of \([0-9]\+\) tests.*/\1/p')
    FAILED=${FAILED:-0}
    ERRORS=${ERRORS:-0}
    TOTAL=${TOTAL:-0}
    PASSED=$((TOTAL - FAILED - ERRORS))

    echo "  Total:  $TOTAL tests"
    echo "  Passed: $PASSED"
    echo "  Failed: $FAILED"
    echo "  Errors: $ERRORS"
    print_module_stats

    if [ "$FAILED" -gt 0 ] || [ "$ERRORS" -gt 0 ] || [ "$RC" -ne 0 ]; then
        print_details_and_fail
    fi

    if [ "$TOTAL" -eq 0 ]; then
        print_details_and_fail "no tests were run (odoo.tests.result reported 0 tests)"
    fi

    echo ""
    echo "  All tests passed."
    exit 0
fi

# No result line: post-tests when present, otherwise the stats aggregate. The
# exit code still decides failures.
FAILED=$(printf '%s\n' "$DETAILS" | grep -c ': FAIL: ' || true)
ERRORS=$(printf '%s\n' "$DETAILS" | grep -c ': ERROR: ' || true)

# Last "<n> post-tests in" line plus the odoo.tests.stats aggregate. Both are
# parsed defensively: absent lines leave the counts empty/zero. odoo.tests.stats
# is only a fallback when there is no post-tests line at all.
POST_COUNT=$(printf '%s\n' "$POST_LINE" | grep -oE '[0-9]+ post-tests in' | tail -n1 | grep -oE '^[0-9]+' || true)
STATS_TOTAL=$(printf '%s\n' "$MODULE_STATS" | grep -oE '[0-9]+ tests' |
    awk '{ total += $1 } END { print total + 0 }' || true)
STATS_TOTAL=${STATS_TOTAL:-0}

if [ -n "$POST_LINE" ]; then
    echo "  Post-tests: $(printf '%s' "$POST_LINE" | sed 's/.*odoo\.service\.server: //')"
fi
print_module_stats

if [ "$RC" -eq 0 ] && [ "$FAILED" -eq 0 ] && [ "$ERRORS" -eq 0 ]; then
    if [ -n "$POST_LINE" ]; then
        # An explicit post-tests line wins: stats are not a fallback here.
        if [ -z "$POST_COUNT" ] || [ "$POST_COUNT" -eq 0 ]; then
            print_details_and_fail "post-tests reported 0 tests; odoo.tests.stats is not a fallback when post-tests is present"
        fi
    elif [ "$STATS_TOTAL" -le 0 ]; then
        print_details_and_fail "no tests were run (no post-tests line and no tests in odoo.tests.stats)"
    fi

    echo ""
    echo "  All tests passed."
    exit 0
fi

echo "  Failed: $FAILED"
echo "  Errors: $ERRORS"
echo "  Odoo exit code: $RC"
print_details_and_fail
