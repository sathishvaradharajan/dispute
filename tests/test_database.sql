-- test_database.sql
-- Oracle PL/SQL Database Layer Tests
-- ====================================
-- Run: sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @tests/test_database.sql

SET SERVEROUTPUT ON;

-- ── Test 1: Verify tables exist ──
PROMPT TEST 1: Tables exist
SELECT table_name FROM user_tables ORDER BY table_name;

-- ── Test 2: Verify seed data ──
PROMPT TEST 2: Seed data counts
SELECT 'customer' AS tbl, COUNT(*) AS cnt FROM customer
UNION ALL SELECT 'account', COUNT(*) FROM account
UNION ALL SELECT 'txn', COUNT(*) FROM txn;

-- ── Test 3: Test pkg_dispute.fn_eligibility_window ──
PROMPT TEST 3: fn_eligibility_window
SELECT
  pkg_dispute.fn_eligibility_window('DUPLICATE_CHARGE') AS dup_30,
  pkg_dispute.fn_eligibility_window('SERVICE_NOT_DELIVERED') AS svc_15,
  pkg_dispute.fn_eligibility_window('WRONG_AMOUNT') AS wrong_7,
  pkg_dispute.fn_eligibility_window('FRAUD_SUSPECTED') AS fraud_60,
  pkg_dispute.fn_eligibility_window('INVALID') AS invalid_0
FROM dual;

-- ── Test 4: Test pkg_dispute.fn_risk_score ──
PROMPT TEST 4: fn_risk_score
SELECT
  pkg_dispute.fn_risk_score(1, 1001) AS full_kyc_low_risk,
  pkg_dispute.fn_risk_score(2, 1003) AS partial_kyc_risk,
  pkg_dispute.fn_risk_score(4, 1007) AS no_kyc_suspended_risk
FROM dual;

-- ── Test 5: Test pkg_dispute.fn_check_eligibility ──
PROMPT TEST 5: fn_check_eligibility
SELECT pkg_dispute.fn_check_eligibility(1001, 1, 'DUPLICATE_CHARGE', 2500.00) AS should_be_eligible FROM dual;
SELECT pkg_dispute.fn_check_eligibility(1005, 3, 'DUPLICATE_CHARGE', 3000.00) AS should_be_reversed FROM dual;
SELECT pkg_dispute.fn_check_eligibility(1008, 5, 'DUPLICATE_CHARGE', 22000.00) AS should_be_chargeback FROM dual;
SELECT pkg_dispute.fn_check_eligibility(1001, 1, 'DUPLICATE_CHARGE', 99999.00) AS should_exceed_amount FROM dual;
SELECT pkg_dispute.fn_check_eligibility(1001, 1, 'INVALID_TYPE', 100.00) AS should_be_invalid_type FROM dual;

-- ── Test 6: Test pkg_dispute.sp_create_dispute ──
PROMPT TEST 6: sp_create_dispute
DECLARE
  v_did NUMBER; v_status VARCHAR2(30); v_msg VARCHAR2(500);
BEGIN
  pkg_dispute.sp_create_dispute(1001, 1, 'DUPLICATE_CHARGE', 2500.00, 'TEST', v_did, v_status, v_msg);
  DBMS_OUTPUT.PUT_LINE('Dispute ID: ' || v_did || ', Status: ' || v_status || ', Message: ' || v_msg);
END;
/

-- ── Test 7: Test pkg_dispute.sp_decide_dispute ──
PROMPT TEST 7: sp_decide_dispute
DECLARE
  v_msg VARCHAR2(500);
  v_did NUMBER;
BEGIN
  SELECT MAX(dispute_id) INTO v_did FROM dispute;
  pkg_dispute.sp_decide_dispute(v_did, 'APPROVE', 'TEST_AGENT', v_msg);
  DBMS_OUTPUT.PUT_LINE('Decision message: ' || v_msg);
END;
/

-- ── Test 8: Test pkg_dispute.sp_issue_refund ──
PROMPT TEST 8: sp_issue_refund
DECLARE
  v_rid NUMBER; v_msg VARCHAR2(500);
  v_did NUMBER;
BEGIN
  SELECT MAX(dispute_id) INTO v_did FROM dispute WHERE status = 'APPROVED';
  pkg_dispute.sp_issue_refund(v_did, 'TEST_AGENT', v_rid, v_msg);
  DBMS_OUTPUT.PUT_LINE('Refund ID: ' || v_rid || ', Message: ' || v_msg);
END;
/

-- ── Test 9: Verify audit trail ──
PROMPT TEST 9: Audit trail
SELECT event_type, actor, notes FROM dispute_event ORDER BY created_at;

-- ── Test 10: Verify dispute final status ──
PROMPT TEST 10: Final dispute status
SELECT dispute_id, status, claim_amount FROM dispute ORDER BY dispute_id;

PROMPT ALL DATABASE TESTS COMPLETED;
