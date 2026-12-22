---
layout: home

hero:
  name: 自动化安全测试平台
  text: TestNet
  tagline: 资产管理 · DAG 工作流编排 · AI Agent 原生 —— 让攻击面洞察触手可及
  actions:
    - theme: brand
      text: 快速开始 →
      link: /guide/quickstart
    - theme: alt
      text: 产品简介
      link: /guide/introduction
    - theme: alt
      text: 实战手册
      link: /guide/playbooks
    - theme: alt
      text: AI 智能体接入
      link: /mcp/overview

features:
  - icon: 🗂️
    title: 8 大资产模型
    details: 公司、域名、子域名、IP、端口、Web、API、漏洞全景纳管，上下游自动推演构建攻击面链路。
  - icon: 🧭
    title: 空间测绘
    details: 聚合 FOFA、Hunter、Quake、Shodan、ZoomEye、0.zone 六大引擎，检索结果一键入库。
  - icon: 🔄
    title: DAG 工作流
    details: 可视化编排 29 个商店收录安全工具，全生命周期自动化资产发现与漏洞扫描。
  - icon: 🖥️
    title: 分布式探针
    details: Go 轻量节点跨平台部署，Docker 工具链沙箱隔离执行，90 个白名单二进制防护。
  - icon: 🛡️
    title: 流量审计中台
    details: HTTP 流量单步中继留痕、响应差分对比与 HAR 1.2 导出。
  - icon: 🤖
    title: AI Agent 原生
    details: 12 个 MCP 核心门面工具，Claude Code / Cursor / Windsurf 一键接入，AI 驱动自动化渗透。
  - icon: 📊
    title: 资产图谱
    details: 关系图谱与攻击链路两种视图，跨资产类型关联关系与风险暴露面一目了然。
---

<style>
/* CNB 风格：Hero 多彩弥散光晕 + 品牌渐变标题 + 居中布局 */
:root {
  --vp-home-hero-name-color: transparent;
  --vp-home-hero-name-background: linear-gradient(120deg, #6366f1 30%, #a855f7);
}
.VPHero {
  position: relative;
  overflow: hidden;
}
.VPHero::before {
  content: '';
  position: absolute;
  inset: -20% -10%;
  z-index: -1;
  background:
    radial-gradient(42% 55% at 18% 30%, rgba(74, 222, 128, 0.28) 0%, transparent 70%),
    radial-gradient(40% 52% at 50% 20%, rgba(168, 85, 247, 0.25) 0%, transparent 70%),
    radial-gradient(45% 60% at 82% 35%, rgba(59, 130, 246, 0.25) 0%, transparent 70%),
    radial-gradient(40% 50% at 30% 85%, rgba(236, 72, 153, 0.18) 0%, transparent 70%),
    radial-gradient(42% 55% at 75% 85%, rgba(56, 189, 248, 0.2) 0%, transparent 70%);
  filter: blur(40px);
  pointer-events: none;
}
/* 无主图时 Hero 居中（对齐 CNB 首页布局） */
@media (min-width: 960px) {
  .VPHero .main {
    max-width: 720px;
    margin: 0 auto;
    text-align: center;
  }
  .VPHero .actions {
    justify-content: center;
  }
}
</style>
