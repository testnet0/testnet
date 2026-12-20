---
title: MCP Action 速查
description: 11 个核心门面工具的 action 操作一览、用途与文档入口
---

# MCP Action 速查

TestNet 的 11 个核心门面工具中，8 个通过 `action` 参数覆盖一个完整业务域，另外 3 个为单用途工具。本页汇总全部 action 及其用途，作为快速索引。

> [!IMPORTANT] 参数以 JSON Schema 为准
> 每个工具的入参、类型与校验规则由 `tools/list` 返回的 JSON Schema 原生提供，AI Agent 在调用前应先读取 Schema；本页只给 action 级索引，不重复罗列参数字典。

## testnet_asset — 资产中台

| action | 用途 |
|--------|------|
| `search` | 跨 8 类资产的全局关键词检索（`compact`/`limit` 控制输出体积） |
| `query` | 按资产类型 + 条件分页查询资产列表 |
| `get` | 读取单条资产详情 |
| `create` | 新增资产（自动标签匹配与归属应用） |
| `batch_create` | 批量新增，返回 saved/blocked/total 统计 |
| `update` | 更新资产字段 |
| `tag` / `batch_tag` | 批量设置/移除资产标签 |
| `dedup` / `merge` | 重复资产检测与合并（默认预览，confirm=true 执行） |
| `delete` | 删除资产 |

## testnet_task — 任务调度

| action | 用途 |
|--------|------|
| `run` | 单工具扫描派发（支持 `wait_timeout_seconds` 同步等待） |
| `await` | 批量挂起等待多个任务完成 |
| `status` / `query` | 任务状态查询 |
| `logs` | 增量控制台日志流（`offset`/`limit` 翻页） |
| `view_output` | 查看任务结构化产出（`offset`/`limit` 为 UTF-8 字节，按返回的 `next_offset` 续读；emoji 等多字节字符不会被截断成半个） |
| `retry` | 重试 FAILED/CANCELLED 终态任务（生成新任务，尊重 max_retries 上限） |
| `cancel` | 取消排队中或执行中的任务 |

## testnet_workflow — 工作流编排

| action | 用途 |
|--------|------|
| `run` | 触发工作流运行 |
| `get_run` | 查询运行实例状态与节点进度 |
| `list` | 列出工作流定义 / 运行记录 |
| `outputs` | 读取运行产出 |
| `cancel` | 取消运行中的工作流 |

## testnet_http — HTTP 渗透

| action | 用途 |
|--------|------|
| `relay` | 单步 HTTP 中继发包并自动留痕（支持 `autoRegisterAsset` 自动登记资产） |
| `batch` | 高并发路径/参数批量探活（`{{FUZZ}}` 占位符） |
| `view_body` | 分片查看指定留痕的完整 Body（`part=res` 默认响应体 / `part=req` 请求体；UTF-8 字节边界对齐） |
| `diff` | 两条留痕 / 两次请求的响应差分比对 |
| `list_records` | 按项目/资产范围分页检索留痕（支持 `changedSince` 增量游标） |
| `get_record` | 读取单条留痕完整请求/响应详情 |
| `export_har` | 导出标准 HAR 1.2（单次上限 500 条） |

> 详见 [流量中继与审计](/ai/http-record)。

## testnet_vuln — 漏洞治理

| action | 用途 |
|--------|------|
| `search` | 漏洞分级检索（severity/fixStatus 过滤，支持 `changedSince` 增量对账） |
| `update` | 研判状态流转 |
| `delete` | 误报删除 |

## testnet_web_recon — Web 侦察

| action | 用途 |
|--------|------|
| `browser_fetch` | 服务端拉取页面并解析 DOM、表单、外链与框架指纹 |
| `js_analyze` | 前端 JS 静态审计与敏感信息挖掘 |
| `param_miner` | 隐蔽参数挖掘 |

## testnet_project — 项目上下文

| action | 用途 |
|--------|------|
| `create` | 创建项目（同名幂等；支持 `strictScope` 严格范围开关） |
| `list` | 列出项目 |
| `update` | 更新项目（含 strictScope 调整） |
| `delete` | 删除项目 |

## testnet_cyberspace — 空间测绘

| action | 用途 |
|--------|------|
| `search` | FOFA/Hunter/Quake/Shodan 等引擎暴露面检索 |
| `quota` | 引擎配额查询 |

## 单用途工具（无 action）

| 工具 | 用途 |
|------|------|
| `testnet_search_tools` | 按自然语言意图检索可用工具与工作流（**触发任何扫描前必查**） |
| `testnet_get_system_status` | 探针集群健康度与任务队列就绪情况 |
| `testnet_query_asset_graph` | 根资产定向 BFS 拓扑子图与项目风险统计 |

## 错误自纠约定

工具执行失败时，错误响应携带 `remediation` 字段（`suggestion` 修复建议 / `recommendedTool` 推荐工具 / `exampleArguments` 示例参数），Agent 可据此直接自纠重试，无需人工介入。
