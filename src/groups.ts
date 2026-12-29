// The site's sections and each one's sidebar groups, in order. src/sidebar.ts builds the sidebar from them;
// src/schemas.ts only accepts a section's group titles in the `group` of its pages, so a typo fails the build. A
// section holds the pages under src/pages/<key>/; the home page (src/pages/index.md) is in none of them. A section's
// link is its first page: its first group's page with order 1.
import type { GroupIcon } from '@clarusjs/theme-docs/nav.ts'

type G = readonly { title: string; icon: GroupIcon }[]

export const sections = {
  guide: 'Guide',
  reference: 'Reference',
  'how-it-works': 'How it works',
} as const

export type SectionKey = keyof typeof sections

export const groups = {
  // Getting going; apps built step by step (guide/tutorials/, one group per tutorial, each step's code a project in
  // code/tutorials/<name>/steps/); what z-ui is for and what comes next (guide/design/); then working on z-ui and its
  // docs.
  guide: [
    { title: 'Start', icon: 'rocket' },
    { title: 'Tasks: an issue tracker', icon: 'form' },
    { title: 'Decisions and plan', icon: 'book' },
    { title: 'Contributing', icon: 'wrench' },
  ],
  // One page per concept and per family of widgets: the smallest example, every option with a picture drawn by
  // z-ui's `zig build docs-shots`, how it combines, its limits.
  reference: [
    { title: 'Concepts', icon: 'box' },
    { title: 'Widgets', icon: 'pointer' },
  ],
  // zui's layers bottom up, then the tools that drive a running app. swala's pages are on swala.forinda.org.
  'how-it-works': [
    { title: 'Layers', icon: 'layers' },
    { title: 'Tools', icon: 'terminal' },
  ],
} as const satisfies Record<SectionKey, G>
