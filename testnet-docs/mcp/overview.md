---
title: MCP 概述
description: "MCP 概述"
---

# MCP 概述

TestNet 实现了 **MCP（Model Context Protocol）** 协议，允许 Claude Code、Cursor、Windsurf、Codex 等 AI 助手直接调用 TestNet 平台的能力。

## MCP 是什么？

MCP 是 Anthropic 发布的开放标准协议，用于 AI 助手与外部系统的集成。通过 MCP，AI 助手可以：

- **调用工具（Tools）**：执行资产检索与录入、工作流编排、任务调度、HTTP 渗透测试与网络测绘等操作
- **访问资源（Resources）**：读取项目列表、工作流列表、工具列表等数据

---

## TestNet 提供的 MCP 能力

平台向外部 AI 助手提供 **11 个核心门面 MCP 工具**与 **3 个 MCP 资源**。全部门面工具常驻 `tools/list` 暴露；每个门面工具通过 `action` 参数覆盖一个完整业务域。历史细粒度原子工具已收敛进对应门面（不再单独暴露），统一通过门面 + `action` 调用。

![MCP 接入治理看板](/screenshots/mcp-dashboard.png)

### 11 个核心门面工具一览

| # | 工具名称 | 业务域 | 功能说明 |
|---|---------|--------|----------|
| 1 | `testnet_asset` | 资产中台 | 8 类资产（company/domain/sub_domain/ip/port/web/api/vul）增删改查、全局搜索、自动标签匹配、批量打标与去重合并 |
| 2 | `testnet_query_asset_graph` | 资产拓扑 | 项目级资产风险统计 + 根资产定向 BFS 拓扑子图（边含 relation 语义，支持 statsOnly/rootType/rootId/depth） |
| 3 | `testnet_project` | 项目上下文 | 项目容器管理（同名幂等创建）；支持 `strictScope` 严格范围开关，开启后 HTTP 中继/批量/差分的目标必须命中项目已登记资产，否则返回 `SCOPE_DENIED` |
| 4 | `testnet_search_tools` | 工具检索 | 按自然语言意图检索扫描工具与工作流（扫描前必查） |
| 5 | `testnet_workflow` | 工作流编排 | DAG 工作流触发、跟踪、取消与模板检索 |
| 6 | `testnet_task` | 任务调度 | 单工具扫描派发、批量等待、日志流、大输出切片、失败重试与中断 |
| 7 | `testnet_get_system_status` | 集群健康度 | 探针节点集群状态与任务队列就绪情况 |
| 8 | `testnet_http` | HTTP 渗透 | 精密发包留痕、响应差异比对、批量探活与响应体切片读取 |
| 9 | `testnet_web_recon` | Web 侦察 | 无头 DOM 解析、隐蔽参数挖掘与前端 JS 静态审计 |
| 10 | `testnet_vuln` | 漏洞治理 | 漏洞分级检索（支持 `changedSince` 增量对账游标）、研判状态流转与误报删除；`remediation`/`comment` 长度上限 60000 字符 |
| 11 | `testnet_cyberspace` | 空间测绘 | FOFA/Hunter/Quake/Shodan 等引擎暴露面检索与配额监控 |

---

### 3 个 MCP 资源

| 资源 URI | 内容 |
|---------|------|
| `testnet://projects` | 项目列表 |
| `testnet://workflows` | 工作流列表 |
| `testnet://tools` | 工具列表 |

## 使用场景示例

**场景 1：AI 助手全自动资产盘点与图谱分析**

```
用户: 帮我分析项目 proj_001 下的所有对外暴露资产并检查是否存在未修复高危漏洞

Claude: 我来调用 TestNet 检索资产图谱与漏洞...
[调用 testnet_query_asset_graph(projectId="proj_001", statsOnly=true)]
[调用 testnet_query_asset_graph(projectId="proj_001", rootType="DOMAIN", rootId="dom_001", depth=2)]
[调用 testnet_vuln(action="search", projectId="proj_001", fixStatus="OPEN", severity="HIGH")]

项目当前拥有 2 个主域名、15 个子域名、8 个开放端口服务及 2 个待修复高危漏洞...
```

**场景 2：AI 助手执行自动化扫描工作流**

```
用户: 对 example.com 执行全自动化域名资产侦察工作流

Claude: 好的，我先确认可用工作流，再为您触发...
[调用 testnet_search_tools(query="域名资产侦察")]
[调用 testnet_workflow(action="run", workflowId="domain-recon-pipeline", target="example.com", assetType="DOMAIN", projectId="proj_001")]

工作流已启动，生成运行 ID: run_abc123...
```

**场景 3：AI 助手辅助 HTTP 渗透测试与审计存证**

```
用户: 测试目标接口 https://api.example.com/user/profile 是否存在越权 (IDOR)

Claude: 我将使用 TestNet HTTP 门面进行响应差异比对...
[调用 testnet_http(action="diff", request_a={url: "https://api.example.com/user/profile?id=1001", headers: {Authorization: "Bearer token_a"}}, request_b={url: "https://api.example.com/user/profile?id=1002", headers: {Authorization: "Bearer token_a"}})]

对比发现 id=1002 的响应同样返回 200 且包含用户敏感手机号与地址信息，越权读取确认成立...
```

**场景 4：资产图谱探索式下钻**

```
用户: 从 api.test.com 这个 Web 站点出发，把关联资产摸清楚

Agent: 先用资产检索定位根资产 ID，再做定向拓扑...
[调用 testnet_asset(action="search", keyword="api.test.com")]                    # 定位根资产（web_001 / dom_001）
[调用 testnet_query_asset_graph(projectId="proj_001", rootType="WEB", rootId="web_001", depth=2)]
# 返回以该站点为根的 BFS 子图，关系边含 HOSTS_WEB / RESOLVES_TO / HAS_PORT 语义（单次最多 300 节点）

用户: 把主域名那一层也展开看看

Agent: 换主域名为根并加大深度...
[调用 testnet_query_asset_graph(projectId="proj_001", rootType="DOMAIN", rootId="dom_001", depth=3)]
```

---

## MCP 传输协议与端点

TestNet MCP 在唯一端点 `/mcp/v1` 上同时支持 **Streamable HTTP**（MCP 2025-03-26 规范，推荐）、**Legacy SSE 流式长连接** 与 **REST API 扩展** 三种接入方式：

| 端点 | 方法 | 协议与说明 |
|------|------|------------|
| `/mcp/v1` | POST | **Streamable HTTP 传输端点**（提交 JSON-RPC 消息，响应 `application/json`；`initialize` 协商协议版本并下发 `Mcp-Session-Id` 会话头；通知/客户端应答返回 202；支持批量数组） |
| `/mcp/v1` | GET | Streamable HTTP 服务器主动通知流（携带 `Mcp-Session-Id` 会话头时打开，进度与日志通知经此下发）；不带会话头时为 legacy SSE 握手（下发 endpoint 事件） |
| `/mcp/v1` | DELETE | Streamable HTTP 会话终止（关闭通知流并回收会话） |
| `/mcp/v1/sse` | GET | Legacy MCP SSE 传输握手端点（下发 endpoint 事件） |
| `/mcp/v1/message` | POST | Legacy JSON-RPC 2.0 消息处理端点（处理 initialize, tools/list, tools/call 等标准请求） |
| `/mcp/v1/info` | GET | 获取 MCP 服务配置、版本与状态 |
| `/mcp/v1/tools` | GET | 获取工具定义列表（REST 方式） |
| `/mcp/v1/tools/call` | POST | 调用指定工具（REST 方式） |
| `/mcp/v1/resources` | GET | 获取资源列表 |
| `/mcp/v1/resources/read` | GET | 读取资源内容 |
| `/mcp/v1/prompts` | GET | 获取提示词列表 |
| `/mcp/v1/prompts/get` | POST | 获取提示词渲染内容 |

**Streamable HTTP 会话机制**：

1. 客户端 `POST /mcp/v1` 发送 `initialize` 请求，服务端协商协议版本（`2024-11-05` / `2025-03-26` / `2025-06-18` 之一原样回显）并通过 `Mcp-Session-Id` 响应头分配会话；
2. 后续请求均携带 `Mcp-Session-Id` 请求头；会话空闲超时（`testnet.mcp.session-ttl-ms`，默认 24 小时）或服务重启后失效，服务端返回 `404`，客户端自动重新 `initialize`；
3. 客户端可随时 `GET /mcp/v1`（带会话头）接收服务器主动通知（`notifications/progress` 实时进度条、`notifications/message` 日志流、`notifications/tools/list_changed` 工具热更新），`DELETE /mcp/v1` 主动终止会话。

---

## 相关文档

- [与 Claude / Cursor 集成](/mcp/claude) — 配置 Claude Code、Cursor 或 Windsurf 使用 TestNet MCP
- [MCP Action 速查](/mcp/actions) — 11 个门面工具全部 action 一览
