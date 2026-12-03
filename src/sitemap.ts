// sitemap.xml and robots.txt for search engines, written at the end of `vite build` (vite.config.ts). The sitemap
// lists every page the build wrote (a folder of dist/client with an index.html) at its trailing-slash address, the one
// GitHub Pages answers 200 for (/design/features redirects to /design/features/). clarusjs has a sitemap of its own
// (its `site` option) but lists pages without the slash, so every URL in it would be a redirect.
// Sitemap protocol: https://www.sitemaps.org/protocol.html
import { existsSync, readdirSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import type { Plugin } from 'vite'

/** Where GitHub Pages serves the site; Vite's base (BASE) adds the path. */
export const ORIGIN = 'https://forinda.github.io'

/** The site's address under Vite's `base`, ending in /: https://forinda.github.io/z-ui-website/ for /z-ui-website/. */
export const siteUrl = (base: string) => new URL(base, ORIGIN).href

/** The routes of the pages built into `dir`: every folder holding an index.html, as /path/ (the home page is /). */
export function builtRoutes(dir: string, route = '/'): string[] {
  const entries = readdirSync(dir, { withFileTypes: true })
  const here = entries.some((e) => e.isFile() && e.name === 'index.html') ? [route] : []
  const below = entries
    .filter((e) => e.isDirectory())
    .flatMap((e) => builtRoutes(join(dir, e.name), `${route}${e.name}/`))
  return [...here, ...below].sort()
}

const escape = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')

/** The sitemap: one <url> per route, absolute under `site` (which ends in /). */
export function sitemapXml(site: string, routes: string[]): string {
  const urls = routes.map((route) => `  <url><loc>${escape(new URL(`.${route}`, site).href)}</loc></url>\n`)
  return `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls.join('')}</urlset>\n`
}

/** robots.txt: every crawler may read every page, and the sitemap is at `site`'s sitemap.xml. */
export const robotsTxt = (site: string) => `User-agent: *\nAllow: /\n\nSitemap: ${new URL('sitemap.xml', site).href}\n`

/** The Vite plugin: after clarusjs has built and prerendered every page, writes sitemap.xml and robots.txt beside
 * them. */
export function sitemap(): Plugin {
  return {
    name: 'z-ui:sitemap',
    buildApp: {
      order: 'post',
      async handler(builder) {
        const { root, base } = builder.config
        const out = resolve(root, builder.environments.client!.config.build.outDir)
        if (!existsSync(join(out, 'index.html'))) throw new Error(`sitemap: no pages built in ${out}`)
        const site = siteUrl(base)
        writeFileSync(join(out, 'sitemap.xml'), sitemapXml(site, builtRoutes(out)))
        writeFileSync(join(out, 'robots.txt'), robotsTxt(site))
      },
    },
  }
}
