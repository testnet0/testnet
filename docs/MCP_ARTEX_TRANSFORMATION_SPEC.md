# TestNet 平台 MCP 服务端面向 ARTEX 智能体协同改造技术规范

> **目标受众**：TestNet 平台研发工程师 / 协同执行 Agent  
> **文档定位**：本规范定义 TestNet 平台 Go 服务端（`vnext/`）与 Web 端（`testnet-web/`）针对外部多智能体系统的 MCP 协议优化与能力增强方案，提供代码文件路径、接口契约变更与回归测试命令。  
> **架构迁移注记**：TestNet 后端已完成从 Java/Spring Boot 到 Go（`vnext/`）的全量迁移（验收见 TESTNET-5057 / TESTNET-5110），新功能统一在 `vnext/` 开发；旧 Java 工程 `testnet-server/` 已随 TESTNET-5190 从仓库删除。下文文件路径与回归测试命令已对齐至 Go 后端 `vnext/` 实现。  
> **工具名注记**：早期草案中的 `*_facade` 命名已统一为实际暴露的 MCP 门面工具名（`testnet_asset` / `testnet_task` / `testnet_workflow` / `testnet_http` 等，以 `vnext/internal/transport/mcp/registry.go` 为准）。

---

## 一、改造背景与设计准则

### 1.1 背景
ARTEX（Go + Next.js）作为外部多智能体决策系统，通过标准 MCP 协议（`POST /mcp/v1`）接入 TestNet 平台。在对接测试中发现以下关键工程瓶颈：
1. **上下文爆炸（Token Bloat）**：TestNet 资产与拓扑查询默认回显全量字段（大段 HTML、完整响应头、证书、Raw Banner），单个分页查询即可消耗数万 Token，冲垮 Agent 的上下文窗口。
2. **异步执行效率低**：任务等待依赖多次轮询或需要二次调用获取输出，缺乏一次性带回输出摘要的能力。
3. **高并发探测冲突**：多 Worker 并发时缺乏针对同一资产/目标的运行期意图排他与去重机制。
4. **流量留痕与证据链路脱节**：HTTP Relay 单步验证产出的记录缺少直观关联标识，不利于 Agent 归档 HAR 1.2 证据。

### 1.2 核心设计准则
- **零破坏性（Non-breaking）**：所有新增参数均为可选，默认行为或参数兜底保证向后兼容既有 MCP 客户端（如 Claude Desktop、Cursor、通用 Agent）。
- **极简投影（Token-Conservative by Default）**：对大体积工具引入 `view: "brief" | "summary" | "full"` 模式，默认采用 `brief` 裁剪投影。
- **Fail-Closed 安全基线**：维持现有的 `strictScope` 目标范围硬隔离机制，不因协议增强降低权限边界。

---

## 二、详细代码改造清单（Go 后端 `vnext/`）

### 2.1 资产与图谱门面轻量投影改造（View Projection）

#### 涉及文件
- `vnext/internal/transport/mcp/registry.go`（门面工具 Schema 定义）
- `vnext/internal/v1/mcpfacade/asset_facade.go`（`testnet_asset` 查询与投影裁剪）
- `vnext/internal/v1/mcpfacade/misc_facade.go`（`testnet_query_asset_graph` 拓扑裁剪）

#### 改造点 1：入参 Schema 扩展
在 `testnet_asset` 与 `testnet_query_asset_graph` 的输入 Schema 中支持 `view` 枚举字段：
```json
{
  "view": {
    "type": "string",
    "enum": ["brief", "summary", "full"],
    "description": "返回字段投影模式：brief（极简核心字段，节省 Token，默认）、summary（含指纹和关键标签）、full（全量属性）",
    "default": "brief"
  }
}
```

#### 改造点 2：投影裁剪规则
在 `vnext/internal/v1/mcpfacade/asset_facade.go` 中按资产类型对记录做字段裁剪（`full` 返回完整字段；`brief` / `summary` 仅保留核心字段）：
- 公共字段：`id`、`type`、`projectId`
- `subdomain`：`subdomain`、`cname`（`summary` 追加 `ips`）
- `ip`：`ip`、`isCdn`（`summary` 追加 `location`、`asn`）
- `port`：`port`、`protocol`、`service`（`summary` 追加 `banner`）
- `web`：`url`、`title`、`statusCode`（`summary` 追加 `fingerprint`）
- `api`：`path`、`method`（`summary` 追加 `authType`）
- `vul`：`title`、`severity`、`targetUrl`（`summary` 追加 `cve`）

#### 改造点 3：资产图谱拓扑裁剪
在 `testnet_query_asset_graph` BFS 遍历返回节点集合时，若 `view` 未显式指定为 `full`，剥离节点的 `rawHeaders`、`htmlBody`、`screenshot` 等高字节属性，仅保留 `id`、`label`、`type`、`riskLevel` 与连边 `relation`。

---

### 2.2 异步任务 Await 增强与取消联动（Task Lifecycle）

#### 涉及文件
- `vnext/internal/v1/mcpfacade/task_facade.go`（`testnet_task` await / cancel 逻辑）
- `vnext/internal/transport/mcp/server.go`（JSON-RPC 分发与 `notifications/cancelled` 处理）

#### 改造点 1：Await 返回附带增量摘要（Composite Await Result）
当 `testnet_task(action="await")` 等待结束且状态为 `SUCCESS` 时，自动聚合产出摘要，避免 Agent 额外调用 `get_task_output`：
```json
{
  "taskId": "<task-id>",
  "status": "SUCCESS",
  "durationMs": 1240,
  "outputExcerpt": "<前 1000 字符结构化输出预览>",
  "deltaAssets": {
    "subdomain": 12,
    "web": 4
  }
}
```

#### 改造点 2：MCP 取消通知绑定（`notifications/cancelled`）
在 `vnext/internal/transport/mcp/server.go` 中处理标准 MCP 取消通知 `notifications/cancelled`：解析 `params.requestId`，查找该请求关联的在途任务并触发任务取消，通知不返回 JSON-RPC 响应体（HTTP 202）。

---

### 2.3 任务意图排他与并发去重（Intent De-duplication）

#### 涉及文件
- `vnext/internal/v1/mcpfacade/workflow_facade.go`
- `vnext/internal/v1/exec/exec_workflow.go`

#### 改造方案
在 `testnet_workflow(action="run")` 入口增加目标并发校验逻辑：
1. 提取入参：`projectId`、`workflowId`、`target`；
2. 查询 PostgreSQL 任务/运行表：检查同 `projectId + workflowId + target` 是否已有状态为 `PENDING` 或 `RUNNING` 的活动任务；
3. **处理策略**：
   - 若入参未指定 `force: true` 且存在活动任务，则**不重复创建任务**，直接返回现有任务详情：
     ```json
     {
       "id": "existing-task-uuid",
       "status": "RUNNING",
       "isReused": true,
       "message": "检测到相同目标与工作流的任务正在执行中，已自动挂载至现有任务。"
     }
     ```
   - 避免多 Agent 或多并发 Worker 抢占节点池造成带宽与计算资源浪费。

---

### 2.4 流量中继 HAR 1.2 证据支持（Evidence Harmonization）

#### 涉及文件
- `vnext/internal/v1/mcpfacade/http_facade.go`
- `vnext/internal/v1/ops/http_record.go`
- `vnext/internal/v1/ops/http_record_relay.go`

#### 改造点
在 `testnet_http(action="relay")` 的返回值中，显式包含 `httpRecordId` 以及请求/响应指纹：
```json
{
  "httpRecordId": 1024,
  "statusCode": 200,
  "sha256": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  "harExportAvailable": true,
  "responseHeaders": { ... },
  "body": "..."
}
```
当 Agent 调用 `testnet_http(action="export_har", recordIds=[1024])` 时，直接返回标准格式的 HAR 1.2 JSON 字符串，可直接作为外部渗透系统的流量证据。

---

## 三、Web 端协同增强（testnet-web）

### 涉及文件
- `testnet-web/src/views/ai/mcp-access/index.vue`
- `testnet-web/src/api/mcp.ts`

### 改造内容
1. **MCP 客户端快速连接向导**：
   - 在 MCP Access 页面增加 "ARTEX 接入配置" 代码片段卡片，提供：
     - Server URL: `http://<server-ip>:8081/mcp/v1`
     - Transport: `Streamable HTTP`
     - 授权头格式：`{"Authorization": "Bearer <API_KEY>"}`
2. **实时调用流水监控**：
   - 增加按 `Mcp-Session-Id` 筛选的调用日志查看器，展示近期的 Tool Name、耗时、状态码及关联的资产与任务变更。

---

## 四、验证与回归测试指南

完成上述修改后，必须运行以下命令进行工程验证：

### 4.1 Go 后端单元与集成测试
```bash
cd vnext
go build ./...
go vet ./...
go test -count=1 ./internal/transport/mcp/... ./internal/v1/mcpfacade/... ./internal/v1/mcpaudit/... ./internal/v1/ops/...
```
> 若需执行依赖真实 PostgreSQL 的 v1 MCP 集成测试，请先设置 `TESTNET_PG_DSN`。

### 4.2 MCP 端到端协议测试
```bash
# 运行 MCP 协议与门面测试套件（仓库根目录）
python3 -m pytest tests/api/test_mcp_protocol.py tests/api/test_mcp_e2e.py -v
```

### 4.3 cURL 手动验证 Brief 模式
```bash
# 验证 testnet_asset 的 brief 模式
curl -X POST http://localhost:8081/mcp/v1 \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer <YOUR_API_KEY>" \
  -d '{
    "jsonrpc": "2.0",
    "id": 1,
    "method": "tools/call",
    "params": {
      "name": "testnet_asset",
      "arguments": {
        "action": "query",
        "type": "subdomain",
        "view": "brief",
        "pageSize": 5
      }
    }
  }'
```
预期结果：返回内容中无长文本冗余字段，JSON 大小应小于 1KB。
