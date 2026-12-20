---
title: 常见问题
description: "部署、节点、任务与通知的常见问题排查速查手册"
---

# 常见问题

## 账号与登录

### 忘记密码怎么办？

**方法一**：联系管理员设置新密码

管理员进入「**系统管理**」→「**用户管理**」，编辑该用户并设置新密码。

**方法二**：使用部署脚本重置管理员密码

```bash
cd testnet-deploy
./testnet.sh reset-password
# 重置后密码为 Admin@123456 (开发/联调环境固定口令; 生产环境安装时已随机生成初始密码)
```

### 账号被禁用了怎么办？

联系系统管理员在「**用户管理**」中重新启用您的账号。

---

## 工作流与任务

### 工作流执行后任务一直是 PENDING 状态

**可能原因 1**：没有在线的扫描节点

- 检查「**扫描节点**」列表，确认有 🟢 在线节点
- 如果没有节点，需要先[部署扫描探针](/deploy/overview#分布式节点部署)

**可能原因 2**：节点工具白名单未包含该工具

- 进入「**扫描节点**」→「**配置**」检查该节点的工具白名单（留空表示不限制）
- 将任务所用的工具加入白名单，或清空白名单

### 工作流执行失败怎么排查？

1. 进入「**运行中心**」找到失败任务
2. 点击「**日志**」查看详细错误信息
3. 常见错误：
   - `Docker image not found`：工具 Docker 镜像未拉取，检查节点网络
   - `Input asset is empty`：输入资产为空，检查上游节点是否有输出
   - `Timeout`：执行超时，可在工作流节点配置中增大超时时间

### 如何重试失败的任务？

在「**任务列表**」中找到失败任务，点击「**重跑**」按钮即可重新执行。

### 如何取消正在执行的任务？

在「**运行中心**」的任务行操作中点击「**取消任务**」。取消后任务状态立即置为 `CANCELLED`，尚未下发的任务不再分发；已在节点上执行的任务不会被实时终止，容器/子进程会在任务超时后自动收敛。

### 如何让某些节点只执行特定工具？

为节点配置「**工具白名单**」：进入「**扫描节点**」→「**配置**」，在「工具运行白名单限制」中勾选允许运行的工具（留空表示不限制）。保存后该节点只会拉取白名单内工具的任务，详见[节点工具白名单](/client/overview#节点工具白名单)。

### 如何调整扫描的并发与节奏？

- **节点并发**：修改节点 `config.yaml` 的 `task.max_concurrent`（默认 3），或通过服务端「节点配置」下发；也可临时用环境变量 `TESTNET_MAX_CONCURRENT` 覆盖。
- **HTTP 探测节奏**：`http.rate_limit_enabled` 与 `http.host_min_interval`（默认 10s）控制对同一主机的请求间隔，避免打垮脆弱目标。
- **批量任务上限**：`testnet_task` 的批量派发受节点在线数与并发上限共同约束，无需人为拆分。

### 工作流运行结果是 PARTIAL（部分成功）是怎么回事？

`PARTIAL` 表示工作流整体跑完，但**部分节点失败或被跳过**。常见于配置了 `errorStrategy: CONTINUE`/`SKIP_NODE` 的工作流：某个节点失败不会中断其余分支。处置建议：

- 在「运行中心 → 工作流记录」中展开该次运行，定位失败节点并查看其任务日志；
- 若失败节点对结论无关紧要，可保持现状；若影响下游，修复后对失败分支单独重跑；
- 默认策略是 `STOP`（任一节点失败即整体失败），需要"尽力而为"的巡检类工作流可显式配置 `CONTINUE`，详见 [DSL 语法参考](/workflow/dsl-reference)。

### 节点显示在线，为什么不接收任务？

按顺序排查：

1. **工具白名单不匹配**：任务所需工具不在该节点的白名单内——调度器只会把白名单内工具的任务派发给它。在「扫描节点」→「配置」中核对白名单（留空表示不限制）。
2. **并发已满**：节点正在执行的任务数已达 `max_concurrent` 上限，新任务会等待其他节点或空闲。
3. **强制升级中**：低于「最低要求版本」的节点在强制升级期间会暂停拉取新任务，升级完成后恢复。
4. **长轮询窗口**：任务派发有最长一个长轮询周期（`poll_timeout`，默认 30s）的延迟，属正常现象。

### 节点如何升级？Docker 节点为什么不能在线自升级？

二进制部署的节点支持控制台一键「**下发升级**」（勾选节点 → 确认抽屉），节点会在空闲时自动下载、校验并原地重启，策略与最低版本见[节点在线自升级](/client/overview#节点在线自升级)。Docker 容器节点内替换二进制会随容器重建失效，因此**不支持在线自更新**——控制台会自动跳过这些节点，请随镜像统一升级。

### 下发升级后节点一直显示「升级失败」？

- 查看节点卡片上的失败原因（`lastUpgradeError` 会上报到控制台）
- 自签名 HTTPS 部署请确认节点 `server.tls.insecure_skip_verify: true`，否则升级包下载会因证书校验失败（最新版本升级请求已自动继承 TLS 策略）
- 校验值不可用时升级会主动跳过（fail-closed），不会无校验覆盖二进制；修复下载链路后重新下发即可

### MCP 的 changedSince 游标怎么用？

`testnet_vuln` / `testnet_asset` / `testnet_task` 与流量留痕检索 `list_records` 均支持 ISO8601 的 `changedSince` 参数：首轮全量拉取后记住当前时刻，后续轮次传入上一轮时刻即可增量获取新增/变更数据，适合长会话周期对账，避免全量重扫。

---

## 资产管理

### 导入 Excel 失败怎么处理？

1. 下载最新导入模板（列表页「**导入**」→「**下载模板**」）
2. 检查必填字段是否已填写（标有 * 的字段）
3. 检查数据格式是否符合规范（如 IP 地址格式）
4. 文件大小不超过 20MB

### 资产被规则拦截了怎么回事？

资产规则可以配置验证规则，不符合条件的资产会被拒绝导入（BLOCKED）。

- 查看导入结果中的被拦截记录
- 进入「**资产配置**」→「**黑白名单**」检查当前生效的规则
- 修改规则或调整数据后重新导入

### 批量操作时选中了太多数据怎么办？

在批量操作栏点击「**取消选择**」清除当前选中，或刷新页面重置状态。

---

## 搜索引擎

### API Key 配置后测试失败

- 检查 Key 是否正确（有无多余空格）
- 检查 Key 是否已过期或被封禁
- 检查主服务器是否能正常访问对应搜索引擎的接口（网络连接是否正常）

### 搜索结果为空

- 尝试简化搜索语法，排除语法错误
- 部分引擎免费账户有查询限制，尝试降低结果数量
- 检查 API 配额是否已耗尽

---

## 系统与权限

### 点击菜单显示"无权限"

联系管理员检查您的角色权限配置：

1. 进入「**角色管理**」
2. 找到您的角色
3. 确认对应模块的查看权限已开启

### WebSocket 连接断开，通知无法实时接收

- 检查网络连接是否稳定
- 刷新页面重新建立 WebSocket 连接
- 如使用了反向代理，检查代理配置是否支持 WebSocket 长连接

---

## AI 与 MCP

### 在哪里获取 MCP API Key？

登录平台后进入「**AI**」→「**MCP 接入**」页面查看与复制 API Key；接入配置步骤见 [Claude / Cursor 接入](/mcp/claude)。生产环境请通过环境变量 `TESTNET_MCP_API_KEY` 配置专属 Key。

### 如何更换（轮换）MCP API Key？

1. 在部署目录 `.env` 中修改 `TESTNET_MCP_API_KEY` 为新的随机长密钥（勿复用开发默认值）
2. 重启服务端（`./testnet.sh restart`）使新 Key 生效——旧 Key 立即失效
3. 同步更新各 AI 客户端（Claude Code / Cursor 等）配置中的 `Authorization` 头
4. 开发环境的默认值 `default-mcp-api-key-for-dev-environment` 仅限本地联调，生产环境务必覆盖

### MCP 静态 API Key 和用户 JWT 有什么区别？

静态 API Key 永不过期、专为 Agent 长期接入设计，认证成功后注入 `mcp-agent` 系统身份（`mcp:view` + `mcp:execute` 最小权限集）；用户 JWT 有效期 24 小时，需账号具备 `mcp:view` / `mcp:execute` 权限，适合人工短期调试。

---

## 性能与稳定性

### 系统响应很慢

- 检查服务端 CPU/内存使用情况
- 检查 PostgreSQL 连接数是否达到上限
- 大量任务并发时可能出现临时性卡顿，稍等片刻

### 任务日志无法加载

- 执行中的任务日志由页面增量轮询加载，请检查网络连接并刷新页面
- 任务已完成时日志会从数据库加载，确认任务确实已执行

---

## 部署与环境排查

### Docker 句柄数限制导致报错 (out of memory / ulimit)

**现象描述**：

在部分 Linux 发行版（如 Kali Linux、Debian 或低版本 CentOS）中启动 Docker 镜像或执行高并发任务时提示：
```text
library initialization failed - unable to allocate file descriptor table - out of memory
```

**解决方案**：

1. 编辑系统的 `docker.service` 配置文件：
   ```bash
   # 通常位于 /etc/systemd/system/ 或 /usr/lib/systemd/system/
   sudo vim /usr/lib/systemd/system/docker.service
   ```
2. 在 `ExecStart=/usr/bin/dockerd` 启动命令参数末尾追加：
   ```text
   --default-ulimit nofile=65536:65536
   ```
3. 重新加载并重启 Docker 服务：
   ```bash
   sudo systemctl daemon-reload
   sudo systemctl restart docker
   ```

### Docker 容器内无法解析域名 (DNS 解析失败)

**现象描述**：

探针节点在执行扫描任务或拉取依赖时报：
```text
Temporary failure resolving 'mirrors.aliyun.com'
```
或各种网络域名无法解析异常。

**解决方案**：

1. 显式指定 Docker 的全局 DNS 配置文件：
   ```bash
   sudo mkdir -p /etc/docker
   sudo vim /etc/docker/daemon.json
   ```
2. 写入可靠的公共 DNS 服务器：
   ```json
   {
     "dns": ["223.5.5.5", "114.114.114.114", "8.8.8.8"]
   }
   ```
3. 重启 Docker 服务使配置生效：
   ```bash
   sudo systemctl restart docker
   ```

### 挂载 Docker 卷或 Socket 时提示 Permission Denied

**现象描述**：

探针节点挂载 `/var/run/docker.sock` 或本地数据卷时报 `Permission denied`，导致无法调用 Docker 启动扫描工具容器。

**解决方案**：

- **临时关闭**：执行 `sudo setenforce 0`
- **永久关闭**：编辑 `/etc/selinux/config` 将 `SELINUX=enforcing` 修改为 `SELINUX=disabled` 并重启服务器。
- **配置策略 (推荐)**：在 Docker 挂载路径后追加 `:z` 或 `:Z` 选项（例如 `-v /var/run/docker.sock:/var/run/docker.sock:z`）。

### 国内网络环境依赖拉取缓慢或失败

**现象描述**：

在线拉取工具依赖（如 Python `pip` 或 GitHub 工具包）时连接超时。

**解决方案**：

1. **Python 依赖源**：在节点配置或镜像拉取中追加国内 PyPI 镜像源：
   ```bash
   pip3 install -r requirements.txt -i https://mirrors.aliyun.com/pypi/simple/
   ```
2. **GitHub 镜像加速**：在扫描节点的配置或环境变量中使用 GitHub 加速代理前缀（例如 `https://gh-proxy.com/`）。

### 本机代理 fake-IP 污染 DNS 结论，资产/子域解析异常

**现象描述**：

管理机或测试机开启了 TUN 模式代理（如 Clash/Surge 的 fake-IP 模式）时，本机直接执行 `nslookup` / `dig` / `ping` 等命令，任意域名都会返回 `198.18.0.0/16` 段的假 IP。据此得出"子域存活/解析异常"等 DNS 结论全部失真，还可能把假 IP 误录入资产库。

**解决方案**：

1. **DNS 结论以平台探针为准**：所有域名解析、存活判断类结论必须通过 TestNet 探针节点或 `testnet_http` 中继发起（探针容器内独立 DNS 栈，不经过本机代理），严禁采信本机侧直接探测的结果。
2. **临时验证本机污染情况**：`nslookup example.com` 若返回 `198.18.x.x` 即为 fake-IP 污染。
3. **需要本机直连验证时**：关闭代理 TUN 模式，或将目标域名加入代理的 fake-ip-filter 排除列表后重试。

### 扫描任务执行报错的手动调试与排查步骤

当探针节点上的扫描脚本报错，且前端界面无法直接看清命令错误细节时，请按以下 5 步进行手动排查：

1. **获取运行命令**：在前端「**运行中心**」中找到失败任务，展开日志，复制探针实际调用的完整 Shell 命令行。
2. **进入探针容器**：在探针宿主机上进入运行中的客户端容器：
   ```bash
   docker exec -it testnet-client /bin/bash
   ```
3. **手动模拟运行**：粘贴刚才复制的工具命令直接在容器内运行，观察真实的 `stdout` / `stderr` 输出。
4. **定位并解决依赖**：
   - 若提示二进制执行权限不足，补全 `chmod +x <tool>`。
   - 若提示 Python / Go 环境缺失依赖，手动补全 `pip install` 或环境配置。
5. **验证复测**：在容器内验证命令成功返回结果（退出码 0）后，回到系统界面重新点击「**重跑**」任务。

---

## 联系支持

如以上内容无法解决您的问题，请：

1. 查看[部署指南](/deploy/overview)确认安装配置正确
2. 收集服务端日志（`docker logs testnet-server`）
3. 联系平台管理员或提交 Issue
