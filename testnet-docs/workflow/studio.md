---
title: 工作流设计器
description: 工作流可视化设计、Schema 实时校验、Dry-Run 命令行模拟与执行调度
---

# 工作流设计器

TestNet 内置专业级 **FlowEditor 工作流设计器**，结合了 CodeMirror 6 高性能编辑器与可视化 DAG 拓扑验证面板，支持 **JSON Schema 实时校验、循环依赖检测、模拟/真实调试运行以及一键任务调度**。

---

## 一、 工作流创建与预置模板导入

进入菜单 **「侦察与编排」->「自动化编排」->「工作流」**，支持多种方式创建工作流：

1. **从商店一键安装**：点击顶部「**DSL 商店**」，官方仓库内置 9 款开箱即用的工作流（如：*Full Asset Discovery、Domain Recon Pipeline、Full Auto Scan、Web Attack Surface*），点击「安装」即可秒级拉取最新 YAML 合约。
2. **可视化新建**：点击右上角「**新建工作流**」，编辑器会自动载入符合 vNext 规范的基础模板骨架。

---

![FlowEditor 可视化设计器](/screenshots/flow-editor.png)

## 二、 在线编辑器与实时诊断

FlowEditor 提供了媲美专业 IDE 的智能辅助能力：

![工作流编辑器](/screenshots/workflow.png)

### 1. 实时语法诊断
- **JSON Schema 实时校验**：输入过程中，编辑器后台通过 Schema 引擎即时校验字段合法性，错误的键名或缺少必填字段（如 `kind`、`metadata`、`spec.nodes`）将以红色波浪线高亮标出。
- **DAG 拓扑成环检测**：实时检测是否存在互相依赖导致的死锁闭环。

### 2. 调试运行（模拟 / 真实）
在将工作流正式下发到扫描节点前，可先验证 DSL 的解析逻辑与数据流是否正确：
- 点击编辑器上方的 **「调试运行」**，打开执行测试弹窗；
- **模拟执行（Mock）**：可选择粘贴工具的原始输出样例（留空时系统按输出 Schema 自动生成），验证各节点的输出解析与下游参数组装是否符合预期；
- **真实执行（Real）**：以真实目标（如 `example.com`）发起一次实际调度，在结果面板逐步查看各节点执行状态与解析产物。

### 3. 编辑器快捷键与撤销重做

FlowEditor 可视化画布与编辑器深度整合了键盘快捷操作：

- **撤销 / 重做**：支持 `Ctrl+Z` 撤销、`Ctrl+Shift+Z` 或 `Ctrl+Y` 重做，历史记录栈上限 50 步；
- **节点复制与粘贴**：支持 `Ctrl+C` 复制选中节点、`Ctrl+V` 粘贴；粘贴时系统自动为新节点重新生成唯一节点 ID，并自动保持节点间的拓扑连线与数据流关系；
- **全选**：`Ctrl+A` 全选画布上的所有节点；
- **取消选择**：按 `Esc` 键快速取消当前选中项，或退出连线状态；
- **删除选中**：按 `Delete`（或 `Backspace`）键删除当前选中的节点或连线。

---

## 三、 执行调度与目标解析

工作流有两种启动入口：
- 在「**工作流**」列表中点击目标工作流行操作里的「**运行**」；
- 在设计器中点击「**调试运行**」。

两者都会打开**执行测试弹窗**（ExecuteTestModal）：

### 1. 目标输入
- 以资产 JSON 形式输入目标（如单个主域名、域名列表或 IP 网段），并声明资产类型；
- 支持「**从历史任务快速填入**」，直接复用此前执行过的输入。

### 2. 节点亲和与目标解析
- 触发执行后，工作流内置的 `TargetResolverEngine` 会按各节点的输入绑定与资产类型解析目标，将子资产自动组装为标准输入信封（Asset Envelope）；
- 任务由服务端调度至在线扫描节点执行，节点的执行能力（Docker/HTTP/DNS/TCP）决定可承接的工具；如需节点分工，可配合 [节点工具白名单](/client/overview#节点工具白名单) 收窄各节点可拉取的工具范围。

确认启动后，系统自动在后台完成 DAG 编译与实例化，可在 [运行中心](/task/run-center) 实时追踪 ANSI 日志与执行进度。

---

## 四、 本地 DSL 校验与 Mock 测试（CLI）

在把工具/工作流 YAML 发布到商店之前，可直接用客户端二进制在本地完成静态校验与 Mock 执行，无需连接服务端：

### 1. `validate` — ExecutionSpec 静态校验

```bash
testnet-client validate --spec spec.yaml          # 基础校验
testnet-client validate --spec spec.yaml --strict # 严格模式
```

### 2. `test` — 本地 Mock/真实执行

```bash
# 使用 Mock 数据执行（验证输出解析与下游参数组装）
testnet-client test --spec spec.yaml --mock mock.yaml --verbose

# 真实执行并保存结果
testnet-client test --spec spec.yaml --output result.json --timeout 600
```

| 参数 | 说明 |
|------|------|
| `--spec` | ExecutionSpec YAML/JSON 文件（必填） |
| `--mock` | Mock 输出文件（可选，提供时不产生真实网络请求） |
| `--output` | 结果输出文件 |
| `--timeout` | 执行超时秒数（默认 300） |
| `--verbose` | 输出详细过程 |

### 3. `verify` — 工具/工作流 DSL 多模式合规验证

```bash
# 离线验证：静态检查 + Mock 执行（无 Docker/网络）
testnet-client verify --spec tool.yaml --mock mock.yaml --mode offline

# 本地优先：仅使用本地 Docker 镜像，缺失时回退 Mock，可输出报告
testnet-client verify --spec tool.yaml --mode local-first --output report.md

# 完整验证：允许拉取镜像执行真实链路
testnet-client verify --spec tool.yaml --mode full

# 也可用配置文件承载上述参数
testnet-client verify --config verify-config.yaml
```

| 模式 | 行为 |
|------|------|
| `offline`（默认） | 静态检查 + Mock 执行，不依赖 Docker 与网络 |
| `local-first` | 仅使用本地已有镜像，缺失时回退 Mock |
| `full` | 允许拉取镜像，完整执行验证链路 |

::: tip
推荐节奏：编辑器内 Ajv 实时校验 → `verify --mode offline` 快速自检 → `test --mock` 验证解析链路 → `--mode full` 真实执行 → 发布到商店。
:::
