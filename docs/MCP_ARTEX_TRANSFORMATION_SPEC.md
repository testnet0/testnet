# TestNet 平台 MCP 服务端面向 ARTEX 智能体协同改造技术规范

> **目标受众**：TestNet 平台研发工程师 / 协同执行 Agent  
> **文档定位**：本规范详细定义 TestNet 平台服务端（`testnet-server`）与 Web 端（`testnet-web`）针对 ARTEX 等外部多智能体系统的协议优化与能力增强方案，提供精确的代码文件路径、接口契约变更、实现示例与回归测试命令。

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

## 二、详细代码改造清单（testnet-server）

### 2.1 资产与图谱门面轻量投影改造（View Projection）

#### 涉及文件
- `src/main/java/com/testnet/ai/mcp/tools/facade/AssetFacadeToolExecutor.java`
- `src/main/java/com/testnet/ai/mcp/tools/QueryAssetsToolExecutor.java`
- `src/main/java/com/testnet/ai/mcp/tools/QueryAssetGraphToolExecutor.java`

#### 改造点 1：入参 Schema 扩展
在 `AssetFacadeToolExecutor` 与 `QueryAssetsToolExecutor` 的 `getInputSchema()` 中增加 `view` 枚举字段：
```java
// 在 properties 定义中追加:
properties.put("view", Map.of(
    "type", "string",
    "enum", List.of("brief", "summary", "full"),
    "description", "返回字段投影模式：brief（极简核心字段，节省Token，默认）、summary（含指纹和关键标签）、full（全量属性）",
    "default", "brief"
));
```

#### 改造点 2：投影裁剪工具方法
在 `com.testnet.ai.mcp.McpToolUtils` 中添加通用的资产字典裁剪辅助方法：
```java
public static Map<String, Object> projectAssetRecord(Map<String, Object> raw, String assetType, String view) {
    if ("full".equalsIgnoreCase(view)) {
        return raw;
    }
    Map<String, Object> projected = new LinkedHashMap<>();
    // 公共字段
    projected.put("id", raw.get("id"));
    projected.put("type", assetType);
    projected.put("projectId", raw.get("projectId"));
    
    switch (assetType.toLowerCase()) {
        case "subdomain":
            projected.put("subdomain", raw.get("subdomain"));
            projected.put("cname", raw.get("cname"));
            if ("summary".equalsIgnoreCase(view)) {
                projected.put("ips", raw.get("ips"));
            }
            break;
        case "ip":
            projected.put("ip", raw.get("ip"));
            projected.put("isCdn", raw.get("isCdn"));
            if ("summary".equalsIgnoreCase(view)) {
                projected.put("location", raw.get("location"));
                projected.put("asn", raw.get("asn"));
            }
            break;
        case "port":
            projected.put("port", raw.get("port"));
            projected.put("protocol", raw.get("protocol"));
            projected.put("service", raw.get("service"));
            if ("summary".equalsIgnoreCase(view)) {
                projected.put("banner", raw.get("banner"));
            }
            break;
        case "web":
            projected.put("url", raw.get("url"));
            projected.put("title", raw.get("title"));
            projected.put("statusCode", raw.get("statusCode"));
            if ("summary".equalsIgnoreCase(view)) {
                projected.put("fingerprint", raw.get("fingerprint"));
            }
            break;
        case "api":
            projected.put("path", raw.get("path"));
            projected.put("method", raw.get("method"));
            if ("summary".equalsIgnoreCase(view)) {
                projected.put("authType", raw.get("authType"));
            }
            break;
        case "vul":
            projected.put("title", raw.get("title"));
            projected.put("severity", raw.get("severity"));
            projected.put("targetUrl", raw.get("targetUrl"));
            if ("summary".equalsIgnoreCase(view)) {
                projected.put("cve", raw.get("cve"));
            }
            break;
        default:
            return raw;
    }
    return projected;
}
```

#### 改造点 3：`QueryAssetGraphToolExecutor` 拓扑裁剪
在 BFS 遍历返回节点集合时，若 `view` 未显式指定为 `full`，剥离 node 的 `rawHeaders`、`htmlBody`、`screenshot` 等高字节属性，仅保留 `id`、`label`、`type`、`riskLevel` 与连边 `relation`。

---

### 2.2 异步任务 Await 增强与取消联动（Task Lifecycle）

#### 涉及文件
- `src/main/java/com/testnet/ai/mcp/tools/AwaitTasksToolExecutor.java`
- `src/main/java/com/testnet/ai/mcp/tools/facade/TaskFacadeToolExecutor.java`
- `src/main/java/com/testnet/ai/mcp/McpJsonRpcDispatcher.java`

#### 改造点 1：Await 返回附带增量摘要（Composite Await Result）
当 `task_facade(action="await")` 等待结束且状态为 `SUCCESS` 时，自动聚合产出摘要，避免 Agent 额外调用 `get_task_output`：
```java
// 在 AwaitTasksToolExecutor 执行成功分支中增强返回 Map:
Map<String, Object> resultPayload = new LinkedHashMap<>();
resultPayload.put("taskId", taskId);
resultPayload.put("status", finalStatus);
resultPayload.put("durationMs", elapsedMs);

// 提取前 1000 字符的结构化输出摘要 (如 JSON/行文本预览)
String outputExcerpt = taskOutputService.getTaskOutputExcerpt(taskId, 1000);
resultPayload.put("outputExcerpt", outputExcerpt);

// 统计该任务生成的资产变动数量 (如有)
Map<String, Integer> deltaAssets = assetLinkageService.countAssetsProducedByTask(taskId);
resultPayload.put("deltaAssets", deltaAssets);
```

#### 改造点 2：MCP 取消通知绑定（`notifications/cancelled`）
在 `McpJsonRpcDispatcher.java` 中支持处理标准 MCP 取消通知：
```java
if ("notifications/cancelled".equals(request.getMethod())) {
    Map<String, Object> params = request.getParamsAsMap();
    String requestId = (String) params.get("requestId");
    // 查找该请求关联正在异步运行的 taskId 并调用 TaskDispatcherService.cancelTask
    taskDispatcherService.cancelTaskByClientRequestId(requestId);
    return null; // 通知无需 JSON-RPC 回复
}
```

---

### 2.3 任务意图排他与并发去重（Intent De-duplication）

#### 涉及文件
- `src/main/java/com/testnet/ai/mcp/tools/facade/WorkflowFacadeToolExecutor.java`
- `src/main/java/com/testnet/ai/mcp/tools/RunWorkflowToolExecutor.java`

#### 改造方案
在 `workflow_facade(action="run")` 入口增加目标并发校验逻辑：
1. 提取入参：`projectId`、`workflowId`、`target`；
2. 查询 Redis 或数据库任务表：检查同 `projectId + workflowId + target` 是否已有状态为 `PENDING` 或 `RUNNING` 的活动任务；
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
- `src/main/java/com/testnet/ai/mcp/tools/facade/HttpFacadeToolExecutor.java`
- `src/main/java/com/testnet/engagement/service/impl/HttpRelayServiceImpl.java`

#### 改造点
在 `http_facade(action="relay")` 的返回值中，显式包含 `httpRecordId` 以及请求/响应指纹：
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
当 Agent 调用 `http_facade(action="export_har", recordIds=[1024])` 时，直接返回标准格式的 HAR 1.2 JSON 字符串，可直接作为 ARTEX 漏洞报告的流量证据。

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

### 4.1 后端单元与集成测试
```bash
cd /home/testnet/testnet-public/testnet-server
mvn test -Dtest=AssetFacadeToolExecutorTest,WorkflowRunMcpToolsTest,McpJsonRpcDispatcherTest,HttpRelayToolExecutorTest
```

### 4.2 MCP 端到端协议测试
```bash
cd /home/testnet/testnet-public
# 运行 MCP 协议与门面测试套件
python3 -m pytest tests/api/test_mcp_protocol.py tests/api/test_mcp_e2e.py -v
```

### 4.3 cURL 手动验证 Brief 模式
```bash
# 验证 asset_facade 的 brief 模式
curl -X POST http://localhost:8081/mcp/v1 \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer <YOUR_API_KEY>" \
  -d '{
    "jsonrpc": "2.0",
    "id": 1,
    "method": "tools/call",
    "params": {
      "name": "testnet_asset_facade",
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
