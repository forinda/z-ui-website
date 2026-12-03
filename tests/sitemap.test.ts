// The sitemap and robots.txt (src/sitemap.ts): the real build, as deployed under /z-ui-website/, lists every page of
// src/pages at its trailing-slash address. Run with `pnpm test`.
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'
import { builtRoutes, robotsTxt, siteUrl, sitemapXml } from '../src/sitemap.ts'
import { mdUnder } from './rules.ts'

const ROOT = fileURLToPath(new URL('../', import.meta.url))
const PAGES = join(ROOT, 'src/pages')
const SITE = 'https://forinda.github.io/z-ui-website/'

/** A page's address on the deployed site: src/pages/design/features.md → …/design/features/, index.md → its folder. */
const urlOf = (file: string) => {
  const route = relative(PAGES, file)
    .replace(/\.md$/, '')
    .replace(/(^|\/)index$/, '')
  return SITE + (route ? `${route}/` : '')
}

const locs = (xml: string) => [...xml.matchAll(/<loc>([^<]*)<\/loc>/g)].map((m) => m[1]!).sort()

test('the site URL follows the base', () => {
  assert.equal(siteUrl('/z-ui-website/'), SITE)
  assert.equal(siteUrl('/'), 'https://forinda.github.io/')
})

test('built pages are listed at their trailing-slash address', () => {
  const dir = mkdtempSync(join(tmpdir(), 'sitemap-'))
  for (const page of ['', 'guide', 'guide/start', 'assets']) mkdirSync(join(dir, page), { recursive: true })
  for (const page of ['', 'guide', 'guide/start']) writeFileSync(join(dir, page, 'index.html'), '')
  writeFileSync(join(dir, 'assets', 'app.js'), '')
  assert.deepEqual(builtRoutes(dir), ['/', '/guide/', '/guide/start/'])
  assert.deepEqual(locs(sitemapXml(SITE, builtRoutes(dir))), [SITE, `${SITE}guide/`, `${SITE}guide/start/`])
})

test('the build writes a sitemap with every page, and robots.txt pointing at it', () => {
  execFileSync(join(ROOT, 'node_modules/.bin/vite'), ['build', '--logLevel', 'error'], {
    cwd: ROOT,
    env: { ...process.env, BASE: '/z-ui-website/' },
    stdio: ['ignore', 'ignore', 'inherit'],
  })
  const client = join(ROOT, 'dist/client')
  const expected = mdUnder(PAGES).map(urlOf).sort()
  assert.deepEqual(locs(readFileSync(join(client, 'sitemap.xml'), 'utf8')), expected)
  assert.equal(readFileSync(join(client, 'robots.txt'), 'utf8'), robotsTxt(SITE))
  assert.match(robotsTxt(SITE), /^Sitemap: https:\/\/forinda\.github\.io\/z-ui-website\/sitemap\.xml$/m)
})
