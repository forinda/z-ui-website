// The site's sections and each one's sidebar groups, in order. src/sidebar.ts builds the sidebar from them;
// src/schemas.ts only accepts a section's group titles in the `group` of its pages, so a typo fails the build. A
// section holds the pages under src/pages/<key>/; the home page (src/pages/index.md) is in none of them. A section's
// link is its first page: its first group's page with order 1.
import type { GroupIcon } from '@clarusjs/theme-docs/nav.ts'

type G = readonly { title: string; icon: GroupIcon }[]

export const sections = {
  guide: 'Guide',
  tutorials: 'Tutorials',
  reference: 'Reference',
  design: 'Design',
  'how-it-works': 'How it works',
} as const

export type SectionKey = keyof typeof sections

export const groups = {
  // Getting going, then working on z-ui and its docs.
  guide: [
    { title: 'Start', icon: 'rocket' },
    { title: 'Contributing', icon: 'wrench' },
  ],
  // Apps built step by step, one group per tutorial; each step's code is a project in code/tutorials/<name>/steps/.
  tutorials: [{ title: 'Tasks: an issue tracker', icon: 'form' }],
  // One page per concept and per family of widgets: the smallest example, every option with a picture drawn by
  // z-ui's `zig build docs-shots`, how it combines, its limits.
  reference: [
    { title: 'Concepts', icon: 'box' },
    { title: 'Widgets', icon: 'pointer' },
  ],
  // What z-ui is for and why, and what comes next.
  design: [{ title: 'Decisions and plan', icon: 'book' }],
  // zui's layers bottom up, then the tools that drive a running app. swala's pages are on swala.forinda.org.
  'how-it-works': [
    { title: 'Layers', icon: 'layers' },
    { title: 'Tools', icon: 'terminal' },
  ],
} as const satisfies Record<SectionKey, G>
