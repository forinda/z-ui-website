// This site's navigation and theme settings: what @clarusjs/theme-docs shows in the header, sidebar and footer.
import { pagesNav, type ThemeConfig } from '@clarusjs/theme-docs/nav.ts'
import pages from 'virtual:theme-docs/pages'
import { sidebar } from './sidebar.ts'

export const sections = pagesNav(sidebar, pages)

export const theme: ThemeConfig = {
  brand: { text: 'z-ui', logo: '/logo.svg' },
  sections,
  menuLinks: [
    ...sections.map((s) => ({ label: s.title, href: s.href })),
    // zui's API reference: Zig autodoc, published from the z-ui repo (`zig build docs`).
    { label: 'API reference', href: 'https://forinda.github.io/z-ui/' },
  ],
  search: true,
  viewTransitions: true,
  pages,
  // The framework's source, issues and milestones.
  social: [{ label: 'GitHub', href: 'https://github.com/forinda/z-ui', icon: 'github' }],
  footer: 'z-ui: a desktop UI framework in Zig, built from the ground up, and swala, the editor that drives it.',
}
