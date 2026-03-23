-- triggers.sql
-- Oracle PL/SQL Audit Triggers
-- ==============================

-- Trigger: Auto-log dispute status changes
CREATE OR REPLACE TRIGGER trg_dispute_status_audit
AFTER UPDATE OF status ON dispute
FOR EACH ROW
BEGIN
  INSERT INTO dispute_event (dispute_id, event_type, actor, notes, created_at)
  VALUES (
    :NEW.dispute_id,
    'STATUS_CHANGE',
    'SYSTEM_TRIGGER',
    'Status changed from ' || :OLD.status || ' to ' || :NEW.status,
    SYSTIMESTAMP
  );
END;
/

-- Trigger: Auto-update updated_at on dispute modification
CREATE OR REPLACE TRIGGER trg_dispute_updated_at
BEFORE UPDATE ON dispute
FOR EACH ROW
BEGIN
  :NEW.updated_at := SYSTIMESTAMP;
END;
/

-- Trigger: Log refund creation events
CREATE OR REPLACE TRIGGER trg_refund_audit
AFTER INSERT ON refund
FOR EACH ROW
BEGIN
  INSERT INTO dispute_event (dispute_id, event_type, actor, notes, created_at)
  VALUES (
    :NEW.dispute_id,
    'REFUND_' || :NEW.refund_status,
    'SYSTEM_TRIGGER',
    'Refund of ' || :NEW.refund_amount || ' initiated. Ref: ' || :NEW.reference_no,
    SYSTIMESTAMP
  );
END;
/
