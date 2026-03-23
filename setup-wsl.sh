#!/bin/bash
# setup-wsl.sh - Smart Dispute & Refund Orchestrator WSL2 Setup Script
# =============================================================================

set -e

echo "=========================================="
echo " Smart Dispute & Refund Orchestrator"
echo " WSL2 Setup Script"
echo "=========================================="

# ── Check for Docker ───
if ! command -v docker &> /dev/null; then
    echo ""
    echo "❌ Docker not found. Installing Docker..."
    sudo apt update
    sudo apt install -y docker.io docker-compose docker-compose-plugin
    sudo service docker start
    sudo usermod -aG docker $USER
    echo "Please log out and back in, then run this script again."
    exit 1
fi

# ── Start Docker service ───
sudo service docker start

echo ""
echo "[1/3] Docker ready. Building and starting services..."

# ── Build and start services ───
docker-compose up -d --build

echo ""
echo "[2/3] Waiting for Oracle DB to be ready (this may take 2-3 minutes)..."
sleep 120

# ── Load database scripts ───
echo ""
echo "[3/3] Loading database schema and data..."
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/schema.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/stored_procedures.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/triggers.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/audit_tables.sql
docker exec -i dispute-oracle sqlplus dispute_user/dispute_pass@//localhost:1521/FREEPDB1 < database/seed_data.sql

echo ""
echo "✅ Setup complete! Access the application at:"
echo "  Frontend: http://localhost:3000"
echo "  Backend:  http://localhost:8080/api/health/db"
echo ""
echo "Docker Containers:"
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
