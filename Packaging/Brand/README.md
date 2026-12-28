# Brand assets

| File | Use |
| --- | --- |
| `AppIcon.png` | Master of the color icon, on a transparent background and without a shadow |
| `AppIcon-small.svg` | Simplified icon for 16 and 32 px, where the master turns to noise |
| `BrandMark.svg` | One-color mark. Its `cutouts` path is unfilled, so the gaps are transparent |

## Replacing the icon

Replace `AppIcon.png`, then run `Scripts/generate-icon Packaging/AppIcon.icns`. Any resolution works, but the art should
be at least 844 px tall. Transparent margins are trimmed. The script adds the shadow and places the art on the icon grid.
Delete `AppIcon-small.svg` to use the master at every size.

## Where the art comes from

- `AppIcon.png` is the icon in `docs/brand/full-logo.png`, enlarged 1.45 times. Its & is painted out and replaced by the n
  traced from `docs/brand/visual-language.png`, whose own icon is a quarter smaller. The outline is a fitted curve.
- `BrandMark.svg` is fitted to `docs/brand/monochrome-mark.png`. `BrandMark.swift` embeds the same paths, and a test keeps
  the two in step.
- The menu bar icon is drawn in `MenuBarMark.swift`.
