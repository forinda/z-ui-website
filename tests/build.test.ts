// The real build, as deployed at https://zui.forinda.org/ (one build: tests run their files in parallel): the sitemap and
// robots.txt clarusjs writes from its `site` option (vite.config.ts), listing every page of src/pages; and every page
// as markdown beside its HTML (llmstxt.org), llms.txt linking those copies, and pages.json (src/markdown-copies.ts).
// Run with `pnpm test`.
import { before, test } from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'
import { frontmatter, mdUnder } from './rules.ts'

const ROOT = fileURLToPath(new URL('../', import.meta.url))
const PAGES = join(ROOT, 'src/pages')
const SITE = 'https://zui.forinda.org/'
const CLIENT = join(ROOT, 'dist/client')

before(() => {
  execFileSync(join(ROOT, 'node_modules/.bin/vite'), ['build', '--logLevel', 'error'], {
    cwd: ROOT,
    // A version of its own, so the test sees the pages take it (src/zui-version.ts).
    env: { ...process.env, BASE: '/', ZUI_VERSION: 'v9.9.9' },
    stdio: ['ignore', 'ignore', 'inherit'],
  })
})

/** A page's route: src/pages/how-it-works/design/features.md → how-it-works/design/features, index.md → its folder. */
const routeOf = (file: string) =>
  relative(PAGES, file)
    .replace(/\.md$/, '')
    .replace(/(^|\/)index$/, '')

const locs = (xml: string) => [...xml.matchAll(/<loc>([^<]*)<\/loc>/g)].map((m) => m[1]!)

test('the build writes a sitemap with every page under the base, and robots.txt pointing at it', () => {
  const client = CLIENT
  const got = locs(readFileSync(join(client, 'sitemap.xml'), 'utf8'))
  for (const loc of got) assert.ok(loc.startsWith(SITE), loc)
  const routes = got.map((loc) => loc.slice(SITE.length).replace(/\/$/, '')).sort()
  assert.deepEqual(routes, mdUnder(PAGES).map(routeOf).sort())
  assert.match(
    readFileSync(join(client, 'robots.txt'), 'utf8'),
    /^Sitemap: https:\/\/zui\.forinda\.org\/sitemap\.xml$/m,
  )
})

const SITE_MD = SITE.replace(/\/$/, '')
/** A page's copy: src/pages/how-it-works/design/features.md → how-it-works/design/features.md, a folder's index.md stays index.md. */
const copyOf = (file: string) => relative(PAGES, file)

test('the build writes 404.html at the root for addresses the site has no page for, and lists it nowhere', () => {
  const page = readFileSync(join(CLIENT, '404.html'), 'utf8')
  assert.match(page, /<title>Page not found · [^<]+<\/title>/)
  assert.match(page, /<h1>Page not found<\/h1>/)
  assert.doesNotMatch(readFileSync(join(CLIENT, 'sitemap.xml'), 'utf8'), /404/)
  assert.doesNotMatch(readFileSync(join(CLIENT, 'llms.txt'), 'utf8'), /404/)
})

test('the build writes each page as markdown, pages.json listing them, and llms.txt linking them', () => {
  const files = mdUnder(PAGES)
  for (const file of files) {
    const fm = frontmatter(readFileSync(file, 'utf8'))
    const out = join(CLIENT, copyOf(file))
    assert.ok(existsSync(out), `no ${copyOf(file)}`)
    const md = readFileSync(out, 'utf8')
    assert.ok(md.startsWith(`# ${fm.title}\n\n${fm.description}\n`), `${copyOf(file)} starts: ${md.slice(0, 80)}`)
    assert.ok(
      !md
        .split('\n')
        .slice(0, 6)
        .some((l) => /^(title|group|order): /.test(l)),
      `${copyOf(file)} keeps its frontmatter`,
    )
  }

  // Links made absolute under the base.
  const features = readFileSync(join(CLIENT, 'how-it-works/design/features.md'), 'utf8')
  assert.match(features, /\]\(https:\/\/zui\.forinda\.org\/how-it-works\/design\/roadmap\)/)
  assert.doesNotMatch(features, /\]\(\/(?!\/)/)

  const pages = JSON.parse(readFileSync(join(CLIENT, 'pages.json'), 'utf8')) as {
    path: string
    title: string
    description: string
    group: string | null
    markdown: string
  }[]
  assert.equal(pages.length, files.length)
  for (const file of files) {
    const fm = frontmatter(readFileSync(file, 'utf8'))
    const entry = pages.find((p) => p.markdown === `${SITE_MD}/${copyOf(file)}`)
    assert.ok(entry, `pages.json lacks ${copyOf(file)}`)
    assert.equal(entry.title, fm.title)
    assert.equal(entry.description, fm.description)
    assert.equal(entry.group, fm.group ?? null)
  }
  assert.deepEqual(
    pages.find((p) => p.path === '/how-it-works/design/features'),
    {
      path: '/how-it-works/design/features',
      title: 'Features',
      description: frontmatter(readFileSync(join(PAGES, 'how-it-works/design/features.md'), 'utf8')).description,
      group: 'Decisions and plan',
      markdown: `${SITE_MD}/how-it-works/design/features.md`,
    },
  )

  // llms.txt links the copies, each one written.
  const links = [...readFileSync(join(CLIENT, 'llms.txt'), 'utf8').matchAll(/\]\(([^)]+)\)/g)].map((m) => m[1]!)
  assert.ok(links.length > 10)
  for (const link of links) {
    assert.ok(link.startsWith(`${SITE_MD}/`) && link.endsWith('.md'), link)
    assert.ok(existsSync(join(CLIENT, link.slice(SITE_MD.length + 1))), link)
  }
})

test('a copy leaves links inside code alone and makes reference links absolute', async () => {
  const { copyOf } = await import('../src/markdown-copies.ts')
  const page =
    '---\ntitle: "T"\ndescription: "D"\n---\n\n# T\n\nSee [a](/a) and [b][b].\n\n```md\n[c](/c)\n```\n\n[b]: /b\n'
  assert.equal(
    copyOf(page, 'https://x.test/base'),
    '# T\n\nD\n\nSee [a](https://x.test/base/a) and [b][b].\n\n```md\n[c](/c)\n```\n\n[b]: https://x.test/base/b\n',
  )
})

test('a copy holds the code its snippets name, not their directives', async () => {
  const { outsideFences } = await import('../src/markdown-copies.ts')
  // Directives left outside fenced code (an example inside one stays as written).
  const unresolved = (md: string) => {
    let found = false
    outsideFences(md, (line) => ((found ||= /^[ \t]*<<<[ \t]+@\//.test(line)), line))
    return found
  }
  const md = readFileSync(join(CLIENT, 'guide/external-data.md'), 'utf8')
  assert.ok(!unresolved(md))
  // database.zig's `driver` region, without its markers, in a zig fence.
  assert.match(md, /^```zig\n[^`]*pub const Driver = struct/m)
  assert.doesNotMatch(md, /#region|#endregion/)
  for (const file of mdUnder(PAGES)) {
    assert.ok(!unresolved(readFileSync(join(CLIENT, copyOf(file)), 'utf8')), copyOf(file))
  }
})

test("snippets: fenced examples kept as written, fences closed only by their own kind, the wrapper longer than the code's backticks", async () => {
  const { withSnippets } = await import('../src/markdown-copies.ts')
  const root = mkdtempSync(join(tmpdir(), 'snippets-'))
  try {
    writeFileSync(join(root, 'a.zig'), '// #region r\nconst a = 1;\n// #endregion r\n')
    writeFileSync(join(root, 'b.md'), 'Text\n\n```zig\nx\n```\n')
    // A four-backtick fence holding a three-backtick one and a directive naming no file: all kept.
    const fenced = '````md\n```\n<<< @/missing.zig\n```\n````\n'
    assert.equal(withSnippets(fenced, root), fenced)
    // Tildes closed only by tildes; an indented fence; one never closed runs to the end.
    assert.equal(withSnippets('~~~\n```\n<<< @/missing.zig\n~~~\n', root), '~~~\n```\n<<< @/missing.zig\n~~~\n')
    assert.equal(withSnippets('   ```\n<<< @/missing.zig\n', root), '   ```\n<<< @/missing.zig\n')
    // Outside fences: expanded, the region alone.
    assert.equal(withSnippets('<<< @/a.zig#r\n', root), '```zig\nconst a = 1;\n```\n')
    // A snippet with a fence of its own: the wrapper longer than it.
    assert.equal(withSnippets('<<< @/b.md [b.md]\n', root), '````md b.md\nText\n\n```zig\nx\n```\n````\n')
  } finally {
    rmSync(root, { recursive: true, force: true })
  }
})

test("the pages name zui's latest release from ZUI_VERSION: the HTML, the markdown copies and llms-full.txt; no placeholder left", () => {
  const html = readFileSync(join(CLIENT, 'guide/getting-started.html'), 'utf8')
  assert.match(html, /z-ui#v9\.9\.9/)
  assert.match(readFileSync(join(CLIENT, 'guide/getting-started.md'), 'utf8'), /z-ui#v9\.9\.9/)
  assert.match(readFileSync(join(CLIENT, 'index.md'), 'utf8'), /z-ui#v9\.9\.9/)
  assert.match(readFileSync(join(CLIENT, 'index.html'), 'utf8'), />zui v9\.9\.9</)
  for (const name of ['llms.txt', 'llms-full.txt', 'index.html', 'guide/getting-started.md']) {
    const path = join(CLIENT, name)
    if (existsSync(path)) assert.doesNotMatch(readFileSync(path, 'utf8'), /\{zui-version\}/, name)
  }
})
