# Smart Dispute & Refund Orchestrator — Implementation Guide

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Architecture Diagram](#2-architecture-diagram)
3. [End-to-End Workflow](#3-end-to-end-workflow)
4. [Dispute Lifecycle Flowchart](#4-dispute-lifecycle-flowchart)
5. [Project Structure & File Reference](#5-project-structure--file-reference)
6. [Database Layer — Oracle PL/SQL](#6-database-layer--oracle-plsql)
7. [Backend Layer — Spring Boot](#7-backend-layer--spring-boot)
8. [Frontend Layer — React](#8-frontend-layer--react)
9. [REST API Contract](#9-rest-api-contract)
10. [Business Rules Reference](#10-business-rules-reference)
11. [Testing Strategy](#11-testing-strategy)

---

## 1. Project Overview

**Smart Dispute & Refund Orchestrator** is a DB-first, full-stack fintech application where customers raise disputes against transactions. The core principle is **"Business Logic in PL/SQL"** — all eligibility checks, decisioning logic, risk scoring, and refund processing live inside the Oracle database as a PL/SQL package. The API and UI layers are thin consumers of the DB logic.

### What the Application Does

```
Customer raises dispute  →  DB validates eligibility  →  DB routes (auto/manual)
    →  Agent decides (approve/reject)  →  DB issues refund  →  Audit trail logged
```

### Tech Stack Summary

| Layer        | Technology                                               |
|--------------|----------------------------------------------------------|
| **Database** | Oracle 19c+ (PL/SQL Package, Procedures, Functions, Triggers) |
| **Backend**  | Java 17, Spring Boot 3.2, Spring JDBC, Oracle JDBC (ojdbc11) |
| **Frontend** | React 18, Vite, TailwindCSS, React Router, Axios, Lucide Icons |
| **DevOps**   | Docker, Docker Compose, Nginx                            |

---

## 2. Architecture Diagram

```
┌──────────────────────────────────────────────────────────────────────┐
│                         USER (Browser)                               │
│                     http://localhost:3000                             │
└──────────────────────────┬───────────────────────────────────────────┘
                           │  HTTP (React SPA)
                           ▼
┌──────────────────────────────────────────────────────────────────────┐
│                    FRONTEND (React + Vite)                            │
│  ┌─────────────┐ ┌──────────────┐ ┌──────────────┐ ┌─────────────┐  │
│  │  Dashboard   │ │CreateDispute │ │ DisputeList  │ │ DbHealth    │  │
│  └─────────────┘ └──────────────┘ └──────────────┘ └─────────────┘  │
│  ┌──────────────────┐                                                │
│  │  DisputeDetail   │   All screens call REST APIs via axios         │
│  └──────────────────┘                                                │
│                      api.js  →  /api/*                               │
└──────────────────────────┬───────────────────────────────────────────┘
                           │  REST (JSON over HTTP)
                           │  Vite proxy (dev) / Nginx proxy (prod)
                           ▼
┌──────────────────────────────────────────────────────────────────────┐
│                 BACKEND (Spring Boot :8080)                           │
│  ┌─────────────────────────────────────────────────────────────────┐ │
│  │  DisputeController.java                                         │ │
│  │  POST /api/disputes         → calls pkg_dispute.sp_create_dispute│
│  │  GET  /api/disputes         → SQL SELECT with filters            │ │
│  │  GET  /api/disputes/{id}    → SQL SELECT + joins                 │ │
│  │  POST /api/disputes/{id}/decision → calls pkg_dispute.sp_decide  │ │
│  │  POST /api/disputes/{id}/refund   → calls pkg_dispute.sp_refund  │ │
│  │  GET  /api/health/db        → SELECT 1 FROM dual                 │ │
│  └─────────────────────────────────────────────────────────────────┘ │
│  ┌─────────────────────────────────────────────────────────────────┐ │
│  │  DisputeRepository.java                                         │ │
│  │  Uses SimpleJdbcCall.withCatalogName("pkg_dispute") to call     │ │
│  │  Oracle PL/SQL package procedures with IN/OUT parameters        │ │
│  └─────────────────────────────────────────────────────────────────┘ │
└──────────────────────────┬───────────────────────────────────────────┘
                           │  JDBC (ojdbc11 thin driver)
                           │  jdbc:oracle:thin:@localhost:1521/FREEPDB1
                           ▼
┌──────────────────────────────────────────────────────────────────────┐
│              ORACLE DATABASE (Oracle Free 23c / 19c+)                │
│                                                                      │
│  ┌── Tables ─────────────────────────────────────────────────────┐   │
│  │ CUSTOMER │ ACCOUNT │ TXN │ DISPUTE │ DISPUTE_EVENT │ REFUND  │   │
│  └───────────────────────────────────────────────────────────────┘   │
│                                                                      │
│  ┌── PL/SQL Package: pkg_dispute (spec + body) ─────────────────┐   │
│  │  FUNCTIONS:                                                   │   │
│  │    fn_eligibility_window(dispute_type) → days                 │   │
│  │    fn_risk_score(cust_id, txn_id) → 0-100                    │   │
│  │    fn_check_eligibility(txn_id, cust_id, type, amt) → msg    │   │
│  │  PROCEDURES:                                                  │   │
│  │    sp_create_dispute(...)  → dispute_id, status, message      │   │
│  │    sp_decide_dispute(...)  → message                          │   │
│  │    sp_issue_refund(...)    → refund_id, message               │   │
│  └───────────────────────────────────────────────────────────────┘   │
│                                                                      │
│  ┌── Triggers ───────────────────────────────────────────────────┐   │
│  │  trg_dispute_status_audit  → logs status changes              │   │
│  │  trg_dispute_updated_at    → auto-sets updated_at             │   │
│  │  trg_refund_audit          → logs refund events               │   │
│  └───────────────────────────────────────────────────────────────┘   │
│                                                                      │
│  ┌── Views ──────────────────────────────────────────────────────┐   │
│  │  v_dispute_audit_trail  │  v_refund_summary                   │   │
│  └───────────────────────────────────────────────────────────────┘   │
└──────────────────────────────────────────────────────────────────────┘
```

---

## 3. End-to-End Workflow

### Workflow: Customer Raises a Dispute

```
Step 1: CUSTOMER opens the React UI → "Create Dispute" page
        ↓
Step 2: UI loads customers (GET /api/customers) and transactions (GET /api/transactions?custId=X)
        ↓
Step 3: CUSTOMER fills form: txnId, custId, disputeType, claimAmount, actor
        ↓
Step 4: UI sends POST /api/disputes with JSON body
        ↓
Step 5: Spring Boot DisputeController receives request
        → Validates required fields
        → Calls DisputeRepository.createDispute()
        ↓
Step 6: DisputeRepository calls Oracle PL/SQL:
        pkg_dispute.sp_create_dispute(txnId, custId, type, amount, actor, OUT id, OUT status, OUT msg)
        ↓
Step 7: INSIDE ORACLE DB (sp_create_dispute):
        a) Calls fn_check_eligibility() which:
           - Validates dispute type → fn_eligibility_window()
           - Checks txn exists & belongs to customer
           - Checks txn status (not REVERSED/CHARGEBACK_DONE)
           - Checks account status (must be ACTIVE)
           - Checks time window (days since txn)
           - Checks claim ≤ txn amount
           - Checks no duplicate active dispute
        b) If NOT eligible → returns error message, NULL dispute_id
        c) If eligible:
           - Gets KYC status
           - Calls fn_risk_score() for risk assessment
           - Determines initial status:
             • FRAUD_SUSPECTED → PENDING_REVIEW
             • KYC ≠ FULL → PENDING_REVIEW
             • Amount > ₹5,000 → PENDING_REVIEW
             • Risk > 50 → PENDING_REVIEW
             • Otherwise → CREATED
           - INSERTs into dispute table
           - INSERTs audit event into dispute_event
           - COMMITs
           - Returns dispute_id, status, message
        ↓
Step 8: Spring Boot returns JSON response to React UI
        ↓
Step 9: UI shows success with link to dispute detail
```

### Workflow: Agent Makes a Decision

```
Step 1: AGENT opens Dispute Detail page (GET /api/disputes/{id})
        ↓
Step 2: UI shows dispute info, transaction info, event trail
        UI shows action buttons: APPROVE / REJECT / MANUAL_REVIEW
        (buttons only visible when status is CREATED or PENDING_REVIEW)
        ↓
Step 3: AGENT clicks "Approve" → UI sends POST /api/disputes/{id}/decision
        { "decision": "APPROVE", "actor": "AGENT" }
        ↓
Step 4: Spring Boot calls pkg_dispute.sp_decide_dispute(id, 'APPROVE', 'AGENT', OUT msg)
        ↓
Step 5: INSIDE ORACLE DB (sp_decide_dispute):
        a) SELECT status FROM dispute FOR UPDATE (locks row)
        b) Validates status is decidable (CREATED or PENDING_REVIEW)
        c) Maps decision → new status (APPROVE→APPROVED, REJECT→REJECTED)
        d) UPDATEs dispute status
        e) TRIGGER trg_dispute_status_audit fires → inserts STATUS_CHANGE event
        f) TRIGGER trg_dispute_updated_at fires → sets updated_at
        g) INSERTs DECISION_APPROVE event
        h) COMMITs
        ↓
Step 6: UI refreshes and shows updated status + new events in timeline
```

### Workflow: Refund Issuance

```
Step 1: Dispute must be in APPROVED status (Refund button only appears then)
        ↓
Step 2: AGENT clicks "Issue Refund" → POST /api/disputes/{id}/refund
        ↓
Step 3: Spring Boot calls pkg_dispute.sp_issue_refund(id, 'AGENT', OUT refund_id, OUT msg)
        ↓
Step 4: INSIDE ORACLE DB (sp_issue_refund):
        a) SELECT status, claim_amount, txn_id FOR UPDATE
        b) Validates status = 'APPROVED'
        c) Gets account_id from txn
        d) Generates reference number: REF-YYYYMMDDHHMMSS-{dispute_id}
        e) UPDATEs dispute → REFUND_INITIATED
        f) INSERTs into refund table (status=INITIATED)
           → TRIGGER trg_refund_audit fires → logs event
        g) UPDATEs account balance (credits refund amount)
        h) UPDATEs refund → COMPLETED
        i) UPDATEs dispute → REFUNDED
        j) INSERTs REFUND_COMPLETED event
        k) COMMITs
        ↓
Step 5: UI shows refund details with reference number and amount
```

---

## 4. Dispute Lifecycle Flowchart

```
                          ┌─────────────┐
                          │   Customer   │
                          │ Raises Claim │
                          └──────┬──────┘
                                 │
                                 ▼
                    ┌────────────────────────┐
                    │  fn_check_eligibility() │
                    │  (PL/SQL Function)      │
                    └────────────┬───────────┘
                                 │
                    ┌────────────┴───────────┐
                    │                        │
                    ▼                        ▼
            ┌──────────────┐        ┌──────────────┐
            │   ELIGIBLE   │        │  NOT ELIGIBLE │
            └──────┬───────┘        └──────────────┘
                   │                  Returns error:
                   │                  • INVALID_DISPUTE_TYPE
                   ▼                  • TXN_NOT_FOUND
          ┌─────────────────┐         • TXN_ALREADY_REVERSED
          │ fn_risk_score() │         • ACCOUNT_SUSPENDED
          │ + Business Rules│         • OUTSIDE_WINDOW
          └────────┬────────┘         • CLAIM_EXCEEDS_AMOUNT
                   │                  • DUPLICATE_DISPUTE
          ┌────────┴─────────────────────┐
          │                              │
          ▼                              ▼
  ┌───────────────┐            ┌──────────────────┐
  │    CREATED    │            │  PENDING_REVIEW   │
  │ (auto-route)  │            │  (manual route)   │
  └───────┬───────┘            └────────┬─────────┘
          │                             │
          │  Reasons for PENDING_REVIEW:│
          │  • FRAUD_SUSPECTED type     │
          │  • KYC ≠ FULL              │
          │  • Amount > ₹5,000         │
          │  • Risk Score > 50          │
          └──────────┬──────────────────┘
                     │
                     ▼
            ┌─────────────────┐
            │  Agent Decides   │
            │  sp_decide_dispute│
            └────────┬────────┘
                     │
        ┌────────────┼────────────────┐
        │            │                │
        ▼            ▼                ▼
  ┌──────────┐ ┌──────────┐  ┌───────────────┐
  │ APPROVED │ │ REJECTED │  │PENDING_REVIEW │
  └────┬─────┘ └──────────┘  │  (escalated)  │
       │                      └───────────────┘
       │
       ▼
  ┌─────────────────┐
  │ sp_issue_refund  │
  └────────┬────────┘
           │
           ▼
  ┌──────────────────┐
  │ REFUND_INITIATED │
  └────────┬─────────┘
           │
           ▼
  ┌──────────────────┐
  │    REFUNDED      │
  │ (balance credited│
  │  to account)     │
  └──────────────────┘
```

### Dispute Status Values

| Status            | Meaning                                        |
|-------------------|------------------------------------------------|
| `CREATED`         | Dispute created, eligible for auto-processing  |
| `PENDING_REVIEW`  | Requires manual agent review                   |
| `APPROVED`        | Agent approved, ready for refund               |
| `REJECTED`        | Agent rejected or eligibility failed           |
| `REFUND_INITIATED`| Refund process started                         |
| `REFUNDED`        | Refund completed, balance credited             |

---

## 5. Project Structure & File Reference

```
smart-dispute-orchestrator/
│
├── README.md                          # Quick start & overview
├── IMPLEMENTATION_GUIDE.md            # This file — detailed implementation docs
├── DEVELOPER_GUIDE.md                 # Step-by-step developer setup guide
├── setup.sh                           # One-click setup script
├── docker-compose.yml                 # Docker orchestration (Oracle + Backend + Frontend)
├── postman_collection.json            # Postman API test collection
│
├── database/                          # ── ORACLE PL/SQL LAYER ──
│   ├── schema.sql                     # DDL: 6 tables + indexes + constraints
│   ├── stored_procedures.sql          # PL/SQL Package: pkg_dispute (spec + body)
│   ├── triggers.sql                   # 3 audit triggers
│   ├── audit_tables.sql               # Lock table + 2 reporting views
│   └── seed_data.sql                  # 5 customers, 5 accounts, 10 transactions
│
├── backend/                           # ── SPRING BOOT LAYER ──
│   ├── pom.xml                        # Maven config (Spring Boot 3.2 + ojdbc11)
│   ├── Dockerfile                     # Multi-stage build (Maven → JRE)
│   └── src/main/
│       ├── resources/
│       │   └── application.properties # Oracle JDBC connection config
│       └── java/com/hackathon/dispute/
│           ├── DisputeOrchestratorApplication.java   # Spring Boot main class
│           ├── config/
│           │   └── CorsConfig.java                   # CORS for frontend
│           ├── controller/
│           │   └── DisputeController.java            # REST endpoints (7 routes)
│           ├── repository/
│           │   └── DisputeRepository.java            # JDBC + stored proc calls
│           ├── model/
│           │   ├── Customer.java                     # Customer POJO
│           │   ├── Dispute.java                      # Dispute POJO
│           │   ├── DisputeEvent.java                 # Audit event POJO
│           │   ├── Refund.java                       # Refund POJO
│           │   └── Transaction.java                  # Transaction POJO
│           └── dto/
│               ├── CreateDisputeRequest.java         # Create dispute input
│               ├── DecisionRequest.java              # Decision input
│               └── RefundRequest.java                # Refund input
│
├── frontend/                          # ── REACT LAYER ──
│   ├── package.json                   # npm deps (React, Vite, Tailwind, Axios)
│   ├── Dockerfile                     # Multi-stage build (Node → Nginx)
│   ├── nginx.conf                     # Nginx config with /api proxy
│   ├── vite.config.js                 # Vite dev server + proxy config
│   ├── tailwind.config.js             # TailwindCSS config
│   ├── postcss.config.js              # PostCSS plugins
│   ├── index.html                     # HTML entry point
│   └── src/
│       ├── main.jsx                   # React DOM root + BrowserRouter
│       ├── App.jsx                    # Layout + routes + navigation
│       ├── api.js                     # Axios API client (all HTTP calls)
│       ├── styles/
│       │   └── main.css               # Tailwind imports
│       └── components/
│           ├── Dashboard.jsx          # Stats cards + recent disputes table
│           ├── CreateDispute.jsx      # Create dispute form
│           ├── DisputeList.jsx        # Searchable dispute table
│           ├── DisputeDetail.jsx      # Detail view + actions + event timeline
│           └── DbHealth.jsx           # Database connectivity check
│
└── tests/                             # ── TEST LAYER ──
    ├── test_api.sh                    # curl-based REST API tests
    ├── test_database.sql              # Oracle PL/SQL unit tests
    └── test_integration.sh            # End-to-end lifecycle test
```

---

## 6. Database Layer — Oracle PL/SQL

### 6.1 Tables (schema.sql)

| Table            | Purpose                           | Key Columns                                      |
|------------------|-----------------------------------|--------------------------------------------------|
| `customer`       | Customer master data              | `cust_id`, `name`, `kyc_status` (NONE/PARTIAL/FULL) |
| `account`        | Customer bank accounts            | `acct_id`, `cust_id`, `status`, `balance`        |
| `txn`            | Transactions against accounts     | `txn_id`, `acct_id`, `amount`, `merchant`, `status` |
| `dispute`        | Dispute records                   | `dispute_id`, `txn_id`, `cust_id`, `dispute_type`, `claim_amount`, `status` |
| `dispute_event`  | Immutable audit trail             | `event_id`, `dispute_id`, `event_type`, `actor`, `notes` |
| `refund`         | Refund records                    | `refund_id`, `dispute_id`, `refund_amount`, `refund_status`, `reference_no` |

**Data flow:** `customer` → `account` → `txn` → `dispute` → `dispute_event` / `refund`

### 6.2 PL/SQL Package: pkg_dispute (stored_procedures.sql)

This is the **heart of the application**. All business logic is here.

#### Package Specification (Interface)

Declares 3 functions + 3 procedures + 1 constant:

```sql
PACKAGE pkg_dispute AS
  c_auto_approve_threshold CONSTANT NUMBER := 5000;
  FUNCTION  fn_eligibility_window(p_dispute_type) RETURN NUMBER;
  FUNCTION  fn_risk_score(p_cust_id, p_txn_id) RETURN NUMBER;
  FUNCTION  fn_check_eligibility(p_txn_id, p_cust_id, p_dispute_type, p_claim_amount) RETURN VARCHAR2;
  PROCEDURE sp_create_dispute(IN..., OUT p_dispute_id, OUT p_status, OUT p_message);
  PROCEDURE sp_decide_dispute(IN..., OUT p_message);
  PROCEDURE sp_issue_refund(IN..., OUT p_refund_id, OUT p_message);
END;
```

#### Functions — What Each Does

| Function | Input | Output | Logic |
|----------|-------|--------|-------|
| `fn_eligibility_window` | dispute_type | days (NUMBER) | DUPLICATE_CHARGE→30, SERVICE_NOT_DELIVERED→15, WRONG_AMOUNT→7, FRAUD_SUSPECTED→60 |
| `fn_risk_score` | cust_id, txn_id | score 0-100 | KYC factor (NONE=+40, PARTIAL=+20) + Account status (SUSPENDED=+25) + Txn amount (>10K=+15) + Dispute history (≥3 in 90d=+20) |
| `fn_check_eligibility` | txn_id, cust_id, type, amount | 'ELIGIBLE' or error string | Runs 7 validation checks sequentially (see flowchart above) |

#### Procedures — What Each Does

| Procedure | What It Does | DB Operations |
|-----------|-------------|---------------|
| `sp_create_dispute` | Validates eligibility, calculates risk, determines routing, creates dispute | INSERT dispute + INSERT dispute_event + COMMIT |
| `sp_decide_dispute` | Applies APPROVE/REJECT/MANUAL_REVIEW decision | SELECT FOR UPDATE + UPDATE dispute + INSERT dispute_event + COMMIT |
| `sp_issue_refund` | Issues refund for approved disputes, credits account | SELECT FOR UPDATE + UPDATE dispute + INSERT refund + UPDATE account.balance + UPDATE refund + UPDATE dispute + INSERT dispute_event + COMMIT |

### 6.3 Triggers (triggers.sql)

| Trigger | Fires On | What It Does |
|---------|----------|-------------|
| `trg_dispute_status_audit` | AFTER UPDATE OF status ON dispute | Inserts STATUS_CHANGE event into dispute_event |
| `trg_dispute_updated_at` | BEFORE UPDATE ON dispute | Sets `updated_at = SYSTIMESTAMP` |
| `trg_refund_audit` | AFTER INSERT ON refund | Inserts REFUND_{status} event into dispute_event |

### 6.4 Views & Lock Table (audit_tables.sql)

| Object | Purpose |
|--------|---------|
| `dispute_lock` | Concurrency control table for dispute processing |
| `v_dispute_audit_trail` | Joined view: dispute + customer + txn + events |
| `v_refund_summary` | Joined view: refund + dispute + customer |

### 6.5 Seed Data (seed_data.sql)

| Data | Records | Details |
|------|---------|---------|
| Customers | 5 | KYC: 3 FULL, 1 PARTIAL, 1 NONE |
| Accounts | 5 | 4 ACTIVE, 1 SUSPENDED |
| Transactions | 10 | 7 SETTLED, 1 REVERSED, 1 CHARGEBACK_DONE, various amounts and merchants |

---

## 7. Backend Layer — Spring Boot

### 7.1 Application Entry (DisputeOrchestratorApplication.java)

Standard `@SpringBootApplication` main class. Spring Boot auto-configures:
- Embedded Tomcat on port 8080
- HikariCP connection pool for Oracle
- Spring JDBC template

### 7.2 Configuration

**application.properties:**
- Oracle JDBC URL: `jdbc:oracle:thin:@localhost:1521/FREEPDB1`
- Driver: `oracle.jdbc.OracleDriver`
- HikariCP pool: min 2, max 10

**CorsConfig.java:**
- Allows all origins on `/api/**` for frontend access

### 7.3 Controller (DisputeController.java)

**What it does:** Maps HTTP requests to repository calls. Contains zero business logic — just request validation, calling the repository, and formatting responses.

| Method | Endpoint | What Controller Does |
|--------|----------|---------------------|
| `POST /api/disputes` | Validates required fields → calls `repo.createDispute()` → returns 201 or 422 |
| `GET /api/disputes` | Extracts `custId`/`status` params → calls `repo.searchDisputes()` → returns list |
| `GET /api/disputes/{id}` | Calls `repo.findDisputeById()` + `findTransactionById()` + `findEventsByDisputeId()` + `findRefundsByDisputeId()` → returns full detail |
| `POST /api/disputes/{id}/decision` | Validates decision field → calls `repo.decideDispute()` → returns updated dispute |
| `POST /api/disputes/{id}/refund` | Calls `repo.issueRefund()` → returns dispute + refund details |
| `GET /api/health/db` | Calls `repo.checkDbConnectivity()` + `repo.getTableCounts()` → returns status |
| `GET /api/customers` | Calls `repo.findAllCustomers()` → returns list |
| `GET /api/transactions` | Calls `repo.findTransactions(custId)` → returns list |

### 7.4 Repository (DisputeRepository.java)

**What it does:** The bridge between Java and Oracle. Contains:

- **Row Mappers** — Convert JDBC ResultSet rows into Java POJOs (Dispute, Transaction, Customer, DisputeEvent, Refund)
- **Stored Procedure Calls** — Use `SimpleJdbcCall` with `.withCatalogName("pkg_dispute")` to call Oracle PL/SQL package procedures
- **Query Methods** — Standard `JdbcTemplate.query()` for SELECT operations

**How stored procedure calls work:**

```java
SimpleJdbcCall call = new SimpleJdbcCall(jdbc)
    .withCatalogName("pkg_dispute")        // Oracle package name
    .withProcedureName("sp_create_dispute") // Procedure name
    .withoutProcedureColumnMetaDataAccess() // Skip metadata lookup
    .declareParameters(
        new SqlParameter("p_txn_id", Types.NUMERIC),       // IN param
        new SqlOutParameter("p_dispute_id", Types.NUMERIC)  // OUT param
    );
Map<String, Object> result = call.execute(params);
Integer disputeId = (Integer) result.get("p_dispute_id");   // Read OUT param
```

### 7.5 Models (model/*.java)

Simple POJOs with getters/setters. No JPA annotations — we use raw JDBC.

| Model | Maps To | Key Fields |
|-------|---------|------------|
| `Customer.java` | `customer` table | custId, name, kycStatus |
| `Dispute.java` | `dispute` table | disputeId, txnId, custId, disputeType, claimAmount, status |
| `Transaction.java` | `txn` table | txnId, acctId, amount, merchant, status |
| `DisputeEvent.java` | `dispute_event` table | eventId, disputeId, eventType, actor, notes |
| `Refund.java` | `refund` table | refundId, disputeId, refundAmount, refundStatus, referenceNo |

### 7.6 DTOs (dto/*.java)

Request body objects for incoming JSON:

| DTO | Used By | Fields |
|-----|---------|--------|
| `CreateDisputeRequest` | `POST /api/disputes` | txnId, custId, disputeType, claimAmount, actor |
| `DecisionRequest` | `POST /api/disputes/{id}/decision` | decision, actor |
| `RefundRequest` | `POST /api/disputes/{id}/refund` | actor |

---

## 8. Frontend Layer — React

### 8.1 Entry Point & Routing

**main.jsx** — Creates React root, wraps with `BrowserRouter`
**App.jsx** — Defines layout (header + navigation) and routes:

| Route | Component | Screen |
|-------|-----------|--------|
| `/` | `Dashboard` | Stats overview + recent disputes |
| `/create` | `CreateDispute` | Dispute creation form |
| `/disputes` | `DisputeList` | Filterable dispute table |
| `/disputes/:id` | `DisputeDetail` | Full detail + actions + timeline |
| `/health` | `DbHealth` | Database connectivity check |

### 8.2 API Client (api.js)

Centralized Axios instance. All HTTP calls go through here:

```javascript
const api = axios.create({ baseURL: '/api' })

export const createDispute = (data) => api.post('/disputes', data)
export const searchDisputes = (params) => api.get('/disputes', { params })
export const getDispute = (id) => api.get(`/disputes/${id}`)
export const decideDispute = (id, data) => api.post(`/disputes/${id}/decision`, data)
export const issueRefund = (id, data) => api.post(`/disputes/${id}/refund`, data)
export const healthDb = () => api.get('/health/db')
export const getCustomers = () => api.get('/customers')
export const getTransactions = (custId) => api.get('/transactions', { params: { custId } })
```

### 8.3 Components — What Each Does

#### Dashboard.jsx
- **On load:** Fetches all disputes + DB health status in parallel
- **Displays:** 4 stat cards (Total, Pending, Approved, Rejected) + DB status banner + recent disputes table
- **Actions:** Click dispute row → navigates to detail page; Refresh button to reload

#### CreateDispute.jsx
- **On load:** Fetches customer list from `/api/customers`
- **On customer select:** Fetches transactions for that customer from `/api/transactions?custId=X`
- **Form fields:** Customer (dropdown), Transaction (dropdown), Dispute Type (dropdown), Claim Amount (number), Actor (text)
- **On submit:** Sends `POST /api/disputes` → shows success message with link to detail, or error message
- **Dropdown options for type:** DUPLICATE_CHARGE, SERVICE_NOT_DELIVERED, WRONG_AMOUNT, FRAUD_SUSPECTED

#### DisputeList.jsx
- **On load:** Fetches all disputes
- **Filters:** Customer ID (number input), Status (dropdown: all statuses)
- **Search button:** Re-fetches with filter params
- **Table columns:** ID, Customer, Txn ID, Type, Amount, Status (color-coded badge), Created date
- **Actions:** Click ID → navigates to detail page

#### DisputeDetail.jsx
- **On load:** Fetches full dispute detail (dispute + transaction + events + refunds)
- **Displays 4 sections:**
  1. **Dispute Info** — type, amount, customer, txn, dates
  2. **Transaction Info** — amount, merchant, status, date
  3. **Actions** (conditional):
     - If status = CREATED or PENDING_REVIEW → Show Approve/Reject/Manual Review buttons
     - If status = APPROVED → Show "Issue Refund" button
     - Otherwise → No action buttons
  4. **Event Timeline** — chronological list of all events (creation, decisions, refunds)
  5. **Refunds** — refund cards with amount, reference, status
- **On action click:** Calls respective API → refreshes page

#### DbHealth.jsx
- **On load:** Calls `GET /api/health/db`
- **Displays:** UP/DOWN status banner + table showing record counts per table (customer, account, txn, dispute, dispute_event, refund)
- **Refresh button:** Re-checks health

---

## 9. REST API Contract

### POST /api/disputes — Create Dispute

**Request:**
```json
{
  "txnId": 1001,
  "custId": 1,
  "disputeType": "DUPLICATE_CHARGE",
  "claimAmount": 2500.00,
  "actor": "CUSTOMER"
}
```

**Success Response (201):**
```json
{
  "dispute": {
    "disputeId": 1, "txnId": 1001, "custId": 1,
    "disputeType": "DUPLICATE_CHARGE", "claimAmount": 2500.00,
    "status": "CREATED", "createdAt": "...", "updatedAt": "..."
  },
  "message": "Dispute created successfully. Risk score: 10"
}
```

**Eligibility Failure (422):**
```json
{ "error": "TXN_ALREADY_CHARGEBACK_DONE", "status": "REJECTED" }
```

### GET /api/disputes?custId=1&status=CREATED — Search

**Response (200):**
```json
{ "disputes": [ { ... }, { ... } ], "count": 2 }
```

### GET /api/disputes/{id} — Detail

**Response (200):**
```json
{
  "dispute": { "disputeId": 1, "status": "APPROVED", ... },
  "transaction": { "txnId": 1001, "amount": 2500, "merchant": "Amazon", ... },
  "events": [ { "eventType": "DISPUTE_CREATED", "actor": "CUSTOMER", ... } ],
  "refunds": []
}
```

### POST /api/disputes/{id}/decision — Decide

**Request:**
```json
{ "decision": "APPROVE", "actor": "AGENT" }
```

**Response (200):**
```json
{
  "dispute": { "disputeId": 1, "status": "APPROVED", ... },
  "message": "Decision applied: APPROVED"
}
```

### POST /api/disputes/{id}/refund — Refund

**Request:**
```json
{ "actor": "AGENT" }
```

**Response (200):**
```json
{
  "dispute": { "disputeId": 1, "status": "REFUNDED", ... },
  "refunds": [ { "refundId": 1, "refundAmount": 2500, "refundStatus": "COMPLETED", "referenceNo": "REF-..." } ],
  "message": "Refund completed. Reference: REF-..., Amount: 2500"
}
```

### GET /api/health/db — Health Check

**Response (200):**
```json
{
  "status": "UP",
  "database": "Oracle",
  "tables": { "customer": 5, "account": 5, "txn": 10, "dispute": 0, "dispute_event": 0, "refund": 0 }
}
```

---

## 10. Business Rules Reference

All rules are implemented **inside Oracle PL/SQL** (not in Java or React).

### Eligibility Rules (fn_check_eligibility)

| # | Rule | Check | Rejection Message |
|---|------|-------|-------------------|
| 1 | Valid dispute type | Type must be one of 4 allowed values | `INVALID_DISPUTE_TYPE` |
| 2 | Txn ownership | Txn must exist and belong to customer's account | `TXN_NOT_FOUND_OR_NOT_OWNED` |
| 3 | Txn not reversed | Txn status must not be REVERSED or CHARGEBACK_DONE | `TXN_ALREADY_REVERSED` |
| 4 | Account active | Account must be ACTIVE | `ACCOUNT_SUSPENDED` |
| 5 | Time window | Days since txn ≤ eligibility window for type | `OUTSIDE_ELIGIBILITY_WINDOW` |
| 6 | Amount valid | Claim amount ≤ transaction amount | `CLAIM_EXCEEDS_TXN_AMOUNT` |
| 7 | No duplicate | No existing active dispute on same txn | `DUPLICATE_ACTIVE_DISPUTE` |

### Routing Rules (sp_create_dispute)

| Condition | Initial Status | Reason |
|-----------|---------------|--------|
| type = FRAUD_SUSPECTED | PENDING_REVIEW | Fraud always needs manual review |
| KYC ≠ FULL | PENDING_REVIEW | Incomplete KYC = higher risk |
| claim > ₹5,000 | PENDING_REVIEW | High-value needs review |
| risk score > 50 | PENDING_REVIEW | High risk needs review |
| Otherwise | CREATED | Safe for auto-processing |

### Risk Score Calculation (fn_risk_score)

| Factor | Condition | Points |
|--------|-----------|--------|
| KYC Status | NONE | +40 |
| KYC Status | PARTIAL | +20 |
| KYC Status | FULL | +0 |
| Account Status | SUSPENDED | +25 |
| Account Status | CLOSED | +30 |
| Txn Amount | > ₹10,000 | +15 |
| Txn Amount | > ₹5,000 | +10 |
| Dispute History (90 days) | ≥ 3 disputes | +20 |
| Dispute History (90 days) | ≥ 1 dispute | +10 |
| **Maximum** | | **100** |

---

## 11. Testing Strategy

### Database Tests (tests/test_database.sql)

Run via: `sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @tests/test_database.sql`

Tests all 3 functions and 3 procedures via anonymous PL/SQL blocks. Verifies:
- Tables exist
- Seed data loaded
- fn_eligibility_window returns correct days
- fn_risk_score returns expected scores for different profiles
- fn_check_eligibility passes/fails correctly for various scenarios
- sp_create_dispute creates dispute and logs event
- sp_decide_dispute transitions status correctly
- sp_issue_refund creates refund and credits account
- Audit trail is complete

### API Tests (tests/test_api.sh)

Run via: `bash tests/test_api.sh`

Tests all REST endpoints with curl. Validates HTTP status codes for:
- Health check (200)
- Customer/transaction listing (200)
- Dispute creation — valid (201) and invalid (400/422)
- Search with filters (200)
- Dispute detail (200) and not-found (404)
- Decision (200) and refund (200)

### Integration Tests (tests/test_integration.sh)

Run via: `bash tests/test_integration.sh`

Full lifecycle test: health check → create dispute → get detail → approve → issue refund → verify final state. All in one script.

### Postman Collection (postman_collection.json)

Import into Postman. Contains 10 pre-configured requests covering all endpoints with sample data.
