---
title: 流量中继与审计
description: HTTP 探测中继、敏感数据脱敏、响应差分对比与 HAR 1.2 导出
---

# 流量中继与审计

在现代自动化渗透与 AI 辅助测试中，**流量的确定性留痕与可审计性**是企业安全合规的生命线。TestNet 内置高可用 **HTTP 流量中继审计中台**，系统不仅能代理 AI 发出的每笔 HTTP/HTTPS 请求，还会自动记录完整的请求/响应头、载荷、状态码及耗时，并支持一键导出标准 **HAR 1.2** 归档。

![HTTP 流量审计列表](/screenshots/http-record.png)

---

## 核心能力一览

```mermaid
flowchart LR
    A[AI Agent / 渗透人员] -->|单步中继 testnet_http action=relay| B(TestNet HTTP 中继网关)
    B -->|重定向单步留痕| C[目标应用 Target Server]
    B -->|结构化审计留痕| D[(HttpRecord 审计表)]
    D --> E[Web 流量看板 / 响应 Diff 对比]
    D --> F[一键导出 HAR 1.2 导入 Burp Suite]
```

1. **单步重定向留痕**：不同于常规 HTTP 客户端自动跟随重定向，中继服务对 `301/302/303/307/308` 单步捕获，忠实记录每一次跳转路径与中间状态。
2. **原始报文全量留存（可选脱敏）**：中继默认完整留存原始请求头（`store_raw=true`），保证审计回放零失真；如需防泄漏，可将 `store_raw` 设为 `false`，系统将对 `Authorization`、`Cookie` 等敏感头脱敏后存储。
3. **响应智能切片与格式化**：支持对超大响应 Body 进行 `offset/limit` 切片（UTF-8 字节边界对齐，中文与多字节字符不会被截断产生乱码）、正则 `grep` 提取，以及转换为 Markdown 视图，避免大包撑爆 AI 上下文。切片响应携带 `nextOffset` / `recommendedLimit` / `hasMore` 续读字段，Agent 按提示翻页即可读完整报文（`grep`/`markdown`/`brief` 等改写视图为裁剪结果，不提供续读游标）。
4. **双向响应差分**：支持在 Web 界面选择任意两条 HTTP 记录（或两次测试用例）进行可视化 Diff 对比，快速发现参数变更前后的细微差异（如越权测试中的数据泄漏）。
5. **标准 HAR 1.2 导出**：一键导出兼容 Chrome DevTools、Burp Suite、OWASP ZAP 的标准 HAR 流量归档文件。

---

## Web 界面操作指引

在系统左侧菜单点击 **「AI」→「流量记录」** 进入流量监控列表。

### 1. 流量筛选与多维检索
顶部工具栏提供快捷检索与过滤能力：
- **关键字搜索**：支持对请求 URL、请求方法、响应状态码进行模糊检索。
- **状态码过滤**：快速筛选 `2xx 成功`、`3xx 重定向`、`4xx 客户端错误`、`5xx 服务端异常`。

### 2. 流量详情弹窗
在列表点击任意一行或操作列的「**查看详情**」：
- **概览面板**：展示完整请求方法、目标 URL、响应状态码、耗时（ms）与响应大小等元信息。
- **Headers 标签页**：格式化展示 Request Headers 与 Response Headers（键值对清晰对齐）。
- **Body 标签页**：内置语法高亮查看器，支持对 JSON、HTML、XML 自动格式化；对于图片或二进制内容提供预览或 Hex 视图。

### 3. 响应差分对比
在针对接口进行越权测试或参数污染测试时：
1. 在列表中勾选需要对比的两条记录。
2. 点击上方的「**差分对比**」按钮。
3. 系统将弹出左右分栏的差异高亮对比框，红色高亮标记删除内容，绿色高亮标记新增内容，一目了然定位响应差异。

### 4. 导出 HAR 1.2 归档
1. 可在列表直接多选需要留痕的流量（或点击顶部「导出全量」）。
2. 点击「**导出 HAR**」按钮，系统生成合规命名的 `.har` 文件并自动下载。
3. 可直接在 **Burp Suite** 菜单中选择 `Engagement tools -> Import -> HAR file` 将流量完整导入 Repeater 与 Proxy 模块继续深入复测。

---

## MCP 联动工具

外部 AI 渗透智能体可通过下列门面工具调用中继能力（历史原子名称 `testnet_http_relay` 等仍兼容可用）：

| 调用方式 | 功能描述 | 核心输入参数 |
| :--- | :--- | :--- |
| `testnet_http(action="relay")` | 发送单次 HTTP 请求并自动写入留痕库 | `method`, `url`, `headers`, `body`, `format`, `grep_regex` |
| `testnet_web_recon(action="browser_fetch")` | 服务端拉取页面并解析 DOM、表单、外链、脚本引用与前端框架指纹 | `url`, `extract`, `timeout`, `headers` |
| `testnet_http(action="batch")` | 高并发批量路径/参数探活（支持 `{{FUZZ}}` 占位符） | `base_url`+`paths` 或 `urls` 或 `url_pattern`+`payloads`, `concurrency`, `timeout`, `filter_status` |
| `testnet_http(action="view_body")` | 分片查看指定流量记录的完整 Body 内容（`part=res` 默认响应体，`part=req` 请求体） | `record_id`, `part`, `offset`, `limit`, `grep_regex` |
| `testnet_http(action="diff")` | 结构化对比两个 HTTP 响应的差异点 | `record_id_a`+`record_id_b` 或 `request_a`+`request_b` |
| `testnet_http(action="list_records")` | 按项目/资产范围分页检索流量留痕 | `project_id`, `asset_id`, `method`, `keyword`, `page_no`, `page_size` |
| `testnet_http(action="get_record")` | 读取单条留痕的完整请求/响应详情（大 Body 自动分片内联） | `record_id` |
| `testnet_http(action="export_har")` | 将留痕导出为标准 HAR 1.2 结构（单次上限 500 条，超出请按 ids/项目增量导出） | `ids`, `project_id`, `asset_id` |

### 报文脱敏与留痕审计

- 中继默认完整留存原始请求头与响应头（`store_raw=true`），保证审计回放零失真；设为 `false` 时，`Authorization`、`Cookie` 等敏感头脱敏入库。
- 跨主机/跨域重定向或 HTTPS 降级时自动剥离 `Authorization`、`Cookie` 等敏感认证头，防止凭据随重定向外泄。

### 中继自动登记资产（可选）

`relay` 支持传入 `autoRegisterAsset`（默认 `false`）：开启后，首次中继某个新 host 时自动在资产库登记**主域名（domain）与 Web 站点（web）**资产（来源标记 `AGENT_RELAY`，已存在则幂等跳过），新建结果通过响应的 `auto_registered_asset` 字段回报。适合让 Agent 在探测过程中「边打边建库」，保持资产台账与实际探测面同步。

---

## 相关文档

- [MCP 概述](/mcp/overview) — TestNet 接入 AI Agent 的整体方式
- [MCP Action 速查](/mcp/actions) — relay / diff / list_records 等 action 一览
