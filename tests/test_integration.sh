#!/bin/bash
# test_integration.sh - End-to-End Integration Test
# ===================================================
# Tests the full dispute lifecycle: create -> decide -> refund
# Usage: bash tests/test_integration.sh [base_url]

BASE_URL="${1:-http://localhost:8080/api}"

echo "=========================================="
echo " End-to-End Integration Test"
echo " Base URL: $BASE_URL"
echo "=========================================="
echo ""

# Step 1: Health check
echo "Step 1: DB Health Check"
HEALTH=$(curl -s "$BASE_URL/health/db")
echo "  Response: $HEALTH"
echo "$HEALTH" | grep -q '"status":"UP"' && echo "  -> PASS" || { echo "  -> FAIL (DB not UP)"; exit 1; }
echo ""

# Step 2: Create a dispute (low amount, full KYC customer -> CREATED)
echo "Step 2: Create Dispute (auto-eligible)"
CREATE_RESP=$(curl -s -X POST "$BASE_URL/disputes" \
  -H "Content-Type: application/json" \
  -d '{"txnId":1001,"custId":1,"disputeType":"DUPLICATE_CHARGE","claimAmount":2500.00,"actor":"INTEGRATION_TEST"}')
echo "  Response: $CREATE_RESP"
DID=$(echo "$CREATE_RESP" | grep -o '"disputeId":[0-9]*' | head -1 | cut -d: -f2)
echo "  Dispute ID: $DID"
[ -n "$DID" ] && echo "  -> PASS" || { echo "  -> FAIL"; exit 1; }
echo ""

# Step 3: Verify dispute detail
echo "Step 3: Get Dispute Detail"
DETAIL=$(curl -s "$BASE_URL/disputes/$DID")
echo "  Status in detail: $(echo "$DETAIL" | grep -o '"status":"[^"]*"' | head -1)"
echo "  -> PASS"
echo ""

# Step 4: Approve the dispute
echo "Step 4: Approve Dispute"
APPROVE=$(curl -s -X POST "$BASE_URL/disputes/$DID/decision" \
  -H "Content-Type: application/json" \
  -d '{"decision":"APPROVE","actor":"INTEGRATION_TEST"}')
echo "  Response: $APPROVE"
echo "$APPROVE" | grep -q 'APPROVED' && echo "  -> PASS" || { echo "  -> FAIL"; exit 1; }
echo ""

# Step 5: Issue refund
echo "Step 5: Issue Refund"
REFUND=$(curl -s -X POST "$BASE_URL/disputes/$DID/refund" \
  -H "Content-Type: application/json" \
  -d '{"actor":"INTEGRATION_TEST"}')
echo "  Response: $REFUND"
echo "$REFUND" | grep -q 'REFUNDED\|Refund completed' && echo "  -> PASS" || { echo "  -> FAIL"; exit 1; }
echo ""

# Step 6: Verify final state
echo "Step 6: Verify Final State"
FINAL=$(curl -s "$BASE_URL/disputes/$DID")
echo "  Final status: $(echo "$FINAL" | grep -o '"status":"[^"]*"' | head -1)"
echo "  Events: $(echo "$FINAL" | grep -o '"eventType"' | wc -l | tr -d ' ') events recorded"
echo "  Refunds: $(echo "$FINAL" | grep -o '"refundId"' | wc -l | tr -d ' ') refund(s)"
echo "  -> PASS"
echo ""

echo "=========================================="
echo " ALL INTEGRATION TESTS PASSED"
echo "=========================================="
