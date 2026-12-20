---
title: 内置工具库
description: "工具商店收录的 29 个安全工具：分类、输入输出与使用场景"
---

# 内置工具库

TestNet 工具商店收录 **29 个安全工具**，覆盖侦察、扫描、漏洞检测各阶段。本页为商店全集清单，工具定义由远端 Registry 商店（`testnet-registry`）统一版本化管理，安装与更新见[工具配置与同步](/tool/management)。

> [!NOTE] 分类与镜像说明
> - 工具 DSL 中的 `category` 分类字段取值为：`RECON`（侦察）、`SCAN`（扫描）、`NETWORK`（网络探测）、`FUZZ`（模糊测试）、`FINGERPRINT`（指纹识别）、`EXPLOIT`（漏洞利用）。下文按功能阶段分组展示，并在每个工具处标注其 registry 分类。
> - 所有 Docker 类工具的镜像统一托管于私有仓库 `registry.cn-hangzhou.aliyuncs.com/testnet-tools/`，探针首次执行时自动拉取。

## 子域名发现

### Subfinder

- **分类**：RECON
- **说明**：被动子域名枚举工具，从多个开源情报来源（DNS、证书、搜索引擎等）收集子域名，不直接与目标交互，隐蔽性强
- **输入**：主域名（DOMAIN）
- **输出**：子域名（SUBDOMAIN）

### Amass

- **分类**：RECON
- **说明**：功能强大的子域名枚举工具，支持主被动多种模式，数据来源丰富
- **输入**：主域名（DOMAIN）
- **输出**：子域名（SUBDOMAIN）

### OneForAll

- **分类**：RECON
- **说明**：国产全能子域名收集工具，集成多种子域名收集方式，支持爆破、证书透明度等
- **输入**：主域名（DOMAIN）
- **输出**：子域名（SUBDOMAIN）

---

## DNS 解析

### DNS-Lookup

- **分类**：NETWORK
- **说明**：DNS 记录查询工具，支持 A/AAAA/CNAME/MX/TXT/NS 等记录类型，内置 DNS 执行器无需 Docker
- **输入**：子域名（SUBDOMAIN）
- **输出**：IP（IP）

### DNSX

- **分类**：RECON
- **说明**：高速 DNS 批量解析工具，支持多种 DNS 记录类型查询
- **输入**：子域名（SUBDOMAIN）
- **输出**：子域名（SUBDOMAIN）/ IP（IP）双通道

---

## URL 收集

### Arjun

- **分类**：SCAN
- **说明**：HTTP 隐藏参数模糊发现工具，主动探测目标 URL 接受的查询参数，供 sqlmap/ffuf 跟进测试
- **输入**：Web / API
- **输出**：参数化 URL（API）

### GAU (GetAllUrls)

- **分类**：RECON
- **说明**：从 Wayback Machine、Common Crawl 等多个来源收集历史 URL
- **输入**：子域名（SUBDOMAIN）
- **输出**：API 接口（API）

### WaybackUrls

- **分类**：RECON
- **说明**：从 Wayback Machine 提取历史 URL，发现已下线但可能存在的接口
- **输入**：子域名（SUBDOMAIN）
- **输出**：API 接口（API）

---

### ParamSpider

- **分类**：SCAN
- **说明**：参数化 URL 发现工具，从 Web 档案（Wayback/Common Crawl 等）中挖掘带参数端点，供 sqlmap/ffuf 跟进测试
- **输入**：主域名 / 子域名
- **输出**：参数化 URL（API）

## HTTP 探测

### HTTP Probe

- **分类**：NETWORK
- **说明**：内置 HTTP 探针，对目标发起存活探测并沉淀 Web 资产，无需 Docker
- **输入**：Web（WEB）/ 子域名（SUBDOMAIN）/ 主域名（DOMAIN）/ IP（IP）/ 端口（PORT）
- **输出**：Web 应用（WEB）
- **执行类型**：HTTP_PROBE（内置执行器）

### HTTPX

- **分类**：SCAN
- **说明**：高速 HTTP 探活工具，可采集标题、状态码、Web 服务器、技术栈等信息
- **输入**：子域名（SUBDOMAIN）/ IP（IP）/ 端口（PORT）/ Web 应用（WEB）
- **输出**：Web 应用（WEB）/ IP（IP）

### HTTPX Screenshot

- **分类**：FINGERPRINT
- **说明**：基于 Httpx 的 Web 页面截图工具，批量截图并将截图与 favicon 信息回写至 Web 资产
- **输入**：子域名（SUBDOMAIN）/ IP（IP）/ 端口（PORT）/ Web 应用（WEB）
- **输出**：Web 应用（WEB，含截图字段）

---

## 端口扫描

### Naabu

- **分类**：SCAN
- **说明**：快速端口扫描器，支持 SYN/CONNECT 模式，精度高
- **输入**：IP（IP）/ 子域名（SUBDOMAIN）
- **输出**：端口服务（PORT）

### Masscan

- **分类**：SCAN
- **说明**：极速端口扫描工具，采用异步发包机制，可以每秒扫描数百万个端口
- **输入**：IP（IP）/ 子域名（SUBDOMAIN）
- **输出**：端口服务（PORT）

### Nmap Service Scan

- **分类**：FINGERPRINT
- **说明**：网络扫描工具，专注于服务版本识别，识别端口上运行的具体服务和版本
- **输入**：IP（IP）/ 子域名（SUBDOMAIN）
- **输出**：端口服务（PORT）/ 漏洞（VUL）

### TCP-Check

- **分类**：NETWORK
- **说明**：轻量级 TCP 端口探测工具，支持 Banner 抓取，内置执行器无需 Docker
- **输入**：端口资产（PORT），可选指定探测端口列表
- **输出**：端口服务（PORT）

---

### RustScan

- **分类**：SCAN
- **说明**：高速端口扫描器，自适应批量 TCP connect 探测并自动提升 ulimit，兼顾扫描速度与准确性
- **输入**：IP / 子域名
- **输出**：开放端口（PORT）

## Web 爬虫与目录发现

### Katana

- **分类**：RECON
- **说明**：高速 Web 爬虫，发现 Web 应用中的链接、表单、API 端点
- **输入**：Web 应用（WEB）
- **输出**：API 接口（API）

### Dirsearch

- **分类**：FUZZ
- **说明**：Web 目录和文件扫描工具，使用字典枚举 Web 路径
- **输入**：Web 应用（WEB）
- **输出**：API 接口（API）

### FFUF

- **分类**：FUZZ
- **说明**：多功能 Web Fuzzing 工具，支持目录发现、参数爆破等多种用法
- **输入**：Web 应用（WEB）
- **输出**：API 接口（API）

---

## 指纹识别

### Wappalyzer

- **分类**：FINGERPRINT
- **说明**：Web 技术指纹识别工具，识别网站使用的框架、CMS、JavaScript 库等
- **输入**：Web 应用（WEB）
- **输出**：更新 WEB 的技术栈字段

### WhatWeb

- **分类**：FINGERPRINT
- **说明**：Web 应用识别工具，支持识别多种 CMS 和 Web 服务器
- **输入**：Web 应用（WEB）
- **输出**：更新 WEB 的技术栈字段

---

### wafw00f

- **分类**：FINGERPRINT
- **说明**：WAF 识别工具，探测目标 Web 前置的 Web 应用防火墙产品，为后续载荷选择提供依据
- **输入**：Web
- **输出**：Web 站点（含 WAF 产品指纹，WEB）

## 漏洞扫描

### Nuclei

- **分类**：SCAN
- **说明**：基于 YAML 模板的快速漏洞扫描工具，内置数千个漏洞检测模板，支持自定义模板
- **输入**：Web（WEB）/ 子域名（SUBDOMAIN）/ IP（IP）/ 端口（PORT）
- **输出**：漏洞（VUL）

### SQLMap

- **分类**：EXPLOIT
- **说明**：专业的 SQL 注入漏洞检测工具，支持多种数据库和注入技术
- **输入**：Web 应用（WEB）/ API 接口（API）
- **输出**：漏洞（VUL）

### Subzy

- **分类**：SCAN
- **说明**：子域名接管漏洞检测工具，检测 CNAME 指向的服务是否已被注销
- **输入**：子域名（SUBDOMAIN）
- **输出**：漏洞（VUL）

### Fscan

- **分类**：SCAN
- **说明**：内网综合扫描工具，支持弱口令爆破、未授权访问与常见漏洞检测，适合内网横向场景
- **输入**：IP / 端口
- **输出**：漏洞（VUL）与开放端口（PORT）

### TruffleHog

- **分类**：SCAN
- **说明**：敏感信息泄露检测工具，扫描 Web 站点与 API 中的 API Key、密码等
- **输入**：Web 应用（WEB）/ API 接口（API）
- **输出**：漏洞（VUL）

---

## 企业资产测绘

### 0.zone 零零信安 (Zero-Zone)

- **分类**：RECON
- **说明**：0.zone (零零信安) 资产检索工具，通过企业名称查询相关根域名及 ICP 备案信息，属于 OSINT 类企业资产测绘工具
- **输入**：公司（COMPANY）
- **输出**：主域名（DOMAIN，含 ICP 备案字段）
- **执行类型**：HTTP（`https://0.zone/api/data/`），需配置 `zoneKey` 参数

---

## 相关文档

- [工具配置与同步](/tool/management) — 从商店安装与更新工具
- [工具规范](/tool/overview) — 工具列表字段与详情说明
- [DSL 语法参考](/workflow/dsl-reference) — 工具 DSL 的完整字段定义
