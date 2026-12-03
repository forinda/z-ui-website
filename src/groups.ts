// The site's sections and each one's sidebar groups, in order. src/sidebar.ts builds the sidebar from them;
// src/schemas.ts only accepts a section's group titles in the `group` of its pages, so a typo fails the build. A
// section holds the pages under src/pages/<key>/; the home page (src/pages/index.md) is in none of them. A section's
// link is its first page: its first group's page with order 1.
import type { GroupIcon } from '@clarusjs/theme-docs/nav.ts'

type G = readonly { title: string; icon: GroupIcon }[]

export const sections = {
  guide: 'Guide',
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
  // What z-ui is for and why, and what comes next.
  design: [{ title: 'Decisions and plan', icon: 'book' }],
  // zui's layers bottom up, then swala's editor core, then the tools that drive a running app.
  'how-it-works': [
    { title: 'Layers', icon: 'layers' },
    { title: 'swala', icon: 'code' },
    { title: 'Tools', icon: 'terminal' },
  ],
} as const satisfies Record<SectionKey, G>
