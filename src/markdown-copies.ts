// Every page published as markdown beside its HTML, as llmstxt.org proposes: a tool reads one page, not all of
// llms-full.txt. At build, after the theme wrote llms.txt: `<page>.md` for each src/pages/**/*.md (its title and
// description as a heading and a line, then its body as written, its `<<< @/file#region` snippets filled in as fenced
// code, links made absolute under the base), llms.txt's links
// pointed at those copies, and pages.json listing every page for the MCP server (z-ui #778).
import { mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs'
import { dirname, join, relative, resolve } from 'node:path'
import type { Plugin } from 'vite'
import { withVersion } from './zui-version.ts'

/** One entry of pages.json. */
export type PageEntry = {
  /** Its route under the base: `/how-it-works/design/features`, `/` for the home page, `/how-it-works/design` for a folder's index. */
  path: string
  title: string
  description: string
  group: string | null
  /** Its markdown copy's URL. */
  markdown: string
}

const mdUnder = (dir: string): string[] =>
  readdirSync(dir).flatMap((name) => {
    const path = join(dir, name)
    if (statSync(path).isDirectory()) return mdUnder(path)
    return name.endsWith('.md') ? [path] : []
  })

/** Frontmatter as key -> string, quotes removed (src/schemas.ts checks it at build). */
const frontmatter = (text: string) => {
  const out: Record<string, string> = {}
  for (const line of (text.match(/^---\r?\n([\s\S]*?)\r?\n---/)?.[1] ?? '').split(/\r?\n/)) {
    const kv = line.match(/^([a-z]+):\s*(.*)$/)
    if (kv) out[kv[1]!] = kv[2]!.replace(/^"(.*)"$/, '$1').replaceAll('\\"', '"')
  }
  return out
}

const MARKER = /^[ \t]*(?:\/\/|#|<!--)?[ \t]*#(end)?region\b/

/** Each line of `md` outside fenced code given to `fn`, fenced lines kept as they are (CommonMark's rules: a fence
 * opens with three or more backticks or tildes indented at most three spaces; it closes on a line of the same
 * character, at least as many, indented at most three, nothing after but spaces; one never closed runs to the end). */
export function outsideFences(md: string, fn: (line: string) => string): string {
  let fence: { char: string; len: number } | null = null
  return md
    .split('\n')
    .map((line) => {
      if (fence) {
        const close = /^ {0,3}(`{3,}|~{3,})[ \t]*$/.exec(line)
        if (close && close[1]![0] === fence.char && close[1]!.length >= fence.len) fence = null
        return line
      }
      const open = /^ {0,3}(`{3,}|~{3,})/.exec(line)
      if (open && !(open[1]![0] === '`' && line.slice(open[0].length).includes('`'))) {
        fence = { char: open[1]![0]!, len: open[1]!.length }
        return line
      }
      return fn(line)
    })
    .join('\n')
}

const SNIPPET = /^[ \t]*<<<[ \t]+@\/(\S+?)(?:#([\w-]+))?(?:\{[^}]*\})?(?:[ \t]+\[([^\]]+)\])?[ \t]*$/

/** `<<< @/path#region` lines outside fenced code made the fenced code they name, as the site's pages show it: the
 * region's lines between `#region name` and `#endregion name` (a file whole without one), markers dropped, indentation
 * taken off; a `[title]` after the language; the fence longer than any run of backticks in the code. */
export function withSnippets(md: string, root: string): string {
  return outsideFences(md, (line) => {
    const m = SNIPPET.exec(line)
    if (!m) return line
    const [, path, name, title] = m as unknown as [string, string, string | undefined, string | undefined]
    let lines = readFileSync(resolve(root, path), 'utf8').replace(/\n$/, '').split('\n')
    if (name) {
      const start = lines.findIndex((l) => new RegExp(`#region[ \\t]+${name}[ \\t]*$`).test(l))
      const end = lines.findIndex((l, k) => k > start && new RegExp(`#endregion[ \\t]+${name}[ \\t]*$`).test(l))
      if (start === -1) throw new Error(`<<< @/${path}#${name}: no such region`)
      lines = lines.slice(start + 1, end === -1 ? undefined : end)
    }
    lines = lines.filter((l) => !MARKER.test(l))
    const indent = Math.min(...lines.filter((l) => l.trim()).map((l) => /^[ \t]*/.exec(l)![0].length))
    const code = lines.map((l) => l.slice(Number.isFinite(indent) ? indent : 0)).join('\n')
    const lang = /\.([\w-]+)$/.exec(path)?.[1] ?? 'text'
    const ticks = '`'.repeat(Math.max(3, ...(code.match(/`+/g) ?? []).map((t) => t.length + 1)))
    return ticks + lang + (title ? ` ${title}` : '') + '\n' + code + '\n' + ticks
  })
}

/** Links to our pages (`](/x)`, `]: /x`) made absolute under `site`, outside fenced code. */
const absolute = (md: string, site: string) =>
  md
    .split(/^((?:```|~~~)[\s\S]*?^(?:```|~~~))/m)
    .map((part, i) =>
      i % 2 ? part : part.replace(/\]\(\/(?!\/)/g, `](${site}/`).replace(/^(\[[^\]]+\]:\s*)\/(?!\/)/gm, `$1${site}/`),
    )
    .join('')

/** A page's copy: its body without frontmatter, leading imports or its own `# ` title, under its title and description. */
export function copyOf(text: string, site: string): string {
  const fm = frontmatter(text)
  const body = text
    .replace(/^---\r?\n[\s\S]*?\r?\n---\r?\n?/, '')
    .replace(/^(?:[ \t]*(?:@import\b[^\n]*)?\r?\n)+/, '')
    .replace(/^# [^\n]*\n+/, '')
    .trim()
  return `# ${fm.title}\n\n${fm.description}\n\n${absolute(body, site)}\n`
}

/** The plugin: `site` is the site's URL with its base, no trailing slash. */
export function markdownCopies(pages: string, site: string): Plugin {
  return {
    name: 'z-ui-website:markdown-copies',
    buildApp: {
      order: 'post',
      async handler(builder) {
        const out = join(builder.config.root, builder.environments.client!.config.build.outDir)
        const entries: PageEntry[] = []
        const byUrl = new Map<string, string>()
        for (const file of mdUnder(pages).sort()) {
          const name = relative(pages, file).replaceAll('\\', '/')
          const text = withVersion(readFileSync(file, 'utf8'))
          const fm = frontmatter(text)
          const target = join(out, name)
          mkdirSync(dirname(target), { recursive: true })
          writeFileSync(target, copyOf(withSnippets(text, builder.config.root), site))
          const path = '/' + name.replace(/\.md$/, '').replace(/(^|\/)index$/, '')
          const markdown = `${site}/${name}`
          byUrl.set(site + path.replace(/\/$/, ''), markdown)
          entries.push({ path, title: fm.title!, description: fm.description!, group: fm.group ?? null, markdown })
        }
        writeFileSync(join(out, 'pages.json'), JSON.stringify(entries, null, 2) + '\n')
        const llms = join(out, 'llms.txt')
        const txt = readFileSync(llms, 'utf8').replace(/\]\(([^)]+)\)/g, (m, url: string) => {
          const md = byUrl.get(url.replace(/\/$/, ''))
          return md ? `](${md})` : m
        })
        writeFileSync(llms, txt)
        // The theme's llms-full.txt holds every page as written: the release put in there too.
        const full = join(out, 'llms-full.txt')
        writeFileSync(full, withVersion(readFileSync(full, 'utf8')))
      },
    },
  }
}
