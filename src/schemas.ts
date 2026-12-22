// Frontmatter rules for every page: markdown({ schema }) in vite.config.ts fails the build when one is broken.
import type { StandardSchema } from '@clarusjs/content'
import { groups, type SectionKey } from './groups.ts'

type Issue = { message: string; path: string[] }
type Data = Record<string, unknown>

const text = (d: Data, key: string, issues: Issue[]) => {
  if (typeof d[key] !== 'string' || !(d[key] as string).trim())
    issues.push({ message: 'Expected a non-empty string', path: [key] })
}

function schema(rules: (d: Data, issues: Issue[]) => void): StandardSchema<Data> {
  return {
    '~standard': {
      version: 1,
      vendor: 'z-ui-website',
      validate(value) {
        const d = (value ?? {}) as Data
        const issues: Issue[] = []
        rules(d, issues)
        return issues.length ? { issues } : { value: d }
      },
    },
  }
}

/** A page: a title, a description, one of its section's groups and a whole-number order within it. */
const page = (allowed: readonly string[]) => (d: Data, issues: Issue[]) => {
  text(d, 'title', issues)
  text(d, 'description', issues)
  if (!allowed.includes(d.group as string))
    issues.push({ message: `Expected one of: ${allowed.join(', ')}`, path: ['group'] })
  if (!Number.isInteger(d.order)) issues.push({ message: 'Expected a whole number', path: ['order'] })
}

/** The home page: a title and a description (it's in no section, so no group or order). */
const home = (d: Data, issues: Issue[]) => {
  text(d, 'title', issues)
  text(d, 'description', issues)
}

const section = (key: SectionKey) => schema(page(groups[key].map((g) => g.title)))

/** One schema per folder, keyed by the glob vite.config.ts applies it to (the first match wins). */
export const schemas = {
  'guide/**/*.md': section('guide'),
  'tutorials/**/*.md': section('tutorials'),
  'reference/**/*.md': section('reference'),
  'design/**/*.md': section('design'),
  'how-it-works/**/*.md': section('how-it-works'),
  'index.md': schema(home),
}
