# TestNet Asset Management System
English / [简体中文](./README_CN.md)

## Product Introduction
TestNet Asset Management System is designed to provide comprehensive and efficient internet asset management and monitoring services, building a detailed asset repository. The system helps corporate security teams or penetration testers conduct deep reconnaissance and analysis of target assets, providing continuous risk monitoring from an attacker's perspective. It assists users in keeping track of asset dynamics in real-time, identifying and fixing security vulnerabilities, thereby effectively reducing the attack surface and enhancing overall security defense capabilities.

## Project Screenshots

### Dashboard
![Dashboard](./images/dashboard_en.png)

### Asset Management

#### Subdomain Asset Management
![Subdomain Asset Management](./images/assets1_en.png)

#### Web Asset Management
![Web Asset Management](./images/assets2_en.png)

### Space Engine
![Space Engine](./images/space_engine_en.png)

---

## Features Overview
Currently, TestNet Asset Management System supports the following key features:
- **Project Management**: Manage multiple independent asset projects.
- **Asset Management**: Comprehensive management of companies, domains, subdomains, IPs, ports, Web interfaces, APIs, vulnerabilities, asset tags, blacklists, etc.
- **User Management**: Configure user permissions, role assignments, and access control.
- **Asset Import & Export**: Easy importing and exporting of asset data (supporting Excel and JSON formats).
- **Advanced Search**: Powerful asset topology graphs and multi-dimensional search, supporting graph analysis and force-directed relationship maps.
- **Workflow & DSL Customization**: Support for Tool Spec and Workflow Spec vNext YAML definitions, enabling fully customized scanning scripts and process orchestration.
- **Batch Scanning & Scheduled Tasks**: Support for batch asset scanning and automatically triggered scheduled scan tasks.
- **Node Configuration Customization**: Flexible configuration of distributed multi-nodes with real-time STOMP communication wakeup mechanism.
- **AI Assistant**: Built-in MCP (Model Context Protocol) adapter layer, allowing external AI assistants to retrieve assets and execute tasks more intelligently and efficiently.

---

## Integrated Tools

### 1. Scanning & Reconnaissance Tools
- **Subdomain Scanning**: OneForAll, subfinder
- **Port Scanning**: nmap, naabu, masscan, Rustscan, firewall detection
- **Web Discovery & Screenshotting**: httpx
- **Web Fingerprinting**: TideFinger, xapp
- **Vulnerability Scanning**: nuclei, Xpoc, Afrog
- **Web Sensitive Directory Scanning**: DirSearch, ffuf
- **Web Crawler**: katana
- **Basic Queries**: ICP filing query

### 2. Space Search Engines Integration
- Quick integration with major cyberspace search engines such as Fofa, Hunter, Shodan, Quake, etc.

---

## Installation & Usage

### Installation

```bash
curl -fsSL https://cnb.cool/testnet0/testnet-public/-/git/raw/main/install.sh | bash
```

Please refer to: [Installation Guide](https://testnet.shengkai.wang/deploy/overview) for more detailed installation steps and configuration methods.

### Usage
- **Quick Start**: Refer to: [Quickstart Guide](https://testnet.shengkai.wang/guide/quickstart) to quickly start using TestNet Asset Management System.

### FAQ
Encountered problems during installation or usage? Please check: [FAQ](https://testnet.shengkai.wang/guide/faq) for help.

### Developer Quick Start (Developer Onboarding)

> **Architecture Note**: The TestNet backend has completed full migration from Java/Spring Boot to **Go (`vnext/`)** (verified in TESTNET-5057 / TESTNET-5110); all new development happens in `vnext/`. The legacy `testnet-server/` Java codebase has been removed; all local development, API endpoints (v1 baseline), MCP (`/mcp/v1`), and WebSocket (`/api/ws`) are served by the Go backend in `vnext/`.

#### 1. Start Database Dependency (PostgreSQL 16+)
```bash
docker compose -f docker/docker-compose-dev.yml up -d
# First-time schema initialization (if the database is empty)
psql -h 127.0.0.1 -U root -d testnet -f deploy/testnet-pg.sql
```

#### 2. Start Backend (Go 1.24+, `vnext/`)
```bash
cd vnext
TESTNET_HTTP_ADDR=:8081 \
TESTNET_PG_DSN="postgres://root:root@127.0.0.1:5432/testnet?sslmode=disable" \
TESTNET_V1_LICENSE_ENABLED=false \
TESTNET_CLIENT_SECRET=default-client-secret-for-dev-environment-32chars \
TESTNET_MCP_API_KEY=default-mcp-api-key-for-dev-environment \
go run ./cmd/testnet
```

> Health check: `curl -s http://127.0.0.1:8081/healthz` and `curl -s http://127.0.0.1:8081/readyz`. For containerized deployment of the Go binary, see [`vnext/deploy/README.md`](./vnext/deploy/README.md).

#### 3. Start Frontend (Vue 3.5 & Vite 8)
```bash
cd testnet-web
npm install
npm run dev
```

#### 4. Start Scan Node (Go 1.25+)
```bash
cd testnet-client
go run ./cmd -server http://localhost:8081 -secret default-client-secret-for-dev-environment-32chars -name MyNode --allow-insecure-dev
```

---

## Directory Structure
```text
TestNet/
├── vnext/              # Go backend core service (Go 1.24+, v1 API / MCP / WebSocket / Orchestration)
├── testnet-web/        # Vue 3 frontend management UI (Vite, Naive UI, UnoCSS)
├── testnet-client/     # Go distributed scan client node (Go 1.25+)
├── deploy/             # Deployment layer: testnet.sh / docker-compose.yml / testnet-pg.sql / nginx.conf / certs / version.yml (installer install.sh stays at repo root)
├── testnet-docs/       # VitePress documentation site (bilingual)
├── docs/               # Technical design & integration specifications
├── tests/              # Cross-module API/MCP/Workflow/GUI test suites
└── scripts/            # Development helper scripts
```

---

## Common Commands & Testing Instructions

### 1. Backend (Go, `vnext/`)
```bash
cd vnext
go build ./...              # Build all packages and binaries (cmd/testnet)
go vet ./...                # Static analysis
go test -count=1 ./...      # Run unit tests (set TESTNET_PG_DSN to include real-PG integration tests)
```

### 2. Frontend (Vue 3, `testnet-web/`)
```bash
cd testnet-web
npm run build               # Type-check (vue-tsc -b) + production build (vite build)
npx vitest run              # Run Vitest unit tests (or npm run test:run)
npx eslint src/             # ESLint check (or npm run lint)
npm run format              # Code formatting (Prettier)
```

### 3. Go Scan Node
```bash
cd testnet-client
go build -o testnet-client ./cmd
./testnet-client verify --spec ../testnet-registry/tools/subfinder/1.0.0.yaml --mode offline
./testnet-client validate --spec execution-spec.yaml
./testnet-client test --spec execution-spec.yaml --mock mock.yaml --verbose
```

---

## Sponsor
If this project has helped you, you can sponsor the author to buy a cup of coffee. Thank you for your support!

![Sponsorship QR Code](./images/qrcode.png)

---

## Disclaimer
1. This tool should only be used in enterprise security architecture where sufficient legal authorization has been obtained.
2. When using this tool, users must ensure that all actions comply with local laws and regulations.
3. If users commit any illegal acts while using this tool, the users themselves shall bear all consequences. All developers and contributors of this tool do not assume any legal or joint liability.
4. Unless users have fully read, completely understood, and accepted all terms of this agreement, please do not install or use this tool.
5. A user's usage behavior or acceptance of this agreement in any other express or implied manner shall be deemed as having read and agreed to be bound by this agreement.
