-- seed_data.sql
-- Oracle seed data for Smart Dispute & Refund Orchestrator
-- =========================================================

-- Customers
INSERT INTO customer (cust_id, name, kyc_status) VALUES (1, 'Arjun Mehta', 'FULL');
INSERT INTO customer (cust_id, name, kyc_status) VALUES (2, 'Priya Sharma', 'PARTIAL');
INSERT INTO customer (cust_id, name, kyc_status) VALUES (3, 'Ravi Kumar', 'FULL');
INSERT INTO customer (cust_id, name, kyc_status) VALUES (4, 'Sneha Patel', 'NONE');
INSERT INTO customer (cust_id, name, kyc_status) VALUES (5, 'Deepak Joshi', 'FULL');

-- Accounts
INSERT INTO account (acct_id, cust_id, status, balance, currency) VALUES (101, 1, 'ACTIVE', 50000.00, 'INR');
INSERT INTO account (acct_id, cust_id, status, balance, currency) VALUES (102, 2, 'ACTIVE', 25000.00, 'INR');
INSERT INTO account (acct_id, cust_id, status, balance, currency) VALUES (103, 3, 'ACTIVE', 75000.00, 'INR');
INSERT INTO account (acct_id, cust_id, status, balance, currency) VALUES (104, 4, 'SUSPENDED', 10000.00, 'INR');
INSERT INTO account (acct_id, cust_id, status, balance, currency) VALUES (105, 5, 'ACTIVE', 120000.00, 'INR');

-- Transactions
INSERT INTO txn (txn_id, acct_id, amount, currency, txn_ts, merchant, status)
VALUES (1001, 101, 2500.00, 'INR', SYSTIMESTAMP - INTERVAL '5' DAY, 'Amazon India', 'SETTLED');

INSERT INTO txn (txn_id, acct_id, amount, currency, txn_ts, merchant, status)
VALUES (1002, 101, 8500.00, 'INR', SYSTIMESTAMP - INTERVAL '10' DAY, 'Flipkart', 'SETTLED');

INSERT INTO txn (txn_id, acct_id, amount, currency, txn_ts, merchant, status)
VALUES (1003, 102, 1200.00, 'INR', SYSTIMESTAMP - INTERVAL '3' DAY, 'Swiggy', 'SETTLED');

INSERT INTO txn (txn_id, acct_id, amount, currency, txn_ts, merchant, status)
VALUES (1004, 102, 45000.00, 'INR', SYSTIMESTAMP - INTERVAL '20' DAY, 'MakeMyTrip', 'SETTLED');

INSERT INTO txn (txn_id, acct_id, amount, currency, txn_ts, merchant, status)
VALUES (1005, 103, 3000.00, 'INR', SYSTIMESTAMP - INTERVAL '2' DAY, 'Zomato', 'REVERSED');

INSERT INTO txn (txn_id, acct_id, amount, currency, txn_ts, merchant, status)
VALUES (1006, 103, 15000.00, 'INR', SYSTIMESTAMP - INTERVAL '50' DAY, 'BigBasket', 'SETTLED');

INSERT INTO txn (txn_id, acct_id, amount, currency, txn_ts, merchant, status)
VALUES (1007, 104, 500.00, 'INR', SYSTIMESTAMP - INTERVAL '1' DAY, 'PhonePe Merchant', 'SETTLED');

INSERT INTO txn (txn_id, acct_id, amount, currency, txn_ts, merchant, status)
VALUES (1008, 105, 22000.00, 'INR', SYSTIMESTAMP - INTERVAL '7' DAY, 'Myntra', 'CHARGEBACK_DONE');

INSERT INTO txn (txn_id, acct_id, amount, currency, txn_ts, merchant, status)
VALUES (1009, 105, 6000.00, 'INR', SYSTIMESTAMP - INTERVAL '15' DAY, 'Tata CLiQ', 'SETTLED');

INSERT INTO txn (txn_id, acct_id, amount, currency, txn_ts, merchant, status)
VALUES (1010, 101, 4500.00, 'INR', SYSTIMESTAMP - INTERVAL '25' DAY, 'Amazon India', 'SETTLED');

COMMIT;
