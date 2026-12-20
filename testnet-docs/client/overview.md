---
title: 节点管理
description: 控制台扫描节点状态查询、维护与离线清理
---

# 节点管理

扫描节点负责执行扫描任务。本页介绍如何在控制台对节点进行日常运维与状态监控。

> [!TIP] 探针的部署与集群水平扩展
> 如果您想在新机器上部署探针、运行多个节点，或查询不同类型节点的硬件配置建议，请参阅部署指南：**[分布式部署](/deploy/overview#分布式节点部署)**。

---

## 节点概览与实时心跳

![扫描节点管理列表](/screenshots/client-list.png)

在左侧导航栏进入「**扫描节点**」，系统将呈现全局所有已注册探针的运行卡片与统计报表：

| 字段栏目 | 作用解释 | 状态示例 |
| :--- | :--- | :--- |
| **节点名称** | 客户端通过 `TESTNET_NODE_NAME` 环境变量设定的业务别名 | `node-beijing-01` |
| **节点 ID** | 节点注册后自动生成的唯一标识（雪花数字串） | `1932123456789012345` |
| **工作状态** | 实时反映节点是否能正常接收任务 | 🟢 在线 / 🔴 离线 |
| **最后心跳** | 上一次心跳的时间 | `12 秒前` |
| **并发任务数** | 当前正在执行的任务数 | `3 / 5` |
| **系统信息** | 节点的操作系统、内核与内存信息 | `Linux x86_64 / 16GB` |
| **升级状态** | 节点相对服务端最新版本的升级状态徽标 | `已下发` / `升级失败` |

---

## 节点状态说明

| 状态 | 图标 | 说明 |
|------|------|------|
| **在线** | 🟢 | 节点正常运行，可接收任务 |
| **离线** | 🔴 | 节点超过约 3 分钟（180 秒）未上报心跳，自动判定离线 |

---

## 节点管理操作

### 查看节点详情

点击节点卡片上的「**详情**」按钮可查看：
- 系统配置（CPU 核心数与使用率、内存、磁盘、运行时长）
- 网络信息（IP、MAC 地址、操作系统与架构）
- 工具白名单（受限工具列表或「全部工具（未限制）」）

### 配置节点

点击「**配置**」打开「节点高级配置」弹窗，可设置：
- **工具运行白名单限制**：限制该节点仅拉取和执行指定工具（见下节）
- **客户端 YAML 配置**：下发节点本地 `config.yaml`（执行器开关、并发数等）

### 删除节点

离线节点可删除（不影响已执行的任务记录）：

1. 确保节点已停止（状态为离线）
2. 点击「**删除**」按钮
3. 确认删除

::: tip
删除后如需重新使用该节点，客户端重新启动时会自动重新注册为新节点。
:::

---

## 节点工具白名单

默认情况下，任意在线节点可以拉取并执行平台内的全部安全工具。通过「**工具白名单**」可以限制某个节点只运行指定的工具，实现节点分工与算力隔离。

### 查看白名单状态

节点卡片与「**详情**」弹窗中均展示当前节点的白名单状态：

| 标签 | 含义 |
| :--- | :--- |
| `N 个工具` | 该节点已被限制，仅允许运行白名单内的 N 个工具 |
| `全部工具` | 未限制，该节点可执行平台内所有已启用工具 |

### 配置白名单

1. 在节点卡片上点击「**配置**」，打开「节点高级配置」弹窗
2. 在顶部「**工具运行白名单限制**」区域的多选框中选择允许运行的工具
3. 点击「**保存配置**」即时生效

选择器会按工具的运行时类型自动分组，便于快速定位：

| 分组 | 包含的工具类型 |
| :--- | :--- |
| **Docker 工具** | 容器化执行的扫描工具（如 Subfinder、Nuclei、Nmap） |
| **HTTP 工具** | 原生 HTTP 请求探测类工具 |
| **DNS 工具** | DNS 解析查询类工具 |
| **TCP 工具** | TCP 端口探测类工具 |
| **Shell 工具** | 本地进程/命令行执行类工具 |
| **其他工具** | 未声明运行时类型的工具 |

::: tip
- 多选框**留空表示不限制**，该节点可执行所有安全工具
- 选择器支持关键字搜索过滤，组内工具按名称排序
- 白名单保存后，节点后续只拉取白名单内工具的任务；已派发的存量任务不受影响
:::

### 典型场景

- **节点分工**：让出口带宽好的节点只跑容器化漏扫（Docker 工具），内网节点只跑 HTTP/TCP 探测
- **资源保护**：低配设备限制为 DNS/TCP 等轻量工具，避免容器任务拖垮主机
- **合规收敛**：指定节点仅执行经过审批的工具集合

---

## 节点在线自升级

二进制方式部署的扫描节点支持**控制台一键在线升级**，无需逐台登录服务器手动替换文件。页面顶部的升级摘要条实时汇总全局升级态势：

| 摘要指标 | 含义 |
| :--- | :--- |
| **待升级** | 版本低于服务端最新发布版本的节点数 |
| **强制升级** | 低于「最低要求版本」被强制升级的节点数（强制期间节点暂停接收新任务） |
| **升级失败** | 自更新失败（下载校验/冒烟自检不通过等）的节点数 |

### 下发升级

1. 在节点列表勾选一个或多个**二进制节点**，点击「**下发升级**」按钮
2. 在确认抽屉中核对目标版本并确认
3. 节点在**空闲时**（无正在执行的任务）自动下载升级包并原地重启，升级期间不中断排队中的任务

::: warning Docker 容器节点不支持在线自更新
容器内替换二进制会随容器重建而失效，因此系统自动探测节点部署形态（`docker` / `binary`）。勾选中包含 Docker 容器节点时会自动跳过并提示；容器节点的升级请随服务端镜像统一升级（见[升级维护](/deploy/upgrade#_4-扫描节点升级)）。
:::

### 升级策略配置

在「系统管理 → 系统配置」中可调整两个全局升级策略（`CLIENT_UPGRADE` 配置组）：

| 配置键 | 默认值 | 说明 |
|--------|--------|------|
| `sys.client.upgrade.mode` | `notify` | 升级策略：`notify` 仅在节点卡片提醒 / `manual` 管理员下发指令后才升级 / `auto` 发现新版本自动升级 |
| `sys.client.upgrade.min-version` | 空 | 最低要求版本（如 `v3.0.5`）。低于该版本的节点强制升级并**拒绝接收新任务**，留空表示不启用 |

### 升级安全机制

自更新全链路内建多重防护，无需人工盯守：

- **防回退**：目标版本不高于当前版本时自动跳过
- **完整性校验**：所有下载源强制 SHA-256 校验，校验值不可用时本轮升级直接跳过（fail-closed），不做无校验下载
- **冒烟自检**：新二进制启动自检通过后才原子替换并原地重启
- **崩溃回滚**：新版本启动失败自动回滚旧二进制，失败原因上报服务端并在节点卡片展示（`升级失败` 徽标）

::: tip 关闭自更新
节点侧总开关为本地 `config.yaml` 中的 `upgrade.enabled`（默认 `true`）。设为 `false` 后节点仍上报版本并接收升级提醒，但不执行下载/替换/重启。
:::

---

## 节点执行能力

| 执行方式 | 所需条件 | 说明 |
|---------|---------|------|
| **Docker** | 挂载 Docker Socket | 执行容器化工具（如 Subfinder、Nuclei） |
| **Shell** | 安装对应二进制 | 执行本地命令行工具（SHELL/CMD 类型） |
| **HTTP** | 网络可达 | 发送 HTTP 请求 |
| **DNS** | 网络可达 | DNS 查询解析 |
| **TCP** | 网络可达 | TCP 端口探测 |

---

## 常见问题排查

### 节点注册后显示离线

- 检查网络连通性（节点能否访问服务端 **3100** 端口（Nginx 统一入口）；`8081` 为后端直连端口，仅在自行暴露该端口时可用）
- 确认 `TESTNET_CLIENT_SECRET` 配置正确
- 查看日志：`docker logs testnet-client`

### 任务一直停留在 PENDING

- 检查是否有**在线**节点
- 查看服务端日志确认任务分发是否正常

### Docker 工具执行失败

> 更多深度排查（镜像 ulimit、DNS、SELinux 等）见 [故障排查手册](/guide/troubleshooting) 与 [FAQ](/guide/faq)。

```bash
# 验证 Docker Socket 是否可访问
docker exec testnet-client docker ps
```

---

## 客户端环境变量参考

客户端节点支持通过 `TESTNET_` 前缀的环境变量覆盖 `config.yaml` 配置：

| 环境变量 | 类型 | 说明 |
|---------|------|------|
| `TESTNET_SERVER_URL` | string | 服务端地址（如 `http://host:8081` 或 `https://host:3100`） |
| `TESTNET_SERVER_TLS_ENABLED` | bool | 是否启用 TLS（`true`/`1`） |
| `TESTNET_SERVER_TLS_INSECURE_SKIP_VERIFY` | bool | 是否跳过 TLS 证书校验（自签名证书时设为 `true`） |
| `TESTNET_CLIENT_SECRET` | string | 节点连接密码（从服务端 `.env` 中获取） |
| `TESTNET_NODE_NAME` | string | 节点名称 |
| `TESTNET_DATA_DIR` | string | 节点数据目录（部署脚本与 docker-compose 使用，优先级高于 `cache_dir` 推导） |
| `TESTNET_LOG_LEVEL` | string | 日志级别（`debug`/`info`/`warn`/`error`） |
| `TESTNET_MAX_CONCURRENT` | int | 最大并发任务数（默认 3） |
| `TESTNET_POLL_TIMEOUT` | duration | 长轮询超时时间（默认 `30s`） |
| `TESTNET_POLL_INTERVAL` | duration | 长轮询间隔（默认 `5s`） |
| `TESTNET_HEARTBEAT_INTERVAL` | duration | 心跳上报间隔（默认 `30s`） |
| `TESTNET_DOCKER_ENABLED` | bool | 是否启用 Docker 执行器（`true`/`1`） |
| `TESTNET_SERVER_TIMEOUT` | duration | 服务端请求超时（如 `30s`） |
| `TESTNET_WORK_DIR` | string | 任务工作目录 |
| `TESTNET_CACHE_DIR` | string | 缓存目录 |
| `TESTNET_ALLOW_PRIVILEGED` | bool | 是否允许容器特权执行（默认 `true`，生产环境建议设为 `false`） |
| `TESTNET_ALLOW_SSRF` | bool | 是否允许 SSRF 探测内网（默认 `true`，生产环境建议设为 `false`） |
| `TESTNET_ALLOWED_VOLUME_PATHS` | string | 允许挂载的目录列表（逗号分隔，整体覆盖内置默认清单，如 `/tmp/,/opt/testnet/`） |
| `TESTNET_HTTP_RATE_LIMIT_ENABLED` | bool | 是否启用同主机 HTTP 限速（默认 `false`） |
| `TESTNET_HTTP_HOST_MIN_INTERVAL` | duration | 同主机请求最小间隔（默认 `10s`，限速开启时生效） |

> [!WARNING]
> `TESTNET_ALLOW_PRIVILEGED` 和 `TESTNET_ALLOW_SSRF` 出厂默认均为 `true`（放行）。面向不可信目标或部署在办公网/生产网的节点务必显式设为 `false`。详见 [探针沙箱与安全机制](/client/security)。

---

## config.yaml 完整配置参考

节点本地 `config.yaml` 的全部配置段与默认值如下（未列出的字段保持内置默认）。该文件也是**服务端远程下发**的载体：在节点「配置」弹窗中推送的 YAML 会保存到节点本地。

**生效时机**：`server.timeout`、`node.name` 在服务端同步后**立即生效**；`server.url`、`server.secret`、`task.*`、`docker.*`、`logging.*`、`node.heartbeat_interval`、`node.offline_timeout`、`http.*`、`dns.*`、`tcp.*` 保存后需**重启节点进程**生效。

```yaml
server:
  url: "http://127.0.0.1:8081"          # 服务端地址（Docker 部署走 https://IP:3100）
  secret: "<连接密码>"                   # 与服务端 TESTNET_CLIENT_SECRET 一致
  timeout: 30s                          # 服务端请求超时（内置默认 60s）
  max_idle_conns: 100                   # HTTP 连接池（进阶项，一般无需调整）
  max_idle_conns_per_host: 10
  idle_conn_timeout: 90s
  tls:
    enabled: false                      # HTTPS 服务端设为 true
    insecure_skip_verify: false         # 自签名证书设为 true

node:
  name: ""                              # 节点名称（留空时使用主机名）
  version: "v3.0.5"                     # 仅展示用途；正式版本号以构建期注入为准
  heartbeat_interval: 30s               # 心跳上报间隔
  offline_timeout: 10s                  # 心跳超时判定窗口（服务端按 180s 判离线）

task:
  max_concurrent: 3                     # 最大并发任务数
  poll_timeout: 30s                     # 长轮询单次挂起时长
  poll_interval: 5s                     # 空闲轮询间隔
  work_dir: /tmp/testnet                # 任务工作目录
  cache_dir: ~/.testnet/cache           # 工具/产物缓存目录（无 HOME 时为 /tmp/testnet/cache）
  default_command_timeout: 3600s        # Shell/CMD 执行器在 DSL 未设超时时的兜底上限
  retry:                                # 任务级重试（指数退避）
    max_attempts: 3
    initial_delay: 1s
    max_delay: 30s
    multiplier: 2.0

docker:
  enabled: true                         # Docker 执行器开关
  socket: /var/run/docker.sock          # Docker Socket 路径
  pull_timeout: 15m                     # 镜像拉取超时
  run_timeout: 72h                      # 容器运行安全上限（DSL 指定 timeout 时以 DSL 为准）
  remove_on_exit: true                  # 容器退出后自动清理
  registry_auth:                        # 私有镜像仓库凭据（可选）
    username: ""
    password: ""
    server: ""

http:
  timeout: 180s                         # 单次 HTTP 请求超时
  max_redirects: 5                      # 最大重定向跟随次数
  insecure_skip_verify: false           # 跳过目标证书校验（探测自签名站点时）
  rate_limit_enabled: false             # 同主机限速开关
  host_min_interval: 10s                # 同主机最小请求间隔
  retry:                                # HTTP 执行器重试
    max_attempts: 3
    initial_delay: 1s
    max_delay: 10s
    multiplier: 2.0

dns:
  timeout: 10s                          # 单次解析超时
  servers: ["8.8.8.8:53", "1.1.1.1:53"] # 自定义解析服务器（内网环境可指向内部 DNS）

tcp:
  timeout: 10s                          # 端口探测超时
  banner_timeout: 5s                    # Banner 抓取等待
  connection_timeout: 5s                # TCP 建连超时

upgrade:
  enabled: true                         # 在线自升级总开关（见「节点在线自升级」）

security:
  allow_privileged: true                # 容器特权执行（生产建议 false）
  allow_ssrf: true                      # SSRF 内网探测（生产建议 false）
  allowed_volume_paths:                 # 允许挂载的宿主目录白名单
    - /tmp/
    - /private/tmp/
    - /var/tmp/
    - /opt/testnet/

logging:
  level: "info"                         # debug / info / warn / error
  format: "json"                        # json / console
  output: "stdout"                      # 日志输出目标
```

::: tip
内网隔离环境（探针需经内部 DNS 解析目标域名）最常调整的是 `dns.servers`；漏扫任务频繁超时可上调 `task.default_command_timeout` 与 `docker.run_timeout`。
:::

---

## 相关文档

- [分布式部署](/deploy/overview#分布式节点部署) — 单机/集群容器部署与硬件配置建议
- [探针沙箱与安全机制](/client/security) — 进程隔离、网络防护与白名单二进制配置
