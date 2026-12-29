// The latest zui release the pages name: `{zui-version}` in a page (its text and its code blocks) is replaced at build
// by ZUI_VERSION (.github/workflows/pages.yml reads the latest release before it builds, and builds again every day),
// else by `fallback`, the release when this was last written (a local build).

/** What a page writes for the release. */
export const token = '{zui-version}'

/** The release a build without ZUI_VERSION names. */
export const fallback = 'v0.18.0'

const given = process.env.ZUI_VERSION ?? ''

/** The release the pages name: ZUI_VERSION when it is one (`v1.2.3`), else `fallback`. */
export const zuiVersion = /^v\d+\.\d+\.\d+$/.test(given) ? given : fallback

/** `text` with the release in place of every `{zui-version}`. */
export const withVersion = (text: string) => text.replaceAll(token, zuiVersion)

/** A markdown-it plugin: the release put in before the page is parsed, so code blocks have it too. */
export function versionInPages(md: {
  core: { ruler: { before: (at: string, name: string, rule: (state: { src: string }) => void) => void } }
}) {
  md.core.ruler.before('normalize', 'zui-version', (state) => {
    state.src = withVersion(state.src)
  })
}
