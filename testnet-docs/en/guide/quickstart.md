---
title: Quick Start
description: "Deploy, sign in, create a project, register assets, and run your first scan in 5 minutes"
---

# Quick Start

This guide helps you go from one-command installation to your first scan in 5 minutes.

## Step 1: One-Command Installation

Run the following command on your target Linux server (with Docker & Docker Compose installed). The script auto-detects the fastest mirror, downloads components, and completes deployment:

```bash
curl -fsSL https://cnb.cool/testnet0/testnet-public/-/git/raw/main/install.sh | bash
```

After installation:

- The admin password and service secrets are auto-generated in the `.env` file; `ADMIN_INIT_PASSWORD` is the initial login password
- Open `https://<server-address>:3100` to access the platform

> [!TIP]
> For full system requirements, offline installation, and parameters, see [Setup & Activation](/en/deploy/overview).

---

## Step 2: Log In to the System

Access the TestNet URL (default `https://your-server:3100`) and log in with the credentials provided by the administrator.

![Login Page](/screenshots/login.png)

::: info Default Credentials
- **Username**: `admin`
- **Password**: Automatically generated during deployment (check deployment logs or `ADMIN_INIT_PASSWORD` in `.env`).

After Docker deployment, you can reset the password to `Admin@123456` using `./testnet.sh reset-password` (fixed for dev/testing; change it right after resetting in production).
:::

### Change Initial Password

1. Click on the user profile icon in the top right corner.
2. Select **Profile**.
3. Switch to the **Security Settings** tab.
4. Fill in your current password and new password.
5. Click **Save**.

---

### Main Modules

| Group | Module | Description |
|------|------|------|
| **Overview** | **Dashboard** | Real-time security posture metrics, recent task status, and operational charts. |
| | **Projects** | Multi-project isolation and dedicated Project Workbench dashboards. |
| **Asset Management** | **Asset Management** | Lifecycle management, topology graph visualization, and filtering across 8 core asset models. |
| | **Asset Config** | Configure tag management, ownership mappings, root-domain settings, access rules, notification linkage, vulnerability types, custom fields, and retention cleanup. |
| **Recon & Automation** | **Cyberspace Search** | Multi-engine search (FOFA, Shodan, Hunter, Quake) with one-click asset batch ingestion (Search / History / Engine Config). |
| | **Automation Studio** | Visual DAG workflow designer, security tool library, and config file distribution. |
| | **Run Center** | Unified view of task and workflow run records. |
| | **Scan Nodes** | Distributed probe registration, heartbeat monitoring, online self-upgrade, and health scheduling. |
| **AI** | **MCP Access** | 11 core facade MCP tools and one-click integration for Claude Code / Cursor / Windsurf. |
| | **Traffic Audit** | Single-step HTTP relay capture, traffic audit, response diff, and HAR 1.2 export. |
| **System** | **Message Center** | Internal notifications with email and Webhook channels, event subscription rules, and dispatch history. |
| | **System** | User, role, department RBAC, granular permission tree, global system configuration, and RSA licensing. |

---

## Step 3: Create Your First Project

A project serves as the logical scope for isolating assets and workflows:

1. Click **Projects** on the left menu.
2. Click **New Project**.
3. Fill in the project name and description.
4. Click **Save**.

Once created, use the **Project Switcher** in the top navigation bar to select the active project context.

---

## Step 4: Add Your First Asset

### Add Manually

1. Click **Asset Management** → **Domain** on the left sidebar.
2. Click the **Add** button.
3. Enter the domain (e.g., `example.com`).
4. Click **OK** to save.

### Import in Bulk

1. Click the **Import** button.
2. Download the Excel template.
3. Fill in the domains according to the template.
4. Upload the file to complete the import.

---

## Step 5: Install Tools and Run Scans

### Install a Tool from the Store

1. Go to **"Recon & Automation" → "Automation Studio" → "Tool Library"**.
2. Click the **Store** button.
3. Find the tool you need (e.g., `Subfinder`).
4. Click **Install**.

### Install a Pre-configured Workflow

1. Go to **"Recon & Automation" → "Automation Studio" → "Workflows"**.
2. Click the **Store** button.
3. Find the workflow you need.
4. Click **Install**.

## Step 6: View Scan Results

1. Open the **Run Center** to monitor running tasks; click **Logs** for live execution details.
2. Discovered assets are deduplicated and saved automatically — review them in the matching **Asset Management** lists.
3. For workflow runs, open **"Run Center" → "Workflow Records"** to inspect batch-produced assets.

---

## Next Steps

::: tip 🎉 Congratulations!
You have completed the basic workflow. Now you can explore:
:::

- [Project Overview](/en/project/overview) — Multi-project isolation and the project workbench.
- [Asset Graph Models](/en/assets/models) — Core entity definitions and automatic cascading resolution.
- [Common Asset Operations](/en/assets/overview) — Filtering, batch actions, and Excel import/export.
- [Workflow Automation](/en/workflow/overview) — Orchestrate complex automated scanning workflows.
- [Distributed Nodes & Security](/en/client/overview) — Probe pool governance, tool whitelists, and sandbox policies.
- [Cyberspace Search Integration](/en/search/overview) — Configure credentials for FOFA, Shodan, Hunter, etc.
- [Playbooks](/en/guide/playbooks) — Hands-on scenarios for asset mapping, 0-day response, and distributed probing.
