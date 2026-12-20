import Teek from 'vitepress-theme-teek'
import type { Theme } from 'vitepress'
import 'vitepress-theme-teek/index.css'
// Teek vp-plus 增强样式（对齐 CNB 文档站的文档页视觉细节）
import 'vitepress-theme-teek/vp-plus/sidebar.scss'
import 'vitepress-theme-teek/vp-plus/nav.scss'
import 'vitepress-theme-teek/vp-plus/aside.scss'
import 'vitepress-theme-teek/vp-plus/table.scss'
import 'vitepress-theme-teek/vp-plus/doc-h1-gradient.scss'
import 'vitepress-theme-teek/vp-plus/blockquote.scss'
import 'vitepress-theme-teek/tk-plus/home-card-hover.scss'
import 'vitepress-theme-teek/tk-plus/fade-up-animation.scss'
import './custom.css'

export default {
  extends: Teek,
} satisfies Theme
