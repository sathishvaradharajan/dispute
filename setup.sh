#!/bin/bash
# setup.sh - Smart Dispute & Refund Orchestrator Setup Script
# ============================================================

set -e

echo "=========================================="
echo " Smart Dispute & Refund Orchestrator"
echo " Setup Script"
echo "=========================================="

# ── Option 1: Docker Compose (recommended) ───
if command -v docker &> /dev/null && command -v docker-compose &> /dev/null; then
    echo ""
    echo "[1/3] Starting services with Docker Compose..."
    docker-compose up -d --build

    echo ""
    echo "[2/3] Waiting for Oracle DB to be ready (this may take 2-3 minutes)..."
    sleep 120

    echo ""
    echo "[3/3] Verifying services..."
    echo "  Backend:  http://localhost:8080/api/health/db"
    echo "  Frontend: http://localhost:3000"
    echo ""
    echo "Setup complete! Open http://localhost:3000 in your browser."
    exit 0
fi

echo ""
echo "Docker not found. Please set up manually:"
echo ""
echo "── Manual Setup ──────────────────────────"
echo ""
echo "1. Oracle DB Setup (Oracle Free/XE 19c+):"
echo "   -- Connect as SYSDBA and create user:"
echo "   sqlplus sys/oraclepass@//localhost:1521/FREEPDB1 as sysdba"
echo "   CREATE USER dispute_user IDENTIFIED BY dispute_pass QUOTA UNLIMITED ON USERS;"
echo "   GRANT CONNECT, RESOURCE, CREATE VIEW, CREATE PROCEDURE, CREATE TRIGGER TO dispute_user;"
echo "   EXIT;"
echo ""
echo "   -- Load scripts as dispute_user:"
echo "   sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @database/schema.sql"
echo "   sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @database/stored_procedures.sql"
echo "   sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @database/triggers.sql"
echo "   sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @database/audit_tables.sql"
echo "   sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 @database/seed_data.sql"
echo ""
echo "2. Backend (Spring Boot):"
echo "   cd backend"
echo "   mvn spring-boot:run"
echo ""
echo "3. Frontend (React):"
echo "   cd frontend"
echo "   npm install"
echo "   npm run dev"
echo ""
echo "4. Access:"
echo "   Backend:  http://localhost:8080/api/health/db"
echo "   Frontend: http://localhost:3000"
