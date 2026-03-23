# Smart Dispute & Refund Orchestrator — Developer Guide

Complete step-by-step instructions to set up, run, and test the entire project. Follow the steps in order — copy-paste each command and you should have the full application running end-to-end.

---

## Prerequisites

### macOS

| Tool                            | Version | Install Command               | Check Command            |
| ------------------------------- | ------- | ----------------------------- | ------------------------ |
| **Homebrew**                    | latest  | [brew.sh](https://brew.sh)    | `brew --version`         |
| **Docker CLI**                  | 20+     | `brew install docker`         | `docker --version`       |
| **Docker Compose**              | 2.0+    | `brew install docker-compose` | `docker compose version` |
| **Colima**                      | 0.5+    | `brew install colima`         | `colima version`         |
| **Java JDK** (manual mode only) | 17+     | `brew install openjdk@17`     | `java -version`          |
| **Maven** (manual mode only)    | 3.8+    | `brew install maven`          | `mvn -version`           |
| **Node.js** (manual mode only)  | 18+     | `brew install node@18`        | `node -v`                |

> **Why Colima?** Docker Desktop allocates only ~2GB RAM by default. Oracle Free DB needs **at least 4GB** and will crash with `ORA-03113` / exit code 41 if memory is insufficient. Colima lets you configure memory from the CLI — no GUI needed.

### Windows

| Tool                            | Version | Install Method                                                                             | Check Command      |
| ------------------------------- | ------- | ------------------------------------------------------------------------------------------ | ------------------ |
| **WSL2**                        | latest  | `wsl --install` (PowerShell as Admin)                                                      | `wsl --status`     |
| **Docker Desktop**              | 4.0+    | [docker.com/products/docker-desktop](https://www.docker.com/products/docker-desktop/)      | `docker --version` |
| **Git**                         | 2.30+   | [git-scm.com](https://git-scm.com/download/win) or `winget install Git.Git`                | `git --version`    |
| **curl**                        | any     | Built into Windows 10+ / PowerShell                                                        | `curl --version`   |
| **Java JDK** (manual mode only) | 17+     | [adoptium.net](https://adoptium.net/) or `winget install EclipseAdoptium.Temurin.17.JDK`   | `java -version`    |
| **Maven** (manual mode only)    | 3.8+    | [maven.apache.org](https://maven.apache.org/download.cgi) or `winget install Apache.Maven` | `mvn -version`     |
| **Node.js** (manual mode only)  | 18+     | [nodejs.org](https://nodejs.org/) or `winget install OpenJS.NodeJS.LTS`                    | `node -v`          |

> **Important for Windows:** Docker Desktop must use the **WSL2 backend** (not Hyper-V) and must be configured with **at least 4GB RAM** (6GB recommended). See Step 2 in the Windows setup below.

---

## Option A: End-to-End Setup — macOS with Docker Compose + Colima (Recommended)

This is the **fastest path** — 6 steps from zero to a fully running application.

### Step 1: Install prerequisites

```bash
# Install Docker CLI, Docker Compose, and Colima (skip if already installed)
brew install colima docker docker-compose
```

Verify installation:

```bash
colima version
docker --version
docker compose version
```

### Step 2: Start Colima with sufficient resources

Oracle Free DB requires **at least 4GB RAM**. We allocate 6GB to be safe.

```bash
# If Docker Desktop is running, stop it first
docker desktop stop 2>/dev/null || true

# Start Colima with 6GB RAM, 4 CPUs, 100GB disk
colima start --cpu 4 --memory 6 --disk 100
```

Verify Colima is running with correct resources:

```bash
colima list
# Expected output:
# PROFILE    STATUS     ARCH       CPUS    MEMORY    DISK      RUNTIME    ADDRESS
# default    Running    aarch64    4       6GiB      100GiB    docker

docker info 2>&1 | grep "Total Memory"
# Expected: Total Memory: ~5.7GiB (must be 4GB+)
```

> **Already have Colima running with less memory?** Stop and restart it:
>
> ```bash
> colima stop
> colima start --cpu 4 --memory 6 --disk 100
> ```

### Step 3: Clone and navigate to the project

```bash
git clone <repository-url>
cd smart-dispute-orchestrator
```

### Step 4: Start all services with Docker Compose

```bash
docker-compose up -d --build
```

This builds and starts 3 containers:

| Container          | Image                         | Port | Purpose         |
| ------------------ | ----------------------------- | ---- | --------------- |
| `dispute-oracle`   | `gvenzl/oracle-free:23-slim`  | 1521 | Oracle Database |
| `dispute-backend`  | Custom (Spring Boot + JRE 17) | 8080 | REST API server |
| `dispute-frontend` | Custom (React + Nginx)        | 3000 | Web UI          |

Wait for Oracle to become healthy (**2-3 minutes** on first run):

```bash
# Watch Oracle logs — wait for "DATABASE IS READY TO USE!"
docker-compose logs -f oracle
# Press Ctrl+C to stop watching once you see the READY message

# Confirm all 3 containers are up and healthy
docker-compose ps
# Expected: all 3 containers showing "Up" / "healthy"
```

### Step 5: Load the database schema and seed data

The Docker volume mount init scripts may not always populate the `dispute_user` schema reliably. **Always run this step** to ensure the database is fully set up:

```bash
# Load all 5 SQL scripts in order (run from project root)
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/schema.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/stored_procedures.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/triggers.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/audit_tables.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/seed_data.sql
```

You should see `Table created`, `Package created`, `Package body created`, `Trigger created`, and `1 row created` messages for each script respectively.

### Step 6: Verify the application is running

```bash
# 1. Test backend health + database connectivity
curl -s http://localhost:8080/api/health/db | python3 -m json.tool
# Expected:
# {
#     "status": "UP",
#     "database": "Oracle",
#     "tables": {
#         "customer": 5,
#         "account": 5,
#         "txn": 10,
#         "dispute": 0,
#         "dispute_event": 0,
#         "refund": 0
#     }
# }

# 2. Test API — list customers
curl -s http://localhost:8080/api/customers | python3 -m json.tool
# Expected: JSON with 5 customers (Arjun Mehta, Priya Sharma, etc.)

# 3. Open the frontend in your browser
open http://localhost:3000
```

**The application is now fully running.** You should see the Dashboard with navigation to Create Dispute, Dispute List, and DB Health.

### Stopping and restarting

```bash
# Stop all containers (data preserved)
docker-compose down

# Stop and delete all data (clean start)
docker-compose down -v

# Restart after stopping
docker-compose up -d
# Then re-run Step 5 if you used "down -v"

# Stop Colima entirely (when done for the day)
colima stop
```

### Quick-start cheat sheet (returning developers)

If you've already done the initial setup, just run:

```bash
colima start --cpu 4 --memory 6 --disk 100
cd smart-dispute-orchestrator
docker-compose up -d
# Wait 2-3 min for Oracle, then:
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/schema.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/stored_procedures.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/triggers.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/audit_tables.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/seed_data.sql
curl -s http://localhost:8080/api/health/db | python3 -m json.tool
open http://localhost:3000
```

---

## Option A-Win: End-to-End Setup — Windows with Docker Compose + Docker Desktop

This is the equivalent of Option A for Windows developers. 6 steps from zero to a fully running application.

### Step 1: Install prerequisites

Open **PowerShell as Administrator**:

```powershell
# Install WSL2 (required for Docker Desktop — restart PC if prompted)
wsl --install

# Install Docker Desktop (download from https://www.docker.com/products/docker-desktop/)
# OR use winget:
winget install Docker.DockerDesktop

# Install Git (if not already installed)
winget install Git.Git
```

**Restart your PC** after WSL2 installation if prompted.

Verify installation (open a **new** PowerShell or Command Prompt):

```powershell
docker --version
docker compose version
git --version
```

### Step 2: Configure Docker Desktop with sufficient memory

Oracle Free DB requires **at least 4GB RAM**. Docker Desktop defaults to ~2GB which is **not enough**.

**Option 1 — Configure via WSL2 `.wslconfig` (recommended):**

Create or edit the file `C:\Users\<YourUsername>\.wslconfig`:

```ini
[wsl2]
memory=6GB
processors=4
swap=2GB
```

Then restart WSL2:

```powershell
wsl --shutdown
# Restart Docker Desktop from Start Menu or system tray
```

**Option 2 — Configure via Docker Desktop GUI:**

1. Open **Docker Desktop**
2. Click **Settings** (gear icon) → **Resources**
3. If you see the memory slider: set it to **6GB** (or higher)
4. Click **Apply & restart**

> **Note:** If you're using the WSL2 backend (recommended), Docker Desktop may not show the memory slider. In that case, use the `.wslconfig` method above.

Verify memory allocation:

```powershell
docker info 2>&1 | findstr "Total Memory"
# Expected: Total Memory: ~5.7GiB (must be 4GB+)
```

### Step 3: Clone and navigate to the project

```powershell
git clone <repository-url>
cd smart-dispute-orchestrator
```

### Step 4: Start all services with Docker Compose

```powershell
docker-compose up -d --build
```

This builds and starts 3 containers:

| Container          | Image                         | Port | Purpose         |
| ------------------ | ----------------------------- | ---- | --------------- |
| `dispute-oracle`   | `gvenzl/oracle-free:23-slim`  | 1521 | Oracle Database |
| `dispute-backend`  | Custom (Spring Boot + JRE 17) | 8080 | REST API server |
| `dispute-frontend` | Custom (React + Nginx)        | 3000 | Web UI          |

Wait for Oracle to become healthy (**2-3 minutes** on first run):

```powershell
# Watch Oracle logs — wait for "DATABASE IS READY TO USE!"
docker-compose logs -f oracle
# Press Ctrl+C to stop watching once you see the READY message

# Confirm all 3 containers are up and healthy
docker-compose ps
```

### Step 5: Load the database schema and seed data

The Docker volume mount init scripts may not always populate the `dispute_user` schema reliably. **Always run this step** to ensure the database is fully set up.

**Using PowerShell:**

```powershell
Get-Content database\schema.sql | docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1
Get-Content database\stored_procedures.sql | docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1
Get-Content database\triggers.sql | docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1
Get-Content database\audit_tables.sql | docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1
Get-Content database\seed_data.sql | docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1
```

**Using Command Prompt (cmd):**

```cmd
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database\schema.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database\stored_procedures.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database\triggers.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database\audit_tables.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database\seed_data.sql
```

**Using Git Bash / WSL terminal:**

```bash
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/schema.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/stored_procedures.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/triggers.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/audit_tables.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/seed_data.sql
```

You should see `Table created`, `Package created`, `Package body created`, `Trigger created`, and `1 row created` messages for each script respectively.

### Step 6: Verify the application is running

**Using PowerShell:**

```powershell
# 1. Test backend health + database connectivity
curl -s http://localhost:8080/api/health/db | python -m json.tool
# Expected:
# {
#     "status": "UP",
#     "database": "Oracle",
#     "tables": {
#         "customer": 5,
#         "account": 5,
#         "txn": 10,
#         "dispute": 0,
#         "dispute_event": 0,
#         "refund": 0
#     }
# }

# 2. Test API — list customers
curl -s http://localhost:8080/api/customers | python -m json.tool
# Expected: JSON with 5 customers (Arjun Mehta, Priya Sharma, etc.)

# 3. Open the frontend in your browser
Start-Process "http://localhost:3000"
```

**The application is now fully running.** You should see the Dashboard with navigation to Create Dispute, Dispute List, and DB Health.

### Stopping and restarting (Windows)

```powershell
# Stop all containers (data preserved)
docker-compose down

# Stop and delete all data (clean start)
docker-compose down -v

# Restart after stopping
docker-compose up -d
# Then re-run Step 5 if you used "down -v"
```

### Quick-start cheat sheet — Windows (returning developers)

Open PowerShell, ensure Docker Desktop is running, then:

```powershell
cd smart-dispute-orchestrator
docker-compose up -d
# Wait 2-3 min for Oracle, then:
Get-Content database\schema.sql | docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1
Get-Content database\stored_procedures.sql | docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1
Get-Content database\triggers.sql | docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1
Get-Content database\audit_tables.sql | docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1
Get-Content database\seed_data.sql | docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1
curl -s http://localhost:8080/api/health/db | python -m json.tool
Start-Process "http://localhost:3000"
```

---

## Option B: Run Each Layer Manually (Development Mode)

Use this when you want hot-reload and debugging.

> **Note:** If using Docker for the Oracle DB in this mode, you still need Colima (or Docker Desktop with 4GB+ RAM). Ensure Colima is running first:
>
> ```bash
> colima start --cpu 4 --memory 6 --disk 100
> ```

### Step 1: Set Up Oracle Database

#### Option B1: Oracle via Docker (easiest)

```bash
docker run -d \
  --name dispute-oracle \
  -p 1521:1521 \
  -e ORACLE_PASSWORD=oraclepass \
  -e APP_USER=dispute_user \
  -e APP_USER_PASSWORD=dispute_pass \
  gvenzl/oracle-free:23-slim
```

Wait 2-3 minutes, then verify:

```bash
docker logs dispute-oracle | tail -5
# Look for: DATABASE IS READY TO USE!
```

#### Option B2: Existing Oracle instance

Connect as SYSDBA and create the user:

```sql
sqlplus sys/YOUR_PASSWORD@//localhost:1521/FREEPDB1 as sysdba

CREATE USER dispute_user IDENTIFIED BY dispute_pass QUOTA UNLIMITED ON USERS;
GRANT CONNECT, RESOURCE, CREATE VIEW, CREATE PROCEDURE, CREATE TRIGGER TO dispute_user;
EXIT;
```

### Step 2: Load Database Scripts

Run each SQL script in order:

```bash
# From project root directory
sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @database/schema.sql
sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @database/stored_procedures.sql
sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @database/triggers.sql
sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @database/audit_tables.sql
sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @database/seed_data.sql
```

**Verify the setup:**

```bash
sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1

SQL> SELECT table_name FROM user_tables ORDER BY table_name;
-- Should list: ACCOUNT, CUSTOMER, DISPUTE, DISPUTE_EVENT, DISPUTE_LOCK, REFUND, TXN

SQL> SELECT object_name, object_type, status FROM user_objects WHERE object_type LIKE 'PACKAGE%';
-- Should show: PKG_DISPUTE  PACKAGE       VALID
--              PKG_DISPUTE  PACKAGE BODY  VALID

SQL> SELECT COUNT(*) FROM customer;
-- Should return: 5

SQL> EXIT;
```

### Step 3: Start Spring Boot Backend

```bash
cd backend

# First time: download dependencies
mvn clean install -DskipTests

# Start the server (port 8080)
mvn spring-boot:run
```

**Verify:**

```bash
curl http://localhost:8080/api/health/db
# {"status":"UP","database":"Oracle","tables":{"customer":5,"account":5,"txn":10,...}}

curl http://localhost:8080/api/customers
# [{"custId":1,"name":"Arjun Mehta","kycStatus":"FULL",...}, ...]
```

Keep this terminal running. The backend is now live.

### Step 4: Start React Frontend

Open a **new terminal**:

```bash
cd frontend

# First time: install dependencies
npm install

# Start dev server (port 3000, auto-proxies /api to :8080)
npm run dev
```

**Verify:** Open **http://localhost:3000** in your browser.

The Vite dev server proxies all `/api/*` requests to `http://localhost:8080` automatically (configured in `vite.config.js`).

---

## Using the Application

### Demo Walkthrough

#### 1. Check Database Health

- Navigate to **DB Health** tab
- Verify status is **UP** and all tables show record counts

#### 2. Create a Dispute (Auto-eligible)

- Navigate to **Create Dispute**
- Select Customer: **Arjun Mehta** (FULL KYC)
- Select Transaction: **Amazon India — ₹2,500** (SETTLED)
- Dispute Type: **DUPLICATE_CHARGE**
- Claim Amount: **2500**
- Actor: **CUSTOMER**
- Click **Submit**
- Expected: Status = `CREATED` (low amount + full KYC + low risk → auto-eligible)

#### 3. Create a Dispute (Manual review)

- Customer: **Arjun Mehta**
- Transaction: **Flipkart — ₹8,500**
- Type: **DUPLICATE_CHARGE**
- Amount: **8500** (> ₹5,000 threshold)
- Expected: Status = `PENDING_REVIEW`

#### 4. Create a Dispute (Fraud — always manual)

- Customer: **Deepak Joshi**
- Transaction: **Tata CLiQ — ₹6,000**
- Type: **FRAUD_SUSPECTED**
- Expected: Status = `PENDING_REVIEW` (fraud always manual)

#### 5. View Disputes

- Navigate to **Disputes** tab
- See all created disputes in the table
- Use filters to narrow by customer or status
- Click a dispute ID to open detail view

#### 6. Approve a Dispute

- Open a dispute with status CREATED or PENDING_REVIEW
- Click **Approve**
- Status changes to `APPROVED`
- Event timeline shows the DECISION_APPROVE event

#### 7. Issue Refund

- On an APPROVED dispute, click **Issue Refund**
- Status changes to `REFUNDED`
- Refund section shows: amount, reference number, COMPLETED status
- Account balance has been credited (verify in DB)

#### 8. Test Rejection Scenarios

- Try creating a dispute for txn 1008 (CHARGEBACK_DONE) → should fail
- Try creating a dispute for customer 4, txn 1007 (SUSPENDED account) → should fail
- Try a claim amount higher than txn amount → should fail

---

## Running Tests

### Database Layer Tests

```bash
sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @tests/test_database.sql
```

Tests all 3 functions and 3 procedures directly in Oracle.

### API Tests

```bash
bash tests/test_api.sh
```

Runs curl commands against all REST endpoints. Reports PASS/FAIL counts.

### End-to-End Integration Test

```bash
bash tests/test_integration.sh
```

Runs the complete lifecycle: create → approve → refund → verify.

### Postman Collection

1. Open Postman
2. Import `postman_collection.json`
3. Set variable `baseUrl` = `http://localhost:8080/api`
4. Run requests in order (Health → Create → Search → Decide → Refund)

---

## Configuration Reference

### Backend (application.properties)

| Property                                     | Default                                     | Description             |
| -------------------------------------------- | ------------------------------------------- | ----------------------- |
| `server.port`                                | 8080                                        | Spring Boot server port |
| `spring.datasource.url`                      | `jdbc:oracle:thin:@localhost:1521/FREEPDB1` | Oracle JDBC URL         |
| `spring.datasource.username`                 | `dispute_user`                              | Oracle username         |
| `spring.datasource.password`                 | `dispute_pass`                              | Oracle password         |
| `spring.datasource.driver-class-name`        | `oracle.jdbc.OracleDriver`                  | JDBC driver             |
| `spring.datasource.hikari.maximum-pool-size` | 10                                          | Max DB connections      |

**Override via environment variables** (Docker Compose does this):

```bash
SPRING_DATASOURCE_URL=jdbc:oracle:thin:@oracle:1521/FREEPDB1
SPRING_DATASOURCE_USERNAME=dispute_user
SPRING_DATASOURCE_PASSWORD=dispute_pass
```

### Frontend (vite.config.js)

| Setting         | Value                            | Description                   |
| --------------- | -------------------------------- | ----------------------------- |
| Dev server port | 3000                             | `server.port: 3000`           |
| API proxy       | `/api` → `http://localhost:8080` | Forwards API calls to backend |

### Docker Compose (docker-compose.yml)

| Service    | Port Mapping | Image                              |
| ---------- | ------------ | ---------------------------------- |
| `oracle`   | 1521:1521    | `gvenzl/oracle-free:23-slim`       |
| `backend`  | 8080:8080    | Custom (Dockerfile in `backend/`)  |
| `frontend` | 3000:80      | Custom (Dockerfile in `frontend/`) |

---

## Troubleshooting

### Oracle container takes too long to start

Oracle Free can take 3-5 minutes on first run. Check logs:

```bash
docker-compose logs -f oracle
```

Wait for `DATABASE IS READY TO USE!` before starting backend.

### Oracle container crashes with exit code 41 (insufficient memory)

The Oracle Free Docker image requires **at least 4GB RAM** allocated to the Docker VM.

**Fix on macOS (Colima):**

```bash
colima stop
colima start --cpu 4 --memory 6 --disk 100
docker-compose down -v
docker-compose up -d --build
# Then re-run Step 5 from Option A to load DB scripts
```

**Fix on Windows (WSL2 `.wslconfig`):**

1. Edit `C:\Users\<YourUsername>\.wslconfig` — set `memory=6GB`
2. Run `wsl --shutdown` in PowerShell
3. Restart Docker Desktop
4. `docker-compose down -v` then `docker-compose up -d --build`

**Fix on macOS/Windows (Docker Desktop GUI):**

1. Open Docker Desktop → Settings → Resources
2. Increase Memory to 6GB → Apply & restart
3. `docker-compose down -v && docker-compose up -d --build`

### Database tables not created (init scripts failed silently)

If the health endpoint returns `"status":"DOWN"` with a "bad SQL grammar" error, the init SQL scripts may not have loaded properly via Docker volume mounts. Manually load them:

```bash
# Load all 5 SQL scripts into the dispute_user schema
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/schema.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/stored_procedures.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/triggers.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/audit_tables.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/seed_data.sql

# Verify
curl http://localhost:8080/api/health/db
# Expected: {"status":"UP","database":"Oracle","tables":{"customer":5,...}}
```

### Backend can't connect to Oracle

1. Verify Oracle is running: `docker ps | grep oracle`
2. Test connection: `sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1`
3. Check `application.properties` has correct URL
4. In Docker Compose, backend uses `oracle:1521` (service name), not `localhost`

### Frontend shows "Network Error"

1. Verify backend is running: `curl http://localhost:8080/api/health/db`
2. In dev mode, ensure Vite proxy is configured (`vite.config.js`)
3. In Docker mode, ensure Nginx proxy is configured (`nginx.conf`)

### PL/SQL package is INVALID

```sql
sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1

SQL> SELECT object_name, status FROM user_objects WHERE object_type LIKE 'PACKAGE%';
-- If status = INVALID:
SQL> ALTER PACKAGE pkg_dispute COMPILE;
SQL> ALTER PACKAGE pkg_dispute COMPILE BODY;
SQL> SHOW ERRORS PACKAGE BODY pkg_dispute;
```

### Port already in use

**macOS / Linux:**

```bash
# Find what's using a port
lsof -i :8080
lsof -i :3000
lsof -i :1521

# Kill the process
kill -9 <PID>
```

**Windows (PowerShell as Administrator):**

```powershell
# Find what's using a port
netstat -ano | findstr :8080
netstat -ano | findstr :3000
netstat -ano | findstr :1521

# Kill the process (replace <PID> with the actual process ID from the last column)
taskkill /PID <PID> /F
```

### Reset everything (clean start)

```bash
docker-compose down -v          # Remove containers + volumes
docker-compose up -d --build    # Rebuild and start fresh
# Then re-run Step 5 from Option A to load DB scripts
```

### Switching between Colima and Docker Desktop

```bash
# Switch to Colima (recommended)
docker desktop stop 2>/dev/null || true
colima start --cpu 4 --memory 6 --disk 100

# Switch back to Docker Desktop
colima stop
open -a Docker   # or: docker desktop start
docker context use desktop-linux
```

> **Tip:** Check which Docker runtime you're connected to:
>
> ```bash
> docker context ls   # shows active context
> colima status       # shows if Colima is running
> ```

---

## Project Conventions

| Convention         | Details                                                                                 |
| ------------------ | --------------------------------------------------------------------------------------- |
| **Business logic** | 100% in Oracle PL/SQL (`pkg_dispute`) — not in Java or React                            |
| **Backend role**   | Thin API layer: validate HTTP input, call stored procs, return JSON                     |
| **Frontend role**  | UI only: render data, collect input, call REST APIs via Axios                           |
| **Audit**          | Every status change and refund is logged in `dispute_event` (via triggers + procedures) |
| **Concurrency**    | `SELECT ... FOR UPDATE` in stored procs to prevent race conditions                      |
| **Error handling** | DB returns error messages as OUT parameters; backend maps to HTTP status codes          |
