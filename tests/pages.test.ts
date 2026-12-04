// The rules every page follows that the build can't check. Run with `pnpm test`.
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { fileURLToPath } from 'node:url'
import { join } from 'node:path'
import { readFileSync } from 'node:fs'
import { groups, sections, type SectionKey } from '../src/groups.ts'
import { frontmatter, linkProblems, mdUnder, orderProblems, pageProblems, statusProblems } from './rules.ts'

const PAGES = fileURLToPath(new URL('../src/pages/', import.meta.url))
const PUBLIC = fileURLToPath(new URL('../public/', import.meta.url))
const HOME = fileURLToPath(new URL('../src/pages/index.md', import.meta.url))
const BROKEN = fileURLToPath(new URL('./fixtures/guide/broken-page.md', import.meta.url))
const GAP = fileURLToPath(new URL('./fixtures/order/', import.meta.url))
const STATUS = fileURLToPath(new URL('./fixtures/status.md', import.meta.url))

const keys = Object.keys(sections) as SectionKey[]
const titles = (key: SectionKey) => groups[key].map((g) => g.title)
/** The pages of one section: every .md under src/pages/<key>/. */
const pagesOf = (key: SectionKey) => mdUnder(join(PAGES, key))

test('the home page has a title and a description', () => {
  assert.deepEqual(pageProblems(HOME, null), [])
})

test('every page is the home page or in a section', () => {
  const inSections = new Set(keys.flatMap(pagesOf))
  const stray = mdUnder(PAGES).filter((f) => f !== HOME && !inSections.has(f))
  assert.deepEqual(stray, [])
})

test("every page in a section has a title, a description, one of its own section's groups and an order", () => {
  for (const key of keys) {
    const files = pagesOf(key)
    assert.ok(files.length > 0, `section ${key} has no pages`)
    for (const file of files) assert.deepEqual(pageProblems(file, titles(key)), [], file)
  }
})

test('pages are ordered 1..n within each group, and every group has pages', () => {
  for (const key of keys) {
    const files = pagesOf(key)
    assert.deepEqual(orderProblems(files), [], key)
    const used = new Set(files.map((f) => frontmatter(readFileSync(f, 'utf8')).group))
    for (const title of titles(key)) assert.ok(used.has(title), `group ${key}/${title} has no pages`)
  }
})

test('every link to a page on this site points at a page that exists', () => {
  for (const file of mdUnder(PAGES)) assert.deepEqual(linkProblems(file, PAGES, PUBLIC), [], file)
})

test('the rules catch a broken page', () => {
  const problems = [...pageProblems(BROKEN, titles('guide')), ...linkProblems(BROKEN, PAGES, PUBLIC)].join('\n')
  for (const rule of [
    'title:',
    'description:',
    'group:',
    'order:',
    'link: /guide/no-such-page',
    'link: /no-such-image.png',
  ]) {
    assert.ok(problems.includes(rule), `expected "${rule}" in:\n${problems}`)
  }
  assert.ok(!problems.includes('/logo.svg'), problems)
})

test("the rules catch a page in another section's group", () => {
  const problems = pageProblems(join(GAP, 'first.md'), titles('guide')).join('\n')
  assert.ok(problems.includes('group: "Layers"'), problems)
})

test("the rules catch a gap in a group's order", () => {
  assert.deepEqual(orderProblems(mdUnder(GAP)), ['order: Layers is ordered [1, 3], expected 1..2'])
})

test('status labels use the Features vocabulary', () => {
  for (const file of mdUnder(PAGES)) assert.deepEqual(statusProblems(file), [], file)
})

test('the rules catch an unknown or mislabelled status', () => {
  assert.deepEqual(statusProblems(STATUS), ['status: "done" labelled "Finished"', 'status: "wip" labelled "WIP"'])
})
