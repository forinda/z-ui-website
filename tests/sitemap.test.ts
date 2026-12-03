// The sitemap and robots.txt clarusjs writes from its `site` option (vite.config.ts): the real build, as deployed
// under /z-ui-website/, lists every page of src/pages. Run with `pnpm test`.
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'
import { mdUnder } from './rules.ts'

const ROOT = fileURLToPath(new URL('../', import.meta.url))
const PAGES = join(ROOT, 'src/pages')
const SITE = 'https://forinda.github.io/z-ui-website/'

/** A page's route: src/pages/design/features.md → design/features, index.md → its folder. */
const routeOf = (file: string) =>
  relative(PAGES, file)
    .replace(/\.md$/, '')
    .replace(/(^|\/)index$/, '')

const locs = (xml: string) => [...xml.matchAll(/<loc>([^<]*)<\/loc>/g)].map((m) => m[1]!)

test('the build writes a sitemap with every page under the base, and robots.txt pointing at it', () => {
  execFileSync(join(ROOT, 'node_modules/.bin/vite'), ['build', '--logLevel', 'error'], {
    cwd: ROOT,
    env: { ...process.env, BASE: '/z-ui-website/' },
    stdio: ['ignore', 'ignore', 'inherit'],
  })
  const client = join(ROOT, 'dist/client')
  const got = locs(readFileSync(join(client, 'sitemap.xml'), 'utf8'))
  for (const loc of got) assert.ok(loc.startsWith(SITE), loc)
  const routes = got.map((loc) => loc.slice(SITE.length).replace(/\/$/, '')).sort()
  assert.deepEqual(routes, mdUnder(PAGES).map(routeOf).sort())
  assert.match(
    readFileSync(join(client, 'robots.txt'), 'utf8'),
    /^Sitemap: https:\/\/forinda\.github\.io\/z-ui-website\/sitemap\.xml$/m,
  )
})
