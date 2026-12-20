---
title: HTTP Relay & Audit
description: HTTP probe relay, sensitive header masking, response diff comparison, and HAR 1.2 export
---

# HTTP Relay & Audit

In modern automated and AI-assisted penetration testing, **deterministic traffic recording and auditability** are critical for compliance and reproducibility. TestNet features a built-in, enterprise-grade **HTTP Traffic Relay and Auditing Hub**. The relay intercepts and dispatches every HTTP/HTTPS probe from AI agents, records headers, bodies, status codes, and round-trip latencies, and supports one-click export of standard **HAR 1.2** traffic archives.

![HTTP Traffic Audit List](/screenshots/http-record.png)

---

## Core Capabilities

```mermaid
flowchart LR
    A[AI Agent / Pentester] -->|Relay testnet_http action=relay| B(TestNet HTTP Relay Gateway)
    B -->|Single-step redirect + Masking| C[Target Server]
    B -->|Structured audit trace| D[(HttpRecord Database)]
    D --> E[Web Traffic Viewer / Response Diff]
    D --> F[Export HAR 1.2 to Burp Suite]
```

1. **Single-Step Redirect Tracing**: Unlike conventional HTTP clients that automatically follow redirects, the relay captures `301/302/303/307/308` responses step-by-step, preserving every intermediate bounce and state.
2. **Full Raw Retention (Optional Masking)**: The relay stores complete raw headers by default (`store_raw=true`) for loss-free audit replay. To prevent leakage, set `store_raw` to `false` and the system will mask sensitive headers such as `Authorization` and `Cookie` before storing.
3. **Intelligent Response Chunking**: Large response bodies can be sliced with `offset/limit` (UTF-8 byte-boundary aligned, so multi-byte characters are never cut into mojibake), filtered via regex `grep`, or converted to Markdown summaries to prevent overflowing AI LLM contexts. Chunk responses carry `nextOffset` / `recommendedLimit` / `hasMore` continuation fields so agents can page through the full body (rewritten views such as `grep`/`markdown`/`brief` return trimmed output and provide no continuation cursor).
4. **Side-by-Side Response Diff**: Compare any two HTTP records directly within the web UI with visual diff highlighting—invaluable for detecting unauthorized data leaks during access control testing.
5. **Standard HAR 1.2 Export**: Export full traffic sessions into standard `.har` archives fully compatible with Chrome DevTools, Burp Suite, and OWASP ZAP.

---

## Web UI Operations

Navigate to **"AI" → "HTTP Records"** in the left sidebar.

### 1. Traffic Filtering & Search
- **Keyword Query**: Search across URLs, HTTP methods, and status codes.
- **Status Codes**: One-click quick filters for `2xx Success`, `3xx Redirection`, `4xx Client Error`, and `5xx Server Error`.

### 2. Record Inspection Modal
Click any row or select **"View Details"**:
- **Overview**: Full method, destination URL, status code, latency (ms), and response size metadata.
- **Headers Tab**: Side-by-side key-value formatting of Request and Response headers.
- **Body Tab**: Syntax-highlighted viewer with automatic formatting for JSON, HTML, and XML; Hex and image preview for binary payloads.

### 3. Response Diff Comparison
When testing for IDOR or parameter pollution:
1. Select two checkboxes corresponding to the baseline and test requests.
2. Click **"Diff Comparison"** in the toolbar.
3. Review the side-by-side view with green highlights for additions and red highlights for deletions.

### 4. Exporting HAR 1.2 Archives
1. Multi-select desired traffic records or choose "Select All".
2. Click **"Export HAR"** to download the timestamped `.har` file.
3. In **Burp Suite**, import via `Engagement tools -> Import -> HAR file` directly into Repeater and Proxy for manual follow-up verification.

---

## Native MCP Integration Tools

External AI agents can invoke relay capabilities through the following facade tools (the legacy atomic names `testnet_http_relay`, etc. remain backward-compatible):

| Facade Call | Description | Key Arguments |
| :--- | :--- | :--- |
| `testnet_http(action="relay")` | Execute a single HTTP request and persist it to the audit log | `method`, `url`, `headers`, `body`, `format`, `grep_regex` |
| `testnet_web_recon(action="browser_fetch")` | Server-side page fetch with DOM, forms, links, scripts, and frontend framework fingerprints | `url`, `extract`, `timeout`, `headers` |
| `testnet_http(action="batch")` | High-concurrency path/parameter probing (supports `{{FUZZ}}` placeholders) | `base_url`+`paths`, or `urls`, or `url_pattern`+`payloads`; `concurrency`, `timeout`, `filter_status` |
| `testnet_http(action="view_body")` | Chunked viewer for stored bodies (`part=res` response by default, `part=req` request) | `record_id`, `part`, `offset`, `limit`, `grep_regex` |
| `testnet_http(action="diff")` | Structured JSON difference between two responses | `record_id_a`+`record_id_b`, or `request_a`+`request_b` |
| `testnet_http(action="list_records")` | Paginated search over traffic records by project/asset scope | `project_id`, `asset_id`, `method`, `keyword`, `page_no`, `page_size` |
| `testnet_http(action="get_record")` | Read full request/response details of one record (large bodies are inlined in chunks) | `record_id` |
| `testnet_http(action="export_har")` | Export records as standard HAR 1.2 (500-record cap per call; export incrementally by ids or per project) | `ids`, `project_id`, `asset_id` |

### Payload Masking & Audit Tracing

- The relay stores complete raw request/response headers by default (`store_raw=true`) for loss-free audit replay; set it to `false` to mask sensitive headers such as `Authorization` and `Cookie` before storing.
- On cross-host/cross-domain redirects or HTTPS downgrades, sensitive auth headers such as `Authorization` and `Cookie` are stripped automatically to prevent credential leakage through redirects.

### Automatic Asset Registration on Relay (Optional)

`relay` accepts an `autoRegisterAsset` flag (default `false`): when enabled, the first relay to a previously unseen host automatically registers the **root domain (domain)** and **web site (web)** assets in the asset inventory (source tagged `AGENT_RELAY`; idempotent when the assets already exist), and reports the created assets through the `auto_registered_asset` response field. This lets agents "build the inventory while probing", keeping the asset ledger in sync with the actual attack surface.

---

## Related Documentation

- [MCP Overview](/en/mcp/overview) — how to connect TestNet to AI Agents
- [MCP Action Reference](/en/mcp/actions) — relay / diff / list_records and every other facade action
