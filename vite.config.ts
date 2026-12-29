import { fileURLToPath } from 'node:url'
import { defineConfig } from 'vite'
import clarusjs from 'clarusjs/vite'
import markdown from '@clarusjs/content'
import { themeDocs } from '@clarusjs/theme-docs/vite.js'
import { schemas } from './src/schemas.ts'
import { markdownCopies } from './src/markdown-copies.ts'
import { versionInPages } from './src/zui-version.ts'

// GitHub Pages serves the site at the root of zui.forinda.org (.github/workflows/pages.yml, the repository's custom
// domain); BASE builds it under a path instead.
const base = process.env.BASE ?? '/'
// Where the site is served; the base adds the path.
const origin = 'https://zui.forinda.org'
// The site's URL with its base, no trailing slash.
const site = new URL(base, origin).href.replace(/\/$/, '')

export default defineConfig({
  base,
  plugins: [
    // The sidebar from src/pages (frontmatter `group` + `order`), search, and llms.txt for AI tools.
    themeDocs({
      // The footer names the project and the site's licenses (README.md, License).
      components: { footer: '/src/parts/footer.tscl' },
      llms: {
        title: 'z-ui',
        summary:
          'z-ui: zui, a lean desktop UI framework written from scratch in Zig 0.17 (Wayland wire protocol, software renderer, own font engine).',
        site,
      },
    }),
    clarusjs({
      // Moving between pages swaps the page instead of reloading it.
      fragments: true,
      // The site's address (under the base): canonical URLs and social cards on every page, and at build sitemap.xml
      // (dated from git) and robots.txt pointing at it.
      site: { url: origin, name: 'z-ui', image: '/og.png' },
      // Links off the site (the API reference at forinda.github.io/z-ui/, GitHub, specs) aren't checked.
      links: { outside: 'off' },
      head: {
        titleTemplate: '%s · z-ui',
        tags: [
          // The SVG for browsers that take it, the .ico for the rest, and a full-bleed square for iOS home screens.
          ['link', { rel: 'icon', href: '/logo.svg', type: 'image/svg+xml' }],
          ['link', { rel: 'icon', href: '/favicon.ico', sizes: '48x48' }],
          ['link', { rel: 'apple-touch-icon', href: '/apple-touch-icon.png' }],
          ['meta', { name: 'theme-color', content: '#fda51d' }],
          // Google tag (gtag.js): Google Analytics, this site's own stream (zui.forinda.org).
          ['script', { async: true, src: 'https://www.googletagmanager.com/gtag/js?id=G-ZV2ZX4B98F' }],
          [
            'script',
            {},
            "window.dataLayer = window.dataLayer || [];\nfunction gtag(){dataLayer.push(arguments);}\ngtag('js', new Date());\ngtag('config', 'G-ZV2ZX4B98F');",
          ],
        ],
      },
      // Markdown pages (src/pages/**/*.md), in the docs layout.
      sources: [
        markdown({
          layout: '/src/layouts/docs.tscl',
          // ::: tip / ::: warning blocks and > [!NOTE] alerts.
          container: { tag: 'callout', from: '@clarusjs/theme-docs/callout.tscl' },
          // A copy button on every code block.
          copy: { tag: 'copy', from: '@clarusjs/theme-docs/copy.tscl' },
          // ::: code-group blocks: several files (or versions) as tabs.
          codeGroups: { tag: 'codeTabs', from: '@clarusjs/theme-docs/code-tabs.tscl' },
          // Every page's frontmatter is checked (src/schemas.ts).
          schema: schemas,
          // `{zui-version}`: the latest zui release (src/zui-version.ts).
          use: [versionInPages],
        }),
      ],
    }),
    // Each page as markdown beside its HTML, llms.txt linking those, and pages.json (after the theme's llms.txt).
    markdownCopies(fileURLToPath(new URL('./src/pages', import.meta.url)), site),
  ],
})
