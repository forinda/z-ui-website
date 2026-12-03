// The site's sections and each one's sidebar groups, in order. src/sidebar.ts builds the sidebar from them;
// src/schemas.ts only accepts these titles in a page's `group`, so a typo fails the build. A section holds the pages
// under src/pages/<key>/; the home page (src/pages/index.md) is in none of them.
import type { GroupIcon } from '@clarusjs/theme-docs/nav.ts'

type G = readonly { title: string; icon: GroupIcon }[]

export const sections = {
  docs: 'Docs',
} as const

export type SectionKey = keyof typeof sections

export const groups = {
  docs: [{ title: 'How it works', icon: 'layers' }],
} as const satisfies Record<SectionKey, G>
