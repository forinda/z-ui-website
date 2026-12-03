// The rules every page follows that the build can't check. Run with `pnpm test`.
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { fileURLToPath } from 'node:url'
import { groups } from '../src/groups.ts'
import { linkProblems, mdUnder, orderProblems, pageProblems } from './rules.ts'

const PAGES = fileURLToPath(new URL('../src/pages/', import.meta.url))
const HOME = fileURLToPath(new URL('../src/pages/index.md', import.meta.url))
const BROKEN = fileURLToPath(new URL('./fixtures/docs/broken-page.md', import.meta.url))

const allGroups = Object.values(groups).flatMap((list) => list.map((g) => g.title))

/** Every page in a section: all but the home page, which is in none. */
const sectionPages = () => mdUnder(PAGES).filter((f) => f !== HOME)

test('the home page has a title and a description', () => {
  assert.deepEqual(pageProblems(HOME, null), [])
})

test('every page in a section has a title, a description, a known group and an order', () => {
  const files = sectionPages()
  assert.ok(files.length > 0, 'no pages found')
  for (const file of files) assert.deepEqual(pageProblems(file, allGroups), [], file)
})

test('pages are ordered 1..n within each group', () => {
  assert.deepEqual(orderProblems(sectionPages()), [])
})

test('every link to a page on this site points at a page that exists', () => {
  for (const file of mdUnder(PAGES)) assert.deepEqual(linkProblems(file, PAGES), [], file)
})

test('the rules catch a broken page', () => {
  const problems = [...pageProblems(BROKEN, allGroups), ...linkProblems(BROKEN, PAGES)].join('\n')
  for (const rule of ['title:', 'description:', 'group:', 'order:', 'link: /docs/no-such-page']) {
    assert.ok(problems.includes(rule), `expected "${rule}" in:\n${problems}`)
  }
})
