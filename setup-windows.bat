@echo off
REM setup-windows.bat - Smart Dispute & Refund Orchestrator Windows Setup Script
REM =============================================================================

echo ==========================================
echo  Smart Dispute and Refund Orchestrator
echo  Windows Setup Script
echo ==========================================

REM ── Check for Docker Desktop ───
docker --version >nul 2>&1
if errorlevel 1 (
    echo.
    echo ❌ Docker not found. Please install Docker Desktop for Windows first:
    echo    https://www.docker.com/products/docker-desktop
    echo.
    echo After installation, make sure Docker Desktop is running and try again.
    pause
    exit /b 1
)

echo.
echo [1/3] Docker Desktop found. Building and starting services...

REM ── Build and start services with Docker Compose ───
docker-compose up -d --build

if errorlevel 1 (
    echo.
    echo ❌ Failed to start services. Please check Docker Desktop is running properly.
    pause
    exit /b 1
)

echo.
echo [2/3] Waiting for Oracle DB to be ready (this may take 2-3 minutes)...

REM Wait for Oracle to be ready
timeout /t 120 /nobreak >nul

echo.
echo [3/3] Verifying services...
echo   Backend:  http://localhost:8080/api/health/db
echo   Frontend: http://localhost:3000
echo.
echo ✅ Setup complete! Open http://localhost:3000 in your browser.
echo.
echo Docker Containers:
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo.
echo Press any key to exit...
pause >nul
