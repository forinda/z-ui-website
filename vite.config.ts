import { defineConfig } from 'vite'
import clarusjs from 'clarusjs/vite'
import markdown from '@clarusjs/content'
import { themeDocs } from '@clarusjs/theme-docs/vite.js'
import { schemas } from './src/schemas.ts'
import { sitemap, siteUrl } from './src/sitemap.ts'

// GitHub Pages serves the site under /z-ui-website/ (BASE in the deploy workflow); locally it's at /.
const base = process.env.BASE ?? '/'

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
          'z-ui: zui, a lean desktop UI framework written from scratch in Zig 0.17 (Wayland wire protocol, software renderer, own font engine), and swala, the code editor built on it.',
        site: siteUrl(base).replace(/\/$/, ''),
      },
    }),
    clarusjs({
      // Moving between pages swaps the page instead of reloading it.
      fragments: true,
      head: {
        titleTemplate: '%s · z-ui',
        tags: [['link', { rel: 'icon', href: '/logo.svg', type: 'image/svg+xml' }]],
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
        }),
      ],
    }),
    // sitemap.xml and robots.txt, once every page is built (src/sitemap.ts).
    sitemap(),
  ],
})
