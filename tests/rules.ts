// The rules every page follows (tests/pages.test.ts runs them on src/pages, section by section, and on broken
// fixtures).
import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs'
import { join } from 'node:path'

/** Every .md file under `dir`, as absolute paths. */
export function mdUnder(dir: string): string[] {
  if (!existsSync(dir)) return []
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name)
    if (statSync(path).isDirectory()) return mdUnder(path)
    return name.endsWith('.md') ? [path] : []
  })
}

/** A page's frontmatter as plain key -> string (quotes removed). */
export function frontmatter(text: string): Record<string, string> {
  const m = text.match(/^---\n([\s\S]*?)\n---/)
  const out: Record<string, string> = {}
  for (const line of (m?.[1] ?? '').split('\n')) {
    const kv = line.match(/^([a-z]+):\s*(.*)$/)
    if (kv) out[kv[1]!] = kv[2]!.replace(/^"(.*)"$/, '$1')
  }
  return out
}

const body = (text: string) => text.replace(/^---\n[\s\S]*?\n---\n/, '')
/** The body without fenced code (links inside code samples aren't links). */
const prose = (text: string) => text.replace(/^(```|~~~)[\s\S]*?^\1/gm, '')

/** What's wrong with one page's frontmatter (empty: nothing). `groups`: the groups its section allows, or null for
 * the home page, which is in no section and needs only a title and a description. */
export function pageProblems(file: string, groups: readonly string[] | null): string[] {
  const fm = frontmatter(readFileSync(file, 'utf8'))
  const problems: string[] = []
  for (const key of ['title', 'description'] as const) if (!fm[key]?.trim()) problems.push(`${key}: missing or empty`)
  if (groups === null) return problems
  if (!groups.includes(fm.group ?? '')) problems.push(`group: "${fm.group}" is not one of ${groups.join(', ')}`)
  if (!/^\d+$/.test(fm.order ?? '')) problems.push(`order: "${fm.order}" is not a whole number`)
  return problems
}

/** Links to this site (`](/...)`) with neither a page under `pagesDir` nor a file under `publicDir` (images). */
export function linkProblems(file: string, pagesDir: string, publicDir: string): string[] {
  return [...prose(body(readFileSync(file, 'utf8'))).matchAll(/\]\((\/[^)#\s]*)/g)]
    .map((m) => m[1]!.replace(/\/$/, ''))
    .filter((route) => {
      const page = route === '' ? 'index' : route.slice(1)
      if (/\.\w+$/.test(page)) return !existsSync(join(publicDir, page))
      return !existsSync(join(pagesDir, `${page}.md`)) && !existsSync(join(pagesDir, page, 'index.md'))
    })
    .map((route) => `link: ${route} has no page or file`)
}

/** Pages of each group ordered 1..n with no gaps or repeats. */
export function orderProblems(files: string[]): string[] {
  const byGroup = new Map<string, number[]>()
  for (const f of files) {
    const fm = frontmatter(readFileSync(f, 'utf8'))
    byGroup.set(fm.group ?? '', [...(byGroup.get(fm.group ?? '') ?? []), Number(fm.order)])
  }
  return [...byGroup].flatMap(([group, orders]) => {
    const sorted = [...orders].sort((a, b) => a - b)
    return sorted.every((o, i) => o === i + 1)
      ? []
      : [`order: ${group} is ordered [${sorted.join(', ')}], expected 1..${sorted.length}`]
  })
}

/** The Features page's status labels: `<span class="status KIND">Label</span>` with a known kind and its own label. */
export const STATUSES: Record<string, string> = {
  done: 'Done',
  partial: 'Partial',
  planned: 'Planned',
  'not-planned': 'Not planned yet',
}

/** Status labels on a page whose kind is unknown or whose text isn't its kind's label. */
export function statusProblems(file: string): string[] {
  return [...prose(body(readFileSync(file, 'utf8'))).matchAll(/<span class="status ([^"]*)">([^<]*)<\/span>/g)]
    .filter((m) => STATUSES[m[1]!] !== m[2])
    .map((m) => `status: "${m[1]}" labelled "${m[2]}"`)
}
