#!/bin/bash
# test_api.sh - API Integration Tests using curl
# ================================================
# Usage: bash tests/test_api.sh

BASE_URL="${1:-http://localhost:8080/api}"
PASS=0
FAIL=0

check() {
  local name="$1"
  local expected_code="$2"
  local actual_code="$3"
  if [ "$actual_code" -eq "$expected_code" ]; then
    echo "  PASS: $name (HTTP $actual_code)"
    PASS=$((PASS + 1))
  else
    echo "  FAIL: $name (expected $expected_code, got $actual_code)"
    FAIL=$((FAIL + 1))
  fi
}

echo "=========================================="
echo " API Integration Tests"
echo " Base URL: $BASE_URL"
echo "=========================================="
echo ""

# ── 1. Health Check ──
echo "--- Health Check ---"
CODE=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/health/db")
check "GET /health/db" 200 "$CODE"
echo ""

# ── 2. List Customers ──
echo "--- Customers ---"
CODE=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/customers")
check "GET /customers" 200 "$CODE"
echo ""

# ── 3. List Transactions ──
echo "--- Transactions ---"
CODE=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/transactions")
check "GET /transactions" 200 "$CODE"

CODE=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/transactions?custId=1")
check "GET /transactions?custId=1" 200 "$CODE"
echo ""

# ── 4. Create Dispute (valid - low amount) ──
echo "--- Create Dispute ---"
RESP=$(curl -s -w "\n%{http_code}" -X POST "$BASE_URL/disputes" \
  -H "Content-Type: application/json" \
  -d '{"txnId":1001,"custId":1,"disputeType":"DUPLICATE_CHARGE","claimAmount":2500.00,"actor":"TEST"}')
CODE=$(echo "$RESP" | tail -1)
BODY=$(echo "$RESP" | sed '$d')
check "POST /disputes (valid low amount)" 201 "$CODE"
DISPUTE_ID=$(echo "$BODY" | grep -o '"disputeId":[0-9]*' | head -1 | cut -d: -f2)
echo "  Created dispute ID: $DISPUTE_ID"
echo ""

# ── 5. Search Disputes ──
echo "--- Search Disputes ---"
CODE=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/disputes")
check "GET /disputes" 200 "$CODE"

CODE=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/disputes?custId=1")
check "GET /disputes?custId=1" 200 "$CODE"

CODE=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/disputes?status=CREATED")
check "GET /disputes?status=CREATED" 200 "$CODE"
echo ""

# ── 6. Get Dispute Detail ──
echo "--- Dispute Detail ---"
if [ -n "$DISPUTE_ID" ]; then
  CODE=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/disputes/$DISPUTE_ID")
  check "GET /disputes/$DISPUTE_ID" 200 "$CODE"
fi

CODE=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/disputes/99999")
check "GET /disputes/99999 (not found)" 404 "$CODE"
echo ""

# ── 7. Decide Dispute ──
echo "--- Decision ---"
if [ -n "$DISPUTE_ID" ]; then
  CODE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$BASE_URL/disputes/$DISPUTE_ID/decision" \
    -H "Content-Type: application/json" \
    -d '{"decision":"APPROVE","actor":"TEST_AGENT"}')
  check "POST /disputes/$DISPUTE_ID/decision APPROVE" 200 "$CODE"
fi
echo ""

# ── 8. Issue Refund ──
echo "--- Refund ---"
if [ -n "$DISPUTE_ID" ]; then
  CODE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$BASE_URL/disputes/$DISPUTE_ID/refund" \
    -H "Content-Type: application/json" \
    -d '{"actor":"TEST_AGENT"}')
  check "POST /disputes/$DISPUTE_ID/refund" 200 "$CODE"
fi
echo ""

# ── 9. Invalid Cases ──
echo "--- Validation / Error Cases ---"
CODE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$BASE_URL/disputes" \
  -H "Content-Type: application/json" \
  -d '{"txnId":1001}')
check "POST /disputes (missing fields)" 400 "$CODE"

CODE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$BASE_URL/disputes" \
  -H "Content-Type: application/json" \
  -d '{"txnId":1008,"custId":5,"disputeType":"DUPLICATE_CHARGE","claimAmount":22000.00,"actor":"TEST"}')
check "POST /disputes (CHARGEBACK_DONE txn -> reject)" 422 "$CODE"
echo ""

# ── Summary ──
echo "=========================================="
echo " Results: $PASS passed, $FAIL failed"
echo "=========================================="
exit $FAIL
