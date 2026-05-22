#!/bin/bash
# =============================================================================
# regress.sh  —  ECE745 Project 4 Regression Script
# =============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

echo "============================================================"
echo " ECE745 Project 4 Regression"
echo " Working directory: $SCRIPT_DIR"
echo "============================================================"

# ---------------------------------------------------------------------------
# Step 1: Clean and compile
# ---------------------------------------------------------------------------
echo ""
echo "[REGRESS] Step 1: Clean and compile ..."
make clean
make compile
echo "[REGRESS] Compilation complete."

# ---------------------------------------------------------------------------
# Step 2: Run every test listed in testlist
# ---------------------------------------------------------------------------
echo ""
echo "[REGRESS] Step 2: Running tests from testlist ..."

UCDB_LIST=""

while IFS= read -r line || [[ -n "$line" ]]; do
  # Skip blank lines and comments
  [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue

  # Parse: first token = test name, rest = vsim args (e.g. -sv_seed 1234)
  TEST_NAME=$(echo "$line" | awk '{print $1}')
  EXTRA_ARGS=$(echo "$line" | cut -d' ' -f2-)

  # Extract seed value for the ucdb filename (look for the token after -sv_seed)
  SEED=$(echo "$EXTRA_ARGS" | grep -oP '(?<=-sv_seed )\S+' || echo "noseed")

  UCDB_NAME="${TEST_NAME}_${SEED}.ucdb"

  echo ""
  echo "------------------------------------------------------------"
  echo "[REGRESS]  test  : $TEST_NAME"
  echo "[REGRESS]  seed  : $SEED"
  echo "[REGRESS]  ucdb  : $UCDB_NAME"
  echo "------------------------------------------------------------"

  vsim -c \
       -classdebug \
       -coverage \
       -msgmode both \
       $EXTRA_ARGS \
       +TEST_NAME="$TEST_NAME" \
       -do "coverage attribute -name TESTNAME -value ${TEST_NAME}_${SEED};  \
            coverage save -onexit ${UCDB_NAME};                     \
            run -all;                                               \
            quit -f" \
       optimized_debug_top_tb

  if [[ -f "$UCDB_NAME" ]]; then
    UCDB_LIST="$UCDB_LIST $UCDB_NAME"
    echo "[REGRESS] Saved: $UCDB_NAME"
  else
    echo "[REGRESS] WARNING: $UCDB_NAME not found after simulation — skipping."
  fi

done < testlist

echo ""
echo "[REGRESS] All tests complete."
echo "[REGRESS] UCDBs collected: $UCDB_LIST"

# ---------------------------------------------------------------------------
# Step 3: Merge all test ucdb's -> merged_tests.ucdb
# ---------------------------------------------------------------------------
echo ""
echo "[REGRESS] Step 3: Merging test ucdb files -> merged_tests.ucdb ..."
rm -f merged_tests.ucdb

if [[ -z "$UCDB_LIST" ]]; then
  echo "[REGRESS] ERROR: No ucdb files were produced. Aborting."
  exit 1
fi

vcover merge -stats=none -strip 0 -totals merged_tests.ucdb $UCDB_LIST
echo "[REGRESS] merged_tests.ucdb created."

# ---------------------------------------------------------------------------
# Step 4: Convert test plan XML -> test_plan.ucdb
# ---------------------------------------------------------------------------
echo ""
echo "[REGRESS] Step 4: Converting test plan XML -> test_plan.ucdb ..."
rm -f test_plan.ucdb
xml2ucdb -format Excel ./i2cmb_test_plan.xml ./test_plan.ucdb
echo "[REGRESS] test_plan.ucdb created."

# ---------------------------------------------------------------------------
# Step 5: Merge test_plan.ucdb + merged_tests.ucdb -> regression.ucdb
# ---------------------------------------------------------------------------
echo ""
echo "[REGRESS] Step 5: Merging test_plan + merged_tests -> regression.ucdb ..."
rm -f regression.ucdb
vcover merge -stats=none -strip 0 -totals regression.ucdb merged_tests.ucdb test_plan.ucdb
echo "[REGRESS] regression.ucdb created."

# ---------------------------------------------------------------------------
# Step 6: Open GUI to view regression.ucdb
# ---------------------------------------------------------------------------
echo ""
echo "[REGRESS] Step 6: Opening Questa GUI for regression.ucdb ..."
vsim -viewcov regression.ucdb

echo ""
echo "============================================================"
echo " Regression COMPLETE"
echo "============================================================"
