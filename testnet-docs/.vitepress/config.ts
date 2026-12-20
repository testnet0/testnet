import { defineConfig } from 'vitepress'
import { withMermaid } from 'vitepress-plugin-mermaid'
import { defineTeekConfig } from 'vitepress-theme-teek/config'
import { version as teekVersion } from 'vitepress-theme-teek/es/version'

// Teek 主题配置（对齐 CNB 文档站风格：面包屑 / 字数统计 / 侧栏折叠 / 分组页脚）
const teekConfig = defineTeekConfig({
  teekHome: false,
  vpHome: true,
  sidebarTrigger: true,
  breadcrumb: { enabled: true },
  articleAnalyze: {},
  switchTheme: { disable: false, disableThemeList: [] },
  footerInfo: {
    theme: { name: `Theme By Teek@${teekVersion}` },
    copyright: { createYear: 2025, suffix: 'TestNet' },
  },
})

// 中文侧边栏（面向用户的帮助文档：按「开始使用 → 资产 → 自动化 → 节点 → AI → 部署 → 系统 → 参考」旅程组织）
const zhSidebar = {
  '/': [
    {
      text: '开始使用',
      collapsed: false,
      items: [
        { text: '产品简介', link: '/guide/introduction' },
        { text: '快速开始', link: '/guide/quickstart' },
        { text: '控制台大盘', link: '/guide/dashboard' },
        { text: '实战手册', link: '/guide/playbooks' },
      ],
    },
    {
      text: '资产管理',
      collapsed: false,
      items: [
        { text: '项目管理', link: '/project/overview' },
        { text: '项目工作台', link: '/project/workbench' },
        { text: '资产管理概述', link: '/assets/overview' },
        { text: '资产模型', link: '/assets/models' },
        { text: '资产图谱', link: '/assets/graph' },
        { text: '资产操作', link: '/assets/operations' },
        { text: '资产配置规则', link: '/assets/rules' },
        { text: '空间测绘', link: '/search/overview' },
      ],
    },
    {
      text: '工作流与任务',
      collapsed: false,
      items: [
        { text: '工作流概述', link: '/workflow/overview' },
        { text: '工作流设计器', link: '/workflow/studio' },
        { text: '触发策略', link: '/workflow/triggers' },
        { text: 'DSL 语法参考', link: '/workflow/dsl-reference' },
        { text: '内置工具库', link: '/tool/builtin' },
        { text: '工具配置与同步', link: '/tool/management' },
        { text: '工具规范', link: '/tool/overview' },
        { text: '运行中心', link: '/task/run-center' },
        { text: '任务生命周期', link: '/task/overview' },
        { text: '任务日志与解析', link: '/task/execution' },
      ],
    },
    {
      text: 'AI 智能体',
      collapsed: true,
      items: [
        { text: 'MCP 概述', link: '/mcp/overview' },
        { text: 'MCP Action 速查', link: '/mcp/actions' },
        { text: 'Claude / Cursor 接入', link: '/mcp/claude' },
        { text: '流量中继与审计', link: '/ai/http-record' },
      ],
    },
    {
      text: '扫描节点',
      collapsed: true,
      items: [
        { text: '节点独立部署', link: '/deploy/client' },
        { text: '节点管理', link: '/client/overview' },
        { text: '节点安全', link: '/client/security' },
      ],
    },
    {
      text: '部署与升级',
      collapsed: true,
      items: [
        { text: '部署与激活', link: '/deploy/overview' },
        { text: '升级维护', link: '/deploy/upgrade' },
      ],
    },
    {
      text: '系统管理',
      collapsed: true,
      items: [
        { text: '系统概述', link: '/system/overview' },
        { text: '角色与权限', link: '/system/rbac' },
        { text: '系统配置', link: '/system/config' },
        { text: '通知渠道', link: '/notification/overview' },
        { text: '授权管理', link: '/system/license' },
      ],
    },
    {
      text: '参考',
      collapsed: true,
      items: [
        { text: '更新日志', link: '/guide/changelog' },
        { text: '常见问题', link: '/guide/faq' },
        { text: '故障排查', link: '/guide/troubleshooting' },
      ],
    },
  ],
}

// 英文侧边栏（User-centric help center navigation）
const enSidebar = {
  '/en/': [
    {
      text: 'Getting Started',
      collapsed: false,
      items: [
        { text: 'Introduction', link: '/en/guide/introduction' },
        { text: 'Quick Start', link: '/en/guide/quickstart' },
        { text: 'Dashboard', link: '/en/guide/dashboard' },
        { text: 'Playbooks', link: '/en/guide/playbooks' },
      ],
    },
    {
      text: 'Asset Management',
      collapsed: false,
      items: [
        { text: 'Project Overview', link: '/en/project/overview' },
        { text: 'Project Workbench', link: '/en/project/workbench' },
        { text: 'Asset Overview', link: '/en/assets/overview' },
        { text: 'Asset Models', link: '/en/assets/models' },
        { text: 'Asset Graph', link: '/en/assets/graph' },
        { text: 'Asset Operations', link: '/en/assets/operations' },
        { text: 'Asset Config & Rules', link: '/en/assets/rules' },
        { text: 'Cyberspace Search', link: '/en/search/overview' },
      ],
    },
    {
      text: 'Workflows & Tasks',
      collapsed: false,
      items: [
        { text: 'Workflow Overview', link: '/en/workflow/overview' },
        { text: 'Workflow Designer', link: '/en/workflow/studio' },
        { text: 'Triggers', link: '/en/workflow/triggers' },
        { text: 'DSL Reference', link: '/en/workflow/dsl-reference' },
        { text: 'Built-in Tools', link: '/en/tool/builtin' },
        { text: 'Tool Config & Sync', link: '/en/tool/management' },
        { text: 'Tool Specifications', link: '/en/tool/overview' },
        { text: 'Run Center', link: '/en/task/run-center' },
        { text: 'Task Lifecycle', link: '/en/task/overview' },
        { text: 'Logs & Parsing', link: '/en/task/execution' },
      ],
    },
    {
      text: 'AI Agent',
      collapsed: true,
      items: [
        { text: 'MCP Overview', link: '/en/mcp/overview' },
        { text: 'MCP Action Reference', link: '/en/mcp/actions' },
        { text: 'Claude / Cursor Setup', link: '/en/mcp/claude' },
        { text: 'HTTP Relay & Audit', link: '/en/ai/http-record' },
      ],
    },
    {
      text: 'Scan Nodes',
      collapsed: true,
      items: [
        { text: 'Standalone Node Setup', link: '/en/deploy/client' },
        { text: 'Node Management', link: '/en/client/overview' },
        { text: 'Node Security', link: '/en/client/security' },
      ],
    },
    {
      text: 'Deployment & Upgrades',
      collapsed: true,
      items: [
        { text: 'Setup & Activation', link: '/en/deploy/overview' },
        { text: 'Upgrades & Maintenance', link: '/en/deploy/upgrade' },
      ],
    },
    {
      text: 'System Administration',
      collapsed: true,
      items: [
        { text: 'System Overview', link: '/en/system/overview' },
        { text: 'Roles & Permissions', link: '/en/system/rbac' },
        { text: 'System Configuration', link: '/en/system/config' },
        { text: 'Notifications', link: '/en/notification/overview' },
        { text: 'License Management', link: '/en/system/license' },
      ],
    },
    {
      text: 'Reference',
      collapsed: true,
      items: [
        { text: 'Changelog', link: '/en/guide/changelog' },
        { text: 'FAQ', link: '/en/guide/faq' },
        { text: 'Troubleshooting', link: '/en/guide/troubleshooting' },
      ],
    },
  ],
}

export default withMermaid(defineConfig({
  extends: teekConfig,
  title: 'TestNet',
  description: 'TestNet 分布式资产管理与自动化扫描平台 — 用户帮助文档',
  lastUpdated: true,
  ignoreDeadLinks: false,

  // 站点头部（增强 SEO 元数据配置）
  head: [
    ['link', { rel: 'icon', href: '/favicon.svg', type: 'image/svg+xml' }],
    ['meta', { name: 'keywords', content: 'TestNet, 资产安全, 空间测绘, DAG工作流, 分布式扫描, MCP智能体, 自动化渗透' }],
    ['meta', { name: 'author', content: 'TestNet Team' }],
    ['meta', { name: 'theme-color', content: '#6366f1' }],
    ['meta', { property: 'og:type', content: 'website' }],
    ['meta', { property: 'og:locale', content: 'zh-CN' }],
    ['meta', { property: 'og:site_name', content: 'TestNet 文档中心' }],
    ['meta', { property: 'og:title', content: 'TestNet 文档中心' }],
    ['meta', { property: 'og:description', content: 'TestNet 分布式资产管理与自动化扫描平台 — 用户帮助文档' }],
    ['meta', { property: 'og:image', content: '/screenshots/dashboard.png' }],
  ],

  // i18n 多语言：根路径 = 中文（现有内容不动），/en/ = 英文
  locales: {
    root: {
      label: '简体中文',
      lang: 'zh-CN',
    },
    en: {
      label: 'English',
      lang: 'en-US',
      link: '/en/',
      title: 'TestNet',
      description: 'TestNet — Distributed Asset Management & Automated Scanning Platform',
      themeConfig: {
        nav: [
          {
            text: 'Getting Started',
            items: [
              { text: 'Introduction', link: '/en/guide/introduction' },
              { text: 'Quick Start', link: '/en/guide/quickstart' },
              { text: 'Dashboard', link: '/en/guide/dashboard' },
              { text: 'Playbooks', link: '/en/guide/playbooks' },
            ],
          },
          {
            text: 'Features',
            items: [
              { text: 'Asset Management', link: '/en/assets/overview' },
              { text: 'Asset Graph', link: '/en/assets/graph' },
              { text: 'Cyberspace Search', link: '/en/search/overview' },
              { text: 'Workflow', link: '/en/workflow/overview' },
              { text: 'Tool Library', link: '/en/tool/builtin' },
              { text: 'Run Center', link: '/en/task/run-center' },
              { text: 'Scan Nodes', link: '/en/client/overview' },
            ],
          },
          {
            text: 'AI Agent',
            items: [
              { text: 'HTTP Traffic Audit', link: '/en/ai/http-record' },
              { text: 'MCP Overview', link: '/en/mcp/overview' },
        { text: 'MCP Action Reference', link: '/en/mcp/actions' },
              { text: 'Claude / Cursor Setup', link: '/en/mcp/claude' },
            ],
          },
          { text: 'Deployment', link: '/en/deploy/overview' },
          {
            text: 'Reference',
            items: [
              { text: 'FAQ', link: '/en/guide/faq' },
              { text: 'Troubleshooting', link: '/en/guide/troubleshooting' },
              { text: 'Changelog', link: '/en/guide/changelog' },
            ],
          },
        ],
        footer: {
          message: 'Released under the MIT License',
          copyright: 'Copyright © 2026 TestNet',
        },
        docFooter: {
          prev: 'Previous',
          next: 'Next',
        },
        outline: {
          label: 'On this page',
          level: [2, 3],
        },
        returnToTopLabel: 'Back to top',
        sidebarMenuLabel: 'Menu',
        darkModeSwitchLabel: 'Appearance',
        lightModeSwitchTitle: 'Switch to light mode',
        darkModeSwitchTitle: 'Switch to dark mode',
        editLink: {
          pattern: 'https://cnb.cool/testnet0/testnet-docs/-/edit/main/:path',
          text: 'Edit this page on CNB',
        },
        lastUpdated: {
          text: 'Last updated',
          formatOptions: {
            dateStyle: 'short',
            timeStyle: 'medium',
          },
        },
      },
    },
  },

  // 主题配置
  themeConfig: {
    logo: { src: '/logo.svg', width: 24, height: 24 },
    siteTitle: 'TestNet',

    nav: [
      {
        text: '开始使用',
        items: [
          { text: '产品简介', link: '/guide/introduction' },
          { text: '快速开始', link: '/guide/quickstart' },
          { text: '控制台大盘', link: '/guide/dashboard' },
          { text: '实战手册', link: '/guide/playbooks' },
        ],
      },
      {
        text: '功能指南',
        items: [
          { text: '资产管理', link: '/assets/overview' },
          { text: '资产图谱', link: '/assets/graph' },
          { text: '空间测绘', link: '/search/overview' },
          { text: '工作流编排', link: '/workflow/overview' },
          { text: '安全工具库', link: '/tool/builtin' },
          { text: '运行中心', link: '/task/run-center' },
          { text: '扫描节点', link: '/client/overview' },
        ],
      },
      {
        text: 'AI 智能体',
        items: [
          { text: 'HTTP 流量审计', link: '/ai/http-record' },
          { text: 'MCP 概述', link: '/mcp/overview' },
        { text: 'MCP Action 速查', link: '/mcp/actions' },
          { text: 'Claude / Cursor 接入', link: '/mcp/claude' },
        ],
      },
      { text: '部署运维', link: '/deploy/overview' },
      {
        text: '参考',
        items: [
          { text: 'FAQ', link: '/guide/faq' },
          { text: '故障排查', link: '/guide/troubleshooting' },
          { text: '更新日志', link: '/guide/changelog' },
        ],
      },
    ],

    sidebar: {
      ...zhSidebar,
      ...enSidebar,
    },

    socialLinks: [
      {
        icon: {
          svg: '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><line x1="6" x2="6" y1="3" y2="15"/><circle cx="18" cy="6" r="3"/><circle cx="6" cy="18" r="3"/><path d="M18 9a9 9 0 0 1-9 9"/></svg>',
        },
        link: 'https://cnb.cool/testnet0/testnet-docs',
        ariaLabel: '代码仓库',
      },
    ],

    search: {
      provider: 'local',
      options: {
        locales: {
          root: {
            translations: {
              button: {
                buttonText: '搜索文档',
                buttonAriaLabel: '搜索文档',
              },
              modal: {
                noResultsText: '无法找到相关结果',
                resetButtonTitle: '清除查询条件',
                footer: {
                  selectText: '选择',
                  navigateText: '切换',
                  closeText: '关闭',
                },
              },
            },
          },
          en: {
            translations: {
              button: {
                buttonText: 'Search',
                buttonAriaLabel: 'Search documentation',
              },
              modal: {
                noResultsText: 'No results found',
                resetButtonTitle: 'Clear query',
                footer: {
                  selectText: 'select',
                  navigateText: 'navigate',
                  closeText: 'close',
                },
              },
            },
          },
        },
      },
    },

    footer: {
      message: '基于 MIT 协议发布',
      copyright: 'Copyright © 2026 TestNet',
    },

    docFooter: {
      prev: '上一页',
      next: '下一页',
    },

    outline: {
      label: '页面导航',
      level: [2, 3],
    },

    returnToTopLabel: '回到顶部',
    sidebarMenuLabel: '菜单',
    darkModeSwitchLabel: '主题',
    lightModeSwitchTitle: '切换到浅色模式',
    darkModeSwitchTitle: '切换到深色模式',

    editLink: {
      pattern: 'https://cnb.cool/testnet0/testnet-docs/-/edit/main/:path',
      text: '在 CNB 上编辑此页',
    },

    lastUpdated: {
      text: '最后更新于',
      formatOptions: {
        dateStyle: 'short',
        timeStyle: 'medium',
      },
    },
  },

  // mermaid 流程图渲染配置
  mermaid: {
    theme: 'default',
  },
}))
