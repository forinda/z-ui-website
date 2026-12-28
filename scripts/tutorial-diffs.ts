// Each tutorial step's changes since the step before, as a diff the step's page shows ("What changed").
// `node scripts/tutorial-diffs.ts` writes code/tutorials/<name>/diffs/NN-slug.diff for every step after the first;
// `--check` (CI) fails when one is missing or out of date. Region markers (`// #region name`, which pages use to
// show parts of a file) are left out: they aren't code.
import { spawnSync } from 'node:child_process'
import {
  cpSync,
  existsSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  readdirSync,
  rmSync,
  statSync,
  writeFileSync,
} from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'

export const TUTORIALS = fileURLToPath(new URL('../code/tutorials/', import.meta.url))
/** What a step is made of; nothing else (a local .zig-cache, zig-pkg) is compared. */
const FILES = ['build.zig', 'build.zig.zon', 'src']
const marker = /^[ \t]*\/\/ #(end)?region\b.*\n/gm

const dirs = (path: string) =>
  existsSync(path)
    ? readdirSync(path)
        .filter((d) => statSync(join(path, d)).isDirectory())
        .sort()
    : []

/** A copy of `step`'s files without region markers, in `into`. */
function clean(step: string, into: string) {
  for (const f of FILES) {
    const from = join(step, f)
    if (!existsSync(from)) continue
    cpSync(from, join(into, f), { recursive: true })
  }
  const walk = (p: string): void => {
    if (statSync(p).isDirectory()) return readdirSync(p).forEach((n) => walk(join(p, n)))
    if (p.endsWith('.zig')) writeFileSync(p, readFileSync(p, 'utf8').replace(marker, ''))
  }
  if (existsSync(into)) walk(into)
}

/** The diff from step folder `prev` to `cur`, paths as a reader sees them (src/main.zig). */
export function diffStep(prev: string, cur: string): string {
  const scratch = mkdtempSync(join(tmpdir(), 'tutorial-diffs-'))
  try {
    clean(prev, join(scratch, 'a'))
    clean(cur, join(scratch, 'b'))
    mkdirSync(join(scratch, 'a'), { recursive: true })
    const r = spawnSync('git', ['diff', '--no-index', '--no-prefix', '--', 'a', 'b'], {
      cwd: scratch,
      encoding: 'utf8',
    })
    if (r.status !== 0 && r.status !== 1) throw new Error(`git diff ${prev} ${cur}: ${r.stderr}`)
    // git names the two sides a/… and b/…: the paths a reader sees are what follows.
    return r.stdout
      .replace(/^(diff --git |--- |\+\+\+ )[ab]\//gm, '$1')
      .replace(/^(diff --git \S+ )[ab]\//gm, '$1')
      .replace(/^index .*\n/gm, '')
  } finally {
    rmSync(scratch, { recursive: true, force: true })
  }
}

/** Every step's diff: [path of the .diff, its text]. */
export function allDiffs(root = TUTORIALS): [string, string][] {
  const out: [string, string][] = []
  for (const t of dirs(root)) {
    const steps = dirs(join(root, t, 'steps'))
    for (let i = 1; i < steps.length; i++) {
      const diff = diffStep(join(root, t, 'steps', steps[i - 1]!), join(root, t, 'steps', steps[i]!))
      out.push([join(root, t, 'diffs', `${steps[i]}.diff`), diff])
    }
  }
  return out
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const check = process.argv.includes('--check')
  let stale = 0
  for (const [path, text] of allDiffs()) {
    const now = existsSync(path) ? readFileSync(path, 'utf8') : null
    if (now === text) continue
    if (check) {
      console.error(`out of date: ${path} (run node scripts/tutorial-diffs.ts)`)
      stale++
    } else {
      mkdirSync(join(path, '..'), { recursive: true })
      writeFileSync(path, text)
      console.log(`wrote ${path}`)
    }
  }
  if (stale) process.exit(1)
}
