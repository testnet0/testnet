---
layout: home

hero:
  name: Automated Security Testing
  text: TestNet
  tagline: Asset Management · DAG Workflow Orchestration · AI Agent Native — Make your attack surface insight effortless
  actions:
    - theme: brand
      text: Quick Start →
      link: /en/guide/quickstart
    - theme: alt
      text: Introduction
      link: /en/guide/introduction
    - theme: alt
      text: Playbooks
      link: /en/guide/playbooks
    - theme: alt
      text: AI Agent Integration
      link: /en/mcp/overview

features:
  - icon: 🗂️
    title: 8 Core Asset Models
    details: Company, domain, subdomain, IP, port, web, API, and vulnerability assets with automatic upstream/downstream derivation.
  - icon: 🧭
    title: Cyberspace Search
    details: Aggregates six engines — FOFA, Hunter, Quake, Shodan, ZoomEye, 0.zone — with one-click asset ingestion.
  - icon: 🔄
    title: DAG Workflows
    details: Visually orchestrate 29 store-catalog security tools for fully automated asset discovery and vulnerability scanning.
  - icon: 🖥️
    title: Distributed Probes
    details: Lightweight Go nodes with cross-platform deployment, sandboxed Docker toolchain, and a 90-binary whitelist.
  - icon: 🛡️
    title: Traffic Audit Platform
    details: Single-step HTTP relay capture, response diffing, and HAR 1.2 export.
  - icon: 🤖
    title: AI Agent Native
    details: 12 core MCP facade tools with one-click Claude Code / Cursor / Windsurf integration for AI-driven testing.
  - icon: 📊
    title: Asset Graph
    details: Two views — Relationship Graph and Attack Chain — across asset types, with relationships and exposure at a glance.
---

<style>
/* CNB-style hero: soft multi-color glow + brand gradient title */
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
/* Centered hero when no hero image (CNB-style) */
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
