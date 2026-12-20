---
title: 部署与激活
description: 包含配置要求、服务端与节点安装的一体化部署指引
---

# 部署与激活

## 硬件配置与系统要求

### 1. 服务器硬件配置建议

根据您需要管理的网络资产数量和并发扫描任务量，平台推荐以下服务器配置：

| 部署角色 | 最低配置 (小型团队) | 推荐配置 (生产环境 / 万级资产) | 大型集群 (大型企业) |
| :--- | :--- | :--- | :--- |
| **服务端主节点** *(Web、主程序与数据库)* | **2 核 CPU** / **4 GB 内存**<br>50 GB SSD 存储 | **4 核 CPU** / **8 GB 内存**<br>100 GB SSD 存储 | **8 核以上 CPU** / **16 GB 以上 内存**<br>500 GB 以上 NVMe SSD 存储 |
| **扫描探针节点** *(Client 客户端)* | **1 核 CPU** / **2 GB 内存**<br>20 GB 剩余磁盘 | **2 核 CPU** / **4 GB 内存**<br>50 GB 剩余磁盘 | 根据任务量按需增加分布式主机数量 |

### 2. 软件运行环境要求

* **操作系统**：支持主流 Linux 发行版（推荐使用 **Ubuntu 22.04 LTS**、**Rocky Linux 8+** 或 **Debian 11+**）。
* **软件依赖**：系统需要预先安装好 `Docker 20.10+` 和 `Docker Compose v2.0+`。
* **Docker 镜像与国内网络环境调优**：
  * **官方镜像拉取与加速**：平台大部分安全工具（如 Subfinder、Naabu、Nuclei 等）以容器方式运行。在特殊网络环境下，标准 Docker Hub 镜像可能拉取缓慢或失败。推荐配置 Docker Daemon 镜像加速器（编辑 `/etc/docker/daemon.json`）：
    ```json
    {
      "registry-mirrors": [
        "https://your-docker-mirror.example.com"
      ]
    }
    ```
    配置后执行 `sudo systemctl daemon-reload && sudo systemctl restart docker` 生效。

## 一键安装

在目标服务器上直接执行以下命令，引导脚本 `install.sh` 会自动探测最快镜像源、下载所需组件并完成安装：

```bash
curl -fsSL https://cnb.cool/testnet0/testnet-public/-/git/raw/main/install.sh | bash
```

安装脚本会自动生成随机密码、创建自签名证书、拉取镜像并启动服务。部署包自带的占位证书是生成失败时（如宿主机缺 openssl）的首装兜底；`check_certs` 在证书缺失、与历史泄露指纹一致或已过期/临期（30 天内）时优先自动重签（自签有效期 3650 天），重签失败回落占位证书，确保 Nginx 始终可用。安装完成后终端会输出访问地址（`https://<服务器IP>:3100`）与随机初始密码。

> [!TIP] 首次登录与系统激活
> - **首次登录**：使用终端输出的账号密码登录，并第一时间在「个人中心」中修改密码，完整步骤见[快速开始](/guide/quickstart)；
> - **系统激活**：生产环境需在「系统管理 → 授权管理」中上传授权文件激活，流程见[授权管理](/system/license)。

> [!NOTE] 常用控制命令参考
> 以下命令均需在 `testnet-deploy` 目录下执行：
> - **启动/停止/重启服务**：`./testnet.sh start` / `./testnet.sh stop` / `./testnet.sh restart`
> - **查看运行日志**：`./testnet.sh logs` 或 `docker compose logs -f testnet-server`
> - **查看服务状态**：`./testnet.sh status`
> - **重置管理员密码**：`./testnet.sh reset-password` 可将密码重置为默认的 `Admin@123456`（该口令固定用于开发/联调环境；生产环境安装时已随机生成初始密码，重置后请在登录后第一时间修改）。
> - **升级到最新版本**：`./testnet.sh update`

---

## 分布式节点部署

系统默认会在服务端主机上启动一个内置客户端。如需在多台服务器上分布式运行扫描任务，可将独立客户端节点连接到主服务器，支持 **Docker** 与 **二进制** 两种部署方式（均含 systemd 服务注册、上线验证与升级方案）。

> [!TIP]
> 完整步骤请参阅专页 **[节点独立部署](/deploy/client)**。

---

## 生产环境安全加固清单

平台开箱即可用，但面向生产/办公网络的部署建议逐项完成以下加固（每一项的详细说明都在对应文档页）：

| # | 加固项 | 操作 |
|---|--------|------|
| 1 | **探针 SSRF 拦截** | 节点 `config.yaml` 设 `security.allow_ssrf: false`，阻断对内网网段的探测 |
| 2 | **特权容器阻断** | 节点 `config.yaml` 设 `security.allow_privileged: false` |
| 3 | **卷挂载收敛** | `security.allowed_volume_paths` 仅保留业务必需目录（整体覆盖默认清单） |
| 4 | **节点工具白名单** | 为每个节点圈定允许执行的工具，实现算力隔离与误派防护 |
| 5 | **关闭自升级（可选）** | 变更管理严格的环境设 `upgrade.enabled: false`，改走审批后的手动升级 |
| 6 | **管理员密码** | 安装后立即修改初始密码；遗忘时用 `./testnet.sh reset-password` 重置后再次修改 |
| 7 | **授权激活** | 生产环境必须激活服务端授权（Go 后端 `vnext` 为 `TESTNET_V1_LICENSE_ENABLED=true`，不可关闭；存量 Java 后端为 `TESTNET_LICENSE_FILE` 挂载）；挂载 `/etc/machine-id` 保证机器码稳定 |
| 8 | **CORS 白名单** | `.env` 中 `CORS_ALLOWED_ORIGINS` / `TESTNET_ALLOWED_ORIGINS` 按需收敛（默认 `*`，注意不要写成带端口的通配）；`*` 为不带凭据的全放开态，生产建议改为精确来源 |
| 9 | **密钥强度** | `TESTNET_JWT_SECRET`（或 `JWT_SECRET`）、`TESTNET_CLIENT_SECRET`、`TESTNET_MCP_API_KEY` 均使用随机长密钥（`install` 自动生成，勿复用示例值） |
| 10 | **传输加密** | 使用 `gen-certs.sh` 生成的证书走 HTTPS 3100 入口；HTTP 80 仅做跳转 |
| 11 | **数据库备份** | 配置 PostgreSQL 定期备份（`pg_dump` 步骤见[升级维护](/deploy/upgrade#数据备份与恢复)） |
| 12 | **最小暴露面** | 仅对外发布 3100 (Nginx) 端口；服务端内部端口（`8081`/`8080`/`7070`）及数据库端口（`5432`）不暴露公网（一键安装的 `deploy/docker-compose.yml` 仍会起 Redis，6379 同样不得对外） |
| 13 | **运行配置与环境变量** | 一键安装的 `deploy/docker-compose.yml` 运行 Go 后端（`vnext` 单一二进制 `testnet-server`），密钥来自 `.env` 的 `DB_ROOT_PASSWORD`/`JWT_SECRET`/`TESTNET_CLIENT_SECRET`/`TESTNET_MCP_API_KEY`/`ADMIN_INIT_PASSWORD`，严禁复用开发默认密钥或占位值；生产必须 `TESTNET_V1_LICENSE_ENABLED=true`（Go 后端单二进制 + 单 PostgreSQL，最小容器化清单见 `vnext/deploy/docker-compose.yml`，详见 `vnext/deploy/README.md`） |

---

## 相关文档

- [升级与维护](/deploy/upgrade) — 版本升级、数据备份与恢复、跨服务器迁移
- [授权管理](/system/license) — 授权获取与系统激活
- [常见问题](/guide/faq) — 部署环境排查
