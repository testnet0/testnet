---
title: "MCP Action Reference"
description: All actions of the 11 core facade tools, their purposes, and doc links
---

# MCP Action Reference

Of TestNet's 11 core facade tools, 8 cover a full business domain through an `action` parameter, and 3 are single-purpose tools. This page indexes every action with its purpose.

> [!IMPORTANT] Parameters live in the JSON Schema
> Each tool's arguments, types, and validation rules are provided natively by the JSON Schema returned from `tools/list`; agents should read the Schema before calling. This page is an action-level index only and intentionally does not duplicate the parameter dictionaries.

## testnet_asset — Asset Platform

| action | Purpose |
|--------|------|
| `search` | Global keyword search across the 8 asset types (`compact`/`limit` control output size) |
| `query` | Paginated asset list by type + conditions |
| `get` | Read a single asset |
| `create` | Create an asset (automatic tag matching and ownership) |
| `batch_create` | Batch create; returns saved/blocked/total |
| `update` | Update asset fields |
| `tag` / `batch_tag` | Batch set/remove asset tags |
| `dedup` / `merge` | Detect and merge duplicate assets (preview by default, set `confirm=true` to execute) |
| `delete` | Delete an asset |

## testnet_task — Task Dispatch

| action | Purpose |
|--------|------|
| `run` | Dispatch a single-tool scan (supports `wait_timeout_seconds` for synchronous waiting) |
| `await` | Suspend and wait for multiple tasks to finish |
| `status` / `query` | Task status queries |
| `logs` | Incremental console log stream (`offset`/`limit` paging) |
| `view_output` | Inspect structured task output (`offset`/`limit` are UTF-8 bytes; continue with the returned `next_offset`; multibyte characters such as emoji are never cut in half) |
| `cancel` | Cancel a queued or running task |
| `retry` | Retry FAILED/CANCELLED terminal tasks (generates a new task, respects `max_retries` cap) |

## testnet_workflow — Workflow Orchestration

| action | Purpose |
|--------|------|
| `run` | Trigger a workflow run |
| `get_run` | Query run status and node progress |
| `list` | List workflow definitions / run records |
| `outputs` | Read run outputs |
| `cancel` | Cancel a running workflow |

## testnet_http — HTTP Penetration

| action | Purpose |
|--------|------|
| `relay` | Single-step HTTP relay with automatic capture (supports `autoRegisterAsset`) |
| `batch` | High-concurrency path/parameter probing (`{{FUZZ}}` placeholder) |
| `view_body` | Chunked read of a record's full body (`part=res` response by default, `part=req` request; UTF-8 byte-boundary aligned) |
| `diff` | Response diff between two records or two requests |
| `list_records` | Paginated record search by project/asset scope (supports the `changedSince` cursor) |
| `get_record` | Full request/response detail of one record |
| `export_har` | Standard HAR 1.2 export (500-record cap per call) |

> See [HTTP Relay & Audit](/en/ai/http-record).

## testnet_vuln — Vulnerability Management

| action | Purpose |
|--------|------|
| `search` | Severity/fixStatus-filtered vulnerability search (supports the `changedSince` cursor) |
| `update` | Triage state transitions |
| `delete` | False-positive deletion |

## testnet_web_recon — Web Recon

| action | Purpose |
|--------|------|
| `browser_fetch` | Server-side page fetch with DOM, form, link, and framework fingerprint parsing |
| `js_analyze` | Frontend JS static audit and sensitive-information mining |
| `param_miner` | Hidden parameter discovery |

## testnet_project — Project Context

| action | Purpose |
|--------|------|
| `create` | Create a project (same-name idempotent; supports the `strictScope` switch) |
| `list` | List projects |
| `update` | Update a project (including strictScope) |
| `delete` | Delete a project |

## testnet_cyberspace — Cyberspace Mapping

| action | Purpose |
|--------|------|
| `search` | Exposure search across FOFA/Hunter/Quake/Shodan and other engines |
| `quota` | Engine quota query |

## Single-Purpose Tools (no action)

| Tool | Purpose |
|------|------|
| `testnet_search_tools` | Natural-language search over available tools and workflows (**always run before any scan**) |
| `testnet_get_system_status` | Probe fleet health and task-queue readiness |
| `testnet_query_asset_graph` | Root-oriented BFS topology subgraph and project risk statistics |

## Error Self-Correction Contract

On failure, error responses carry a `remediation` field (`suggestion` / `recommendedTool` / `exampleArguments`) so agents can self-correct and retry without human intervention.
