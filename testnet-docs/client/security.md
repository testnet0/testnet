---
title: 节点安全
description: 扫描节点安全沙箱配置与加固指南
---

# 节点安全

扫描节点执行外部扫描脚本和容器，为防止恶意任务入侵主机或作为内网跳板，节点内置了多层安全防护。

---

## 一、 核心安全防御机制

### 1.1 二进制白名单（默认强制）

当任务类型为 `SHELL` 或 `CMD`（本地命令行执行）时，只允许执行白名单中的可执行文件。
- **默认白名单**：内置 90 个常用安全工具和系统命令（如 `nmap`、`nuclei`、`httpx`、`curl`、`python3` 等）。
- **拦截**：非白名单命令会被直接拦截，任务标记为 `FAILED`。

> [!NOTE]
> 二进制白名单是客户端本机的**执行层沙箱**。平台侧另有「**节点工具白名单**」（调度层），用于限制节点从服务端拉取哪些工具的任务，两者互补，配置方式见 [节点管理 → 节点工具白名单](/client/overview#节点工具白名单)。

### 1.2 环境变量屏蔽

节点执行命令前会自动屏蔽敏感环境变量，包括系统变量、动态链接劫持变量、云商凭证及容器管理套接字等，防止凭证泄露或共享库劫持。

### 1.3 容器卷挂载限制

Docker 执行器挂载宿主机目录时有严格限制：
- **允许路径**：仅允许 `/tmp/`、`/private/tmp/`、`/var/tmp/` 和 `/opt/testnet/`。
- **拦截路径**：`/etc/`、`/var/run/docker.sock`、`/root/` 等敏感路径会被阻断。

### 1.4 SSRF 内网防护（默认放行，需显式加固）

节点默认**允许**对内网网段发起 HTTP/DNS/TCP 探测（`allow_ssrf` 默认 `true`），以满足内网隔离网段的扫描需求。若节点部署在不受控网络，**务必显式开启防护**：

- 将 `allow_ssrf` 设为 `false` 后，所有私有网段（`10.0.0.0/8`、`172.16.0.0/12`、`192.168.0.0/16` 等）、本地回环和链路本地地址都会被拦截，防止扫描内网服务。
- 开启防护后，对域名探测会进行双重校验（解析前与解析后各校验一次），防止 DNS 重绑定绕过。

### 1.5 容器特权防护

节点默认**放行**容器特权模式（`allow_privileged` 默认 `true`）：masscan 等网络扫描工具依赖特权容器构造原始套接字，默认关闭会导致该类工具任务全部被拒。面向不可信网络的部署可在 `config.yaml` 中显式设为 `false`，此时声明 `--privileged` 的 Docker 扫描任务会被直接拦截，防止容器逃逸。

### 1.6 原生 SHELL 执行门控（默认关闭）

服务端下发的 `SHELL` 类型任务等效"在节点上执行任意命令串"，属于最高危执行通道。节点默认**拒绝**该类任务（`allow_shell` 默认 `false`），标准的 29 个 Docker/HTTP/DNS/TCP 工具不受影响。确需开启时通过配置或 `TESTNET_ALLOW_SHELL=true` 显式放行，放行后每次执行都会输出完整审计日志（命令、参数与工作目录）。

### 1.7 默认开发密钥启动阻断（生产防呆）

为防止生产环境因配置疏忽直接沿用公开的弱凭据，节点在启动时会校验连接密码：若检测到使用的是代码库公开的默认开发密钥（`default-client-secret-for-dev-environment-32chars`），客户端会**强制拒绝启动**。在本地快速联调等受控开发场景下，必须显式通过命令行参数 `--allow-insecure-dev` 予以豁免方可运行。

> [!WARNING]
> `allow_shell` 出厂默认为**关闭**；`allow_privileged` 与 `allow_ssrf` 出厂默认为**放行**（满足授权内网扫描与端口扫描工具的产品定位）。部署在办公网/生产网的节点应按需显式收紧 `allow_ssrf` 与 `allow_privileged`，详见下节。

---

## 二、 节点安全加固配置

通过客户端的 `config.yaml`（或 `TESTNET_` 前缀环境变量）可自定义安全参数：

```yaml
# testnet-client config.yaml
server:
  url: "https://your-server:3100"
  secret: "your-node-secret"

node:
  name: "hardened-node-01"

security:
  # 是否允许 SSRF 探测内网网段（默认 true，满足授权内网扫描）
  # 生产/办公网环境务必设为 false，开启内网探测拦截
  allow_ssrf: false

  # 是否允许容器特权执行（默认 true；不可信网络建议关闭）
  # allow_privileged: false

  # 是否允许服务端下发原生 SHELL 命令（默认 false，已默认关闭）
  # 开启后每次执行都会留审计日志
  # allow_shell: true

  # 自定义允许挂载的物理目录（整体覆盖内置默认清单
  # /tmp/、/private/tmp/、/var/tmp/、/opt/testnet/，而非追加）
  allowed_volume_paths:
    - "/tmp/"
    - "/opt/testnet/"
```

等价的环境变量写法：

```bash
export TESTNET_ALLOW_SSRF="false"
export TESTNET_ALLOW_PRIVILEGED="false"
export TESTNET_ALLOW_SHELL="false"
export TESTNET_ALLOWED_VOLUME_PATHS="/tmp/,/opt/testnet/"
```

---

## 三、 工具校验

部署新工具 DSL 前，可使用客户端的 `validate` 命令进行本地格式校验：

```bash
# 校验 spec 的格式规范（必填字段、类型、超时与文件字段等）
./testnet-client validate --spec my-tool-spec.yaml
```

> [!NOTE]
> `validate` 只做静态格式校验；挂载路径、SSRF、特权等安全拦截发生在节点**实际执行任务**时，由安全沙箱强制执行。
