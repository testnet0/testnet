---
title: DSL Reference
description: TestNet vNext DSL tool and workflow standardized syntax reference
---

# DSL Reference

TestNet standardizes all security tools and automated pipelines using **vNext DSL (Domain Specific Language)**. Built around YAML, vNext eliminates legacy boilerplate edge definitions and separates definitions into two concise types: `kind: Tool` (atomic tool specification) and `kind: Workflow` (multi-step DAG pipeline).

---

## 1. Core Architectural Principles

1. **Type Isolation & Unified Registry**: Every DSL file must explicitly declare `kind: Tool` or `kind: Workflow` at the root;
2. **No Explicit Edges**: DAG topology is determined naturally via `dependsOn` declarations and data-flow parameter mapping (`inputs.*.from`);
3. **Dynamic Expression Engine**: Supports real-time side-effect-free DSL expression evaluation in step parameters or conditional branches (`when`) (e.g., `size(outputs) > 0`).

---

## 2. Tool Specification (`ToolSpec`)

`kind: Tool` defines how a security utility or Docker container executes on remote Go nodes and how its raw output is parsed into structured data.

### Complete ToolSpec Example

```yaml
kind: Tool
metadata:
  id: subfinder
  name: Subfinder
  version: 1.0.0
  description: Passive subdomain discovery engine
  category: recon
  tags:
    - subdomain
    - dns
spec:
  inputs:
    target:
      required: true
      accepts: [DOMAIN]
      resolve:
        DOMAIN: '{{asset.domain}}'
      batch:
        enabled: true
        mode: FILE
        argName: -dL
        size: 50
  params:
    threads:
      type: INTEGER
      defaultValue: 10
      min: 1
      max: 100
    recursive:
      type: BOOLEAN
      defaultValue: false
  runtime:
    type: DOCKER
    timeoutSeconds: 300
    docker:
      image:
        default: projectdiscovery/subfinder:latest
      network: host
      args:
        - -silent
        - -t
        - '{{params.threads}}'
        - -d
        - '{{input.target}}'
        - -o
        - /tmp/output.json
        - -json
  outputs:
    subdomain:
      assetType: SUBDOMAIN
      parser:
        type: JSONL
      map:
        subdomain: $.host
        source: $.source
      identity:
        field: subdomain
```

### Core Structure Reference

| Level | Field | Description |
|-------|-------|-------------|
| Top | `kind: Tool` | Fixed type identifier |
| Top | `metadata` | Metadata: `id`, `name`, `version` (semver) |
| Top | `spec` | Tool specification (see below) |

| Spec Field | Description |
|-----------|-------------|
| `spec.inputs` | **Input channels**: defines accepted asset types and data resolution rules, supports `batch` mode |
| `spec.params` | **Runtime parameters**: supports `STRING/INTEGER/NUMBER/BOOLEAN/ARRAY/OBJECT` types with defaults and validation |
| `spec.runtime` | **Execution engine**: defines `type` (DOCKER/HTTP/DNS/TCP) and engine-specific config |
| `spec.outputs` | **Output channels**: defines asset type mapping and parser (LINE/JSON/JSONL/REGEX/FILE/CSV/XML) |

### Engine Types (`runtime.type`)

| Type | Description | Config Fields |
|------|-------------|---------------|
| `DOCKER` | Docker container execution | `docker.image`, `docker.args`, `docker.network` |
| `HTTP` | HTTP probe | `http.url`, `http.method`, `http.headers` |
| `DNS` | DNS query probe | `dns.domain`, `dns.recordType` |
| `TCP` | TCP port probe | `tcp.host`, `tcp.port`, `tcp.data` |

> [!NOTE]
> The vNext DSL does not provide a `SHELL` runtime. Local command-line tools (the legacy `SHELL`/`CMD` ExecutionSpec types) have no vNext equivalent — use `DOCKER` or the native `HTTP`/`DNS`/`TCP` executors instead. The schema also defines a standalone `HTTP_PROBE` built-in lightweight prober executor (its own `httpProbe` config block; the store's http-probe tool is built on it).

### Placeholders & Variable Resolution

All placeholder expressions within Tool Spec use double curly braces <code v-pre>{{...}}</code> under strict namespaces:

| Namespace | Format | Allowed In | Description |
|-----------|--------|------------|-------------|
| **Input Channels** | <code v-pre>{{input.&lt;channel&gt;}}</code> (or alias <code v-pre>{{inputs.&lt;channel&gt;}}</code>) | `runtime.docker.args`, `runtime.http.url`, `runtime.tcp.host`, `runtime.env`, etc. | References data from channels declared in `spec.inputs` (resolved from assets or upstream nodes) |
| **Parameters** | <code v-pre>{{params.&lt;param&gt;}}</code> | Any runtime configuration fields | References parameter values declared in `spec.params` (defaults or caller overrides) |
| **Asset Properties** | <code v-pre>{{asset.&lt;field&gt;}}</code> | `spec.inputs.<channel>.resolve` and `runtime.*` | Maps asset properties in input resolve templates; also provides direct fallback when executing on single assets (e.g. <code v-pre>{{asset.domain}}</code>, <code v-pre>{{asset.ip}}</code>) |
| **Secret References** | <code v-pre>{{secret.&lt;key&gt;}}</code> | Only fields exempt from the runtime contract check (mapping-style fields such as `http.headers` / `docker.image`, resolved via a server-side env fallback); rejected at Spec build time in primary fields like `docker.args` / `http.url` | References platform-managed secrets (e.g. API keys) so credentials never appear in plain text inside the DSL. Note: this capability is not yet fully end-to-end — primary execution fields are currently unsupported |

> [!IMPORTANT] Strict Placeholder Enforcement
> 1. **Compile-time Static Validation**: When saving or validating a Tool DSL, the system statically scans all runtime placeholders. Any reference to undeclared inputs/params or unknown namespaces is **rejected immediately with a compilation error**.
> 2. **Runtime Contract Enforcement**: When constructing task execution specifications, any unresolvable placeholder (e.g. missing target value or unset required parameter) **immediately raises an exception**, preventing silent drops that cause corrupted CLI flags.

---

## 3. Workflow Specification (`WorkflowSpec`)

`kind: Workflow` chains multiple independent tools into an enterprise-grade Directed Acyclic Graph (DAG).

### Complete WorkflowSpec Example

```yaml
kind: Workflow
metadata:
  id: domain-recon-pipeline
  name: Domain Recon Pipeline
  version: 1.0.0
  description: "Domain reconnaissance pipeline: discover subdomains and probe web services"
  tags:
    - recon
    - subdomain
    - web
spec:
  trigger:
    type: MANUAL
    enabled: true
    input:
      assetTypes: [DOMAIN]
  nodes:
    subfinder:
      tool: subfinder
      inputs:
        target:
          from:
            - trigger.asset
      params:
        threads: 20
        recursive: true
      timeoutSeconds: 600
      skipOnNoInput: true
    httpx_probe:
      tool: httpx
      inputs:
        target:
          from:
            - subfinder.outputs.subdomain
      dependsOn:
        nodes: [subfinder]
        policy: ALL_SUCCESS
      params:
        followRedirects: true
        threads: 50
      timeoutSeconds: 900
      skipOnNoInput: true
  outputs:
    subdomain:
      from: [subfinder.outputs.subdomain]
    web:
      from: [httpx_probe.outputs.web]
  policy:
    errorStrategy: CONTINUE
    maxConcurrency: 5
    timeoutSeconds: 1800
    maxRetries: 2
```

### Core Structure

| Field | Description |
|-------|-------------|
| `metadata` | Metadata: `id`, `name`, `version`, `description`, `tags` |
| `spec.trigger` | Trigger config: `type` supports `MANUAL`/`CRON`/`AUTO`, plus a `cron` expression (for `CRON` type); `AUTO` means asset-event-linked auto-trigger (executes when new assets are discovered) |
| `spec.nodes` | **DAG nodes**: each node declares its `tool`, `inputs.*.from` bindings, and `dependsOn` dependencies |
| `spec.outputs` | Workflow output declarations: aggregates node output channels |
| `spec.policy` | Execution policy: `errorStrategy` (STOP (default) / CONTINUE / SKIP_NODE / RETRY_NODE), `maxConcurrency`, `timeoutSeconds`, `maxRetries`. Note: `timeoutSeconds` counts wall-clock time from run start (including task queue wait) — for wide fan-out workflows factor in the expected queue drain time; force-finalize on timeout cancels in-flight tasks |

### Node Dependency (`dependsOn`)

| Field | Description |
|-------|-------------|
| `dependsOn.nodes` | List of upstream node IDs |
| `dependsOn.policy` | Strategy: `ALL_SUCCESS` (default, all must succeed), `ALL_DONE` (run when all finish), `ANY_SUCCESS` (run when any succeeds), `ANY_DONE` (run when any finishes), `EXPRESSION` (custom DSL expression via `dependsOn.expression`) |

### Input Binding (`inputs.*.from`)

| Source | Syntax | Description |
|--------|--------|-------------|
| Trigger input | `trigger.asset` | References the asset passed to the workflow trigger |
| Node output | `{nodeId}.outputs.{channel}` | References an output channel of an upstream node |

### Conditional Execution (`when`)

Nodes support built-in DSL expressions for conditional execution:

```yaml
nodes:
  nuclei_scan:
    tool: nuclei
    dependsOn:
      nodes: [httpx_probe]
      policy: ALL_SUCCESS
    when: 'size(httpx_probe.outputs.web) > 0'
```

A node may also declare `skipOnNoInput: true` to be skipped gracefully (instead of failing) when its input resolves to zero assets.

### Decision Nodes (retired)

> [!WARNING] AI decision nodes (System One / `decision://`) have been retired along with the AI infrastructure
> Nodes using `tool: decision` or `tool: decision://*` are **rejected at compile time** (validation error: the AI decision node has been retired — use a condition branch or a manual confirmation node instead).
>
> Replacements:
> - Condition branches: route deterministically on upstream artifacts (`when` expressions over port counts, vulnerability severities, etc.);
> - Manual confirmation nodes: pause the workflow at key decision points for human ruling.


> [!TIP]
> To learn how to maintain versioned DSL files inside your local `testnet-registry` store and publish custom tools, refer to the [testnet-registry README](https://cnb.cool/testnet0/registry.git).

---

## Related Documentation

- [Workflow Overview](/en/workflow/overview) — workflow lifecycle and preset workflows
- [Triggers](/en/workflow/triggers) — cron scheduling and asset event triggers
- [Built-in Tools](/en/tool/builtin) — the 29 store-catalog tools available for orchestration
