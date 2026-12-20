---
title: Tool Specifications
description: "Security tool categories, runtime types, and the store installation mechanism"
---

# Tool Management Overview

Tools are the smallest execution units in TestNet for performing specific scanning tasks. Each tool encapsulates the invocation logic of a security tool.

## Tool List

![Security tool list](/screenshots/tool-list.png)

Go to "**Tool Management**" → "**Tool List**" to view all installed tools:

| Field | Description |
|-------|-------------|
| **Tool Name** | Display name of the tool |
| **Tool ID** | Unique identifier (e.g., `subfinder`) |
| **Version** | Currently installed version |
| **Category** | RECON / SCAN / NETWORK / FUZZ / FINGERPRINT / EXPLOIT |
| **Status** | Available / Disabled |
| **Last Updated** | Version update time |

---

## Tool Categories

Tools are grouped by the registry `category` field into six categories covering the full recon-to-exploit chain:

| Category | Responsibility |
|------|------|
| `RECON` | Reconnaissance & collection (subdomain discovery, DNS resolution, historical URLs, enterprise mapping) |
| `SCAN` | Active scanning (liveness probing, port scanning, vulnerability templates) |
| `NETWORK` | Native network probing (built-in HTTP/DNS/TCP executors) |
| `FUZZ` | Fuzzing (directory brute-forcing, parameter fuzzing) |
| `FINGERPRINT` | Fingerprinting (tech stacks, service versions, page screenshots) |
| `EXPLOIT` | Exploitation & verification (SQL injection, etc.) |

For which tools belong to each category — with each tool's inputs/outputs and image details — see the full [Built-in Tools](/en/tool/builtin) catalog instead of repeating it here.

---

## Runtime Types

A tool's `runtime.type` determines how it executes — five types in total:

| Runtime | Execution | Typical Tools |
|--------|----------|----------|
| `DOCKER` | Pulls an image from the private registry and runs containerized (first-run auto-pull) | Subfinder, Nuclei, SQLMap and most external tools |
| `HTTP` | Built-in HTTP request executor | Web probing tools |
| `HTTP_PROBE` | Built-in lightweight prober executor (its own `httpProbe` config block) | http-probe |
| `DNS` | Built-in DNS query executor | DNS resolution tools |
| `TCP` | Built-in TCP connect/banner executor | Port probing tools |

::: tip
`DOCKER` tools require the node to access the Docker Socket and reach the image registry; native executors (HTTP/HTTP_PROBE/DNS/TCP) need no Docker and suit lightweight VPS or container-free nodes. The vNext DSL provides no `SHELL` runtime — local command tools belong to the legacy ExecutionSpec concept.
:::

---

## Tool Details

Click a tool name to view tool details:

- **Basic Information**: Name, version, description, category
- **Input/Output**: What input types the tool accepts and what output types it produces
- **Parameter List**: Supported parameters with descriptions and default values
- **DSL Definition**: Raw YAML definition file

---

## Related Documentation

- [Store & Config File Sync](/en/tool/management) — Store installation, defaults, and remote config file sync
- [29 Store Tools List](/en/tool/builtin) — Detailed descriptions of all tools