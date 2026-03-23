-- stored_procedures.sql
-- Oracle PL/SQL Package for Smart Dispute & Refund Orchestrator
-- ==============================================================
-- Contains: 1 Package (spec + body), 3 Functions, 3 Procedures

-- =============================================
-- PACKAGE SPECIFICATION (pkg_dispute)
-- =============================================
CREATE OR REPLACE PACKAGE pkg_dispute AS

  -- Constants
  c_auto_approve_threshold CONSTANT NUMBER := 5000;

  -- FUNCTION: Get eligibility window in days for a dispute type
  FUNCTION fn_eligibility_window(
    p_dispute_type IN VARCHAR2
  ) RETURN NUMBER;

  -- FUNCTION: Calculate risk score for a customer+txn (0-100)
  FUNCTION fn_risk_score(
    p_cust_id IN NUMBER,
    p_txn_id  IN NUMBER
  ) RETURN NUMBER;

  -- FUNCTION: Full eligibility check. Returns 'ELIGIBLE' or error string
  FUNCTION fn_check_eligibility(
    p_txn_id       IN NUMBER,
    p_cust_id      IN NUMBER,
    p_dispute_type IN VARCHAR2,
    p_claim_amount IN NUMBER
  ) RETURN VARCHAR2;

  -- PROCEDURE: Create a new dispute
  PROCEDURE sp_create_dispute(
    p_txn_id       IN  NUMBER,
    p_cust_id      IN  NUMBER,
    p_dispute_type IN  VARCHAR2,
    p_claim_amount IN  NUMBER,
    p_actor        IN  VARCHAR2,
    p_dispute_id   OUT NUMBER,
    p_status       OUT VARCHAR2,
    p_message      OUT VARCHAR2
  );

  -- PROCEDURE: Make a decision (APPROVE / REJECT / MANUAL_REVIEW)
  PROCEDURE sp_decide_dispute(
    p_dispute_id IN  NUMBER,
    p_decision   IN  VARCHAR2,
    p_actor      IN  VARCHAR2,
    p_message    OUT VARCHAR2
  );

  -- PROCEDURE: Issue refund for an approved dispute
  PROCEDURE sp_issue_refund(
    p_dispute_id  IN  NUMBER,
    p_actor       IN  VARCHAR2,
    p_refund_id   OUT NUMBER,
    p_message     OUT VARCHAR2
  );

END pkg_dispute;
/

-- =============================================
-- PACKAGE BODY (pkg_dispute)
-- =============================================
CREATE OR REPLACE PACKAGE BODY pkg_dispute AS

  -- ─────────────────────────────────────────────
  -- FUNCTION: fn_eligibility_window
  -- Returns number of days allowed per type
  -- ─────────────────────────────────────────────
  FUNCTION fn_eligibility_window(
    p_dispute_type IN VARCHAR2
  ) RETURN NUMBER IS
  BEGIN
    RETURN CASE p_dispute_type
      WHEN 'DUPLICATE_CHARGE'      THEN 30
      WHEN 'SERVICE_NOT_DELIVERED'  THEN 15
      WHEN 'WRONG_AMOUNT'          THEN 7
      WHEN 'FRAUD_SUSPECTED'       THEN 60
      ELSE 0
    END;
  END fn_eligibility_window;

  -- ─────────────────────────────────────────────
  -- FUNCTION: fn_risk_score
  -- Risk scoring 0-100 based on KYC, account,
  -- txn amount, and dispute history
  -- ─────────────────────────────────────────────
  FUNCTION fn_risk_score(
    p_cust_id IN NUMBER,
    p_txn_id  IN NUMBER
  ) RETURN NUMBER IS
    v_score       NUMBER := 0;
    v_kyc         VARCHAR2(20);
    v_acct_status VARCHAR2(20);
    v_txn_amount  NUMBER;
    v_dispute_cnt NUMBER;
  BEGIN
    -- KYC factor
    SELECT kyc_status INTO v_kyc FROM customer WHERE cust_id = p_cust_id;
    IF v_kyc = 'NONE' THEN v_score := v_score + 40;
    ELSIF v_kyc = 'PARTIAL' THEN v_score := v_score + 20;
    END IF;

    -- Account status factor
    BEGIN
      SELECT a.status INTO v_acct_status
      FROM account a JOIN txn t ON t.acct_id = a.acct_id
      WHERE t.txn_id = p_txn_id AND ROWNUM = 1;
      IF v_acct_status = 'SUSPENDED' THEN v_score := v_score + 25;
      ELSIF v_acct_status = 'CLOSED' THEN v_score := v_score + 30;
      END IF;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      v_score := v_score + 10;
    END;

    -- Transaction amount factor
    BEGIN
      SELECT amount INTO v_txn_amount FROM txn WHERE txn_id = p_txn_id;
      IF v_txn_amount > 10000 THEN v_score := v_score + 15;
      ELSIF v_txn_amount > 5000 THEN v_score := v_score + 10;
      END IF;
    EXCEPTION WHEN NO_DATA_FOUND THEN NULL;
    END;

    -- Past dispute frequency in 90 days
    SELECT COUNT(*) INTO v_dispute_cnt
    FROM dispute
    WHERE cust_id = p_cust_id
      AND created_at > SYSTIMESTAMP - INTERVAL '90' DAY;
    IF v_dispute_cnt >= 3 THEN v_score := v_score + 20;
    ELSIF v_dispute_cnt >= 1 THEN v_score := v_score + 10;
    END IF;

    RETURN LEAST(v_score, 100);
  END fn_risk_score;

  -- ─────────────────────────────────────────────
  -- FUNCTION: fn_check_eligibility
  -- Validates dispute eligibility end-to-end
  -- ─────────────────────────────────────────────
  FUNCTION fn_check_eligibility(
    p_txn_id       IN NUMBER,
    p_cust_id      IN NUMBER,
    p_dispute_type IN VARCHAR2,
    p_claim_amount IN NUMBER
  ) RETURN VARCHAR2 IS
    v_txn_status   VARCHAR2(20);
    v_txn_ts       TIMESTAMP;
    v_txn_amount   NUMBER;
    v_acct_status  VARCHAR2(20);
    v_window       NUMBER;
    v_days_elapsed NUMBER;
    v_existing     NUMBER;
  BEGIN
    -- 1. Validate dispute type
    v_window := fn_eligibility_window(p_dispute_type);
    IF v_window = 0 THEN
      RETURN 'INVALID_DISPUTE_TYPE: ' || p_dispute_type;
    END IF;

    -- 2. Validate txn exists and belongs to customer
    BEGIN
      SELECT t.status, t.txn_ts, t.amount, a.status
      INTO v_txn_status, v_txn_ts, v_txn_amount, v_acct_status
      FROM txn t
      JOIN account a ON a.acct_id = t.acct_id
      WHERE t.txn_id = p_txn_id
        AND a.cust_id = p_cust_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RETURN 'TXN_NOT_FOUND_OR_NOT_OWNED';
    END;

    -- 3. Txn status
    IF v_txn_status IN ('REVERSED', 'CHARGEBACK_DONE') THEN
      RETURN 'TXN_ALREADY_' || v_txn_status;
    END IF;

    -- 4. Account status
    IF v_acct_status != 'ACTIVE' THEN
      RETURN 'ACCOUNT_' || v_acct_status;
    END IF;

    -- 5. Time window
    v_days_elapsed := EXTRACT(DAY FROM (SYSTIMESTAMP - v_txn_ts));
    IF v_days_elapsed > v_window THEN
      RETURN 'OUTSIDE_ELIGIBILITY_WINDOW: ' || v_days_elapsed || ' days elapsed, max ' || v_window;
    END IF;

    -- 6. Claim vs txn amount
    IF p_claim_amount > v_txn_amount THEN
      RETURN 'CLAIM_EXCEEDS_TXN_AMOUNT';
    END IF;

    -- 7. Duplicate active dispute
    SELECT COUNT(*) INTO v_existing
    FROM dispute
    WHERE txn_id = p_txn_id
      AND status NOT IN ('REJECTED', 'REFUNDED');
    IF v_existing > 0 THEN
      RETURN 'DUPLICATE_ACTIVE_DISPUTE';
    END IF;

    RETURN 'ELIGIBLE';
  END fn_check_eligibility;

  -- ─────────────────────────────────────────────
  -- PROCEDURE: sp_create_dispute
  -- ─────────────────────────────────────────────
  PROCEDURE sp_create_dispute(
    p_txn_id       IN  NUMBER,
    p_cust_id      IN  NUMBER,
    p_dispute_type IN  VARCHAR2,
    p_claim_amount IN  NUMBER,
    p_actor        IN  VARCHAR2,
    p_dispute_id   OUT NUMBER,
    p_status       OUT VARCHAR2,
    p_message      OUT VARCHAR2
  ) IS
    v_eligibility VARCHAR2(500);
    v_kyc         VARCHAR2(20);
    v_risk        NUMBER;
    v_init_status VARCHAR2(30);
  BEGIN
    -- Check eligibility via function
    v_eligibility := fn_check_eligibility(p_txn_id, p_cust_id, p_dispute_type, p_claim_amount);
    IF v_eligibility != 'ELIGIBLE' THEN
      p_dispute_id := NULL;
      p_status := 'REJECTED';
      p_message := v_eligibility;
      RETURN;
    END IF;

    -- Determine initial status using business rules
    SELECT kyc_status INTO v_kyc FROM customer WHERE cust_id = p_cust_id;
    v_risk := fn_risk_score(p_cust_id, p_txn_id);

    IF p_dispute_type = 'FRAUD_SUSPECTED' THEN
      v_init_status := 'PENDING_REVIEW';      -- Fraud always manual
    ELSIF v_kyc != 'FULL' THEN
      v_init_status := 'PENDING_REVIEW';      -- Non-full KYC -> manual
    ELSIF p_claim_amount > c_auto_approve_threshold THEN
      v_init_status := 'PENDING_REVIEW';      -- High amount -> manual
    ELSIF v_risk > 50 THEN
      v_init_status := 'PENDING_REVIEW';      -- High risk -> manual
    ELSE
      v_init_status := 'CREATED';             -- Low risk auto-eligible
    END IF;

    -- Insert dispute
    INSERT INTO dispute (txn_id, cust_id, dispute_type, claim_amount, status)
    VALUES (p_txn_id, p_cust_id, p_dispute_type, p_claim_amount, v_init_status)
    RETURNING dispute_id INTO p_dispute_id;

    -- Log creation event
    INSERT INTO dispute_event (dispute_id, event_type, actor, notes)
    VALUES (p_dispute_id, 'DISPUTE_CREATED', NVL(p_actor, 'CUSTOMER'),
            'Type=' || p_dispute_type || ', Amount=' || p_claim_amount || ', Risk=' || v_risk);

    p_status := v_init_status;
    p_message := 'Dispute created successfully. Risk score: ' || v_risk;

    COMMIT;
  END sp_create_dispute;

  -- ─────────────────────────────────────────────
  -- PROCEDURE: sp_decide_dispute
  -- ─────────────────────────────────────────────
  PROCEDURE sp_decide_dispute(
    p_dispute_id IN  NUMBER,
    p_decision   IN  VARCHAR2,
    p_actor      IN  VARCHAR2,
    p_message    OUT VARCHAR2
  ) IS
    v_current_status VARCHAR2(30);
    v_new_status     VARCHAR2(30);
  BEGIN
    -- Validate dispute exists and lock for update
    BEGIN
      SELECT status INTO v_current_status
      FROM dispute WHERE dispute_id = p_dispute_id
      FOR UPDATE;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      p_message := 'DISPUTE_NOT_FOUND';
      RETURN;
    END;

    IF v_current_status NOT IN ('CREATED', 'PENDING_REVIEW') THEN
      p_message := 'CANNOT_DECIDE: current status is ' || v_current_status;
      RETURN;
    END IF;

    -- Map decision to new status
    IF UPPER(p_decision) = 'APPROVE' THEN
      v_new_status := 'APPROVED';
    ELSIF UPPER(p_decision) = 'REJECT' THEN
      v_new_status := 'REJECTED';
    ELSIF UPPER(p_decision) = 'MANUAL_REVIEW' THEN
      v_new_status := 'PENDING_REVIEW';
    ELSE
      p_message := 'INVALID_DECISION: must be APPROVE, REJECT, or MANUAL_REVIEW';
      RETURN;
    END IF;

    -- Update
    UPDATE dispute SET status = v_new_status WHERE dispute_id = p_dispute_id;

    -- Audit event
    INSERT INTO dispute_event (dispute_id, event_type, actor, notes)
    VALUES (p_dispute_id, 'DECISION_' || UPPER(p_decision), NVL(p_actor, 'SYSTEM'),
            'Decision: ' || p_decision || ', Previous status: ' || v_current_status);

    p_message := 'Decision applied: ' || v_new_status;

    COMMIT;
  END sp_decide_dispute;

  -- ─────────────────────────────────────────────
  -- PROCEDURE: sp_issue_refund
  -- ─────────────────────────────────────────────
  PROCEDURE sp_issue_refund(
    p_dispute_id  IN  NUMBER,
    p_actor       IN  VARCHAR2,
    p_refund_id   OUT NUMBER,
    p_message     OUT VARCHAR2
  ) IS
    v_status       VARCHAR2(30);
    v_claim_amount NUMBER;
    v_txn_id       NUMBER;
    v_acct_id      NUMBER;
    v_ref_no       VARCHAR2(64);
  BEGIN
    -- Validate dispute is APPROVED
    BEGIN
      SELECT status, claim_amount, txn_id
      INTO v_status, v_claim_amount, v_txn_id
      FROM dispute WHERE dispute_id = p_dispute_id
      FOR UPDATE;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      p_refund_id := NULL;
      p_message := 'DISPUTE_NOT_FOUND';
      RETURN;
    END;

    IF v_status != 'APPROVED' THEN
      p_refund_id := NULL;
      p_message := 'REFUND_NOT_ALLOWED: dispute status is ' || v_status || '. Must be APPROVED.';
      RETURN;
    END IF;

    -- Get account for balance credit
    SELECT t.acct_id INTO v_acct_id FROM txn t WHERE t.txn_id = v_txn_id;

    -- Generate reference number
    v_ref_no := 'REF-' || TO_CHAR(SYSTIMESTAMP, 'YYYYMMDDHH24MISS') || '-' || p_dispute_id;

    -- Update dispute status
    UPDATE dispute SET status = 'REFUND_INITIATED' WHERE dispute_id = p_dispute_id;

    -- Create refund record
    INSERT INTO refund (dispute_id, refund_amount, refund_status, reference_no)
    VALUES (p_dispute_id, v_claim_amount, 'INITIATED', v_ref_no)
    RETURNING refund_id INTO p_refund_id;

    -- Credit balance back
    UPDATE account SET balance = balance + v_claim_amount WHERE acct_id = v_acct_id;

    -- Mark completed
    UPDATE refund SET refund_status = 'COMPLETED' WHERE refund_id = p_refund_id;
    UPDATE dispute SET status = 'REFUNDED' WHERE dispute_id = p_dispute_id;

    -- Audit event
    INSERT INTO dispute_event (dispute_id, event_type, actor, notes)
    VALUES (p_dispute_id, 'REFUND_COMPLETED', NVL(p_actor, 'SYSTEM'),
            'Refund ' || v_ref_no || ' of ' || v_claim_amount || ' completed');

    p_message := 'Refund completed. Reference: ' || v_ref_no || ', Amount: ' || v_claim_amount;

    COMMIT;
  END sp_issue_refund;

END pkg_dispute;
/
