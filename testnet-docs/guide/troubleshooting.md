---
title: 故障排查
description: 常见节点离线、工作流异常、授权失效与 MCP 报错诊断指南
---

# 故障排查

本文档整理了用户在日常使用 TestNet 平台过程中可能遇到的高频问题及其标准排查步骤。

---

## 一、扫描节点 常见问题

### 1. 探针在后台已启动，但 Web 界面显示「离线」
- **排查步骤 1：核对连接密钥 (Client Secret)**
  - 探针启动命令中 `-secret` 参数必须与服务端的 `TESTNET_CLIENT_SECRET` 环境变量完全一致。若密钥错误，服务端会拒绝探针心跳与注册。
- **排查步骤 2：验证服务端地址连通性**
  - 在探针机器上执行 `curl -k -s -o /dev/null -w "%{http_code}\n" https://<your-server-ip>:3100`，返回 `200` 即代表网络通畅、端口未被安全组拦截（默认部署仅发布 3100 端口）。
- **排查步骤 3：时钟同步 (NTP)**
  - 建议为探针宿主机与服务端配置统一的时钟源（如 `ntpdate ntp.aliyun.com`），保证日志时间线可互相比对，TLS 证书校验也更加稳定。

### 2. Docker 工具报镜像拉取失败
- **检查网络与镜像源**：容器化工具镜像统一托管于私有仓库 `registry.cn-hangzhou.aliyuncs.com/testnet-tools/`，节点需能访问该地址；国内节点可直接使用阿里云加速源。
- **拉取超时**：镜像较大时默认 `docker.pull_timeout: 15m` 可能不够，可在节点 `config.yaml` 中上调后重试。
- **私有仓库认证**：若仓库开启了认证，在 `docker.registry_auth` 中配置 `username/password/server`。
- **Socket 权限**：确认 `docker exec testnet-client docker ps` 可执行（权限问题见下条）。

### 3. 探针在线，但工作流任务一直处于「排队中」不执行
- **检查节点工具白名单**：
  - 若在线节点的「工具白名单」未包含任务所用的工具，调度器不会把任务派发给它。进入「**扫描节点**」→「**配置**」检查该节点的白名单范围（留空表示不限制）。
- **检查并发度上限**：
  - 若探针机器正在执行多个重型任务已达到并发上限，新任务会自动排队。

### 4. 节点在线自升级失败或卡住
- **查看失败原因**：节点卡片会展示最近一次升级错误（下载/校验/冒烟自检/重启各阶段均有留痕），详细语义见[节点在线自升级](/client/overview#节点在线自升级)。
- **自签名 HTTPS 下下载失败**：确认节点 `server.tls.insecure_skip_verify: true`（自升级请求会继承该 TLS 策略）。
- **校验失败即跳过**：所有下载源强制 SHA-256 校验，校验值不可用时本轮升级主动跳过（fail-closed），不会无校验覆盖二进制。
- **新版本启动失败**：自动回滚旧二进制并上报失败原因；反复失败可临时在节点 `config.yaml` 中设 `upgrade.enabled: false`，改用脚本手动升级。
- **Docker 容器节点**：不支持在线自更新（控制台会自动跳过），请随镜像统一升级。

### 5. Docker 模式执行器报错：`permission denied while trying to connect to the Docker daemon socket`
- **原因**：运行 `testnet-client` 的系统用户没有访问 `/var/run/docker.sock` 的权限。
- **解决办法**：
  ```bash
  sudo usermod -aG docker $USER
  newgrp docker
  # 或临时提权赋予 socket 读写权限
  sudo chmod 666 /var/run/docker.sock
  ```

---

## 二、工作流与扫描任务常见问题

### 1. 工作流卡在某个节点无法推进
- **检查上一级节点是否有有效数据产出**：
  - 若上游节点（如子域名挖掘）未发现任何目标，产出的资产信封为空，下游依赖节点（如 Web 探活）将自动跳过或优雅终止。
- **检查任务运行日志**：
  - 进入「**运行中心**」找到对应的原子任务，点击「**查看日志**」，检查工具是否因目标域名解析失败、网络不通或内存溢出（OOM）而异常闪退。

### 2. 任务执行报错：`Command not found / Tool not installed`
- **Native 模式排查**：若配置使用原生 Shell 模式运行工具，必须确保探针宿主机的 `PATH` 环境变量中已安装该二进制文件（如 `subfinder`、`httpx`）。
- **Docker 模式建议**：建议优先使用 Docker 镜像执行模式（如 `registry.cn-hangzhou.aliyuncs.com/testnet-tools/subfinder:latest`），探针会在首次执行时自动拉取镜像，环境完全自闭环。

---

### 3. 工作流配置了 AUTO 触发但资产入库后没有自动执行
- **工作流处于 `DISABLE` 状态**：列表中的启用开关会同时暂停定时（CRON）与资产联动（AUTO）触发，确认工作流处于启用状态。
- **`assetTypes` 未覆盖入库类型**：AUTO 触发只匹配 `trigger.input.assetTypes` 中声明的资产类型（如只写了 `[SUBDOMAIN]` 就不会响应新增 Web 站点），按需补全类型。
- **`filter` 字段不参与匹配**：`trigger.input.filter` 当前为 schema 预留字段、不参与触发判定，目标筛选请在节点输入绑定与 `when` 条件中完成。
- **确认联动事件源**：AUTO 由资产入库事件驱动——直接改库或经 API 灌入的资产同样会触发，但需注意工作流绑定的项目与资产所属项目一致。
### 3. 任务执行成功（COMPLETED）但没有产出资产
- **解析器与实际输出不匹配**：工具 DSL 声明的输出解析器（`LINE`/`JSON`/`JSONL`/`REGEX`/`FILE`/`CSV`/`XML` 七种）必须与工具真实 stdout 格式一致，格式不符时解析结果为空。把一段**真实输出样例**贴进设计器的 Mock 执行（或 CLI `test --mock`）即可快速验证解析是否命中。
- **`identity` 唯一键冲突**：输出通道的 `identity.field` 用于去重，若字段取值恒为空或恒定，所有记录会被判定为重复而丢弃。
- **上游无输出导致节点被跳过**：`skipOnNoInput: true` 的节点在输入为空时优雅跳过，属预期行为。
- **保存被规则拦截**：查看任务详情与资产配置规则（黑白名单），被拦截的记录会计入批量统计的 blocked 而不入库。
### 4. 定时触发（CRON）到点没有执行
- **确认工作流已启用**：`DISABLE` 状态会同时暂停 CRON 与 AUTO 触发。
- **注意时区**：Cron 表达式按**服务端系统时区**求值。Docker 部署的服务端容器默认为 UTC（镜像与 compose 均未设置 TZ），想要"北京时间每天 2 点"执行，要么在 `docker-compose.yml` 的 server 服务中加 `TZ=Asia/Shanghai` 环境变量后重启，要么把表达式按 UTC 换算（如北京时间 02:00 = UTC 前一日 18:00，即 `0 0 18 * * ?`）。
- **表达式格式**：支持标准 5 字段（分 时 日 月 周）与 6 字段（秒 分 时 日 月 周）Cron 格式，非法表达式会在保存/校验阶段被拦截——能保存成功说明格式合法。
- **区分"未触发"与"触发后失败"**：到点后到「运行中心 → 工作流记录」查看是否有触发源为 `CRON` 的运行记录——没有记录说明未触发（回到前两条），有记录则按运行状态排查节点与任务。

---

## 三、资产管理常见问题

### 1. 刚刚手动新增或批量导入了资产，在表格中却看不到
- **检查顶部「项目切换器」**：
  - TestNet 严格采用项目级数据隔离。新增或导入资产会自动归属于当前选定的项目。请确认顶部导航栏的项目名称与导入时一致。
- **检查快捷筛选器 (Quick Filters)**：
  - 检查页面上方的快捷过滤器与高级查询条件是否处于激活状态。清除已激活的筛选条件后即可查看全量资产。

### 2. 为什么相同的主机/域名没有重复入库？
- **自动去重保护**：TestNet 内部对资产实施严格的去重保护机制：
  - 主域名以 FQDN（小写）去重；
  - IP 以标准 IPv4/IPv6 格式去重；
  - Web 站点以去除末尾斜杠的标准 URL（协议+主机+端口）去重。
- 再次扫描到相同资产时，系统只会自动更新该资产的「**最后存活时间 (Last Seen)**」和新检测到的指纹/标签，不会产生脏数据。

---

## 四、AI / MCP 智能体连接常见问题

### 1. Claude Desktop / Cursor 连接 MCP 报错：`SSE connection failed (401 Unauthorized)`
- **检查 API Key**：
  - 在 MCP 配置文件中检查 `Authorization: Bearer <API_KEY>` 或 Query 参数中的 `apiKey` 是否与系统「**AI**」→「**MCP 接入**」中展示的一致。
- **检查服务端反向代理超时配置**：
  - MCP 基于 Server-Sent Events (SSE) 协议保持长连接。如果使用了 Nginx 作为前端反向代理，需确保 Nginx 配置中关闭了代理缓冲：
    ```nginx
    proxy_set_header Connection '';
    proxy_http_version 1.1;
    chunked_transfer_encoding off;
    proxy_buffering off;
    proxy_cache off;
    proxy_read_timeout 86400s;
    ```
### 2. MCP 发包被拒绝并返回 `SCOPE_DENIED`
- **这是严格范围守卫生效的表现**：该项目开启了 `strictScope`，HTTP 中继/批量探活/响应差分的目标 host 必须属于项目已登记资产（domain/sub_domain/web 关联 host）。
- **处置**：先把目标登记为项目资产（或在 `relay` 中开启 `autoRegisterAsset` 自动登记），再重试；确属授权范围外的目标就不要探测。
- **关闭守卫**：确有需要时通过 `testnet_project(action="update")` 将 `strictScope` 设为 `false`（默认即为关闭）。

---

## 五、授权许可 常见问题

### 1. 未激活授权时，内置/独立客户端会不断重启
- **现象**：系统尚未上传授权文件（或授权已过期），`docker compose ps` 显示 `testnet-client` 容器频繁重建；独立部署时 `systemctl status testnet-client` 显示服务反复重启，日志反复出现 `server license is not activated`。
- **原因**：授权未激活时，服务端 `LicenseInterceptor` 会以 403 拦截 `/api/v1/client/register`（业务码 `40301`），客户端无法完成注册；容器 `restart: unless-stopped` 与 systemd `Restart=on-failure` 会因此触发秒级重启循环。这是预期行为——**平台核心四容器（`db`/`redis`/`server`/`web`）不受影响**，仅扫描节点暂时无法上线。
- **解决流程**：
  1. 登录 Web 管理端，在「**系统管理**」→「**授权管理**」中上传授权文件完成激活；
  2. 客户端会自动识别未激活状态并进入 **3 分钟** 一次的低频重试，激活成功后无需人工干预即可自动完成注册上线；
  3. 若希望立即生效，可执行 `./testnet.sh restart`（或 `bash install-client.sh restart`）手动重启客户端。
- **说明**：客户端已能区分「授权未激活（40301/40302）」与「连接密钥不匹配（其他 403）」，前者低频等待，后者仍会立即报错退出，便于快速定位真实配置问题。

### 2. 提示「系统未授权」或「机器码不匹配」
- **原因**：系统更换了物理宿主机、更换了主网卡或重装了操作系统，导致硬件指纹哈希（Machine ID）发生变化。
- **解决流程**：
  1. 在控制台运行 `./testnet-license show-machine-id` 查看当前服务器最新的机器码。
  2. 将新机器码提交给您的系统管理员或通过商务支持重新签发专属 `.lic` 文件。
  3. 登录 Web 管理端，在「**系统管理**」→「**授权管理**」中上传新许可证，系统即时验证激活、恢复使用。

---

## 相关文档

- [常见问题](/guide/faq) — 高频使用问题速查
- [部署与激活](/deploy/overview) — 安装配置与环境变量
- [节点安全](/client/security) — 探针沙箱与安全加固
