---
title: 更新日志
description: "TestNet 平台主要版本演进、新增功能与问题修复记录"
---

# 更新日志

本项目的所有显著变更都将记录在本文档中。

格式遵循 [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)，版本号遵循 [语义化版本规范](https://semver.org/lang/zh-CN/spec/v2.0.0.html)。

> [!NOTE]
> v2.x 版本的 AI 应用、AI 模型、AI 知识库、AI 流程编排、Ollama/DeepSeek 集成、gRPC、Elasticsearch 等功能已在 **v3.0 架构重构中移除**。如需了解当前功能，请以 v3.0 及之后版本为准。

## [Unreleased]

### Added
- **本地联调一键启停脚本与服务端契约自检套件（TESTNET-5255）**：新增 `scripts/tanjie-itest-env.sh`（Bash 3.2+ 兼容，子命令 `up|seed|status|down|reset`，运行态文件落在 `.tmp/tanjie-itest/`）——库与端口隔离（独立库 `testnet_itest`、独立端口 `127.0.0.1:18081`，不触碰默认 `testnet` 库与 `:8081`）；本机 PostgreSQL 优先、不可用时自动拉起 `postgres:16-alpine` 兜底；`up` 自动建库、编译 `vnext/cmd/testnet`（按源码指纹缓存二进制）、强制联调环境变量并轮询 `/readyz`；`seed` 经真实 `POST /api/v1/auth/login` 取 JWT，辅以幂等 SQL 注入确定性夹具（项目 `scope_config`/`roe_policy`、1 公司 / 1 域名 / 2 子域 / 2 IP / 2 端口 / 3 Web / 3 条不同可信状态漏洞、可选模拟探针节点），产出含 baseUrl、mcpUrl、mcpApiKey、jwt、projectId 与 `assets.*` / `vuls.*` 的 `context.json`，可重复执行。新增 `tests/integration/test_tanjie_contract.py`（纯 Python 3 标准库，零第三方依赖）覆盖 5 组真实契约回归：MCP `/mcp/v1` initialize → tools/list（断言 11 核心门面）→ `testnet_project` / `testnet_asset` 调用；`GET /api/v1/integration/assets/snapshot` 的静态 Key 鉴权、授权边界回传、excludeCdn 与阴性知识默认过滤、limit+cursor 分页无重无漏；`GET /api/v1/asset/graph/skeleton` 双通道放行且普通 `/api/v1/asset/graph` 用静态 Key 仍 401；`POST /api/v1/integration/writeback/batch` 的 created → skipped → updated 与 `sub_domain` 归一化；Webhook 的 SSRF 拒绝、本地接收器订阅、`vul.retest_requested` 真实投递与 `X-TestNet-Signature` HMAC-SHA256 验签、静态 Key 提交 FIXED 与同 key 幂等重放。
- **顶栏跨资产全局快速搜索（TESTNET-5262）**：新增 `GET /api/v1/asset/global-search`（登录即可访问，`q` 关键字长度不足 2 直接返回空分组且不查库，`projectId` 可选，`perTypeLimit` 默认 5、封顶 20）按 company/domain/subdomain/ip/port/web/api/vul/app 分组返回命中计数与轻量标识字段；所有查询 fail-closed 经 `user_project` 项目范围过滤（越权 `projectId` 返回空分组），并按 `asset:<type>:view` 逐类跳过无权限资产。前端新增 `GlobalAssetSearch` 顶栏搜索组件，仅通过点击/输入触发、不注册任何全局快捷键监听，280ms 防抖并中止/丢弃过期响应，自动透传当前项目作用域并展示「当前项目范围 / 全局范围」提示，结果按资产类型分组展示并在点击命中项时打开 `AssetInspectorDrawer` 查看详情；中英文 i18n 同步上线，并补齐后端真实 PostgreSQL 集成测试与前端单测。
- **工作流任务真实 ExecutionSpec 编译与资产信封结构化 DAG 路由（TESTNET-5211）**：工作流节点任务此前只有占位输入（上游 join 的原始文本），客户端拿到无法按 DSL 语义执行。现 `createRun` 经 `recompileTriggerTasks` 为 TRIGGER 任务编译真实严格规格（工具缺失或编译失败置 `FAILED` fail-closed），`advanceDAG` 优先读取解析器写入的 `testnet_asset_envelope` 信封按真实资产 id/载荷路由下游（per-channel `filter` / `when` 求值、全滤且 `skipOnNoInput` 时节点 `SKIPPED`、按工具 `batch` 声明分块或逐项建任务，无信封回退既有 join 输出路径）；解析器为 workflow 任务（`runId` 非空）每条落库资产额外写一行信封（确定性 md5 id、`ON CONFLICT DO NOTHING`，写入失败只降级该行结构化路由）。工具运行（`NewToolRunTask`）同步编译真实线缆契约规格（`contractVersion 1.1.0`、strict、无未渲染占位符）与解析器可消费的 `OutputConfig`，`batch.enabled` 工具按 `batch.size` 分块，每块一个任务携带 `originAssetIds` / `targetAssetMapping`；8 类资产上下文加载补 `testnet_asset_ip` JOIN 与驼峰别名，`dslcore` 导出 `BatchConfig` / `BuildOutputConfig` 且 args 中列表值输入按项展开（不再漏出 Go 切片格式）。无 schema 变更。
- **JWT 吊销状态外置与多副本 Worker 隔离（TESTNET-5196）**：进程内 `revoked` / `revokedU` 两个 map 迁出到共享 `testnet` 库——新增幂等迁移 `0002_jwt_revocation.sql` 与 `testnet_jwt_revoked_token` / `testnet_jwt_user_revocation` 两表（同步 `deploy/testnet-pg.sql` 基线）；`internal/v1/revocation.go` 统一读写，只缓存**正向**吊销（"未吊销"每次查共享库，跨副本登出/禁用即时生效，查询失败 fail-closed），登出、刷新轮换、重置/修改密码、禁用用户、角色分配与角色权限/状态变更全部落持久化吊销，刷新端点不再接受已吊销的旧令牌；新增 `v1-revocation-cleanup` 后台循环定期清理过期行。后台轮询循环按 `--role` / `TESTNET_ROLE` 收口（仅 `all` / `orchestrator` 启动调度、解析、编排、告警、webhook 与清理循环，`api` / `mcp` 等仅提供 HTTP 请求处理，`TESTNET_V1_WORKERS=auto|on|off` 可强制开关），关键单活循环以 PostgreSQL Advisory Lock 会话租约保证同一时刻只在一个副本运行（持有者退出后其余副本自动接管）。
- **受控内网探测代理转发通道（Stage 3，TESTNET-5188）**：新增 `POST /api/v1/integration/nodes/{nodeId}/probe`（HTTP/TCP 两种类型）经 `testnet-client` 节点通道转发定向探测，服务端以同步 RELAY 任务模式派发（`source_asset_type='PROBE_PROXY'`，发布 `TASK_AVAILABLE` 后轮询终态 `task_output`）。服务端 fail-closed 守卫全覆盖：强制 `user_project` 项目范围、项目 `scope_config.inScope` 白名单（空则拒绝）与 `outOfScope` 黑名单优先、每主机 QPS 上限（默认 5/s）、阻断回环/链路本地（含 `169.254.169.254` 云元数据）/组播/保留地址/`.localhost` 及元数据域名并对可解析目标做 DNS 解析后逐 IP 校验、禁止 shell/Docker socket/SOCKS/隧道、方法白名单（PUT/PATCH/DELETE 仅 `full_pentest` 且未 `forbidDestructive`，TRACE/CONNECT 永不放行）、响应体截断 16KB、超时上限与敏感请求头脱敏，全链路留 `testnet_integration_probe_audit` 审计（放行/拦截/失败/超时皆落库）。节点新增 `probe_proxy_enabled` 开关（默认关闭、老节点兼容），仅在线且显式授权节点承接探测任务；新增 `GET /api/v1/integration/probe/audit/list` 审计查询与权限码 `integration:probe:execute` / `integration:probe:view`。前端节点卡片新增「定向探测代理」开关与「探测审计」入口（审计抽屉按节点分页展示目标/结果/状态码/耗时/拦截原因），中英文 i18n 同步上线。DDL 幂等并入部署基线与内嵌迁移（无带外回调表/路由）。
- **项目级授权边界、渗透画像标签、APP 一等资产与高价值骨架图导出（TESTNET-5186）**：`testnet_project` 新增 `scope_config` / `roe_policy` jsonb 列承载结构化测试范围（`inScope`/`outOfScope`，一行一项：域名 / URL 前缀 / CIDR）与 RoE 渗透策略（`mode`=`poc_only`|`full_pentest`、`maxQpsPerHost`、`allowedTimeWindow`、`forbidDestructive`）；历史项目两列为 NULL 时由 `support.DefaultRoE()` 按 PoC-only + 禁止破坏性操作兜底，非管理员对未授权项目的读写一律 fail-closed 403，越界保存参数在入库前校验拒绝。Web/API 资产新增渗透高价值画像列（`importance_tier` P0/P1/P2、`is_login_page`、`is_admin_panel`、`is_api_doc`、`waf_vendor`、`auth_required`、`cert_fp`；IP 新增 `is_cdn`），列表列 / 表单开关字段 / FOFA 快捷筛选与中英文 i18n 同步上线。新增 `testnet_asset_app` 一等资产表（应用名称 / APP类型 / 包名 / 版本 / 平台 / 后端API域名 / 关联Web）与通用 CRUD 端点 `/api/v1/asset/app`（含 import/export），前端新增「APP/小程序」菜单与列表页（路由 `asset/app`、权限 `asset:app:*`，permissions.yaml SSOT 同步再生成 3 角色 / 170 权限种子）。新增项目级高价值关联骨架图导出 `GET /api/v1/asset/graph/skeleton`（仅收录高价值 Web/API 与 APP 后端域名命中的子域等节点，边含 SHARES_IP/SHARES_CERT/SAME_ROOT_DOMAIN/SAME_COMPANY/APP_CALLS_API/HOSTS_APP 与结构外键，`maxNodes`∈[10,300] 默认 150、`maxEdges`∈[10,2000] 默认 500，`user_project` fail-closed）；项目工作台图谱页新增「导出高价值骨架图」按钮（JSON 下载，供 Gatyusha 因果攻击路径推演消费），并新增「授权边界」Tab 结构化编辑 In/Out-of-Scope 与 RoE 策略。
- **TestNet↔Gatyusha 集成数据通道（Stage 1，TESTNET-5184）**：新增 `vnext/internal/v1/integration/` 包与 9 条 `/api/v1/integration/*` 路由——① 资产快照增量导出 `GET /api/v1/integration/assets/snapshot`（8 类资产 UNION 归一投影、`external_ref=testnet:<type>:<id>`、`updatedAfter` 水位、aliveOnly/excludeCdn/hasRiskSignal 预过滤、base64url keyset 游标分页不重不漏）；② 批量幂等写回 `POST /api/v1/integration/writeback/batch`（`(project_id, idempotency_key)` 唯一台账幂等，逐项 created/updated/skipped/error，单项失败不拖垮整批，全部留 `AGENT_WRITEBACK` 变更审计）；③ 项目级 Webhook 订阅与投递（事件目录闭合为 `workflow.completed`/`asset.exposed_change`/`vul.retest_requested`，单一后台 worker 轮询变更源入队，HMAC-SHA256 `X-TestNet-Signature: t=<unix>,v1=<hex>` 签名，有界指数退避重试 30s 翻倍封顶 1h，SSRF 默认 fail-closed 且 DNS 解析后逐 IP 校验、禁止重定向，运维可经 `TESTNET_INTEGRATION_WEBHOOK_TRUSTED_HOSTS` 显式信任内网主机/CIDR）。全部端点复用 `user_project` fail-closed 项目范围闸门，权限码 `integration:snapshot:view` / `integration:writeback:edit` / `integration:webhook:view` / `integration:webhook:edit`；部署基线新增 3 张表与权限种子。
- **测绘工作流噪声分级、资产变更 Diff 摘要与静态预处理产物只读挂载（TESTNET-5185）**：工作流运行级 `noiseProfile` 档位（`passive_only` / `low_noise_verify` / `full_recon`，空值/历史调用回落 `full_recon` 保持兼容）持久化于 `testnet_workflow_run.metadata` jsonb 列（零 DB 迁移），编排引擎每轮按运行行重放策略；`passive_only` 仅放行零主动发包节点、其余节点在创建任务前收敛 `SKIPPED` 并留审计原因（未知工具 fail-closed 视为主动，节点分类先剥离 `toolId@version` / `tool://` 前缀），`low_noise_verify` 阻断全量爆破/全模板节点并注入并发与限速上限（`threads≤4`/`concurrency≤4`/`rate≤10`）附 `_noiseLimits` 审计块，档位与节点分类写进任务 `inputParams` 与节点 `Metadata`；REST `runNow`/`runForAssets`/`batchRunWorkflow`、`POST /task/test` 与 MCP `testnet_workflow` 均透传并校验档位，非法值在创建任何任务前拒绝。节点分类支持 DSL `noiseClass` 显式声明（schema、严格 YAML 解析器、客户端校验器与前端生成类型同步放行该字段）。新增 `GET /api/v1/asset/changes/diff`（基于 `testnet_asset_change_log` 反向关联 8 类资产表过滤项目归属，按类型聚合新增/变更/消失计数，`newAliveWeb` 仅收录存活 Web，另高亮新增开放端口与子域名）与 `GET /api/v1/asset/preprocess/artifacts`（既有 `custom_fields` 的 `preprocessArtifacts` 保留键只读列举，按资产类型逐类校验 `asset:<type>:view`）；两接口均走 `user_project` fail-closed 闸门。前端 `ExecuteTestModal` 工作流 REAL 模式新增噪声分级选择器，`Dashboard` 新增最近 24h 变更 Diff 区块（窗口每次加载现算，静默轮询与失败降级不触发全局加载条）。
- **通知渠道统一管理（全渠道整合）**：新增 `testnet_notification_channel` 渠道实例表与「系统配置 → 通知渠道管理」页面（V1.0.54 迁移 + 部署基线 + H2 schema 三源同步），邮件、站内信、Webhook、钉钉、飞书、Telegram、企业微信 7 类渠道全部作为普通渠道实例集中配置（同类可多条实例，如多个钉钉群/两套 SMTP），规则页渠道下拉改为选择渠道实例（保存 `channelId`，`effectType` 由后端按实例类型自动回填，规则 extraConfig 仅保留模板与过滤参数，不再承载任何 webhookUrl/secret/botToken 等凭据）。发送链路统一为「渠道实例 config 合并进 NotificationContext.extraConfig → 各渠道发送器消费」，`EmailChannelSender` 与 `MailSenderFactory` 改为从渠道配置读 SMTP 参数，不再依赖 `sys.mail.*` 全局配置；新增统一「测试发送」端点（凭据经掩码下发、编辑留空保留原值），系统配置页移除独立邮件 SMTP 卡片与测试邮件入口；通知规则事件类型下拉由 2 项补齐为后端全部 10 项（含节点离线/任务与工作流失败完成/测试失败完成等系统事件），使系统告警也能通过任意已配置渠道投递；新增 `notification:channel:view/edit` 权限码与 `system:notification-channel` 菜单。站内信无规则命中时的全员兜底投递保留（系统安全机制），IN_APP 渠道实例仅用于让规则可主动选择。
- **MCP 调用流水持久化与接入页运行观测面板**：后端 `McpCallAuditService` 由内存环形缓冲（最近 200 条、重启即清）升级为 PostgreSQL 持久化——新表 `testnet_mcp_call_log`（V1.0.31 migration，H2 测试 schema 与部署基线 `deploy/testnet-pg.sql` 同步），落库失败仅告警不阻断 MCP 调用链路，`error_message` 截断 2000 字符，流水保留 90 天（每日 03:30 定时 + 启动时清理）；`GET /api/v1/mcp/call-log/list` 兼容保留（内部改查库），新增 `GET /api/v1/mcp/call-log/page`（远程分页 + `rangeHours` 时间窗口，上限 90 天）与 `GET /api/v1/mcp/call-log/stats`（当日总数/失败数/成功率/平均耗时 + 最近 24 小时分布 + Top5 工具；聚合为一次范围查询 + 内存分桶，不依赖数据库方言函数）。前端 MCP 接入页同步重构为双栏工作台——左栏「接入向导」三步时间线（选择 AI 客户端 → 写入连接配置 → 验证调用链路），右栏「运行观测」常驻面板（今日调用/成功率/平均耗时统计卡、24h 调用分布热力条带失败占比红层与悬浮明细、调用流水远程分页 + 最近 24 小时/7 天/30 天范围筛选 + 失败原因悬浮全文），窄屏自动堆叠，新增 `McpRunStats` 组件与 17 组中英文案。
- **MCP 异步任务 Await 增强与取消联动（ARTEX §2.2）与调用流水监控**：`testnet_await_tasks` 等待期间登记 requestId→taskIds 取消绑定（`McpTaskCancellationRegistry`，有界 256 条、超限淘汰最早防泄漏），客户端发送标准 MCP `notifications/cancelled`（无 id 合法通知）即联动取消关联任务（带 id 协议违规仍回 -32601，行为不变）；COMPLETED 终态任务回带 `outputExcerpt`（任务输出前 1000 字符截断，summary 字段保持向后兼容）与按 runId 聚合的工作流资产产出增量 `deltaAssets`（按资产类型计数），聚合层新增 `durationMs`；`McpContext` 新增 requestId 随 `wrap()` 透传；补齐调用流水监控后端：`McpCallAuditService` 内存环形缓冲最近 200 条工具调用记录（toolName/耗时/成败/错误信息，线程安全），新增 `GET /api/v1/mcp/call-log/list`（mcp:view 权限，sessionId 筛选、limit 缺省 50 上限 200）。
- **真实 PostgreSQL 冒烟门禁接入 CI**：新增 PG-Smoke 流水线（main.push 与 PR 双入口，改动 `deploy/**`、服务端 `src/main`、H2 schema 或 `.cnb.yml` 触发）——容器内 apt 起 PostgreSQL（基线自声明适用于 PG 14+，本地 dev 与生产为 16）并 fail-closed 导入 `deploy/testnet-pg.sql` 基线（`ON_ERROR_STOP=1` + 表数量断言），classpath 直启后端（test profile 数据源/Redis/MCP API Key 经 CLI 参数优先级覆盖为真实 PG，Flyway 保持关闭）。断言体沉淀为 `tests/api/test_pg_smoke.py`（纯标准库，支持 `--self-test` 离线自检，纳入 `verify_all.py` 专项套件）共 18 项断言：REST 登录 + 项目增/改/删覆盖 SELECT/INSERT/UPDATE/逻辑删除；MCP 全链覆盖 initialize 协商、notifications/initialized、tools/list 11 门面契约、testnet_project/testnet_asset 增查删（MCP 写入经 REST 交叉读回）、PROJECT_NOT_FOUND/ASSET_NOT_FOUND 稳定错误码与会话终止 404 语义。补齐"H2 容忍而真实 PG 报错"缺陷类（如 boolean 列被写整数）的 CI 防线，全链已在本地 postgres:16 容器完整演练（18/18 通过）。
- **MCP 工作流触发并发去重与 force 直通（ARTEX §2.3）**：`testnet_run_workflow` 与 `testnet_workflow(action=run)` 触发前探测同项目同工作流下进行中 WorkflowRun（STATUS_RUNNING）内的活动状态任务（PENDING/ASSIGNED/RUNNING/PARSING/WAITING），按 targetValue 精确串匹配或 sourceAssetId 解析资产ID匹配识别重复目标——全部命中（含单目标命中）直接挂载现有任务返回 `status=reused`/`isReused=true` 及现有 runId/taskIds，不重复触发；多目标部分命中仅对未命中目标触发，命中目标回带 `skippedTargets`；探测查询异常 fail-open 照常触发不阻断主流程。新增 `force` 参数（默认 false）：true 时跳过去重检查强制重复触发。匹配口径为 best-effort：targetValue 支路精确串匹配，大小写/协议前缀等规范化形态差异不命中（仅可解析为库内资产的目标由 sourceAssetId 兜底）。
- **MCP HTTP 中继 HAR 证据增强（ARTEX §2.4）**：`testnet_http(action=relay)` 成功且流量记录可查时，计算存储响应体 (res_body) 的 SHA-256 指纹并回传 `sha256` 与 `har_export_available=true` 证据键，Agent 可直接以 record_id 调用 `testnet_http(action=export_har, ids=[record_id])` 导出标准 HAR 1.2 流量证据；记录不存在/响应体为空/查询异常/服务未注入时静默降级不添加证据键，不影响中继主流程。
- **资产检索 FOFA 风格冒号简写与自然语言短语回退**：高级查询语法新增 `field:value` 冒号简写——仅当字段可解析为实体持久化列时展开为等价的 `field="value"` 引号语法，含冒号的普通关键词（如 URL）保持关键字搜索，不会被误判为条件导致合法关键词静默零结果（字段→列名解析逻辑同步抽取为统一方法：精确映射/大小写不敏感/驼峰下划线互转/通用别名四级回退）；`&&` / `||` 组合中的带引号短语与无操作符裸词组按关键字搜索条件处理，`"任务执行失败"`、`任务执行失败 || 节点` 等自然语言组合不再抛「不支持的查询语法」；新增冒号简写、URL 关键词、引号短语、裸词组合与混合条件 5 组单测。
- **Excel 导入重复行明细回显**：8 类资产导入监听器（company/domain/subdomain/ip/port/web/api/vul）在去重命中（实际执行更新）时记录行号与业务键明细（如「第 3 行: 10.66.0.2」，上限 50 条防响应膨胀），前端导入完成后以弹窗展示重复明细，便于核对哪些行命中了已有记录。
- **工具/工作流列表批量操作**：工具库新增批量启用/批量禁用/批量删除，工作流列表新增批量运行/批量删除（工具栏「批量操作」下拉入口；共享 CRUD 骨架新增 `toolbar-batch` 插槽并暴露勾选状态与统一删除弹窗回调，逐项执行并汇总成功/失败计数）。
- **商店更新前确认弹窗与拉取失败态**：DSL 商店抽屉更新工具/工作流前弹确认框（展示名称与「本地版本 → 远程版本」版本对，无本地版本时退化为「更新至最新版本」）；远程商店拉取失败显式呈现错误态与重试入口，不再伪装成「商店中暂无可用工具」空态。
- **漏洞可信生命周期状态机、证据胶囊与复测闭环（TESTNET-5187）**：新增 `vnext/internal/v1/vultrust` 纯函数包（状态常量、历史值 `MapLegacy` 映射、`CanTransition` 严格边集 + 恒等无操作 + 历史状态兼容采纳、证据胶囊解析与结论推导），在既有 `vul_status` 值域上安全扩展 `SUSPECTED` / `VERIFIED_BY_AGENT` / `FALSE_POSITIVE` / `RETESTING` / `FIXED` 五个可信状态（历史值保持可读，无破坏性回填）。部署基线新增 `proof_capsule` / `false_positive_reason` / `false_positive_fingerprint` 列与复测表 `idempotency_key` / `request_payload` 列（均幂等、向前兼容）；新增 `POST /api/v1/asset/vul/{id}/retest`（项目归属 fail-closed + 状态前置校验 → 置为 RETESTING 并落 REQUEST 复测行，quick_check 载荷经 `vul.retest_requested` Webhook 播报，项目无订阅时接口如实返回提示而非静默失败）与 `POST /api/v1/asset/vul/retest/result`（幂等回写：eliminated→FIXED、仍复现→VERIFIED_BY_AGENT、证伪→FALSE_POSITIVE 并沉淀阴性原因与指纹，INCONCLUSIVE 仅记录证据）。Stage-1 Webhook 派发收敛为只播报 REQUEST 行；快照导出投影证据胶囊与阴性字段并默认过滤阴性状态（`includeFalsePositives` 显式回捞）；图谱未修复口径排除阴性状态；前端新增漏洞证据胶囊抽屉（证据字段、误报原因、发起复测与复测时间线）、可信状态标签/筛选与资产详情抽屉的发起复测入口。

- **Go 后端内置嵌入式增量 SQL 迁移器（承接 Flyway 退场，TESTNET-5195）**：新增 `vnext/internal/v1/migrations/` 包——`//go:embed *.sql` 打包版本化迁移（`0001_baseline.sql` 为 `deploy/testnet-pg.sql` 的确定性幂等变换：移除 `DROP TABLE ... CASCADE`、补齐 `CREATE TABLE IF NOT EXISTS`、`ADD CONSTRAINT` 包裹 `pg_constraint` 存在性守卫、`INSERT` 追加 `ON CONFLICT DO NOTHING`，守卫测试强制基线与部署脚本逐字节同步）；`v1.OpenStore` 打开连接池后自动按版本序执行待应用迁移，`testnet` 库内以 `testnet_schema_migrations(version, checksum, applied_at, applied_by)` 记录状态（与旧 Flyway 历史表解耦），每条迁移与其登记行同事务提交（失败回滚且不落版本行，fail-fast 阻止服务带病启动）。空库首启自动建表并写入种子数据；已由 `deploy/testnet-pg.sql` 初始化的存量库按基线 SQL 全量对象（表/索引/新增列）逐项探测判定：对象齐全则自动基线对齐（不执行 SQL、不触碰既有数据），缺任一对象即经幂等安全重放补齐（不再依赖单张哨兵表误判为已对齐）；重放时种子 `INSERT` 的 `ON CONFLICT ... DO UPDATE SET` 降级为 `ON CONFLICT DO NOTHING`，绝不覆盖用户改过的配置（如历史清理保留天数）；增量迁移一经发布即不可变——校验和漂移（SHA-256）直接阻断启动，基线校验和随部署脚本演进自动刷新。经会话级 `pg_advisory_lock` 串行化多副本并发迁移；设 `TESTNET_V1_MIGRATE=false` 可整体关闭自动迁移（灰度/只读巡检）。覆盖空库首启、重复重启幂等、部署脚本导入后对齐、旧基线重放修复、漂移阻断与失败回滚阻断的 Go 自动化测试（真实 PG 集成用例沿用 `TESTNET_V1_PG_DSN` 门控 + 一次性临时库隔离）；`AGENTS.md` 数据库变更规范同步更新为「单源 Go 迁移 + `deploy/testnet-pg.sql` 同步基线」。
- **仪表盘统计聚合端点与任务节点名回填（TESTNET-5197）**：新增 `GET /api/v1/dashboard/summary` 聚合统计端点（可选 `projectId`，非管理员 `user_project` fail-closed 校验），一次返回 12 类资产/项目/任务/工作流/工具计数、任务状态分桶（`running`/`failed`，口径与任务列表一致排除 RELAY 中继任务）、节点在线/离线汇总及最近 8 条任务/节点样本（任务样本经 LEFT JOIN 直接携带 `clientName`，并同样排除 RELAY 中继任务）；调用方缺少 `asset:stats:view` / `task:list:view` / `client:list:view` 权限时对应段（计数 / 任务 / 节点）返回 `null` 与空样本而非 403，不阻断整页其余数据。`GET /api/v1/task/list` 每行补充 `clientName` 字段（后端对分页结果批量映射 `testnet_client`），下游消费方不再需要额外拉取 `/client/all` 做雪花 ID → 节点名解析。
- **项目工作台集成 Webhook 订阅管理与投递审计面板（TESTNET-5261）**：新增前端 API 封装 `testnet-web/src/api/integration.ts`（对齐 `vnext/internal/v1/integration/webhook.go` 的 `list` / `queryById` / `add` / `edit` / `delete` / `delivery/list` 六个端点，含 `WebhookSubscription` / `WebhookAddResult` / `WebhookDeliveryRecord` 强类型）与 `views/project/ProjectWebhookPanel.vue` 面板：订阅列表展示名称、回调 URL、事件标签、`hasSecret` 密钥状态、启停开关与更新时间；新建/编辑弹窗校验必填名称、合法 `http(s)://` URL 及至少 1 个事件，新建留空密钥由后端生成并在响应中一次性展示（复制后可关闭，关闭即清空不再回显），编辑留空保留现有密钥、输入新值轮换；投递审计抽屉展示事件类型、状态、HTTP 状态码、尝试次数、最近错误与下次重试，支持手动刷新与按订阅过滤；按 `integration:webhook:view` / `integration:webhook:edit` 区分只读与编辑态，无查看权限时展示权限空态。项目工作台新增 `webhook` 独立 Tab 懒加载该面板并沿用 `?tab=` URL 同步；补齐中英双语词条与 7 组单测。

### Changed
- **WebSocket 优先与页面可见性自适应轮询收敛（TESTNET-5207）**：新增 `testnet-web/src/composables/useAdaptivePolling.ts` 通用自适应轮询 composable——页面切后台（`document.visibilityState === 'hidden'`）暂停定时轮询、切回前台立即补刷一次；`enabled` 响应式开关（false 暂停 / true 恢复，`catchUpOnEnable` 控制恢复时是否补刷）；订阅 `subscribeWebSocketStatus` 在 WS 断链恢复（connected）时立即补刷一次，弥补断链期间错过的状态变更；组件卸载完整清理定时器与 `visibilitychange`/WS 监听器。`NotificationBell.vue` 改为 WS 优先、30s 轮询仅作断链降级（WS connected 时由 `/user/topic/notification` 实时递增未读数，挂载首刷兜底保留）；`TaskList.vue` / `WorkflowRuns.vue` 的 3s 列表轮询收敛至该 composable（仅「自动刷新开启 || 存在非终态任务(运行)」时轮询，全量终态后自动停轮，原 `scheduleNextListPoll` 自愈逻辑由 `enabled` 计算属性取代）；`Dashboard.vue` 的 60s 静默刷新同样收敛，后台标签页不再空转请求。新增 `__tests__/useAdaptivePolling.test.ts` 7 用例与 `NotificationBell` 4 用例覆盖降级/可见性/卸载清理。
- **前端巨型组件拆解、i18n 按语言懒加载与 `any` 收敛（TESTNET-5206）**：`AssetInspectorDrawer`（3015 行）按页签拆出 `components/inspector/` 六个异步子组件（PropertiesPanel / RelationsTableTab / VulReportTab / RetestTab / GraphTab / RetestModal），状态与列定义留在宿主经 `provide/inject`（`context.ts` 契约）共享，图谱页签以 props 接收宿主 `defineAsyncComponent` 产物打破与 `AssetGraphChart` 的双向模块依赖；`ResourceCrudPage` 抽取 `composables/useResourceTable.ts`（URL 同步/取数竞态中止/分页筛选排序）与 `useResourceSelection.ts`，解构绑定保持既有 vm 契约。i18n 英文语言包改按需懒加载（zh-CN 随启动 bundle 同步内置，en-US 经 `ensureEnUSLoaded()` 动态 import 拆独立 chunk，`main.ts` 在 mount 前 `await whenLocaleReady()`），**运行时 `setLocale('en-US')` 改为先等词条 chunk 落地再翻转 `localeState`**（原先会先切语种后加载，界面短暂回显词条 key），词条 chunk 加载失败仅记录日志并回退显示 key、不阻塞应用挂载，`node-tool-whitelist` 等既有测试补齐 `whenLocaleReady` 等待；`Dashboard` / `AssetInspectorDrawer` / `ResourceCrudPage` 的 `any` 分别 15/28/10 → 0（剩余 4 处为 props 公开扩展槽），`vite.config.ts` 的 `chunkSizeWarningLimit` 1500 → 800。
- **前端 Design Token 单一真相源与 `naive-overrides` 清理（TESTNET-5205）**：新增 `testnet-web/src/theme/palette.ts` 集中维护深浅主题的 surface / text / border / accent / status / severity / tag / table / chart / actions / dock / button 配色（含 `assetGraphPalette` 与漏洞等级顺序；统计卡片色由 `config/assetMeta.ts` 的 `ASSET_META` 统一提供），`theme/index.ts` 的 Naive UI `GlobalThemeOverrides` 全部由其派生（DataTable 补齐 `thFontWeight`、Popover/InternalSelectMenu 圆角、Layout 侧栏底色），`useAppTheme()` API 不变；新增 `composables/useChartTheme.ts` 派生 ECharts 主题、漏洞等级图例与关系图配色，`Dashboard.vue` / `ProjectWorkbench.vue` / `AssetGraphChart.vue` 的重复硬编码色板改为消费该组合式函数；`styles/tokens.css` 按 palette 镜像补齐图表、Tag、表格排序/筛选、行操作、按钮/单选/Dock 等 CSS 变量（既有变量取值不变）；`styles/naive-overrides.css` 内约 87 处硬编码 hex/rgba 字面量全部改为引用 `tokens.css` 变量，可迁移的视觉配置收口至 `theme/index.ts`，另以 `:root` 提升选择器特异性替代大批 `!important`（179 → 28），并新增 `__tests__/design-tokens.test.ts` 守护 palette 与 tokens.css 深浅主题同步、`useChartTheme` 派生结果、`naive-overrides.css` 无硬编码颜色且所引 token 均已定义。清理 `!important` 时顺带修复两处特异性回落：表头字距 `letter-spacing: 0.04em` 在移除原有 `!important` 后丢失，以及环形进度 `stroke` 因 Naive 自身 4 层类选择器权重更高而回落为默认（按 severity 变色的 `success` 状态同步失效），现分别以同属性声明与同层级选择器补齐。
- **面向人文档统一为 Go-only 后端口径**：README / README_CN / AGENTS.md / CONTRIBUTING.md / docs / testnet-docs / scripts/README.md / tests/README.md / GUI 测试手册中残留的 Java·Spring Boot·Maven·H2·Flyway·JDK·Aviator 后端说明与命令，全部改写为 `vnext/` Go 后端口径（`go build/vet/test`、`TESTNET_V1_PG_DSN`、`/healthz`·`/readyz`、5/6 字段 Cron、无 Redis 依赖）；该轮文档按「旧 `testnet-server/` 仍保留在仓库」的口径改写（当时其代码与 H2 种子仍随部署层/CI 与 `gen-permissions.py` 生效）；随后旧 Java 后端已在本周期整体删除，文档口径同步回到 Go-only（见下方 Fixed「删除 Java 后端后的三处首装回归」）。
- **CI Go 工具链镜像对齐 go.mod 实际要求**：`testnet-client/go.mod` 声明 `go 1.25.0`（与 `testnet-client/Dockerfile` 的 `golang:1.25-alpine` 一致），但 `.cnb.yml` 五处流水线镜像仍停在 `golang:1.24-alpine`，GOTOOLCHAIN=local 下 `go test ./...` 直接以「go.mod requires go >= 1.25.0」失败——客户端测试门禁自依赖升级起就处于全程红灯、零用例执行；现统一改为 `golang:1.25-alpine`（客户端测试/客户端镜像/客户端 Release/vNext 检查四处），并同步 README、README_CN、AGENTS.md 与 testnet-client/README.md 中过期的 Go 版本声明（中英文入口与客户端模块文档此前一并遗漏）。
- **任务列表默认隐藏 http-relay 中继任务**：MCP HTTP 工具（testnet_http/testnet_web_recon 等）及流量留痕页手工重放走探针节点中继时，会在任务表落一条 `sourceAssetType=RELAY` 的中继任务（执行规格即 HTTP 请求、输出即 HTTP 响应），与流量留痕列表内容完全重复；现 `GET /api/v1/task/list` 默认追加 `source_asset_type != 'RELAY' OR IS NULL` 排除条件（覆盖 q 高级查询与普通过滤双分支，规避 SQL 三值逻辑误杀 sourceAssetType 为 NULL 的普通任务），新增 `includeRelay=true` 参数显式放行，前端任务列表按「来源资产类型」过滤时自动携带该参数；中继下发/回传链路不变（MCP 任务查询行为不受影响），流量留痕列表成为唯一的 HTTP 请求审计视图。
- **MCP 资产检索回显缺省 view=brief 白名单投影（ARTEX §2.1，行为变更声明）**：`testnet_asset(action=query)` 与 `testnet_query_assets` 的记录回显新增 view 投影参数（brief/summary/full），**缺省（未传或非法值）降级为 brief 白名单投影**（sub_domain/ip/port/web/api/vul 仅回显核心标识字段 + id/projectId/type；company/domain 及未纳入白名单类型不投影原样返回）——存量客户端未显式传 view 时回显由全字段收敛为极简白名单，需完整字段的调用方请显式传 `view=full`（fields 显式指定时优先于 view；view=full 保持原有 compact 语义；schema 中 view 的 `default: brief` 即此缺省裁剪语义）。另附图谱改造点缓行偏差说明：`testnet_query_asset_graph` 有意不引入 view 裁剪参数——拓扑节点为强类型轻量 POJO（AssetGraphNode）本就不含 rawHeaders/htmlBody/screenshot 等原始大字段，投影属构造性空操作，回显体积由 depth/节点上限/statsOnly 兜底（详见该类偏差注释）。
- **可更新版本展示取本地 spec 实际版本**：`InstalledPackageEntity` 新增非持久化 `localVersion` 字段（installed 列表查询时回填本地 spec 实际版本），商店抽屉与列表页「可更新: A → B」的 A 及当前版本展示优先取本地版本而非安装/更新时刻的 `remote_version` 快照（本地 spec 被手工编辑推进/回退后展示不失真）；工具/工作流列表挂载即触发更新检查（3 分钟 TTL 节流），消除「本地已降版但更新标记滞后到下次手动检查才出现」的展示滞后。
- **仪表盘首屏/轮询请求压降 9 → 2（TESTNET-5197）**：Dashboard 单次刷新由 9 个并发请求收敛为「聚合汇总 `/api/v1/dashboard/summary` + 图表明细 `/asset/stats/detail`」2 个（带项目上下文时额外 1 个变更 Diff）；任务表「执行节点」列直接读取任务行后端回填的 `clientName`（保留 `clientId → clientName` 映射与原始 ID 两级兜底），移除 6 个计数请求与 `/client/all` 全量拉取；图表明细失败仅影响图表、不阻断汇总卡片，无任务/节点权限时卡片回退样本口径。

- **资产图谱直达入口与空间测绘配置入口收敛（TESTNET-5203）**：新增独立路由 `/asset/graph`（复用 `AssetGraphChart`，跟随全局项目上下文，未选项目时按全局范围检索根节点）与侧边栏 ASSETS 分组「资产图谱」直达入口，沿用存量权限码 `asset`（不新增权限种子，权限树完全兼容）；空间测绘查询页内重复的引擎/语法配置模态框下线，配置界面收敛为容器 `?tab=config` 单一真相源，「配置引擎 / 配置语法 / 语法词典配置」快捷入口经容器 `switchTab` 跳转到配置 Tab 并写入 `?section=engine|syntax` 定位子区块，`SearchConfig` 在嵌入态同样消费该定位参数。
- **资产设置/项目工作台导航重构与 Dashboard 风险雷达升级（TESTNET-5204）**：资产设置容器（`/asset/settings`）桌面端由顶部 `ProSegmented` 改为左侧分组垂直二级导航（4 组 9 个 Tab），移动端折叠为 `NSelect` 并保留 `?tab=` 深链、回显与 RBAC 权限过滤；修复复用于资产设置容器的 `NotificationRuleList` 固定上报 `rules` 劫持深链、把面板打成空白的问题（`useTabbedContainer.syncTab` 只接受宿主容器已授权的 Tab id）；项目工作台 11 个 Tab 改用 `NTabs` 下划线导航（原生横向滚动 + 数量徽标），8 个资产列表子页与 `AssetGraphChart` 改为懒加载、`jszip` 按需动态导入，全量导出改走 `lib/http.ts` 的 `requestRaw<Blob>` 复用统一 Bearer 注入、401 会话清理与错误映射；新增 `config/assetMeta.ts` 作为 8 类资产图标/菜单图标名/配色/路由的单一事实源（Dashboard 资产盘点卡片、工作台 Tab 与统计卡片、侧边栏菜单均由它派生，8 类图标互不重复）；Dashboard 雷达图由「资产规模对数归一化」升级为 5 个 0-100 风险占比维度（漏洞风险、高危漏洞占比、异常任务占比、节点离线率、新增暴露占比，越高越需优先处置），新增 tooltip 百分比与图下口径说明文案，中英双语词条同步注册。

### Removed
- **剥离空转 Go v2 骨架与双库依赖，vnext 收口为单轨 Go 后端（TESTNET-5198）**：全仓依赖核查证实 `testnet-web` / `testnet-client` / `/mcp/v1` 100% 消费 `vnext/internal/v1/`，而组合根仍无条件装配无人消费的 v2 骨架（约 2.7 万行）并强制第二套数据库。现整体删除 `vnext/internal/domain/`、`internal/infra/{pgstore,bus,orchestrator,storage}`、`internal/transport/{httpapi,sse}`（`/api/v2` 网关）、`internal/agent/`、`cmd/testnet-agent/`、`db/migrations/0001_init.sql` 与 `pkg/{port,protocol,dsl}`；`internal/v1` 扶正为唯一核心后端，`internal/transport/mcp` 内置所需的最小鉴权结构（`auth.go`：`Principal` / `JWTVerifier` / `CompositeAuthenticator`），`internal/app` 组合根重写为「v1 + MCP + telemetry + v1 后台循环」单轨装配，`:7070` 探针控制面、事件总线、durable 编排、对象存储与 testnet-agent 探针随之退场；`go.mod` 移除 NATS 等孤立依赖，部署层删除 `deploy/vnext-db.sql` 第二套初始化库、双 DSN 与探针相关环境变量，`vnext/deploy/` 双形态（standalone/cluster）清单收敛为单库单二进制一份 `docker-compose.yml`（同步 version.yml MD5 与各处文档口径）。
- **移除 vNext 独立前端控制台（`vnext/web`）**：新版 Go 后端（`vnext/`）自带的契约驱动前端控制台为独立验证原型，自引入以来从未接入 `.cnb.yml` 构建/测试门禁、部署编排（standalone/cluster 两份 Compose 仅交付纯 Go 二进制）或文档站，Go 服务端亦不内嵌其静态产物；现整体删除该目录，平台前端统一收敛到 `testnet-web` 单一入口，Go 后端继续以 REST/SSE/MCP 服务形式对外提供能力，不受影响。

### Fixed
- **测绘搜索导入去重行计入 Skipped 统计（TESTNET-5388）**：`ImportSearchRecords` 的 `Skipped` 此前只统计「既无合法 ip 也无合法 domain」的无效行，四类 `ensureSearch*` 命中已存在资产（`created=false`）的去重行不计入，导致 `POST /api/v1/asset/search/batch-import` 后台任务把 `result.Skipped` 累加进进度时同一批结果重复导入恒报「跳过 0 条」、`importedRecords` 与 `totalRecords` 对不上。现改为行级口径：一行未产生任何新资产（含批内重复 URL）或缺少合法 ip/domain 即计入 `Skipped`，与 Excel 导入（TESTNET-5372）/ Burp 导入（TESTNET-5387）的去重跳过语义对齐；不改表结构、去重键与「已存在行不更新字段」语义。新增真实 PG 集成用例覆盖重复导入（第二次 `Imported=0`、`Skipped=N`，首次 `Skipped=0`）与混合批次（`Skipped` = 去重行数 + 无效行数）。
- **Burp 导入按 hash 去重跳过重复资产与历史（TESTNET-5387）**：`POST /api/v1/asset/api/import/burp` 此前对同一份 Burp 文件反复导入会重复写入 API 资产、「导入新增」变更历史并触发 NEW_ASSET 通知。现按 parser `apiHash` 公式为每个导入项计算 `hash`（Burp 无 Web 关联，WebID 固定为空：`md5(project#""#METHOD#path)`，方法缺省 GET、方法/项目/路径统一 trim 与大小写归一），Insert 前按 `(project_id, hash)` 且未删除行预查，命中则计入 `duplicates`（附 `duplicateDetails`）并跳过 INSERT、「导入新增」历史与 NEW_ASSET 通知，与 Excel 导入「已有行」分支语义一致；同一文件内的重复项同样被识别，hash 含 projectID 因此跨项目不会互相去重。新增纯单测（hash 公式与归一化、查重决策）与真实 PG 集成测试（重复导入、同文件重复项、跨项目不去重、历史与通知断言）。
- **Excel 导入无变化行不再执行 UPDATE 与写 no-op 历史（TESTNET-5372）**：`handleImport` 的 existing 分支此前无条件执行 `Update` 并写一条「导入更新」变更历史——原样回导导出文件时业务字段一个未变，历史行却 `old_value == new_value` 且 `update_time` 被刷新，该行成为最新历史，用户点「回滚」接口成功但数据毫无变化。现新增 `importUpsertChanged`，按 `Store.Update` 的可写列口径（跳过审计列 / generated 列 / 非本表列）比较 `before` 与 `effective` 的业务字段，并统一 flag / time / jsonb / numeric 两侧的表示差异避免误判；无变化行跳过 `Update` 与历史写入（不刷新 `update_time`），仅在实际变化时更新并记「导入更新」。`importStats` 语义明确为：`duplicates` 计命中的已有行，`updated` 只计真正发生更新的行。补齐纯单测（无变化 / 有变化 / 审计列 / 各类型表示）与真实 PG 集成测试（断言无变化不写历史、不刷新 `update_time`，有变化正常写「导入更新」），并同步 `export_display_test.go` 中复用导入的计数断言。
- **未认证 WebSocket STOMP CONNECT E2E 用例起点与关闭码断言修正（TESTNET-5352）**：`e2e/websocket.spec.ts` 的「未认证 WebSocket STOMP CONNECT 被拒绝」用例此前在回归 baseline 稳定失败——Playwright 的 `page` 初始停在 `about:blank`，`Origin` 为 `null` 被后端 `checkWebSocketOrigin` 在握手阶段直接拒绝（403/1006），根本走不到 STOMP CONNECT；现建连前先 `page.goto('/login')` 使页面处于应用源，握手可建立并继续断言「收到 ERROR 帧 + 无 CONNECTED 帧」；ERROR 帧断言补充鉴权原因正则匹配（`/Authorization|token/i`），与协议版本/未知命令等其它 STOMP 错误区分；关闭码断言接受 `1006`（后端鉴权拒绝后回 ERROR 帧即直接关闭 TCP、未发 WebSocket Close 帧）或 `1008`（后续补发 Close 帧），并在注释说明原因。
- **页面内 Tab 深链参数污染列表关键字查询（TESTNET-5350）**：`useResourceTable` 的「其他 GET 参数拼接高级查询语法」分支此前只排除了 `page` / `pageNo` / `pageSize` / `projectId` / `sortField` / `sortOrder` / `status` / `fixStatus` / `tab` / `q`，旧深链 `/asset/config/tag-management?tab=auto-tag` 重定向为 `/asset/settings?tab=tag&subTab=auto-tag` 后 `subTab` 被拼成 `q=subTab="auto-tag"` 透传后端，列表被关键字过滤恒为空；现新增并导出 `PAGE_CONTEXT_QUERY_KEYS`（`tab` / `subTab` / `section`）与 `NON_QUERY_ROUTE_KEYS` 保留参数集合，页面内深链参数不再参与关键字拼接，`updateUrlQuery()` 回写 URL 时原样透传三者（原仅保留 `tab`），旧书签在首次列表查询后不再丢失二级页签定位；补齐 3 组 Vitest 用例覆盖初始化、与真实 `q` 并存及 URL 回写路径。
- **MCP E2E 项目列表契约解析与环境缺失显式 SKIP（TESTNET-5351）**：`tests/api/test_mcp_e2e.py` 此前把 `testnet_project(action=list)` 返回的分页信封 `{records,total,pageNo,pageSize}` 一律当作 32KB 保护性截断信封处理，取不到 `preview` 即静默置 `projects=[]`、`project_id=None`，随后 update/delete/view_body/get_record 等 7 项依赖 `projectId` 的用例以各不相同的形式连锁失败。现统一按「对象数组 / 分页信封 records / preview 截断信封」三态解析列表载荷，形状不可识别时硬失败并打印原始载荷（不再静默降级为空列表），新增 `1. testnet_project (list)` 断言校验可解析出 project id，并在干净 PG 无预置项目时自举项目容器；本机未检出 `testnet-registry`（工作流/工具/DSL 注册表为空）时，相关工作流、任务与 DSL 检查项改为显式 SKIP（报告与汇总单列 SKIP，退出码仅在存在真实失败时为 1），并新增离线 `--self-test` 校验列表载荷解析。`testnet_project list` 分页信封契约不变（与 asset query 一致，`test_tanjie_contract.py` 亦断言 `records`），并新增 `mcpfacade` 契约测试锁定该信封形状。
- **MCP 门面响应字段与结构化错误码对齐（TESTNET-5322）**：11 个门面统一错误信封为 `{error,errorCode}`，补齐 `ACTION_REQUIRED` / `ACTION_UNKNOWN` / `PROJECT_NOT_FOUND` / `ASSET_NOT_FOUND` / `TASK_NOT_FOUND` / `WORKFLOW_RUN_NOT_FOUND` / `RECORD_NOT_FOUND` / `VULN_NOT_FOUND` / `INVALID_ARGUMENT_FORMAT` / `INVALID_ASSET_TYPE` 等稳定错误码（写入/查询路径的最后一处裸字符串错误也已收口）；传输层（JSON-RPC 与 REST）在核心工具校验前解析 `asset_graph` / `status` 别名且不扩大 `tools/list` 暴露面，REST `tools/call` 透传 `data.errorCode` 与 `content` 文本；图谱 `maxDepth` 上限收敛到 1..3，`statsOnly` 统计复用 `graph.StatsFor` 单一实现（与 `GET /api/v1/asset/graph/stats` 口径一致，补回 companies/APIs 计数），根节点按复合节点 id（`TYPE:id`）定位以取回真实展示名。评审修复项：`preview_render` 的 Dry-Run 命令此前因 `images` 实为 `map[string]string` 而始终渲染占位镜像 `tool`；`changedSince` 游标按库内 GMT+8 墙钟解析（原按 UTC 解析会偏移 8 小时）并对窗口截断回传 `truncated`/`cursorWindow`；`requireProject` 把项目存在性探测移到 scope 校验之后，避免受限调用方拿到 `PROJECT_NOT_FOUND` 而形成项目存在性探针；已终态任务取消回执不再误报 `CANCELLED`；别名表统一到 `mcp.ToolAliases` 单一真相源；DSL 保存的审计时间改用 `v1.NowString()` 与其它写入路径一致；图谱错误仅在根资产缺失时回 `ASSET_NOT_FOUND`，基础设施错误不再被误分类。新增 `mcpfacade` 契约测试与 transport 别名/错误信封测试。
- **资产历史回滚 UI 竞态、旧标签管理深链内层页签丢失与通知渠道必填定位（TESTNET-5326）**：`AssetHistoryDrawer` 回滚前新增并发保护（确认框保持 pending 直到回滚 POST、历史列表刷新与父列表刷新全部完成才提示成功，新增 `refreshParent` 回调），`fetchHistory` 加请求序号守卫并在目标历史记录消失时清空展开态，避免快速切换资产时的过期响应回写；旧深链 `/asset/config/tag-management?tab=auto-tag` 的路由重定向改为函数式并按 `subTab` 透传内层页签，`TagManagement` 嵌入资产设置容器时消费该参数恢复「自动打标规则」面板；`ResourceFormModal` 提交校验失败后按容器内的错误表单项（含标签与错误提示）滚动定位，并优先聚焦 `.n-base-selection-input`（下拉选择器可聚焦输入）。同步修复 Playwright 深度套件缺陷：`deep-rules.spec.ts` 的 `beforeEach` 空解构导致 collection 失败，`deep-cross.spec.ts` / `deep-schedule.spec.ts` 改用创建响应返回的工作流行 id 定位详情与运行批次，`deep-final.spec.ts` 资产搜索框改用精确 placeholder，`deep-multistep.spec.ts` 离开编辑器断言改为 `/automation?tab=workflows` 且 HTTP Diff 用例改为 Playwright 路由 mock，`deep-engagement.spec.ts` 断言回环目标被 SSRF 防护以业务码 400 拦截，`notification.spec.ts` 标题断言更新为「消息中心」，`e2e/seed.ts` 幂等铺设激活通知渠道。
- **testnet-client 单测基线回归与安全边界加固（TESTNET-5325）**：`testnet-client` 5 个包共 14 个用例此前在非 Linux 开发机与 CI 沙箱上失败，本轮区分真实缺陷与跨平台测试假设后修复——`internal/security` 的 `IsURLAllowed` 拒绝未加方括号的畸形 IPv6 主机（`http://::1` 经 `url.Parse` 宽松解析后 `Hostname()` 得 `:`，此前会直接送 DNS 解析器而绕过 SSRF 拦截），`ValidateFilePath` 对黑名单目录同时按字面量与 `EvalSymlinks` 规范路径匹配（macOS `/etc` → `/private/etc`），`AllowedFileRoots` 补齐 `/private/var/tmp` 及各允许根的规范路径（修复 macOS `/var/tmp/...` 被误判非法），`ValidateCleanupPath` 的挂载点判定同时检查原路径与解析后路径；`internal/upgrade` 将自更新平台门控抽为包内注入点 `selfUpdateGOOS`（生产语义仍为 `runtime.GOOS`）以在非 Linux 上覆盖 forced 重触发逻辑；`internal/configfile` / `internal/task` 的「必须被拒」拨号与 Docker 镜像解析失败用例改为按平台构造（Linux `127.0.0.2` / 非 Linux 已释放的 `127.0.0.1` 端口、按 `GOOS/GOARCH` 生成不匹配 key），`internal/utils` 的采集器抽为包内注入点并新增 Linux `HOST_PROC` 真实路径用例（该路径下 gopsutil 的 `cpu.Percent` 与 `mem.VirtualMemory` 不报错，聚合错误仅含 `host info` / `cpu counts`，避免沿用注入用例的四项断言在 CI 恒失败）。
- **批量运行工作流缺少查询解析路径与图谱 `depth` 下限语义偏差（TESTNET-5324）**：`POST /api/v1/workflow/batchRunWorkflow` / `runForAsset` 此前只认 `assetId` / `ids`，前端「按查询范围批量运行」传的 `query` + `searchParam` 被忽略，必然报「资产ID不能为空」。现补齐工作流侧的资产查询解析：按资产表白名单与列元数据把前端筛选表达式（`field op "value"`、`&&` / `||`、普通关键词、`searchParam`、`projectId`）安全转换为参数化 SQL（别名表复用 `asset/meta.go` 单一真源，未知字段回退到可搜索列全文匹配而不是静默丢条件），结果受调用方 `user_project` scope 约束并设 1000 资产硬上限，查询无匹配返回语义化提示；显式 `ids` / `assetId` 仍优先（空的 `ids` 数组不回落到 query 路径）。POST body 的 `projectId` 改为按请求上下文 scope 显式校验（中间件只读查询串），越权返回 403。图谱 `GET /api/v1/asset/graph` 的 `depth` 参数改按原始值解析：缺省/非整数回落 2，显式 `<=0` 收敛为 1、`>3` 收敛为 3（此前 `support.QueryInt` 把 `depth=0` 当作缺省 2）。
- **浏览器 WebSocket 握手 403 与 NODE_OFFLINE / NEW_ASSET 即时通知（TESTNET-5323）**：SockJS 升级路径此前只在 `Origin` 与 `r.Host` 的原始 host/port 完全相同时放行，未把 `localhost` / `127.0.0.1` / `::1` 视为等价回环，也未读取 CORS 白名单——前端固定发送 `Origin: http://127.0.0.1:3100`，经 `localhost:8081` 访问后端时握手被拒 403。现抽出 `vnext/internal/v1/ws/origin.go` 的 `checkWebSocketOrigin`，统一供原生 `/api/ws` 与 SockJS 两条升级路径复用：回环主机 `localhost` / `127.0.0.1` / `::1` 等价（兼容 IPv6 方括号与端口）、支持 `X-Forwarded-Host`（含逗号分隔列表）、支持 `CORS_ALLOWED_ORIGINS`（`*` 或逗号分隔白名单，兼容 `TESTNET_ALLOWED_ORIGINS` 别名）、无 `Origin` 的 CLI/非浏览器连接继续放行，非法/非 http(s)/外部 `Origin` 拒绝。通知链路补齐两处缺失事件入口：① `POST /api/v1/client/offline` 完成 `ONLINE → OFFLINE` 状态迁移后同步回调 `Deps.OnNodeOffline`（返回节点显示名），与 30s 检测轮询共享 `seenMark` 去重，站内信与 `/user/topic/notification` 推送即时完成；② 新增 `AlertEngine.NotifyNewAssets`，经 `asset.Deps.OnAssetsCreated`（新增/批量新增/Excel 导入/Burp 导入）与解析流水线 `parser.OnAssetsCreated`（任务产出资产）在**单次请求/单个任务**粒度汇总送入 `CollectBatch(ctx, "NEW_ASSET", projectID, items)`，跳过 `vul`（仍走 NEW_VUL 链路）与非业务表，一次导入 500 行产生 1 条 `assetCount=500` 通知而非 500 条；事件 `Extra`（`clientId`/`clientName`）同时带入规则路由后的 IN_APP `extraData`，`extraData` 携带 `projectId`、`projectName`、`assetCount`、`countByType` 等项目上下文。新增 Go 单测覆盖 CheckOrigin 正反例（回环等价、`X-Forwarded-Host`、CORS 白名单/通配、非法/外部 Origin）、raw `/api/ws` 与 SockJS 双升级路径、NODE_OFFLINE 站内信落库 + WS 推送/去重、NEW_ASSET 规则匹配/落库/WS 推送与批次聚合、主动下线回调幂等以及解析流水线新增资产回调。
- **复测结果回写接受 `sub_domain` 类型别名（TESTNET-5254）**：Gatyusha 复测端沿用 MCP 旧拼写 `sub_domain` 提交批量写回，`POST /api/v1/integration/writeback/batch` 只认规范名 `subdomain`，资产条目被整体判为「不支持的资产类型」丢弃。现 `canonicalAssetType` 在入口做小写去空白并映射 `sub_domain` → `subdomain`，回执 `externalRef`（`testnet:subdomain:<id>`）、台账 `target_type` 与变更审计 `asset_type` 全部使用规范名；同一资产的别名与规范名重复提交仍命中幂等（skipped），不会产生重复资产行。
- **资产导出外键只输出裸 ID、公司父子关系缺失（TESTNET-5244）**：Excel 导出此前直接把 `project_id` / `asset_manager` / `asset_department` 等外键原样写出，导出的表格无法直接阅读或回导。现全部资产导出统一批量翻译外键为可读名称（项目名称、负责人 `real_name`/`username`、部门、公司、主域名、IP、Web URL），未命中时回退原值；公司导出新增「父级公司」列（`parent_id` → 父公司名称），主域名新增「所属公司」、子域名新增「所属主域名」「关联IP」、端口新增「IP」、Web 新增「关联域名」「关联IP」、APP/API 新增由 `web_id` 解析的 Web URL 列，导入表头同步补齐别名与「名称 → ID」解析，关联解析均为单次批量查询（无 N+1）。按平台导出文件的原始行序回导（公司导出按 `create_time DESC`，子公司必在母公司之前）时，此前每一行子公司都因父级公司尚未入库而失败——现导入器将未解析父级的行延后重试（含孙→子→根多级链），整表可原样回导。
- **资产快照全类型导出 UNION 类型冲突 500（TESTNET-5238）**：`GET /api/v1/integration/assets/snapshot` 不带 `assetTypes`（默认全 8 类）时整条查询必 500——前三个 UNION 分支（company/domain/subdomain）把所有数值/jsonb 投影列留成裸 NULL，PostgreSQL 将这种全 NULL 列解析为 text，随后首个携带真实类型的分支（ip.is_public smallint 等）即报 `UNION types text and smallint cannot be matched`，带管理员 JWT 的请求同样命中（基线 e162d7df 可复现，受影响列：status_code/port int、is_open/is_public smallint、cvss_score numeric、proof_capsule jsonb）。现 `buildSnapshotSQL` 按物理 schema 为这些 NULL 占位补显式类型转换（`NULL::int` 等 6 列），任意资产类型组合均类型稳定；纯单元测试守护生成 SQL 的转换完整性（无需 PG 即随 CI 运行），真实 PG E2E 覆盖默认全类型导出。
- **单 DSN 收口后真实 PG 集成测试仍只认旧变量（TESTNET-5198）**：文档与 `AGENTS.md` 已把数据库唯一入口改为 `TESTNET_PG_DSN`（旧 `TESTNET_V1_PG_DSN` 仅作兼容别名），但 18 个包里的 26 个真实 PostgreSQL 集成测试仍只读旧变量名——按文档只配 `TESTNET_PG_DSN` 时这些用例全部被静默 `t.Skip`，集成门禁形同虚设。现新增 `vnext/internal/v1/pgtest`（`DSN()` 先读 `TESTNET_PG_DSN`，回落兼容别名；`EnvHint` 供 skip 提示复用，与 `internal/v1.ConfigFromEnv` 同优先级），全部集成测试统一改用它取 DSN，跳过提示与注释同步为双变量口令，并补 `DSNPrefersPrimaryAndFallsBackToAlias` 用例固定优先级语义。
- **客户端测试黑洞端口依赖与升级 forced 竞态（TESTNET-5219）**：`testnet-client` 多个用例把「必须被拒」的拨号指向 `127.0.0.1:1` 等无监听端口，CI 沙箱防火墙会静默丢弃该 SYN、dial 只能等满客户端超时（`Server.Timeout` 180s / configfile 120s），`TestDownloadAndUpload_UploadFailsAfterDownload` 直接拖爆整包超时；现统一改指 `127.0.0.2` 占量端口（内核立即回 RST，拒绝确定性成立），HTTP 传输失败用例改用 close 后的 httptest 地址并改写主机，上传策略 S3 PUT 指向测试服务器自身（不再外拨 `s3.example.com`），缺凭据/背压早退用短 ctx 中断 `DefaultRetrySleep`。`tcp_executor.go` 新增 `classifyDialError`（先判 `net.Error.Timeout()` 再回落字符串匹配），升级测试的 `gatedTasks` 增加进入信号，不再依赖「等 upgrading 归零」的脆弱轮询。
- **`{{input.<channel>.value}}` 标量通道渲染与迁移集成测试脆断（TESTNET-5218）**：v1 派发层把输入通道解析为标量字符串（`{"target": "example.com"}`），而注册表时代/标准工具 DSL 统一使用 `{{input.<ch>.value}}` 信封写法，`dslcore.deepGet` 强制把中间段断言为 map，标量通道的 `.value` 后缀恒返回 nil，严格编译在 `tool/runForAsset`、`tool/batchRunTool` 与工作流节点编译上直接 500。现 `dslcore` 新增 `resolveInputChannel` 供渲染与严格校验共用：单段通道带 `.value` 后缀且通道值非 map 时退化为通道值本身，map 通道仍严格按 key 访问（缺 `value` 键继续拦截），batch 列表通道不会退化为整个切片（避免把 `[a.com b.com]` 塞进运行时字段），更深层子键语义不变。另 `migrations` 的 4 项真实 PG 集成测试原先硬编码「仅 0001」，随 `0002_jwt_revocation.sql` 落地即脆断，现断言改为动态对照 `Load(FS)`（空库=全量版本序、全新导入=基线对齐 + 增量全执行、陈旧基线重放=全量版本序），并在 `migrate.go` 包注释写明该演进契约。
- **前端会话仓库统一与权限自愈（TESTNET-5202）**：`token` / `user` / 权限缓存原先在 `lib/http.ts`、`store/menu.ts`、`router/guards/authGuard.ts` 等多处直读直写，后端调整角色或回收授权后前端在 JWT 24h 有效期内不会同步，按钮 403 或新增菜单看不到。现新增 `store/auth.ts`（`useAuthStore`）作为会话单一入口（`setSession` / `clearSession` / `syncFromStorage` / `setToken` / `setUser`），登录页与 `useLogout` 接入，消除散落的 `localStorage` 写入；`hydrateSession()` 经 `GET /api/v1/auth/info` 拉取最新用户与 RBAC 权限同步到 `menuStore`，并带并发 Promise 复用（同一事件循环内多次调用只发一次请求）、5 分钟新鲜期（过期后导航重新拉取，使权限变更在当前会话内生效）、失败后 30 秒冷却（后端故障/无权限账号不反复刷接口）与 `force` 直通；换令牌或登出会复位同步状态。路由守卫改为：项目列表后台预热（`void ...catch()`，保留一次性失败提示但不阻塞导航），token 存在时先自愈再判权限，401 时清理会话并带 `redirect` 回登录页（不再误落 `/403`）；`api/auth` 新增 `authInfo()`，`Permission` 类型收敛到 `config/menus.ts` 单一事实源。
- **项目授权边界与 APP 一等资产的四处链路缺陷（TESTNET-5186）**：① 快照响应的项目边界头把可空 jsonb 列直接扫进 `json.RawMessage`，`scope_config` 与 `roe_policy` 任一为 NULL 时整条 Scan 失败并静默降级为双 null，只配置单侧的项目边界就此丢失；现按 `sql.NullString` 读取再归一化。② 骨架图的高价值漏洞种子按 `severity IN ('CRITICAL','HIGH')` 精确匹配，而解析入库写入的是小写 `high`/`critical`，导致经解析器入库的漏洞永远选不进骨架图（API 资产的 `asset_type='api'` 同理）；现统一 `UPPER(COALESCE(...))` 比较。③ APP 资产未接入通用资产管道：`importKeyColumns` 缺 `app` 分支（Excel 导入每行都报「缺少业务主键」无法 upsert）、`primaryAssets` 缺 `app`（APP 增删改不入变更日志，历史抽屉与回滚失效）、导出工作表名与 MCP 资产类型别名也缺 `app`；现全部补齐。④ `/project/edit` 先校验边界载荷再校验项目归属，非成员可凭 400/403 的差异探测载荷合法性；现改为先 fail-closed 判定项目归属再校验载荷。另修骨架图有界查询缺 `ORDER BY`（`LIMIT` 截断结果不确定）与 `emitPairEdges` 依赖 map 遍历顺序（溢出预算时丢弃的边集每次不同）。
- **集成快照增量测试的变更类型大小写断言（TESTNET-5186 附带）**：`vnext/internal/v1/integration/integration_pg_test.go` 读取写回审计的 `change_type` 时按小写 `'update'` 断言，而写入端统一落大写 `'UPDATE'`（见上方 Fixed「集成 Webhook 事件发现与写回」③），在真实 PostgreSQL 环境该用例恒败（已于干净 origin/develop 工作树复现）；现按写入端大写口径断言。
- **集成 Webhook 事件发现与写回的三处静默失效**：① `asset.exposed_change` 事件在真实数据下**永不触发**——事件过滤按小写 `create`/`update` 与 snake_case 快照键（`status_code`/`is_open`/`is_public`）比对，而平台写入方落库的是大写 `CREATE`/`UPDATE`（asset/changelog.go 与解析入库）与 camelCase 键名（`httpStatus`/`isOpen`/`isPublic`），两类口径全部失配；现统一大小写不敏感并同时接受两种键名拼写，另补 `sub_domain`/`ROOT_DOMAIN` 等历史 asset_type 别名归一。② 事件发现批被 LIMIT 截断时游标仍推进到窗口上界，超出单批数量的变更事件整批静默丢失；现按源分别推进游标，截断时回退到末条已扫排序键前 1 微秒（唯一索引保证边界重扫幂等），订阅加载失败时同样不前进游标（原先被当成「无订阅」吞掉）。③ 写回审计 `change_type` 写小写 `create`/`update`，与平台其余写入方的大写口径不一致，资产历史与暴露面 Diff 两个视图读同一份变更日志时呈现割裂；现统一为大写。另修：写回目标校验忽略逻辑删除行（已删资产不再被挂上漏洞结论，软删目标的重复提交换为重建）、`last_error` 按 UTF-8 字符边界截断（原先按字节切分会产生非法 UTF-8 令审计 UPDATE 失败、投递卡在 PENDING）、漏洞写回补写 `cvss_score`（原先仅落审计快照不落列）、快照导出仅数值列转 number（port 的 `name` 由 "443" 变 float64 的问题修复）。
- **DSL 商店安装丢失认证头与派生索引列（私有注册表 401/403、CRON 工作流不被调度）**：`vnext/internal/v1/ops/registry.go` 的 `fetchSpec` 用裸 `http.Get`，管理员配置的 Bearer/BASIC 凭据在包定义下载路径被整体丢弃且无超时控制，私有 testnet-registry 安装直接 401/403；`doInstall` 又只写基础列，工具 `type`/`category`/`supported_asset_types` 与工作流 `trigger_mode`/`cron_expression`/`enabled` 全部留空，商店装的工具按类型/资产筛选不到、CRON 与 AUTO 触发无法被调度器识别（`CronWorkflows` 依赖 `enabled AND trigger_mode='CRON' AND cron_expression`），安装工作流也不校验 YAML 合法性、不联动安装缺失依赖工具。现统一收口为带 30s 超时的共享 `registryHTTPClient` + `registryAuth` 装配 helper（连接测试/远程目录/包定义下载同一认证路径），下载后先校验 kind/metadata.id/spec/UTF-8，再按 `ToolVO`/`WorkflowVO.syncFromConfig` 口径写入全部派生索引列，工作流安装自动补齐缺失依赖工具（检查要求 `status='ENABLE'`，卸载残留的 DISABLE 行不算已安装）并在返回体带 `missingTools` 清单；另将 `testnet-web/package.json` 的 `generate:types`、`testnet-client/Makefile` 的 `SCHEMA_DIR` 与 `schema_drift_test.go` 的 Schema 目录从已随 TESTNET-5190 删除的 `testnet-server/src/main/resources/schemas/` 切到 `vnext/internal/v1/exec/schemas/`。
- **删除 Java 后端后的三处首装回归**：Java/Flyway 移除后 Go 侧缺口被实测（全新 PG 基线重放 + distroless 非 root 运行）暴露——① 首启管理员密码引导消失：基线种子把 `admin` 写成弱口令 `123456` 的 bcrypt 哈希且 `testnet_install_flag.installed=0`，原 Java `InstallService/InstallInitializer` 会把它替换为 `ADMIN_INIT_PASSWORD`（缺省随机 16 位）并翻转标记，Go 侧无等价实现，导致 `ADMIN_INIT_PASSWORD` 在全新安装上永远无法登录；现 vNext 启动时补做该步骤（`Store.FirstInstallPending` / `ApplyFirstInstall` + `bootstrapV1Admin`，事务内改密码并置 installed=1，生成口令只记长度不打明文，未设环境变量且 admin 哈希已被外部改过时不覆盖）。② 全新基线缺 `testnet_mcp_call_log` 表（原由 Flyway V1.0.31/32/49 建表，迁移随 Java 删除后无人生成），MCP 调用审计写入与 `/api/v1/mcp/call-log/*` 在全新部署上直接 500 `relation "testnet_mcp_call_log" does not exist`；现将该表与 4 个索引补入 `deploy/testnet-pg.sql`。③ distroless 镜像以 nonroot 运行但基线种子 `sys_config.sys.storage.localPath=/app/uploads` 在镜像内不存在，`/api/v1/common/file/upload` 报 `mkdir /app/uploads: permission denied`；现镜像预建并 chown `/app/uploads`，并把运维配置上传目录固定到可写的 `/data/uploads`（`TESTNET_V1_UPLOAD_DIR`）。
- **CI 前后端测试红灯（合并冲突口径残骸）**：`QueryParserWebVirtualFieldsTest` 与 `QueryParserBranchCoverageTest` 的 10 条虚拟字段 SQL 断言仍停留在合并前的旧口径（`subdomain_id IN (SELECT id FROM testnet_asset_sub_domain)`、`port_id IN (SELECT id FROM testnet_asset_port WHERE ip_id IN ...)`），而基座合并带入的 `QueryParser` 已统一追加 `is_deleted = 0` 逻辑删除过滤并改写为 `subdomain_id IN (子域子查询)` / `ip_id IN (IP 子查询)`，测试全线失配——现按实现口径校正 14 处断言；另 `view-HttpRecordList.test.ts` 两个整页挂载用例（Repeater 标签页存在/SendRecordToRepeater 预填）在 CI 高负载下逼近默认 5s 上限而超时（本地单跑与全量跑均通过），这两条断言的是渲染契约而非性能，显式放宽到 20s。
- **CI 客户端测试门禁双灯（Go 工具链与合并残缺）**：`testnet-client/go.mod` 已声明 `go 1.25.0`（x/text v0.39.0 升级所致），而 `.cnb.yml` 四处 Go 构建镜像仍停留在 `golang:1.24-alpine` 且未放开 `GOTOOLCHAIN`，客户端测试与镜像构建流水线在 `go test` 前置即报 `go.mod requires go >= 1.25.0` 直接失败——镜像统一升级 `golang:1.25-alpine`（与 `testnet-client/Dockerfile` 的 1.25 对齐）；另 `testnet-client/cmd/bugfix_regression_test.go` 在基座合并时留下残缺冲突块（`TestParseMockDataAcceptsSuccessMockWithEmptyOutput` 的 `mockYAML` 声明与 `parseMockData` 调用被吞、7 处 `if` 花括号丢失、`TestVerifyCommandFailedAssertionExitsNonZero` 整段消失），按双分支原文重建并补齐 `errors`/`os/exec` 导入，`go build` + `go test ./...` 全包通过。
- **FlowEditor 可视化↔代码往返静默丢失未保存 YAML 注释**：画布是语义真源，任何画布变更都会把 DSL 重序列化覆写代码面板，用户未保存的注释行（不属于 DSL 模型）随之静默丢失——上一轮的「画布未变更则切回时恢复原文」保护只覆盖零交互往返，改属性/增删节点后注释仍丢。现重序列化时以画布变更前用户最近的代码文本为注释事实源，按锚点（注释行后第一个内容行）回插无法映射的注释行（锚点失效并入顶部前导块，块标量中形如注释的字符串内容已被保留故不重复回插），新增 `utils/yamlComments.ts` 与 5 组单测；真实浏览器实测：改名场景下注释由丢失转为保留且改名生效。
- **关闭端口被结果解析写为开放 (isOpen=1)**：`PortAssetResultHandler.buildPort` 无条件 `setIsOpen(PORT_OPEN)` 覆盖预处理行——官方 registry 工具 tcp-check 1.0.2 上报 `open:false`（连接拒绝）的端口经解析入库后 isOpen="1"，所有会上报关闭端口的工具都在向资产库写入虚假开放端口。现 open/isOpen 口径以工具上报为准（布尔/整型/字符串形态统一归一化，false 如实落 "0"），仅行内未携带状态时默认开放，补 4 组口径单测。
- **required=1 自定义字段在资产行整体不带 customFields 时被静默绕过**：`AbstractAssetService` 仅在 map 非空时调用校验、`CustomFieldDefServiceImpl` 对 null/空 map 直接 return，两处短路叠加导致必填约束在 REST /add（body 不含 customFields）与 Excel 导入（自定义字段列为空）两条主流录入路径全部失效（非空 map 缺键时校验本有效，对照可证）。校验器取消空 map 短路改为全量必填存在性校验，并区分通道：用户直连入口（/add、/batchAdd、/edit、Excel 导入、MCP 创建/更新资产门面）整体缺失同样拦截，扫描自动入库（结果解析、关联补全、中继发现）保持放行——自动入库无法提供自定义字段，强制会阻断扫描归仓。
- **Excel 导入被拦截行静默丢弃、created 计数虚高**：8 类资产导入监听器在行解析阶段即 `recordCreated()`，随后调用 `saveBatch` 丢弃 `BatchSaveResult`——被规则/自定义字段校验拦截的行既不进 failed/errors 也不扣减 created，响应称 created=3 实际落库 2（拦截原因仅存在于服务端 WARN）。现统一走 `saveBatchWithResult(..., enforceRequired=true)` 并回捞拦截明细：`BlockedItem` 新增人类可读 `reason` 字段（携带校验失败原因），回写行级失败明细并按实际落库数回扣 created（`ImportStats.adjustCreated`），审计 createdRecords 改用真实落库实体，响应计数与落库严格一致。
- **仅 workflow:runs 权限账号在运行中心「工作流运行」Tab 恒加载失败**：后端 `/api/v1/workflow/runs` 系列端点要求 `workflow:config:view`，而前端运行中心门禁是 `task:list`/`workflow:runs`（菜单）+ `workflow:runs:view`（查看记录按钮）——按权限树授予「执行记录」菜单的用户 Tab 可达但列表持续 403、3 秒轮询空转。现运行读取类端点（runs 列表/详情/任务/节点/资产类型）放行 `workflow:runs`/`workflow:runs:view`，取消执行放行 `workflow:runs:control`，与前端门禁契约对齐。
- **工作流触发型节点的 when 条件被静默忽略**：INITIAL 默认任务创建、runForAsset 单资产/批量触发三条任务创建路径完全不评估 when——恒假条件（甚至沙箱必拒的 `System.getProperty(...)`）节点照常建任务执行；信封路由路径的 when 评估本正常（单测在证），缺陷精确定位在创建路径遗漏。现三条路径任务创建前统一评估 when（空 item 环境 + 当前节点状态表，与 CONTROL 路径同口径），恒假使节点 SKIPPED 而非照常执行，补 2 组引擎回归单测。
- **Aviator 表达式静态方法形态在编译期校验与保存入口双双放行**：`validateWhenSyntax` 仅 tryCompile（只编译不执行），而 `System.getProperty("user.dir")`、`Math.class.forName(...)` 等形态编译期可通过（函数名只是调用点占位），运行期才被沙箱以 FunctionNotFoundException 拒绝——validate/save 双入口 false-green，错误推迟到执行期且失败形态是节点静默卡死而非明确报错。现评估器新增 `tryEvaluate` 空环境 dry-run（复用同一沙箱实例，仅把「引用沙箱中不存在的函数」判为不可用，变量未绑定等空环境无法判定的异常不拒绝），validateWhenSyntax 在 tryCompile 之上追加该检查，validate/save 双入口前移拦截，补 5 组单测。
- **商店远程拉取失败被后端吞掉伪装成空态**：`RemoteRegistryClient.getOrFetchIndex` 捕获异常返回 null → `listTools/listWorkflows` null 返回空列表 → 服务层 catch 再兜空——registry 地址不可达时接口仍 200 空数组，前端上轮修的失败态+重试分支被「失败=200 空列表」契约架空。现拉取失败上抛携带原因（registry URL + 失败原因）的 BusinessException（经全局处理器回 code!=200，前端 loadFailed 分支生效），仅索引确实为空时才返回空列表。
- **角色管理权限树静默丢弃 menuId 悬空权限（H2 环境 7 条不可达）**：`getPermissionTree` 按 menuId 分组挂载，menuId 指向不存在 id 或被 ACTIVE 过滤排除的已下线菜单的权限既非根也挂不上、被静默丢弃——H2 环境下 http-record:*/mcp:view（种子 MERGE 悬挂值）与 search:syntax:*（父菜单 menu-053 INACTIVE）共 7 条在角色编辑树永久不可见不可勾选，权限只能经 API 绕过分配（PG 侧 V1.0.33 已修数据但代码层丢弃逻辑仍在）。现悬挂分组整体提升为根节点兜底，任何权限码树内可达（挂在悬挂权限下的按钮保持嵌套），补 2 组单测；连带修复 H2 种子层根因：`h2-schema.sql` 末尾遗留的 `MERGE INTO sys_permission`/`sys_role_permission` 块携带修复前旧值（悬挂 menuId）且 `KEY(permission_code)` 改写 PERMISSION-SEED 锚点区正确种子行（id 漂移致 role 2/3 绑定断链），该冗余块已删除（锚点区已含正确种子，gen-permissions --check 验证一致）。
- **资产删除为物理删除而非约定口径的逻辑删除**：8 类资产实体均未声明 isDeleted，全局 `logic-delete-field: isDeleted` 因实体无该字段而失效，removeById 落为物理 DELETE——删除后数据不可恢复，与 AGENTS.md「逻辑删除」约定不符。现 8 类实体补 `@TableLogic isDeleted`，三源同步（deploy/testnet-pg.sql 基线、h2-schema.sql、新增 V1.0.34 迁移）补 `is_deleted` 列，PG 唯一索引改部分索引（`WHERE is_deleted = 0`，逻辑删除残留行不再阻断同业务键重新录入；H2 无部分索引能力降级普通索引、唯一性由应用层 upsert 去重保证），补实体/schema 守卫测试与 H2 运行时回归（删除后 MP 查询不可见、行保留 is_deleted=1、同业务键重新录入得新 id）。行为说明：资产表间 DB 级 FK ON DELETE CASCADE 仅在物理删除时触发，逻辑删除后子资产保留可按需再删。
- **客户端 CLI test --mock 失败场景被误判为格式不识别**：`parseMockData` 以 `output != ""` 作为 MockData 判据——失败场景 mock（exitCode≠0 且工具崩溃通常无输出）与空输出的成功 mock 均落入 TaskEnvelope 分支报「格式不识别」，失败 mock 完全无法表达且报错误导排查方向（README 文档明确支持该用法，既有回归测试仅覆盖普通 YAML 拒绝）。现按文档键位识别（version/toolId/exitCode/duration/error/timestamp/output 任一存在即 MockData），空 output 失败/成功 mock 正确解析并按 mock exitCode 报错，TaskEnvelope 路径不受影响，补 3 组回归测试（go test ./cmd/ 通过）。
- **工具/工作流批量操作确认后无加载反馈**：批量删除（工作流为级联事务，耗时可达数秒）与工具批量启用/禁用、工作流批量运行（逐项串行请求，耗时与勾选数成正比）在确认弹窗点击后按钮毫无状态变化且可被重复点击，形同卡死（naive-ui 对异步确认回调不会自动转圈）——统一在执行期间对确认按钮置 loading（转圈 + 防重复提交），串行循环同步更新「正在处理 (n/N)」进度文案，完成或失败后复位；CRUD 骨架的单行删除确认弹窗同样补齐该反馈。
- **CRUD 骨架恒转发 toolbar-batch 插槽遮蔽工具栏批量删除回落按钮**：`ResourceCrudPage` 无条件向内层 `ResourceToolbar` 转发 `#toolbar-batch` 模板，使其 `$slots['toolbar-batch']` 恒为真、自定义插槽分支恒命中——未提供该插槽且无 assetType/statusType 的 13 个列表页（通知/项目/项目工作台/搜索引擎与语法配置/8 个资产配置规则页）勾选行后工具栏批量删除图标消失（仅剩底部悬浮栏一条路），且恒渲染空批量操作组与两条相邻悬空分隔线（纯视觉噪音，勾选与否均存在）；现改为仅当页面确实提供该插槽时才转发（`v-if` 条件插槽，编译为 `createSlots` 条目），未提供时恢复「勾选后出现批量删除图标按钮（点击走统一删除确认弹窗）、未勾选不渲染批量区」的原行为，空组与分隔线噪音一并消除。
- **行级删除后选中集未剪除**：勾选 2 行后在其中一行点行级删除并确认，底部「已选中 N 项」计数与批量删除确认框数量仍包含已删除行，继续确认会向 deleteBatch 提交已不存在的 id——`doRemoveRow` 成功后同步从 `selectedRowKeys` 剪除该行 id（批量删除成功路径本就清空选中集，不受影响）。
- **悬浮批量操作栏图标按钮缺无可访问名称**：底部 Dock 的运行工作流/运行工具/修改状态/修改标签/批量删除/取消勾选 6 个纯图标按钮均无 title 与 aria-label，屏幕阅读器与无悬浮提示场景不可辨识——补齐两属性（复用既有词条，不新增 key）。
- **资产合并级联静默销毁子资产**：`AssetMergeServiceImpl` 对 ip/domain/sub_domain/port/web 五类合并仅物理删除重复行，而库内全部子表外键为 `ON DELETE CASCADE`——合并重复 IP/域名/子域名/Web 会把挂在其下的端口/漏洞/子域名/API 树一并静默销毁且无任何留痕（H2 测试库 `REFERENTIAL_INTEGRITY=FALSE` 无法暴露，唯一真实 PG 集成测试仅覆盖无子外键的 company 类型）。现删除前新增 `reparentChildReferences` 把子表外键重挂到 survivor（port/ip_sub_domain/api_tree 等带唯一约束的子表先按业务键去重再重挂），补 2 个重挂单测。
- **License 机器码存量自愈对克隆模板主机失效（升级后整站 403）**：`MachineIdGenerator.generateLegacy()` 声称逐字复刻旧口径哈希但三处语义丢失——board_serial 对 "None"/"To be filled by O.E.M."/空串的过滤与 fall-through、Windows 全 F UUID 排除、锚点记录 `anchor:null` 存量形态被判损坏触发加盐重生成覆盖存量 machineId——VMware/KVM 克隆模板主机（正是自愈目标人群）升级后归属校验恒失配。三处按基线逐字复刻并各补单测；连带修复：`/license/machine-id` 与 `/license/info` 在锚点失配时不再静默回退 `generate()` 展示必然无法激活的机器码（改为明示删除 `machine_id.json` 的引导错误）、自愈落盘路径丢失 fbSalt（落盘前回读回盐）、`LicenseInterceptor` 到期判定 `!isAfter` 与 `LicenseManager` 的 `isBefore` 在 expiresAt==now 边界语义相反（统一为 isBefore）。
- **权限树永久丢失 8 项权限（mcp:view / tool:registry:* / http-record:*）**：`permissions.yaml` 上述权限的 menu_id 指向真相源中不存在的菜单 id（menu-mcp/menu-056/menu-http-record），断链被忠实传播到 pg/H2 种子，自定义角色经 UI 永远拿不到这些权限。真源改挂真实行（mcp:view、http-record:view 成根，tool:registry:* 挂工具库菜单）并重新生成种子；因已发布迁移 V1.0.6/V1.0.8 的 `ON CONFLICT DO UPDATE` 会在全新安装重放时写回悬挂值，追加 V1.0.33 修复迁移（按 permission_code 定位、按钮父级 `UPDATE...FROM` 关联），未触碰任何已发布迁移；pg_smoke 全新安装重放实测 8 项全部可达。
- **日期/时间参数边界缺陷四处（同型）**：`McpCallAuditService` 日期-only endTime 补秒级 `23:59:59` 漏掉当日毫秒流水（改 `.999` 与前端口径对齐）；`HttpRecordServiceImpl` 纯日期 endTime 补 `00:00:00` 漏末日全天留痕；`HttpRecordServiceImpl.parseDate` 无年份上限致超界年份绑定 timestamptz 500（补 clampYear 1970~9999）；`HttpRelayRequest.timeout` `@Builder.Default=30` 使新引入的 60s 默认在缺省场景不可达（对齐 60 并同步 MCP schema 文案）。
- **MCP JSON-RPC 入参非字符串强转 500**：`McpJsonRpcDispatcher`/`McpController` 对客户端可控的 method/name/uri 直接 `(String)` 强转，非字符串值抛 ClassCastException 逃逸为 HTTP 500，违反 JSON-RPC 2.0 应答契约——全部改 instanceof 判型（非字符串 method→-32600，name/uri→既有 -32602），补 4 个单测。
- **漏洞 IGNORED 状态检索语义相反**：update 侧将 IGNORED/IGNORING 归一写入 INVALID，search 侧却映射 IGNORING 精确匹配——按门面描述检索"已忽略漏洞"对新数据必空。search 改为 `in(IGNORING, INVALID)` 双值匹配同时覆盖存量与归一数据。
- **MCP 任务广播假终态**：解析失败自动重试把任务置回 PENDING 后仍广播 `task_completed(PENDING)`，AI Agent 会误判任务已结束——`notifyMcpTaskCompleted` 的状态选取加终态集过滤（COMPLETED/FAILED/TIMEOUT/CANCELLED/PARSE_FAILED），非终态回落入参。
- **Excel 导入项目路由缺陷（4 监听器）**：IP/子域名监听器的关联装配仍按裸业务键路由，同批同 IP/子域名跨项目时错挂首行项目、前行子列表被覆盖丢失、级联创建错项目资产——全链路改 (业务键, project_id) 复合键；API 监听器缺项目解析兜底，项目名缺失时静默落 `project_id=null` 资产不可见（补齐同口径）；公司监听器"空项目名+多项目"静默落 null 收敛为与其余监听器一致报错。
- **分页 pageSize 负值穿透族**：Client/Project/SearchHistory 等多处仅钳正向上界（`>100→100`），负值穿透后经分页拦截器放大为 `LIMIT 1000000` 击穿上限设计（字节码实证）、pageSize=0 生成恒空页——统一 `Math.max(1, Math.min(pageSize, 100))` 钳下界；ScanWorkflowController assetType 过滤路径的钳制在分片计算之后才执行，一并前移。
- **批量运行工具/工作流 scopeAll 双端断链**：前端"全部数据"档发送的 `scopeAll=true` 在 `BatchRunToolRequest`/`BatchRunWorkflowRequest` 无对应字段被 Jackson 静默丢弃，后端 fail-closed 恒 400"没有匹配的资产"，该 UI 明示可选的范围分支恒不可用——后端 DTO 补 scopeAll 字段并放行空 query 走全表（保留 maxAssets 上限），前端补"先筛选或勾选"守卫并在无查询条件时禁用该档位。
- **Zoomeye 非规范 200 报文伪装成功空结果**：与已在 FOFA/Quake 修复的"非规范 200 报文不再伪装空结果"完全同型漏网——网关/WAF 返回的错误 JSON 会被当作 0 条成功结果并落一条搜索历史。同款收口：校验 data/total 结构后抛业务异常。
- **TokenBlacklist 防御契约回归**：重构把 `md5Hex(token)` 移出 try 块，null token 抛未捕获 NPE 破坏"吊销失败不阻断登出"契约（补空白防御）；revokeUser 硬编码 24h TTL 与可配置的 `testnet.jwt.expiration` 耦合（配置超 24h 时被吊销 Token 在 Redis 路径复活，改 max(24h, 配置)+5 分钟余量）。
- **缓存失效断链三处**：`ProjectServiceImpl.removeByIds` 被 MyBatis-Plus default 方法绕过（批量删除后 `project` 缓存不失效、ScopeCacheEvictListener 不触发，陈旧窗口在批量场景重现）→ 覆写 removeByIds 补 @CacheEvict 与逐 id 事件；WorkflowList 复制路径、ToolList 删除路径漏 `workflowConfigStore` 失效调用 → 对齐同文件失效链路。
- **前端交互与一致性修复**：FlowEditor 撤销/重做按钮在 YAML 代码模式仍用图形历史快照整篇覆盖未保存手编内容（fc0b556 修复的残留按钮路径，函数级守卫+按钮禁用）；工作流图多节点复制粘贴漏 when 条件重映射（副本仍指向原始节点 ID，与 dependsOn 语义脱节）；WorkflowRuns 进度条分子漏 SKIPPED/CANCELLED 终态（含跳过任务批次终态后进度恒 <100% 与"已完成"状态矛盾）；createCachedFetcher 失败改抛后 ResourceCrudPage 4 处 fire-and-forget 未接 .catch 产生 unhandled rejection；BatchActions 节点下拉硬编码 pageSize=100 截断（改全量端点）。
- **工具 DSL fail-closed 校验位置错误**：`YamlConfigEntity.setConfiguration` 在 setter 内校验，MyBatis-Plus 结果集水合也走 setter——存量坏配置行在 tool/workflow 列表与详情 SELECT 水合时即抛异常 500，读路径容错永不可达。setter 恢复纯赋值，写路径校验迁移到 service save/updateById（读路径按空配置降级）。
- **TaskTriggerContext 手工继承链漏 targetResolver（潜伏断链）**：`inheritTriggerContext` 只传播 sessionId/runtimeParams 两个字段，指定解析器在批量/逐资产拆分重建后丢失退回首通道默认（当前调用方均传 null 属潜伏，与 sessionId 修复同型遗漏）——补 `withTargetResolver` 与继承回传。
- **测试与守护基建修复**：`pg_smoke.sh` 表存在性断言含已被 V1.0.30 删除的 `testnet_report_template` 致每次运行恒 exit 1（换终态存在表并补 7 张已删表防复活反向断言，自跑 PASS=24）；`verify_all.py` Phase 7 跑 `test_pg_smoke.py` 缺 `--api-key` 在标准 dev 后端恒 401（透传 MCP Key）；H2 方言钉住 `JSON_UNQUOTE`（H2 无此函数）改 fail-fast；`h2-schema.sql` 的 `domain_normalized` 补计算列与 PG 基线对齐；e2e 三处脆弱用例自播种/去时序依赖（HTTP Diff 假设存量留痕、未读翻页在首页后、单选下拉选中后按 Escape 反模式）；`LicenseInterceptorTest` 不再覆写+删除真实机器锚点文件（备份/恢复纪律）；测试脚本修复（test_mcp_e2e 工作流选择恒短路取首条、test_pg_smoke 空载荷迭代崩溃、HttpRelayServiceTest 硬编码端口、恒真断言 ×3、空 catch 吞断言）。
- **用户编辑接口误吊销令牌致保存即自我登出**：`SysUserServiceImpl.updateUser` 的吊销条件 `!ACTIVE.equals(status) || roleIds != null` 在 `status` 未传时恒为真（`!ACTIVE.equals(null)`=`true`）、roleIds 传了但与库内现状一致时也照吊——个人资料页保存（回传 status=ACTIVE）即触发 `revokeUser` 把该用户全部会话踢下线（e2e 共享登录态 47 用例级联 401 即此根因）。现改为仅在认证上下文实际变更时吊销：status 显式变更，或角色集合与库内现状不一致（集合比对，忽略顺序与重复）；未传或同值一律放行。前端 `Profile.vue` 同步移除 roleIds 回传（双保险）。
- **MCP 发起任务终态通知仅广播、会话定向不可达**：MCP 门面 (`testnet_task` run / `testnet_workflow` run) 构建 `TaskTriggerContext` 时未携带 `McpContextHolder` 会话，任务落库 `session_id` 为空（`trigger_source=TOOL`），`AssetTaskServiceImpl` 终态通知的会话定向分支 (`sendNotification(task.getSessionId(), ...)`) 在 MCP run 与 workflow 全路径不可达、仅全量广播生效；现两个门面在上下文构建处附加当前 MCP 会话（新增 `TaskTriggerContext.withSessionId`），多目标拆分/逐任务重建同步继承会话（`ClientToolExecutionServiceImpl`），MCP run 与 workflow 双路径任务均落 `session_id`，定向 + 广播双通道生效（实测发起会话 SSE 流与异会话广播流均收到字段一致的 `notifications/task_completed`）。
- **V1.0.31 迁移缺 IF NOT EXISTS 致全新安装 Flyway 重放失败**：`V1.0.31__mcp_call_log.sql` 的 `CREATE TABLE`/`CREATE INDEX` 未带 `IF NOT EXISTS`，而部署基线 `deploy/testnet-pg.sql` 已含同名表与索引——全新安装（先导基线再 Flyway 重放）必然报重复对象；已补幂等守卫（该迁移未随任何 release tag 发布，dev 库 Flyway 历史已按修正后文件对齐 checksum）。三源 Schema 守护脚本同步修正迁移重放模型：迁移内 `DROP TABLE` + `CREATE TABLE` 重建的表（V1.0.24/25 重建 `sys_operation_log`/`user_project`）此前会被误判为「H2 多表（基线+迁移均无）」。
- **WebSocket 握手被 301 打断（公网 /api/ws）**：`deploy/nginx.conf` 的前缀 `location /api/ws/` 会对裸路径 `/api/ws` 触发 nginx 目录补斜杠 301，而 WS 握手客户端（浏览器/Gorilla）不跟随 3xx，握手必然失败进入无限重连；链路上反代改写 Host 后 301 的绝对 Location 还会把内部地址泄漏给客户端（`https://127.0.0.1/api/ws/`）。修复：新增 `location = /api/ws` 精确匹配直接代理（不产生重定向），并加 `absolute_redirect off` 使 Location 恒为相对路径。
- **COMPANY 资产解析缺失致 zero-zone 等公司维度工具报 ASSET_NOT_FOUND**：`resolveExistingAssetId` 此前只有 IP/DOMAIN/SUBDOMAIN/WEB/PORT 五个分支，COMPANY 落 default 恒返回 null——资产明明在库（如京东/滴滴/快手/OPPO）仍报「未找到」。现补 COMPANY 分支（资产 ID 直验 → 公司名称精确匹配 → 简称 like 模糊回退，均限定项目范围），并接入 run_tool/run_workflow 双调用点；`run_tool` 未指定 assetType 的自动匹配链与最优匹配优先级同步补 COMPANY（最低优先兜底），零指定场景也能命中公司资产。
- **客户端配置包 zip 目录条目解压失败**：`configfile/archive.go` 对 zip 目录条目使用条目原始 mode 建 `MkdirAll`——目录条目 mode 缺失时（如 Go `zip.Writer.Create("dir/")` 产出 mode=0）目录以 0000 权限创建，其下文件解压报 permission denied（Go 1.26 起必现，CI 的 Go 1.24 恰好掩盖）；现固定 0755 创建目录并检查错误返回，本地 Go 1.24/1.26 双版本回归通过。
- **通知列表未读行高亮从未生效**：`NotificationList` 向共享骨架 `ResourceCrudPage` 传入的 `row-class-name` 未被声明与转发（naive-ui 表格从未收到），未读行整行高亮样式一直未渲染；现 `ResourceCrudPage` 新增 `rowClassName` prop 并透传至内部 `n-data-table`。
- **通知列表未读圆点从未显示**：标题列渲染器的 `h()` VNode 不携带组件 scoped `data-v` 属性（渲染发生在子组件上下文），`<style scoped>` 的 `.unread-indicator` 规则整段不命中，圆点实测 0×0 透明；现改为 inline style（与标题单元格既有做法一致，主题色变量带 fallback）。
- **工作流节点配置面板中英文混杂文案清理**：`WorkflowNodeConfigPanel` 七处「中文 (English)」式章节标题（输入映射 / 工具参数 / 上游依赖 / 条件执行 / 触发输入 / 触发过滤条件 / 全局策略）统一收敛为纯中文词条并在中英双字典重新注册（英文字典承载英文含义与 `dependsOn`/`when` 字段提示）；枚举选项括注（`ALL_SUCCESS`/`CREATED` 等协议常量）与 Cron/Aviator 专有名词按既有惯例保留；参数回退占位符 `JSON/Array` 由裸硬编码改为 i18n 词条引用。
- **HTTP 批量探活误报「请提供有效的探测目标」**：`testnet_http` action=batch 的目标构建此前只认 JSON 数组形态的 `paths` / `urls` / `payloads`，LLM 调用方惯传的字符串标量（单路径 `"/admin"` 或逗号拼接串）会被静默判空而报错（文档数组形态本身正常）。现统一走 `McpToolUtils.parseStringValues` 宽松解析——数组或逗号/分号/换行/空白分隔字符串均可（与 `parseTargets` 同口径），严格范围守卫（strictScope）的批量目标提取同步收敛为逐个目标；新增目标构建 11 例与门面守卫回归测试。
- **自动触发工作流保存后调度静默失效**：保存前校验接入编译级 `VNextWorkflowCompiler.validateForCompile`（输入绑定/类型匹配/工具缺失/版本锁定），坏 DSL 不再放行入库；CRON 以 YAML 为准校验并回填实体——此前实体字段与 YAML 脱节时可放行 5 字段 CRON，工作流保存成功但每次调度静默失败仅日志可见。
- **通知渠道响应解码统一 UTF-8**：`AppConfig` 的 `RestTemplate` 将 `StringHttpMessageConverter` 默认 charset 显式设为 UTF-8（Spring 裸默认 ISO-8859-1），钉钉/飞书等渠道响应缺 charset 头时其中的中文错误消息不再乱码；新增契约与功能回归测试（JDK 内置 HttpServer 发送无 charset 中文响应，修复前必红）。
- **Registry 下载中文乱码（真实网关/静态托管环境）**：`RemoteRegistryClient` 的索引抓取与工具/工作流 YAML 下载统一改为 `byte[]` 接收后显式 UTF-8 解码——`RestTemplate` 的 `StringHttpMessageConverter` 在响应缺 charset 头时按默认 ISO-8859-1 误解码，含中文注释/描述的 registry YAML 会触发 SnakeYAML 非法字符异常；补齐"响应缺 charset 仍正确 UTF-8 解码"回归测试。
- **定时工作流调度真实 PG 类型错误**：`WorkflowSchedulerImpl` 写 `enabled` 列由整数 `1/0` 改为布尔值——该列在 PostgreSQL 为 boolean 类型，整数写入报 `column "enabled" is of type boolean but expression is of type integer`（H2 测试库容忍 boolean/integer 混用，单测无法拦截此类缺陷）。
- **MCP 资产创建去重合并被审计为「AI 新增」**：`saveReturnResult` 命中既有资产走更新分支时（entity.id 被改写为已有记录、insertFill 不回填 createTime），审计改记「AI 更新」与导入路径口径对齐，避免同一次去重合并被审计为两条新增。
- **用户密码长度上限缺失**：新增用户显式密码与编辑路径统一 6~64 位同口径校验（后端 `validatePassword` 补 64 字符上限——BCrypt 编码输入上限 72 字节，超长密码被静默截断；前端表单规则同步），新增 `user.passwordTooLong` 中英词条。
- **工作流调试入口 YAML kind 不匹配静默误导**：工作流调试入口运行 `kind: Tool` 的 YAML 时，旧路径静默按工具链路产出 8+ 条逐字段 Tool Schema 校验错误，用户无法得知根因是 kind 写错；现显式报「类型不匹配」并引导改回 kind 或使用工具调试入口。
- **批量删除空筛选「全部数据」档位放行全表删除**：删除类批量操作在无勾选、无关键词、无固定条件、无项目上下文时，旧路径显式传 `scopeAll=true` 放行一键清空全表；现该档位在无筛选时禁用并提示「先筛选或勾选记录」（前端守卫 + 移除全表放行参数，后端 fail-closed 校验保留），批量操作弹窗同步展示禁用原因。
- **共享 CRUD 骨架三处缺陷**：`defineExpose` 在所选成员声明之前执行存在 TDZ（暂时性死区）风险，移至声明之后；快捷筛选激活时用户在搜索框输入纯文本搜索词改为组合查询（`quick && keyword`，保留固定过滤），不再整体覆盖导致固定条件（如未读过滤）被静默丢弃、已读记录混入；表单弹窗打开时项目选项空态兜底重拉（初次拉取遇 403/断网后，新增/编辑不再被项目必填校验阻断）。
- **窄视口顶栏控制簇叠压页面标题**：顶栏高度改为自适应换行（min-height 保底），右侧控制簇（项目切换/通知/个人中心）在窄视口下换行自然撑高，不再溢出叠压页面标题卡片。
- **渲染帧饥饿下 out-in 过渡冻结两处**：运行中心 Tab 面板切换与流量留痕页视图模式切换的 `<transition mode="out-in">` 在渲染帧饥饿环境（长任务/低性能设备）下会冻结在 leave 相位、新面板永不挂载且仅整页刷新可恢复——移除过渡改为即时替换；运行中心深链接 `?tab=workflow` 的初始 Tab 改为首帧渲染前按 URL 解析，不再先渲染任务面板再切换。
- **MCP 调用监控窄容器首帧列布局与时间格式**：挂载时同步测量容器宽度（ResizeObserver 首次回调依赖渲染帧投递，此前初始渲染先按宽表 7 列布局导致窄容器下操作列被裁切），并以 window resize 作为 RO 未投递场景的兜底重测；窄表时间列统一为全格式 `YYYY-MM-DD HH:mm:ss`（与宽表/详情抽屉一致，不再降级短格式丢失年份与秒）。
- **WorkflowRuns 失败口径、取消计数与进度展示**：「失败任务」口径不再包含 CANCELLED（取消是用户主动终态，与列表行 failedCount 后端口径一致，避免用户被误导去排查不存在失败的取消任务），运行摘要新增「已取消」计数卡；批次状态 COMPLETED 时任务进度强制 100%，消除「已完成但进度 <100%」的自相矛盾展示。
- **检索失败态下「检索结果 0 条」误导**：搜索引擎检索失败时隐藏结果计数（与错误面板并存会被误读为「确实无结果」），改为显示「检索失败」。
- **权限列表「关联菜单」列恒显示 -**：menuId 关联的是权限表内的菜单型权限行（seed id 如 menu-034）而非前端路由 code，旧逻辑按前端菜单 code 匹配必然失配；现拉全量权限构建 id→名称映射（拉取失败时列展示退化为 - 不阻断页面）。
- **FlowEditor 图形模式往返丢失 YAML 注释与幽灵选中栏**：进入图形模式前保留原始 YAML 文本，图形未发生变更时切回代码模式原样恢复（注释等不可入图的文本层内容不再被画布状态重新生成 YAML 静默丢弃）；撤销/重做整体替换 DSL 快照后同步清理已不存在节点的选中态，画布底部不再残留幽灵节点的操作栏。
- **虚拟查询字段单测断言与 is_deleted 收敛脱节（10 例）**：`QueryParser` 的 7 个虚拟字段子查询补齐软删过滤后，`QueryParserBranchCoverageTest` 与 `QueryParserWebVirtualFieldsTest` 仍断言旧 SQL 片段——6 例锚定在 `WHERE LOWER(...)` / `WHERE ip_id IN` 之前被新插入的 `is_deleted = 0 AND` 截断，4 例锚定的 `testnet_asset_sub_domain` 空值子查询已追加子域存在性过滤；本应拦截的回归被红灯暴露，现按当前契约（软删父行不算已关联）更新断言前缀，防止改写回归被测试放行。
- **侧边栏子菜单动画压缩未生效（快速切换菜单首击仍丢）**：移除 350ms `pointer-events: none` 全局吞点击补丁后，改由 `.pro-sider-menu :deep(.n-submenu-children){transition-duration:.01ms}` 直接压缩 Naive UI 高度展开动画，但该规则特异性 (0,2,0 + scope) 低于 naive-ui 自带的 `.n-menu .n-submenu .n-submenu-children.fade-in-height-expand-transition-enter-active`（0,4,0，内联 `transition` 简写带 `.2s`），实测 computed `transition-duration` 仍为 `0.2s`，动画位移与误点窗口原样存在。现选择器补全祖先层级 `.n-menu .n-submenu .n-submenu-children` 压过 naive-ui 规则（浏览器实测压缩生效）；同批修复 `/project/:id` 面包屑标题与父级菜单同名（`menu.project`）时重复追加，退化为「项目管理 / 项目管理」的问题（同名不再追加）；Tab 容器面包屑改为统一取 `getTabbedTabs` 单一真相源，补齐 `/run-center`（`RUN_CENTER_TABS`）与 `/notification`（`NOTIFICATION_TABS`）两份 Tab 定义，删除 `MainLayout` 内手写的 `RUN_CENTER_TAB_LABELS` 与 `TAB_CONTAINER_PATHS` 硬编码清单；移动端底部 Tab 的资产入口由「仅认 `asset:domain`」改为 8 类资产权限码任一命中即显示并落到首个已授权列表（此前仅持 `asset:vul` 等单权限的角色整块丢失资产入口、或点击被守卫弹回）；顶栏工作台入口按 `project` 菜单权限过滤（无权角色点击 `/project/:id` 会被守卫弹回，入口直接不暴露）；`e2e/deep-context.spec.ts` 项目切换器用例同步为新契约（切换项目不跳页 + 显式 `.workbench-entry-btn` 进工作台）。

### Security
- **复测结果回写端点开放静态 MCP API Key 双通道鉴权（TESTNET-5254）**：`POST /api/v1/asset/vul/retest/result` 是继 `/api/v1/integration/*` 与 `GET /api/v1/asset/graph/skeleton` 之后接入静态 `TESTNET_MCP_API_KEY` 的第三个机机端点（`asset.Deps` 新增可选 `IntegrationRequire`，与 `graph.Deps.SkeletonRequire` 同形）。用户 JWT 通道 100% 不变（保留 `asset:vul:edit` 权限码与 `user_project` fail-closed 范围校验）；密钥通道落 `mcp-static-key` 服务主体、跳过 `sys_user` RBAC 查表，仍校验目标漏洞存在且未逻辑删除（否则 404），并在 `verified_by` 与 `VUL_RETEST` 审计中按服务主体归属。其余 `/asset/*` 路由（含 `POST /api/v1/asset/vul/{id}/retest`）保持 JWT-only，对该密钥一律 401；密钥未配置、凭据为空或错误一律 fail-closed 401。
- **Gatyusha 机机集成端点接入静态 MCP API Key（TESTNET-5238）**：`/api/v1/integration/*` 与 `GET /api/v1/asset/graph/skeleton` 新增第二凭据通道——在用户 JWT 之外接受静态 `TESTNET_MCP_API_KEY`（`Authorization: Bearer <key>` 或 `X-API-Key: <key>`，`subtle.ConstantTimeCompare` 常量时间比较防时序侧信道），鉴权通过即落为显式集成服务主体 `mcp-static-key`（无 sys_user 行，仅跳过 RBAC 查表、按密钥凭据解析项目范围，与 `/mcp/v1` 传输层 automation 主体同权；该身份由凭据通道在 context 上打标，`sys_user.id` 恰好等于 `mcp-static-key` 的普通账号持 JWT 调用不落此身份、仍走正常 RBAC 与 `user_project` 范围校验），批量回写 `create_by`/`changed_by` 与受控探测审计 `caller` 全部落服务主体、机机写入全程可溯源；普通业务与管理端点（`/system/*`、`/auth/*` 及 skeleton 之外的其余 `/asset/graph/*` 路由）仍由原 JWT 守卫把关、对该密钥一律 401，密钥未配置/凭据为空/密钥错误一律 fail-closed 401，projectId 必填校验、SSRF 防护、探测限流、审计与用户 JWT 登录/吊销链路 100% 不变。
- **通知 Webhook SSRF 校验器补齐保留网段**：`NotificationUrlValidator` 仅封 loopback/RFC1918/link-local——CGNAT (100.64/10，Tailscale 等内网横向高发网段)、198.18/15、组播 224/4、TEST-NET、IPv6 ULA (fc00::/7)、0/8 与 240/4 等均可通过并发起真实外连（本机 tailscale0 CGNAT 地址监听器实测捕获到服务端发出的 POST，对照组 127.0.0.1/169.254.169.254 均被拦截，放行差异确因网段覆盖缺失）。现按 IANA 特殊用途地址注册表补齐全量 IPv4/IPv6 保留网段（含 IPv4-mapped 兜底），域名多 A 记录逐地址校验任一命中即整体拒绝，补 2 组参数化单测（合法公网地址不误伤）。
- **日志异常堆栈绕过运行时脱敏 (%wEx 直出)**：logback pattern 仅将 %msg 换为 %redactMsg，异常转换字仍为 %wEx 原样输出——Telegram 渠道发送失败时 bot token 位于 URL 路径段（RestTemplate 异常消息丢 query 不丢 path），堆栈首行 `ResourceAccessException: I/O error on POST request for ".../bot<TOKEN>/sendMessage"` 绕过全部脱敏管道明文落日志，直接违背运行时兜底确保凭据不落盘的目标。新增 `SensitiveParamThrowableConverter`（继承 Boot %wEx 对应转换器，输出叠加统一脱敏），CONSOLE_LOG_PATTERN 异常转换字默认 %redactEx（仍可经 LOG_EXCEPTION_CONVERSION_WORD 覆盖），消息/堆栈双出口脱敏闭环，补 3 组堆栈脱敏单测。

## [3.2.1] - 2026-10-25

### Added
- **权限真源一致性守护接入 CI**：`gen-permissions.py --check`（校验 `deploy/permissions.yaml` 与 pg/H2 种子锚点区同步）新增为 Consistency-Guard 流水线 stage，仅修改权限真源而未重新生成种子的提交将被 CI 拦截；E2E-Smoke 触发面同步补齐（H2 种子、权限真源、前端依赖清单）。
- **权限注解契约测试**：`PermissionSeedConsistencyTest` 新增第 6 层契约——扫描全部 Controller `@PreAuthorize` 权限码并断言被 `permissions.yaml` 真源覆盖，未来引用不存在权限码的注解（永假分支，端点将拒绝全部请求）在 `mvn verify` 即被拦截。

### Changed
- **E2E-Smoke Maven 构建走腾讯云镜像**：与 Server-Test 流水线对齐使用 `ci-maven-settings.xml`，规避共享构建节点直连 Maven Central 被 429 限流导致的偶发失败。

### Removed
- **报告模板功能下线**：移除 `testnet_report_template` 表 (迁移 V1.0.30)、8 个 `/api/v1/engagement/template/*` CRUD 端点与 `engagement:template:view/edit`、`engagement:export` 权限码——前端入口已随渗透会话生态剥离，端点成为无消费方的 REST 孤岛；存量升级经迁移删表删码，全新安装基线不再含该表。
- **MCP `testnet_http` 系列输出移除恒空凭据字段**：`testnet_http` 单条留痕、留痕列表与 `testnet_diff_response` 差异对比输出不再包含 `credential_id`/`credential_alias` (v3.2.0 凭据剥离后新记录恒空)；实体与 `testnet_http_record` 列按历史留痕设计保留。
- **tests/ 死套件清理**：删除测已删端点的 `tests/credential/`、`tests/engagement/` 专项套件与 api/MCP e2e 中的死用例（`verify_all.py` 一键验证编排同步修剪，不再运行即必败）；GUI 巡检脚本/冒烟脚本中的死路由与死表断言同步清理（workflows 套件经核实端点全部存活，予以保留）。
- **死代码与历史兼容逻辑清理**：删除零引用的 `WorkflowEvent` 密封接口、`AssetGraphResponse` 死类、`HttpRecordService.pageRecords` 6 参兼容重载；`TestCaseController` 移除无调用方的 `queryById`/`edit`/`deleteBatch` 端点与 `/edit`、`/delete`、`/deleteBatch` 短路径别名；前端移除 `/engagement`、`/http-record`、`/credential` 旧路由兼容重定向（E2E 已同步改用 `/ai/*` 新路径）、未使用的 `saveEngagement`/`deleteEngagement`/`getAssetGraphStats`/`fixStatusOptions` 导出与 `DecisionLog` 死类型、Vite 脚手架残留静态资源、未使用的 `codemirror` 依赖与废弃的 `@types/dompurify` stub、一次性调试脚本；服务端移除死配置 `testnet.notification.webhook.timeout` 与全量 `@Disabled` 的性能测试类；Go 客户端合并 `ws.NewClient` 至 `NewClientWithProvider`；清理仓库根一次性巡检报告与过期 `CLAUDE.md` 副本（改为指向 `AGENTS.md` 的指针）。

### Fixed
- **MCP 门面工具契约数一致性**：`test_mcp_protocol.py` 的 `tools/list` 与 REST `/mcp/v1/tools` 门面工具数断言由过时的 14 修正为 11，对齐 `McpToolExposureRegistry.EXPOSED_TOOLS` 唯一事实源（记忆/黑板/凭据门面已于 v3.1.0/v3.2.0 剥离）；`McpServerAdapter` 未知工具错误提示中的核心工具数量改为从 `EXPOSED_TOOLS` 动态读取（原硬编码 12 与实际不符）；MCP 全链路 E2E 中已删除的零引用孤儿工具 `testnet_list_tools` 用例切换为 `testnet_search_tools` 全量清单契约（issue #119）。
- **测试环境健壮性**：`SysConfigTestServiceImplCoverageTest` 默认存储目录回退用例改为仅在 `/app/uploads` 可创建且可写时执行（非 root 环境条件跳过，不再误报）；MCP 全链路 E2E 兼容 32KB 保护性截断信封并从 preview 前缀提取项目上下文（大数据量 dev 库不再崩溃）。
- **Go 客户端 `validate` 子命令**：合法类型集合补齐 `HTTP_PROBE`（此前会误拒已注册执行器的 HTTP_PROBE spec），并新增 `httpProbeConfig.url` 必填校验。
- **资产合并去重规模化与溯源落库**：重复组定位改为数据库侧 GROUP BY 聚合 + 分批取回（不再全量载入单项目资产），写库拆为每组独立事务并批量化；重复实体删除经变更历史落 `[merged-into:幸存者ID]` 溯源快照（原实现只改内存注释、从未持久化）。
- **任务重试并发竞态**：`retryTask` 检查-后-执行改为条件 UPDATE 原子占位（受影响行数判定胜负），并发重试不再产生重复重试任务。
- **批量入库审计"新增"失真**：`BatchSaveResult` 暴露真新增/去重命中（更新）精确分类，任务解析与 AI 批量建仓路径不再把既有资产的更新记为"任务新增/AI 批量新增"（旧以 id 回填判定，重复扫描时审计随重跑线性膨胀且 oldValue 恒空）；去重命中现记"任务更新/AI 批量更新"并携带库中现值快照。
- **ReportTemplate 权限注解清理**：移除 7 处引用已删除权限码（`engagement:view/edit`）的永假兜底分支，统一为 `engagement:template:*`。
- **AGENTS.md 口径对齐 v3.2.0 实际结构**：11 个 MCP 门面（以 `McpToolExposureRegistry` 为唯一事实源）、移除已剥离的 credential 模块段与凭据页面描述、MCP 资源 3 个/提示词 0 个、前端模块实测计数（54 视图/18 API 模块/39 子路由）、Vitest 5、JaCoCo 门禁 86.5%/69.5% 等逐项核实修正。
- **FlowEditor 快捷键作用域与状态分叉修复**：图形画布快捷键（撤销/重做、复制/粘贴、全选、Delete/Backspace、Escape）从 window 级监听收敛至画布容器元素（容器可聚焦后生效，YAML 模式完全依赖 CodeMirror 原生 undo/redo），修复 YAML 模式下焦点不在编辑器时按 Ctrl+Z 用图形历史快照覆盖未保存手编内容、以及弹窗/抽屉打开时 Backspace 误删背后节点的问题；图形编辑状态（剪贴板/撤销历史栈/节点坐标）改为 FlowEditor 单实例创建并经 provide/inject 注入 WorkflowGraphEditor，消除父子双实例导致的剪贴板与历史栈分叉；YAML→图形模式切换时以当前 DSL 补一次历史快照，保证切换后撤销/重做粒度连贯。
- **PIPELINE 输出解析器 stages 全链路打通**：工具 DSL 声明 `parser: {type: PIPELINE, stages: [...]}` 此前仅存在于模型与 Schema（输出通道从不读取 stages），运行期恒返回空结果；现于 TaskOutputChannel/WorkflowTaskBuilder/MultiChannelResultParser 等构造链路透传 stages，PipelineOutputParser 优先消费 stages（regex patterns 保留为兼容回退）。
- **TaskFile 多行 pretty JSON 数组文件引用恢复**：任务输出含换行时此前一律按 JSONL 逐行解析，多行缩进的单根 JSON 数组因逐行非法被整体忽略、`/output/` 文件引用不再落库；现先以 JsonParser 探测单根（整体解析）或多根（回退 JSONL 逐行），"多根不截断"与"多行单根可解析"两种语义同时保住。
- **HTTP 中继桥接等待恢复 10s 宽限**：桥接等待时长不再与下发给客户端的执行超时严格相等，客户端压线完成的响应不再被服务端误判为"任务式中继超时"丢弃。
- **Excel 导入随批落审计与健壮性加固**：8 类资产导入监听器改为每批事务提交后立即落变更历史，修复导入中途异常时"前 N 批已永久落库但审计一条都没有"的空洞；审计集合随批清空，内存峰值从 O(全文件) 回到 O(批)；Port/Web/SubDomain/Vul 四个监听器补齐逐行行号追踪（失败提示不再漂移到错误行）；`/import` 端点统一补 `.xlsx` 扩展名校验与解析异常友好报错。

### Security
- **通知渠道日志脱敏**：钉钉/飞书/Webhook/Telegram 渠道日志不再回显完整 URL（钉钉机器人 `access_token`、Telegram Bot 路径 token 此前随日志落盘）；脱敏实现自搜索引擎接口升格为 `common/util/SensitiveParamRedactor` 统一出口，覆盖敏感 query 参数与 `/bot<token>/` 路径两种泄漏形态。
- **工具配置 YAML 保存 fail-closed**：语法无效的 YAML 由静默返回空 Map 改为抛出 `IllegalArgumentException`（保存入口拒绝、全局映射 400），不再静默按空配置同步清空冗余字段；语法合法但根非 Map（标量/列表）维持既有容错契约（保留原文不清空），存量坏数据的读路径按空配置降级不崩溃。
- **搜索引擎错误片段脱敏**：FOFA/Quake 等引擎的错误透出片段统一脱敏 `key`/`token`/`secret`/`apikey` 等敏感参数值（WAF/拦截页回显请求 URL 时不再把 API Key 带入日志与前端回显）。
- **无锚点环境机器码加盐**：全部硬件锚点缺失/伪值时的 FB 兜底机器码混入首装生成并持久化的随机盐，同 OS 裸容器不再生成相同 machineId（有真实锚点的存量环境不受影响）。
- **Registry 校验和 fail-closed**：远程 registry 详情缺失 checksum 字段时显式拒绝安装，堵住"响应裁剪字段即绕过完整性校验"的旁路。
- **Aviator 沙箱安全关键项 fail-fast**：类白名单（ALLOWED_CLASS_SET）、关键 Feature（Module/NewInstance/StaticMethods）与 functionMissing 重置建立失败时抛异常阻止启动，不再 warn 降级（防升级 Aviator 后沙箱静默消失）。
- **v-html 渲染链接入 DOMPurify**：日志查看器与 HTTP 留痕列表的 v-html 渲染统一经 `sanitizeHtml` 消毒（上游转义之外的纵深防御），dompurify 生产依赖从零消费变为真实生效。
- **MCP 细粒度权限校验对 JWT 用户生效**：`mcp:execute` 万能兜底收窄为仅限静态 API Key 的 `mcp-agent` 系统身份（id+username 双因子判定）；普通 JWT 用户经 `tools/call` 调用批量打标/资产合并/任务重试等工具时须真实持有对应 `asset:{type}:edit` / `task:list:execute` 权限码，与 REST 层 RBAC 口径对齐。
- **WebSocket CONNECT 回查 Token 吊销黑名单**：与 HTTP 链路对齐，已登出/被强制下线的 JWT 无法再在剩余有效期内通过 STOMP 建立长连接订阅推送。

## [3.2.0] - 2026-10-19

### Breaking Changes
- **目标凭据功能剥离**：平台移除目标凭据管理（Credential）全部前后端能力——凭据管理页面、`credential` 后端包与 `testnet_credential` 数据表。凭据的持有与注入职责移交外部 AI Agent 平台：Agent 持有凭据并经 MCP 调用中继时直接携带鉴权头，平台保持无状态转发与审计，敏感凭据不再落资产平台库。
- **MCP 门面工具 12 → 11**：`testnet_access_control`（越权矩阵测试）门面工具下线（其多身份对比能力完全依赖凭据库）；`testnet_http` 中继与 `testnet_diff_response` 的 `credential_id` / `auto_inject_credential` 参数同步移除。
- **HTTP 中继不再支持凭据注入**：`credentialId` / `autoInjectCredential` 请求参数与自动匹配注入、显式注入、匿名剥离逻辑全部移除，中继按原始请求头转发（`store_raw` 存储脱敏与跨域重定向剥离敏感头能力保留）。
- **数据库凭据表删除（迁移 V1.0.29__drop_credential）**：`testnet_credential` 表随迁移删除，并同步清理 `system:credential:view/edit` 权限种子与角色绑定；`testnet_http_record.credential_id / credential_alias` 列保留以兼容历史留痕（仅不再写入）。

## [3.1.0] - 2026-10-18

### Breaking Changes
- **AI 基础设施剥离（四波收尾）**：平台移除 AI 记忆库、技能库、渗透测试会话与决策思考链（含 System One 决策引擎）全部前后端能力，技能知识包（SKILL.md）能力移出平台（转由外部独立项目维护）。
- **MCP 门面工具 14 → 12**：`testnet_memory`（持久记忆）与 `testnet_blackboard`（会话与决策链）两个门面工具下线，MCP 资源 5 → 3（移除 `testnet://engagements`、`testnet://memory`），MCP 提示词模板全部移除。
- **HttpRecord.engagementId 转为历史字段**：`testnet_http_record` 表及其 `engagement_id` 列保留以兼容历史数据，但新写入记录该字段恒为空，关联中继/检索接口不再接受会话维度参数。
- **数据库五表删除（迁移 V1.0.28__drop_ai_tables）**：`testnet_engagement`、`testnet_decision_log`、`testnet_decision_call`、`testnet_ai_memory`、`testnet_skill` 五张表随迁移删除，并同步清理 `engagement:view/edit`、`decision-log:view`、`ai:memory:view/edit`、`skill:view/edit` 权限种子与角色绑定；报告模板（`testnet_report_template`）与目标凭据表保留。

### Added
- **AI 视图与搜索组件补测**：MemoryList/SkillList 组件测试新建（创建/编辑/删除与失败分支），SearchMain 分支覆盖大幅提升（格式化与筛选边界）。
- **通知规则前端接入新渠道**：通知规则表单支持 Telegram（BotToken+ChatId）/ 钉钉（Webhook+加签 Secret）/ 飞书（Webhook+签名 Secret）配置，渠道选项改为从 `/channels` 端点动态拉取（失败回退静态列表），按渠道动态渲染与校验配置字段。
- **商店升级体验闭环**：工具/工作流列表对可更新项提供「当前版本 → 目标版本」确认升级入口（打通安装 API 与缓存失效），商店抽屉新增远程版本详情（变更说明/依赖工具）展示。
- **FlowEditor 编辑体验**：新增撤销/重做（历史栈上限 50，Ctrl+Z / Ctrl+Shift+Z）、节点复制粘贴（自动重生成 ID 并保持连线）、全选/Esc 快捷键，核心逻辑抽为 `useUndoRedo` composable 并配套单测。
- **渗透报告 PDF 导出与模板自定义**：报告 HTML 模板可入库自定义（新增 `report_template` 表与默认模板兜底），新增 PDF 导出端点（OpenHTMLtoPDF 纯 Java 渲染，内嵌文泉驿微米黑解决中文矢量嵌入，跟随既有导出权限与审计）。
- **通知渠道扩展**：新增 Telegram Bot、钉钉自定义机器人（加签模式）、飞书自定义机器人三种通知渠道，跟随既有渠道抽象与配置存储；新增支持渠道列表查询端点。
- **MCP 工具面增强**：新增 `testnet_retry_task`（终态任务重试，尊重重试上限）、批量资产打标、重复资产检测合并（预览/显式确认双模式）三个工具，能力落位 asset/task 域服务。
- **多节点负载感知调度**：任务派发策略可配置（`round_robin`/`least_load`，默认保持既有行为），least_load 综合节点 CPU/内存余量选优；支持任务级手动指定目标节点，离线节点显式报错。
- **AI 代码评审流水线**：main/develop 的 PR 事件接入 `cnbcool/code-review`（基于 CodeBuddy CLI），评审结果自动评论到 PR（`fail_on_critical: false` 不阻塞合并；文档-only 改动不触发）。
- **客户端发布 Release 自动保障**：发布流水线新增「确保 Release 存在」阶段，目标 tag 无 CNB Release 时按 tag 自动创建，`cnbcool/attachments` 不再因 Release 缺失 404。
- **PIPELINE 输出解析器**：ToolSpec 新增 `PIPELINE` 解析器类型与 `stages` 有序级联模型，支持按序组合 `LINE`、`JSON`、`JSONL`、`CSV`、`XML`、`REGEX`、`TRANSFORM` 与 `FILTER` 多阶段解析，各阶段可独立声明定界符、正则提取、字段映射及过滤条件，满足复杂命令行工具复合输出的结构化提取。

### Changed
- **BusinessException i18n 延迟解析重构**：异常构造不再预翻译消息，改为在输出边界（全局异常处理器/控制器）按 locale 解析，根治单测与全量测试因 MessageSource 初始化顺序不同导致的顺序敏感 flaky；搜索引擎测试断言迁移至 `getMessageCode()`/`getArgs()`。
- **Workflow Spec 严格校验与废弃键拒绝**：`workflow-vnext.schema.json` 将 spec 层 `additionalProperties` 设为 `false`（解析期拒绝未知键）；`VNextDslParser` 对历史误用键 `spec.execution` 显式报错并提示迁移至 `spec.policy`，根治此前宽松解析静默丢弃整个策略块导致 `errorStrategy` 形同未配置的问题。
- **工作流错误策略双层校验防线**：在 Schema enum 解析期强制约束（限定 `STOP`/`CONTINUE`/`SKIP_NODE`/`RETRY_NODE`）的基础上，`VNextDslValidator` 补齐 `policy.errorStrategy` 的空值语义防线，防止编程式构造或反序列化降级时缺省策略逃逸。
- **文档站术语表下线归位**：下线中英文术语表页面（其内容偏向内部架构口径），相关概念（如 ExecutionSpec、意图租约、System One 决策等）已在 MCP、工作流与资产等面向用户的专题页面中就地展开解释，精简文档导航结构。

### Fixed
- **空资产参数全量执行漏洞修复**：`runForAsset`/批量运行端点在 `assetId` 与 `ids` 均缺失、且未提供有效 `query` 时不再回退全量查询（原先空串 query 会触发全表扫描并对全库该类型资产触发工作流/工具执行），改为显式 400 或空结果；两处控制器口径统一为「仅显式提供非空 query 才走查询路径」。
- **目标解析占位符同型缺陷修复**：`TargetResolverSupport` 的目标占位符正则与 `VNextDslValidator` 存在同一「非空匹配漏空输入」缺陷，`{{}}` 空占位符可绕过校验——同步修复并统一两处口径。
- **重跑/重试任务字段复制不全修复**：`AssetTaskServiceImpl` 的 rerun/retry 复制任务补齐 `toolName`/`targetValue`/`sessionId`/`triggerSource`/`dslTimeoutSeconds` 等字段，重试任务不再丢失触发上下文与超时配置。
- **输出解析器缓存竞态修复**：`JsonOutputParser`/`RegexOutputParser`/`ParserFieldMapper` 的共享缓存「检查→写入」原子化；`ClientToolRunController` 与 `PackageRegistryServiceImpl` 的重复校验/`log+throw` 块抽取公共方法。
- **高级查询悬挂操作符校验修复**：`QueryParser` 的 `&&`/`||` 分组改用保留空切片的分割，`port="80" && ` 之类的悬挂操作符不再被静默接受，统一进入空条件错误分支。
- **AI 触发任务 sessionId 同步修复**：AI 资产任务构建与批量分片时将触发会话 ID 写入任务实体（普通任务保持 null 不受影响），修复下游依赖 sessionId 的报表关联缺失。
- **资产图谱统计字段命名规范化**：`AssetGraphStats` 布尔字段更名 `sampled` 并保持 `@JsonProperty("isSampled")` 序列化键与 Builder 兼容方法，API JSON 结构不变。
- **演练打标空快照 NPE 修复**：`EngagementServiceImpl` 8 处打标路径的恒假三元死代码清理，快照序列化返回 null 时以空串兜底，不再因 `Map.of` 拒绝 null value 而中断打标。
- **任务式中继零超时修复**：HTTP 中继未指定超时或传 0/负数时回退默认 60s（新增 `resolveRelayTimeout` 统一口径），不再立即判超时；同步/任务式两条路径一致。
- **工具配置标量串崩溃修复**：`YamlConfigEntity` 解析配置为非 Map 标量/列表时降级为空 Map 并告警，不再抛 ClassCastException 中断同步链。
- **DSL 空占位符校验绕过修复**：`VNextDslValidator` 占位符正则改为允许空捕获后统一 trim 判空，`{{}}` 与 `{{ }}` 均报 EMPTY_EXPRESSION；带空格的合法占位符行为不变。
- **客户端 CLI 校验与 Mock 解析修复**：`validate` 对 `timeout <= 0` 不再重复追加两条相同错误（保留「缺失 required」与「非法值 must be > 0」的语义区分，非法值也不再误报超短警告）；`test --mock` 对既非 MockData 也非 TaskEnvelope 的普通 YAML（如 `foo: bar`）显式报「格式无法识别」，不再静默降级为合法 Mock 执行；升级代理下载的 origin 校验分支补充纵深防御注释（前置校验已保证，防御 `ResolveReference` 语义变化）。
- **会话过期回跳 403 死循环修复**：401 拦截器不再把 `/login`、`/403` 这类无业务内容的死胡同路径写入 `?redirect=`（实际停在 403 时回落为 `/`）；登录页消费 `redirect` 时二次过滤死胡同目标；路由守卫新增兜底——已认证且确有可用权限的用户若落在 `/403`，自动送回首个可用菜单，彻底消除「过期跳 403 → 重新登录 → 仍跳 403」闭环。
- **Go 探针授权等待无上限重试**：`registerWithLicenseWait` 新增 24 小时默认等待上限（`license_wait_timeout` 可配置、支持 `TESTNET_LICENSE_WAIT_TIMEOUT` 环境变量），超时返回 `ErrLicenseWaitTimeout`。
- **Go 探针命令输出管道永久挂起**：`runCommandWithTaskLog` 改用手动 `os.Pipe`，主进程退出后管道读协程 3 秒未获 EOF 即关读端解除阻塞，根治被扫描工具派生的孤儿守护子进程持有写端导致的任务永久卡死。
- **机器码校验 fail-open 修复**：`MachineIdGenerator` 在授权文件已绑定硬件锚点、但当前环境读不到任何锚点源（受限容器/裁剪镜像常见）时改为拒绝（fail-closed），堵「把授权文件拷贝到无锚点环境即可绕过硬件绑定」的绕过链；锚点实现改为可注入并新增确定性单测覆盖该分支。
- **硬件锚点伪值过滤**：`MachineIdGenerator` 不再把占位值（全零 machine-id、全 F UUID、`None`/`Unknown`/`To be filled by O.E.M.` 等）当作有效硬件锚点——克隆镜像共享伪值会使硬件绑定退化为“占位值比较”；生成端将伪值锚点持久化为空串，读取端将其等价视为锚点不可读。
- **存量锚点自愈与本机归属校验**：旧版本持久化的伪值锚点（含旧版 `BS:`/`PUUID:` 前缀格式，如 `BS:全零序列号`）在升级后原地重新锚定（环境可读真实锚点时）或重置为未绑定（不可读时），未绑定文件检测到真实锚点时升级绑定（绑定只增不减），避免升级后 fail-closed 拒绝所有请求导致整站不可用；两处自愈在改写前均无条件校验文件机器码与当前环境一致（同时兼容新旧两种机器码计算口径，目标机锚点是否可读均不豁免），防止把 A 机授权目录拷贝到 B 机借自愈放行。
- **文档站 EdgeOne 部署流水线修复**：恢复 main.push 的 `Docs-Deploy-EdgeOne` 流水线，构建镜像补装 git 修复 VitePress `lastUpdated` 的 `spawn git ENOENT`。
- **长轮询挂起请求并发超限竞态**：`TaskPollingManager.addRequest` 的「检查上限→移除最旧→加入」改为对 per-client 列表原子执行，堵高并发下瞬时堆积超过 `MAX_PENDING_REQUESTS_PER_CLIENT` 的窗口（并发测试在 CI 高负载下稳定复现）。
- **测试任务输出通道解析丢失与空记录修复**：`TestTaskService` 输出解析重构为通过 `TaskOutputChannel` 适配器执行，修复此前使用裸 `convertValue` 丢失 `items`、`regex` 与 `flatten` 参数，导致 JSON、JSONL、REGEX 及 FILE 输出通道解析出的 `parsedRecords` 恒为空的问题。

## [3.0.6] - 2026-10-13

### Added
- **资产变更历史全链路覆盖**：新增 `ImportChangeLogRecorder` 通用审计组件，8 个资产 Excel 导入监听器全面接入变更历史（记录变更前快照与导入更新语义）；任务解析、MCP 工具、联动建仓与演练打标等非 Controller 写入路径全量接入追踪，`sourceType` 明确区分 `TASK`、`AI`、`LINKAGE` 与 `ENGAGEMENT`；前端资产历史抽屉同步支持导入更新展示。

### Security
- **表达式引擎 RCE 防护**：Aviator 沙箱新增类执行白名单，阻断任意类加载与静态调用（`AviatorConfig`）。
- **MCP 工具调用鉴权**：`tools/call` 新增方法级 `mcp:execute` 权限校验，堵未授权调用链（`McpController`/`McpJsonRpcDispatcher`）。
- **授权（License）过期与激活加固**：拦截器每次请求实时校验 `expiresAt`，堵「进程不重启则过期后仍放行」；激活接口改为内存验签前置，失败不覆盖/删除现有有效授权文件，堵未授权 DoS。
- **配置文件上传路径穿越修复**：`originalFilename` 清洗为安全 basename，落盘与删除均校验规范化路径位于存储根目录内。
- **凭据敏感字段脱敏**：列表/详情/匹配接口对 `password`/`cookieString`/`authHeaders` 掩码下发并支持掩码回写还原库中原值；仅持 `engagement:view` 的查询必须显式限定 `projectId`。
- **HTML 报告存储型 XSS 修复**：渗透评估报告导出对全部插值（目标/总结/决策/HTTP 记录等）执行含引号的 HTML 转义。
- **客户端 SSRF 与资源泄漏加固**：文件下载改用 SSRF 安全 dialer 专用 client 且每次重定向逐跳校验；WebSocket 所有退出路径幂等关闭底层连接堵 FD 泄漏；`ValidateFilePath` 对不存在文件降级解析父目录软链；封禁 IPv6 未指定地址 `::/128`；`configs` 目录纳入卷挂载白名单并热重载后重建。
- **AI 出网范围治理补强**：JS 分析递归抓取的分包 URL 逐个过 strictScope 裁决；严格范围快照补载 IP 资产；异常回退路径的 URL host 提取先剥协议。
- **中继重定向凭据保护**：跟随重定向时跨主机或 https 降级即剥离 `Authorization`/`Cookie` 等敏感认证头。
- **测绘引擎凭据脱敏**：搜索引擎配置 `engineToken`/`engineHeaders` 掩码下发，编辑回传掩码/空值时回读库中原值。
- **超级管理员保护**：普通编辑接口禁止停用超管或移除其管理员角色（i18n 中英同步）。
- **AI 记忆并发写入修复**：按 (project, memoryKey) 粒度加锁且事务在锁内提交，消除 check-then-act 唯一键冲突。

### Fixed
- **workflow/task/dsl 解析链路**：DSL `dependsOn.nodes` 判空防 NPE；批量拆分信封 `assetId` 指向真实新建资产、母体归位 `parentAssetId`；CSV `fieldMap` 支持表头列名映射并兼容旧下标；pipeline 阶段迭代纳入异常处理防 CCE 逃逸；客户端确认启动后补发 `ASSIGNED→RUNNING` 事件；RELAY 任务跳过即时分发防重复发包；解析失败按重试预算回流 `PENDING` 而非直接落终态；`selectByRunIdForUpdate` 显式映射 jsonb `metadata` 列；可恢复 TIMEOUT 推迟到超时恢复流程防 STOP 误杀；RETRY 任务回填资产归属；依赖终态判断改按节点状态表查询修复空输出卡 RUNNING。
- **Go 客户端**：DNS 自定义 Dial 遵循传入 network 参数修复 TCP 降级失效；hostLimiter 清理协程加锁读取消除数据竞争；任务输出文件收集补 `/tmp` 前缀映射；心跳重注册成功后持久化新 nodeID；配置文件缓存命中先确认本地文件存在。
- **前端**：store 请求失败不再静默吞错返回空数组，改为记录后向上抛出并补齐各调用点异常保护；WebSocket 复用分支改为停用后重建修复半开假死；日志查看器过滤级别切换清空渲染缓存修复显示错位；批量操作空筛选需显式 `scopeAll` 防误伤全表；新手引导延迟启动前校验路由与锚点；`/system/profile` 路由取消 `public` 误配。
- **资产域**：主域名后缀按长度降序匹配修复 `com.cn` 被 `cn` 先命中错切；资产图谱 BFS 按（源,目标）解析边去重修复同 IP 多解析关系丢边；漏洞入库唯一键冲突回填改 `REQUIRES_NEW` 独立事务修复 PG aborted 事务 25P02；子域/Web 联动建仓锁覆盖事务提交消除并发重复插入；`ensurePort` 校验端口 1-65535；端口统计 `projectId` 为空不再拼接恒假 NULL 条件。
- **MCP 资源读取**：`readResource` 改调用现存门面工具（`testnet_project`/`testnet_workflow`/`testnet_blackboard`/`testnet_memory`），修复资源订阅全部报错。
- **测试套件**：修复 `ConfigFilePreviewTest` 既有 3 Errors（mock 动态配置存储根）与前端 `authGuard-order` 6 例超时（mock http 模块），纯测试修复零实现改动。


## [3.0.5] - 2026-09-30

### Added
- **Streamable HTTP 双传输协议支持**：服务端在 `POST /mcp/v1` 原生支持 Streamable HTTP 规范（含 `Mcp-Session-Id` 会话管理与 `DELETE /mcp/v1` 会话终止），与 Legacy SSE (`/mcp/v1/sse`) 并行运行。
- **目标凭据全协议支持**：凭据管理页面表单与列表渲染全面支持全部 6 类凭据（`PASSWORD`、`HEADERS`、`BEARER`、`TOKEN`、`API_KEY`、`BASIC_AUTH`），与后端注入引擎和 MCP 凭据闭环无缝对齐。
- **客户端在线自升级控制台支持**：节点列表新增升级状态徽标与升级摘要条（待升级 / 强制升级 / 升级失败），支持手动及批量下发升级指令；节点在空闲时自动下载、升级并原地重启。
- **客户端升级策略配置与形态感知**：新增 `sys.client.upgrade.mode`（`notify` / `manual` / `auto`）与 `sys.client.upgrade.min-version` 最低版本配置；节点注册与心跳自动上报 `docker` / `binary` 部署形态并自动豁免容器节点。
- **AI System One 决策引擎**：新增 `decision://` 协议工作流节点，异步线程池隔离执行、与客户端任务同构事件流驱动并具备僵尸运行恢复，决策合约在编译期强校验。
- **黑板意图租约原语**：`testnet_blackboard` 新增 `claim_intent`（1~86400 秒意图租约）、`release_intent`（释放租约）、`deprecate`（误报剪枝废弃留痕）与 `decide`（原子裁决）四个操作。
- **决策原语与研判状态体系**：决策记录支持 FACT（已证事实）/ INTENT（待验证意图）/ HINT（人工纠偏提示）三类原语标注；决策树视图补齐 VERIFIED / DEPRECATED 研判状态统一过滤展示。
- **流量审计闭环工具**：`testnet_http` 新增 `list_records`（多维度分页检索留痕）、`get_record`（单条完整详情与大 Body 分片）与 `export_har`（导出标准 HAR 1.2）三个操作。
- **中继自动登记资产**：`testnet_http(action="relay")` 新增 `autoRegisterAsset` 开关，首次中继新 host 时自动幂等登记主域名与 Web 站点资产。
- **增量对账游标扩展**：`changedSince` 游标（ISO8601）从 `testnet_vuln` 扩展至 `testnet_asset`、`testnet_task` 与流量留痕检索（`list_records`），便于长会话增量拉取。
- **资产图谱拓扑探索与交互能力**：新增边关系语义化 `relation` 字段、根检索端点 `GET /api/v1/asset/graph/search`、节点详情下钻与一跳邻居增量展开、图谱 PNG 导出与根至选中节点攻击路径高亮。
- **CI 部署胶水层一致性守护**：新增 `tests/deploy/check_deploy_glue.py` 自动化检测部署脚本变量、证书逻辑与安全基线。

### Changed
- **资产图谱重构为根定向子图探索**：图谱从"全项目采样大图"重构为以任一资产为根的 BFS 定向探索（`GET /api/v1/asset/graph?rootType=&rootId=&depth=`，深度 1~3，上限 300 节点）；`GET /api/v1/asset/graph/stats` 改为纯 COUNT 并行查询；`testnet_query_asset_graph` 落实 `rootType`/`rootId`/`depth` 参数并对齐文档。
- **MCP 接入面板全新重构**：前端看板重构为模块化 `McpAccess` 页面与 `mcp-access/` 架构组件，支持一键切换客户端（Claude Code / Cursor / OpenCode / 通用 JSON）并生成配置与接入命令。
- **AI 技能与记忆库视图重构**：全面引入 `SummaryStatsGrid` 统计网格卡片与全新卡片/列表双视图，强化筛选与检索体验。
- **子域名归属最长后缀匹配**：`SubDomainLinkageHandler` 优先按项目已录入的主域名做最长后缀匹配；前端表单同步新增「所属主域」选择字段。
- **公司资产换行拆分**：`TargetParser` 针对 `COMPANY` 资产类型优化为仅按换行切分，完全兼容包含逗号、空格的合法公司全称。
- **报文续读语义统一**：中继与 `view_body` 响应切片统一为真 UTF-8 字节切片，并新增 `nextOffset` / `recommendedLimit` / `hasMore` 续读字段。
- **客户端平滑升级防覆盖**：`install-client.sh update` 改为暂存解压、包完整性预检与原子二进制换装，严禁覆盖现有 `configs/config.yaml` 节点配置。
- **SSL 证书到期自愈与跨平台对齐**：部署脚本自签证书有效期设为 3650 天；`check_certs` 在证书缺失、指纹泄露或 30 天内临期时优先自动重签；跨平台密码重置 bcrypt 哈希严格同步。
- **文档与技能体系同步**：用户手册（中英）、MCP 概览及 SKILL 全部更新为根探索口径。

### Removed
- **独立资产图谱入口收敛**：移除独立「资产图谱」侧边栏菜单与页面，入口收敛为资产详情抽屉「关联图谱」页签与项目工作台图谱页签两处上下文入口。

### Fixed
- **修复客户端 verify 校验丢记录**：修复客户端 `verify` 校验 nmap XML 时丢记录与丢失 product/version 的问题。
- **修复前端 authGuard 路由死锁**：修复前端 authGuard 分支次序导致 public 路由不可达与登录页被堵死的问题。
- **修复自签名 HTTPS 下客户端升级失败**：修复自签名 HTTPS 部署下客户端在线自升级因升级请求未继承 TLS 策略而永久失败的问题。
- **修复客户端长轮询超时抖动**：修复客户端长轮询抢在服务端响应前超时导致任务拉取抖动的问题。
- **修复报文续读与升级字段重复赋值**：修复多字节字符处报文切片续读漂移与心跳升级状态重复赋值的问题。
- **修复表格横向滚动与时间格式化**：修复资源表格横向溢出问题，滚动宽度改为基于真实列宽合计，并添加滚动右缘渐隐提示；时间列统一使用 `formatDateTime` 格式化。
- **修复 FlowEditor 模板版本硬编码与 Schema 校验**：修复 FlowEditor 默认新建模板版本硬编码问题，动态解析工具库最新版本；升级实时 DSL 校验至 Ajv 2020-12 元模式。
- **修复 HTTP 中继 30s 静默超时**：修复 HTTP 中继在 JDK HttpClient 下由于 HTTP/2 明文升级协商导致的 30s 静默超时问题，统一固定为 HTTP/1.1。
- **修复资产图谱高危端口统计**：修复 `GET /api/v1/asset/graph/stats` 在 statsOnly 模式下高危端口统计恒为 0 的问题。

### Security
- **自助修改密码与接口闭环**：个人中心改密采用专用 `POST /api/v1/system/user/changePwd` 接口，强制校验当前密码并以 BCrypt 校验与更新哈希；新密码经 JSON Body 传输，杜绝代理日志泄露明文；封死非管理员直接调用重置口令端点的越权风险。
- **登录防爆破限流**：新增 `LoginAttemptLimiter`，按 `用户名 + 客户端真实 IP`（解析 `X-Forwarded-For`）统计连续登录失败次数，连续 5 次失败自动锁定 15 分钟（Redis TTL 计数自动清理），登录成功即刻重置计数。
- **JWT 登出主动吊销**：新增 `TokenBlacklist`，用户登出后将 Token 的 MD5 写入 Redis 黑名单，认证过滤器拦截已吊销令牌，防凭据窃取复用。
- **权限树祖先继承与路由兜底**：角色管理中勾选上级菜单组自动沿祖先链放行（`hasMenuPermission`）叶子路由；无仪表盘权限的受限用户登录后自动重定向至首个可用业务菜单，消除 403 路由死胡同。
- **项目严格范围守卫**：项目新增 `strictScope` 开关，开启后 HTTP 中继 / 批量探活 / 响应差分的目标 host 必须属于项目已登记资产，越界发包直接拒绝并返回 `SCOPE_DENIED` 错误码。
- **批量操作全表保护锁**：批量删除、更新状态及标签增加 `scopeAll` 显式 opt-in 保护，未携带过滤条件的操作必须显式传入 `scopeAll: true`，防止空请求误伤全表。
- **客户端默认弱密钥阻断**：客户端启动校验默认 secret，使用开发默认值时强制拒绝启动，必须显式传递 `--allow-insecure-dev` 方可放行。
- **客户端在线升级全链路安全保障**：服务端同源代理优先、外部 Release 兜底双镜像下载；强制 SHA-256 完整性校验（校验值不可用即跳过，fail-closed）；新二进制冒烟自检通过后原子替换并原地重启；启动失败自动回滚旧版本。

---

## [3.0.4] - 2026-09-17

### Added
- **目标凭据管理中台**：全面支持 COOKIE、TOKEN、BEARER、API_KEY、BASIC_AUTH、HEADER_MAP 六种凭据类型管理；新增「AI 智能体 → 目标凭据」前端管理页面，提供完整 CRUD、状态控制与国际化多语言支持。
- **分布式探针内网 HTTP 中继探测**：`HttpRelayService` 引入 `RelayTaskBridge`，支持指定出口探针节点代理中继探测内网隔离网段；支持单步重定向自动留痕、全生命周期 HTTP 审计记录保存与标准 HAR 1.2 导出。
- **MCP 标准长任务通知协议**：引入 `notifications/progress` 实时进度条、`notifications/message` 日志流与 `notifications/tools/list_changed` 工具热重载广播。
- **任务执行与状态机优化**：支持控制台日志按 offset/limit 增量拉取及 JSON 结构化流式传输；支持在任务排队或执行阶段主动中断取消，防止无效算力浪费。

### Changed
- **MCP 门面工具架构统一（14 Core Facade Tools）**：`tools/list` 由 57 个原子工具统一收敛为 14 个核心门面工具（`testnet_asset`、`testnet_project`、`testnet_blackboard`、`testnet_memory`、`testnet_search_tools`、`testnet_workflow`、`testnet_task`、`testnet_get_system_status`、`testnet_http`、`testnet_web_recon`、`testnet_access_control`、`testnet_vuln`、`testnet_cyberspace`、`testnet_query_asset_graph`），每个门面工具通过 `action` 参数覆盖一个完整业务域，显著降低 Agent 工具选择噪音与上下文占用；历史 57 个原子工具名称保持向后完全兼容。
- **帮助文档体系同步**：`mcp/tools.md` 重构为「14 门面工具详解 + 57 原子工具兼容映射附录」结构，全站产品简介、MCP 概述、客户端集成指南等文档及中英双语版本口径全面同步。

### Security
- **目标凭据敏感数据脱敏与注入防护**：凭据敏感字段自动脱敏；支持旧鉴权头动态剥离与新身份凭据覆盖注入，防止脏凭据混用与未授权越权。

---

## [3.0.3] - 2026-08-25

### Added
- **MCP 工具链扩展至 29 个**：新增项目容器创建 (`testnet_create_project`)、任务实时日志流 (`testnet_get_task_logs`)、网页 DOM 提取 (`testnet_browser_fetch`)、隐藏参数挖掘 (`testnet_param_miner`)、HTTP 响应差异比对 (`testnet_diff_response`) 及历史报文分片读取 (`testnet_http_view_body`)。
- **任务全生命周期状态筛选**：任务列表筛选新增支持「等待中」、「已分配」、「解析中」、「已跳过」等完整状态，便于精准追踪任务生命周期。
- **关键资产信息一键复制**：域名、IP、URL、Cookie、Header 等关键信息全面支持鼠标悬停一键复制，大幅提升资产整理与研判效率。

### Changed
- **数据表格序号连续累加**：优化所有资产和任务列表的序号显示，翻页后序号跨页连续累加，浏览海量资产更清晰直观。
- **界面语言与文案规范**：全面优化界面文案，消除中英混杂，提供纯净一致的语言本地化体验。
- **Web 资产卡片网格排版重构**：重构 Web 资产卡片网格排版，自适应不同屏幕分辨率，卡片展示更整齐美观。
- **任务终端日志查看器升级**：优化任务执行日志查看器，支持 ANSI 彩色高亮实时流式展示、高度自适应与平滑滚动。
- **扫描节点池管理界面精简**：简化扫描节点卡片与配置面板，去除冗余信息，节点健康状态一目了然。
- **移动端浏览体验提升**：优化移动端访问体验，支持流畅横向滚动查看完整表格数据，多端体验保持一致。
- **长日志与大任务收集加固**：优化容器化任务执行引擎，解决超长单行扫描日志截断问题，大幅提升任务输出与生成结果文件的收集上限。
- **分页排序机制确定性提升**：优化全平台资产与任务列表的排序机制，彻底消除分页浏览时相同权重数据在页面间跳动的问题。
- **SSE 流式长连接与反代缓冲优化**：MCP SSE 握手自动下发 `X-Accel-Buffering: no`，解决 Nginx/CDN 缓冲导致事件延迟问题。
- **工作流分布式锁解耦**：解耦 Redisson 分布式锁与底层数据库事务，彻底消除大批量任务并发时连接池饿死死锁。
- **大响应报文传输与渲染保护**：优化渗透测试 HTTP 流量审计中继，支持大报文正则过滤、行截断及分片拉取，保障高并发下的全链路传输稳定。

### Fixed
- **修复高级搜索字段别名映射**：修复实体高级搜索中的字段别名映射与筛选逻辑，提升资产多条件检索的准确性。
- **修复 MCP 工具资产录入表单死锁**：全面优化 MCP 工具参数别名映射，针对漏洞资产严格区分生命周期状态 `status` (`ACTIVE`/`INACTIVE`) 与修复状态 `fixStatus`，自动规整非法参数，杜绝表单校验死锁。

### Security
- **跨项目批量操作安全隔离**：工作流与工具批量触发时增加严格的项目归属校验，防止非当前项目下的资产被误触发。

---

## [3.0.2] - 2026-08-04

### Fixed
- **修复扫描探针外网连接隔离**：修复 Docker 部署模式下客户端探针无法访问公网（如查询外部测绘接口）的网络隔离问题，保障 HTTP/DNS/TCP 原生工具正常运行。
- **修复一键升级配置模板同步**：修复执行 `./testnet.sh update` 时部分配置文件未按最新版本同步的问题。

---

## [3.0.1] - 2026-08-04

### Added
- **版本管理与更新检测**：系统设置与授权管理页面新增产品版本检测能力，可实时感知新版本发布并引导升级。
- **授权到期智能预警**：新增授权状态感知与到期倒计时，支持提前 30 天主动预警，避免业务中断。

### Changed
- **授权管理页面重构**：整合授权信息、机器码与版本状态展示，并将系统激活入口统一收敛至登录引导，流程更直观。

### Fixed
- **修复批量操作信息显示异常**：修复在批量触发工作流与工具时个别场景下的信息显示异常。

---

## [3.0.0] - 2025-07-01

::: danger 重大升级提示
本版本包含破坏性变更，请务必先完整备份数据后再升级。数据库已从 MySQL 迁移至 **PostgreSQL 16**，**不支持从 v2.x 直接升级**，请全新安装后通过 Excel 导出/导入迁移资产数据。
:::

### Added
- **MCP 协议集成**：支持 Model Context Protocol，Claude Code、Cursor 等 AI Agent 可直接调用 TestNet 执行资产查询、工作流触发等 8 种操作（`testnet_query_assets`、`testnet_run_workflow` 等）。
- **vNext DSL 引擎全面切换**：工具与工作流 DSL 规范（`kind: Tool/Workflow`），DAG 结构采用 `dependsOn` + `inputs.*.from` 表达控制流与数据流，内置 JSON Schema 实时校验。
- **资产关联图谱**：新增跨资产类型关联拓扑图（ECharts force-directed 可视化），在图谱视角下一览资产关联关系，端点 `GET /api/v1/asset/graph`。
- **工具商店（Registry）**：支持从远程 DSL 仓库一键安装、更新工具与工作流，内置 23 个安全工具 + 8 个预置工作流。
- **熔断与限流保护**：工作流与任务执行支持自动熔断与指数退避重试，系统告警实时推送。
- **配置文件远端同步**：扫描节点支持从服务端拉取配置文件并自动同步。

### Changed
- **数据库全面迁移至 PostgreSQL 16**：主数据库全面迁移至 PostgreSQL 16，数据处理性能与并发稳定性显著提升。`docker-compose.yml` 中数据库容器更名为 `testnet-db`，卷名为 `testnet-db-data`；备份命令变更为 `pg_dump`，恢复命令变更为 `pg_restore`。
- **后端 API 端口调整为 8081**：后端服务端口由 `:8080` 调整为 `:8081`（分布式客户端连接时需相应修改配置 `TESTNET_SERVER_URL`）。
- **通信架构重构为 HTTP 长轮询**：扫描探针升级为更可靠的长轮询任务接收模式，大幅改善复杂网络下的任务丢失与断连问题。
- **客户端环境变量更名**：客户端环境变量 `TESTNET_SERVER` 已更名为 `TESTNET_SERVER_URL`。
- **前端架构全面重构**：页面加载速度大幅提升，全新交互设计，且支持在 Web 界面上对 DSL 规则进行代码高亮在线编辑与格式校验。

### Removed
- **移除 v2.x 历史组件与依赖**：v2.x 版本的 AI 应用、AI 模型、AI 知识库、AI 流程编排、Ollama/DeepSeek 集成、gRPC、Elasticsearch 等功能在本次架构重构中全面移除。
- **移除 MySQL 支持**：不再支持 MySQL 5.7/8.0 作为底层存储。

### Fixed
- **修复工作流循环依赖无限等待**：修复工作流 DAG 在循环依赖场景下无限等待的问题。
- **修复多节点任务状态竞争**：修复多节点并发执行时任务状态竞争条件。
- **修复 Web 资产导入 URL 去重**：修复 Web 资产批量导入时 URL 去重逻辑错误。
- **修复 Cron 定时跨时区误触发**：修复工作流定时触发（Cron）在时区偏移场景下误触发的问题。

---

## [2.2.0] - 2025-04-21

### Added
- **AI 应用管理**：新增普通应用、高级流程应用配置。
- **AI 模型管理**：统一管理对接的各家大模型 API 接口。
- **AI 知识库**：支持上传本地资产背景与知识条目，建立本地知识图谱。
- **AI 流程编排**：支持基于图形化拖拽的 AI Agent 任务编排。
- **AI 向量库**：提供向量数据库本地化存储与检索接口，方便智能 Agent 进行资产语义搜索。

### Fixed
- **修复大文件批量导入内存泄露**：修复了大文件批量导入资产时偶尔内存泄露的问题。
- **修复 Web 资产导入 API 报错**：修复了 Web 资产未自动导入到 API，以及 API 资产录入报错的问题。
- **修复 Web 资产导入去重失效**：修复了 Web 资产导入时没有正常去重的问题。
- **修复 Httpx 扫描并发解析错位**：修复了 Httpx 扫描的 Web 资产在并发下解析错位的问题。
- **修复 Httpx 扫描结果缺失**：修复了 Httpx 扫描没有返回状态码和包大小的问题。
- **修复特定 Linux 内核崩溃**：修复了部分特定 Linux 内核不兼容导致扫描节点崩溃报错的问题。

---

## [2.1.0] - 2025-04-11

::: warning 重新部署提示
本次更新对分布式通信机制进行了重构，已部署的分布式扫描节点（Client）需要拉取最新代码重新编译部署。
:::

### Added
- **多端口输入**：端口列表支持一次录入/导入多个端口（以逗号分隔）。
- **多项目上下文**：新增顶部导航栏项目切换器，支持快速过滤和切换项目上下文。
- **日志搜索强化**：任务日志实时监控查看器新增关键词全局过滤与高亮。
- **Web 资产路径支持**：Web 资产 URL 支持非根路径识别。
- **数据确权与权限控制**：资产新增分配归属人与部门，支持数据权限控制。

### Changed
- **分布式通信机制重构**：优化分布式扫描探针与服务端的数据同步机制。
- **页面跳转逻辑优化**：对资产点击跳转逻辑进行优化，防止误触导致离开当前编辑页面。
- **海量资产导入导出提速**：优化了百万级资产 Excel 导入导出速度，内存消耗减少 40%。

### Fixed
- **修复子域名顶级域提取规则**：修复了子域名导入时自动提取顶级主域名规则错误的问题。
- **修复节点自定义工具重载失败**：修复了节点自定义工具加载失败后不重新加载的问题。
- **修复资产列表批量删除失效**：修复了资产列表页「批量删除」特定条件下不生效的问题。
- **修复任务结果入库报错**：修复了扫描任务完成上报结果时导入到资产中台报错的问题。

---

## [2.0.0] - 2025-02-07

::: danger 全新安装提示
本版本移除了外部 Elasticsearch 依赖，重构了数据库模型，升级前请务必先将资产数据导出备份，并进行全新数据库初始化。
:::

### Added
- **AI 助手升级**：官方集成 DeepSeek API 以及 Ollama 本地私有部署（如 DeepSeek-R1 蒸馏模型）。
- **空间引擎增强**：支持 0.zone（零零信安）网络空间搜索引擎数据拉取与导入。
- **资产中台优化**：端口服务支持主动标记为 OPEN 或 CLOSED 状态。
- **结果上报指数退避重试**：当扫描节点由于网络波动无法上报结果时，支持本地队列暂存与自动指数退避重传。
- **API 资产联合唯一索引**：新增 API URL 与 Methods 联合唯一索引，自动过滤重复数据。

### Changed
- **底层通信性能升级**：优化服务端与分布式客户端的同步性能。
- **资产搜索性能提升**：高级查询与列表搜索响应速度提升 50%。
- **探针高可用改善**：解决因 Docker 容器执行异常导致 Go client 挂起或不在线的问题。

### Removed
- **移除 Elasticsearch 组件**：优化原生 SQL 查询，去除 ES 组件依赖，整体系统内存占用降低 30% 以上。

### Fixed
- **修复空间测绘项目选择对话框错位**：修复了空间测绘引擎结果导入时项目选择对话框错位的问题。
- **修复 Web 资产技术栈 JSON 显示**：修复了 Web 资产导出时个别技术栈 JSON 显示异常的问题。
- **修复高级查询时间戳解析**：修复了高级查询中关于资产时间筛选的时间戳解析逻辑错误。
- **修复任务列表分页跳转失效**：修复了任务列表中分页数量跳转失效的问题。

### Security
- **容器随机初始密码**：管理员初始密码调整为容器启动时随机生成（可查看日志 `docker logs testnet-server | grep '随机密码：'`），避免默认凭据风险。

---

## [1.9.0] - 2024-12-05

### Added
- **内置 URLFinder 路径扫描工具**：支持抓取 Web 前端页面 JS 提取 API。
- **内置 wih 敏感信息扫描工具**：扫描 Web 响应和源码中的敏感凭据与邮箱。
- **镜像预置工具链**：扫描节点镜像默认集成了 Naabu、Subfinder、Nuclei 等 10 多个安全工具，免除首次运行安装的等待时间。
- **自定义超时配置**：支持在工具全局配置与节点配置中自定义 `timeout` 参数（单位：分钟），默认脚本超时为 2 小时。

### Changed
- **节点工具持久化优化**：优化了节点容器重启后临时安装的外部工具丢失的问题。
- **失败任务排查体验优化**：任务执行失败时在任务详情中展示具体的标准错误（stderr）提示，降低排查难度。

---

## [1.8.0] - 2024-10-11

### Added
- **资产黑名单过滤**：支持配置基于正则表达式的黑名单过滤规则，自动拦截不需要关注的内网或特定资产。
- **端口扫描防拉黑**：Naabu 和 Nmap 扫描节点新增防火墙（WAF/IDS）识别防拉黑过滤器。
- **多渠道通知推送**：系统通知新增企业微信、钉钉和飞书的群机器人 Webhook 推送支持。

### Fixed
- **修复长连接并发中断**：修复了并发执行任务导致部分客户端节点长连接被服务端断开的问题。
- **修复离线环境工具自动安装**：修复了工具自动安装在离线/无公网环境未生效报错的问题。

[Unreleased]: https://cnb.cool/testnet0/testnet-public/-/compare/v3.2.1...main
[3.2.1]: https://cnb.cool/testnet0/testnet-public/-/compare/v3.2.0...v3.2.1
[3.2.0]: https://cnb.cool/testnet0/testnet-public/-/compare/v3.1.0...v3.2.0
[3.1.0]: https://cnb.cool/testnet0/testnet-public/-/compare/v3.0.6...v3.1.0
[3.0.6]: https://cnb.cool/testnet0/testnet-public/-/compare/v3.0.5...v3.0.6
[3.0.5]: https://cnb.cool/testnet0/testnet-public/-/compare/v3.0.4...v3.0.5
[3.0.4]: https://cnb.cool/testnet0/testnet-public/-/releases/tag/v3.0.4
[3.0.3]: https://cnb.cool/testnet0/testnet-public/-/releases/tag/v3.0.3
[3.0.2]: https://cnb.cool/testnet0/testnet-public/-/releases/tag/v3.0.2
[3.0.1]: https://cnb.cool/testnet0/testnet-public/-/releases/tag/v3.0.1
[3.0.0]: https://cnb.cool/testnet0/testnet-public/-/releases/tag/v3.0.0
[2.2.0]: https://cnb.cool/testnet0/testnet-public/-/releases/tag/v2.2.0
[2.1.0]: https://cnb.cool/testnet0/testnet-public/-/releases/tag/v2.1.0
[2.0.0]: https://cnb.cool/testnet0/testnet-public/-/releases/tag/v2.0.0
[1.9.0]: https://cnb.cool/testnet0/testnet-public/-/releases/tag/v1.9.0
[1.8.0]: https://cnb.cool/testnet0/testnet-public/-/releases/tag/v1.8.0
