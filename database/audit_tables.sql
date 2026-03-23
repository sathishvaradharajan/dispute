-- audit_tables.sql
-- Oracle additional audit/concurrency support
-- =============================================

-- Dispute processing lock table for concurrency control
CREATE TABLE dispute_lock (
  dispute_id   NUMBER PRIMARY KEY REFERENCES dispute(dispute_id),
  locked_by    VARCHAR2(80) NOT NULL,
  locked_at    TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  lock_expiry  TIMESTAMP NOT NULL
);

-- Audit summary view
CREATE OR REPLACE VIEW v_dispute_audit_trail AS
SELECT
  d.dispute_id,
  d.cust_id,
  c.name AS customer_name,
  d.txn_id,
  t.amount AS txn_amount,
  t.merchant,
  d.dispute_type,
  d.claim_amount,
  d.status AS dispute_status,
  d.created_at AS dispute_created,
  d.updated_at AS dispute_updated,
  e.event_id,
  e.event_type,
  e.actor,
  e.notes,
  e.created_at AS event_created
FROM dispute d
JOIN customer c ON c.cust_id = d.cust_id
JOIN txn t ON t.txn_id = d.txn_id
LEFT JOIN dispute_event e ON e.dispute_id = d.dispute_id
ORDER BY d.dispute_id, e.created_at;

-- Refund summary view
CREATE OR REPLACE VIEW v_refund_summary AS
SELECT
  r.refund_id,
  r.dispute_id,
  d.cust_id,
  c.name AS customer_name,
  r.refund_amount,
  r.refund_status,
  r.reference_no,
  r.refund_ts,
  d.dispute_type,
  d.claim_amount
FROM refund r
JOIN dispute d ON d.dispute_id = r.dispute_id
JOIN customer c ON c.cust_id = d.cust_id
ORDER BY r.refund_ts DESC;
