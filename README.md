# Smart Dispute & Refund Orchestrator

A full-stack fintech application for managing customer disputes and refunds. Business logic lives in **Oracle PL/SQL packages/procedures/functions** (DB is system of record), exposed via **Spring Boot REST APIs**, with a **React** frontend.

> **Documentation:**
>
> - [IMPLEMENTATION_GUIDE.md](IMPLEMENTATION_GUIDE.md) — Architecture, workflows, flowcharts, file-by-file details, business rules
> - [DEVELOPER_GUIDE.md](DEVELOPER_GUIDE.md) — Step-by-step setup, run, test, and troubleshooting instructions

## Tech Stack

| Layer        | Technology                                                                      |
| ------------ | ------------------------------------------------------------------------------- |
| **Database** | Oracle 19c+ / Oracle Free 23c (PL/SQL package, procedures, functions, triggers) |
| **Backend**  | Java 17, Spring Boot 3.2, Spring JDBC, Oracle JDBC (ojdbc11)                    |
| **Frontend** | React 18, Vite, TailwindCSS, React Router, Axios                                |
| **DevOps**   | Docker, Podman, Docker Compose, Podman Compose, Nginx |

## End-to-End Flow (Summary)

```
Customer → React UI → POST /api/disputes → Spring Boot → pkg_dispute.sp_create_dispute() → Oracle DB
                                                                ↓
Agent    → React UI → POST /api/disputes/{id}/decision → pkg_dispute.sp_decide_dispute() → Oracle DB
                                                                ↓
Agent    → React UI → POST /api/disputes/{id}/refund → pkg_dispute.sp_issue_refund() → Oracle DB
                                                                ↓
                                                  Account balance credited, audit trail logged
```

## Project Structure

```
├── README.md                          # Quick start & overview
├── IMPLEMENTATION_GUIDE.md            # Detailed architecture, workflows, file reference
├── DEVELOPER_GUIDE.md                 # Step-by-step developer setup & run guide
├── setup.sh                           # One-click Docker setup script (Linux/macOS)
├── setup-windows.bat                  # One-click Windows setup script (Docker Desktop)
├── setup-podman.sh                    # One-click Podman setup script (Linux/macOS)
├── setup-podman.bat                   # One-click Windows Podman setup script
├── docker-compose.yml                 # Docker orchestration (cross-platform)
├── podman-compose.yml                 # Podman orchestration (cross-platform)
├── postman_collection.json            # API test collection
│
├── database/
│   ├── schema.sql                  # DDL - tables, constraints, indexes
│   ├── stored_procedures.sql       # 3 functions + 3 procedures
│   ├── triggers.sql                # Audit triggers
│   ├── audit_tables.sql            # Lock table + views
│   └── seed_data.sql               # Sample data (5 customers, 10 txns)
│
├── backend/
│   ├── pom.xml                     # Maven dependencies
│   ├── Dockerfile
│   └── src/main/java/com/hackathon/dispute/
│       ├── DisputeOrchestratorApplication.java
│       ├── config/CorsConfig.java
│       ├── controller/DisputeController.java
│       ├── repository/DisputeRepository.java
│       ├── model/   (Dispute, Transaction, Customer, DisputeEvent, Refund)
│       └── dto/     (CreateDisputeRequest, DecisionRequest, RefundRequest)
│
├── frontend/
│   ├── package.json
│   ├── Dockerfile
│   ├── nginx.conf
│   └── src/
│       ├── App.jsx
│       ├── api.js
│       └── components/
│           ├── Dashboard.jsx
│           ├── CreateDispute.jsx
│           ├── DisputeList.jsx
│           ├── DisputeDetail.jsx
│           └── DbHealth.jsx
│
└── tests/
    ├── test_api.sh                 # curl-based API tests
    ├── test_database.sql           # Oracle PL/SQL DB layer tests
    └── test_integration.sh         # E2E lifecycle test
```

## Quick Start

### Option 1: Windows (Docker Desktop)

```bash
# Run the Windows setup script
setup-windows.bat
```

### Option 2: Windows (Podman)

```bash
# Run the Windows Podman setup script
setup-podman.bat
```

### Option 3: Docker Compose (Linux/macOS)

```bash
docker-compose up -d --build
```

### Option 4: Podman Compose (Linux/macOS)

```bash
podman-compose -f podman-compose.yml up -d --build
```

Services will be available at:

- **Frontend**: http://localhost:3000
- **Backend API**: http://localhost:8080/api
- **DB Health**: http://localhost:8080/api/health/db

### Option 5: Manual Setup

#### 1. Oracle Database (19c+ / Oracle Free / XE)

```sql
-- Connect as SYSDBA and create user
sqlplus sys/oraclepass@//localhost:1521/FREEPDB1 as sysdba

CREATE USER dispute_user IDENTIFIED BY dispute_pass QUOTA UNLIMITED ON USERS;
GRANT CONNECT, RESOURCE, CREATE VIEW, CREATE PROCEDURE, CREATE TRIGGER TO dispute_user;
EXIT;
```

```bash
# Load schema, PL/SQL package, triggers, and seed data
sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @database/schema.sql
sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @database/stored_procedures.sql
sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @database/triggers.sql
sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @database/audit_tables.sql
sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @database/seed_data.sql
```

#### 2. Spring Boot Backend

```bash
cd backend
mvn spring-boot:run
```

Backend runs on **http://localhost:8080**

#### 3. React Frontend

```bash
cd frontend
npm install
npm run dev
```

Frontend runs on **http://localhost:3000** (proxies `/api` to backend)

## REST API Endpoints

| Method | Endpoint                        | Description                  |
| ------ | ------------------------------- | ---------------------------- |
| POST   | `/api/disputes`                 | Create a new dispute         |
| GET    | `/api/disputes?custId=&status=` | Search disputes              |
| GET    | `/api/disputes/{id}`            | Get dispute detail           |
| POST   | `/api/disputes/{id}/decision`   | Approve/Reject/Manual Review |
| POST   | `/api/disputes/{id}/refund`     | Issue refund                 |
| GET    | `/api/health/db`                | DB connectivity check        |
| GET    | `/api/customers`                | List customers (helper)      |
| GET    | `/api/transactions?custId=`     | List transactions (helper)   |

## DB Artifacts (Mandatory Requirements)

### PL/SQL Package: `pkg_dispute` (spec + body)

All core business logic resides in one Oracle PL/SQL package.

### Functions (3) — inside `pkg_dispute`

1. **`pkg_dispute.fn_eligibility_window(dispute_type)`** — Returns eligibility window in days per dispute type
2. **`pkg_dispute.fn_risk_score(cust_id, txn_id)`** — Calculates risk score (0-100) based on KYC, account status, txn amount, dispute history
3. **`pkg_dispute.fn_check_eligibility(txn_id, cust_id, dispute_type, claim_amount)`** — Full eligibility validation

### Procedures (3) — inside `pkg_dispute`

1. **`pkg_dispute.sp_create_dispute(...)`** — Creates a dispute after eligibility check, determines initial routing
2. **`pkg_dispute.sp_decide_dispute(dispute_id, decision, actor)`** — Applies APPROVE/REJECT/MANUAL_REVIEW decision
3. **`pkg_dispute.sp_issue_refund(dispute_id, actor)`** — Issues refund for approved disputes, credits account

### Triggers (3)

1. **`trg_dispute_status_audit`** — Logs status changes to `dispute_event`
2. **`trg_dispute_updated_at`** — Auto-updates `updated_at` timestamp on dispute changes
3. **`trg_refund_audit`** — Logs refund creation events

## Business Rules (Implemented in DB)

| Rule                         | Logic                                                                                 |
| ---------------------------- | ------------------------------------------------------------------------------------- |
| Eligibility window           | DUPLICATE_CHARGE=30d, SERVICE_NOT_DELIVERED=15d, WRONG_AMOUNT=7d, FRAUD_SUSPECTED=60d |
| Fraud disputes               | Always routed to PENDING_REVIEW                                                       |
| Claim > ₹5,000               | Routed to PENDING_REVIEW                                                              |
| KYC != FULL                  | Routed to PENDING_REVIEW                                                              |
| Risk score > 50              | Routed to PENDING_REVIEW                                                              |
| Txn REVERSED/CHARGEBACK_DONE | Dispute rejected                                                                      |
| Account not ACTIVE           | Dispute rejected                                                                      |
| Duplicate active dispute     | Rejected                                                                              |
| Claim > txn amount           | Rejected                                                                              |

## Testing

### API Tests (curl)

```bash
bash tests/test_api.sh
```

### Database Tests (Oracle PL/SQL)

```bash
sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @tests/test_database.sql
```

### End-to-End Integration Test

```bash
bash tests/test_integration.sh
```

### Postman

Import `postman_collection.json` into Postman. Set variable `baseUrl` to `http://localhost:8080/api`.

## Sample curl Commands

```bash
# Health check
curl http://localhost:8080/api/health/db

# Create dispute
curl -X POST http://localhost:8080/api/disputes \
  -H "Content-Type: application/json" \
  -d '{"txnId":1001,"custId":1,"disputeType":"DUPLICATE_CHARGE","claimAmount":2500,"actor":"CUSTOMER"}'

# Search disputes
curl "http://localhost:8080/api/disputes?custId=1&status=CREATED"

# Get dispute detail
curl http://localhost:8080/api/disputes/1

# Approve dispute
curl -X POST http://localhost:8080/api/disputes/1/decision \
  -H "Content-Type: application/json" \
  -d '{"decision":"APPROVE","actor":"AGENT"}'

# Issue refund
curl -X POST http://localhost:8080/api/disputes/1/refund \
  -H "Content-Type: application/json" \
  -d '{"actor":"AGENT"}'
```

## UI Screens

1. **Dashboard** — Stats overview + recent disputes table
2. **Create Dispute** — Form with customer/txn selection, type, amount
3. **Dispute List** — Searchable/filterable table, click to open detail
4. **Dispute Detail** — Full info + transaction + actions (Approve/Reject/Manual/Refund) + event timeline
5. **DB Health** — Database connectivity + table record counts
