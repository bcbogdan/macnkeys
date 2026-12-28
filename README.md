<p align="center">
  <img src="docs/brand/app-icon.png" alt="" width="128" height="128">
</p>

<h1 align="center">Mac n Keys</h1>

A macOS 13+ menu bar app that binds global or per-app keyboard shortcuts to actions: open an app or URL, arrange windows, control Spotify, take screenshots. It also remaps keys, such as Caps Lock to Escape.

## Install

With Homebrew, on Apple silicon:

```sh
brew install --cask bcbogdan/tap/macnkeys
```

### From source

Needs Xcode or its command line tools.

```sh
Scripts/install-app          # build, sign, copy to /Applications
Scripts/install-app --user   # ~/Applications instead
Scripts/install-app --quit   # quit a running Mac n Keys or Mackeys first
```

Neither script launches the app. `Scripts/build-app` only builds `dist/MacNKeys.app`.

macOS ties permissions to the bundle ID and signature. The build signs with your Apple Development certificate, so permissions survive rebuilds. Without one it signs ad hoc, and you have to grant them again after each rebuild. If you have several certificates, set `MACNKEYS_SIGN_IDENTITY`. If macOS asks for keychain access, choose Always Allow. Other options are in `Scripts/build-app --help`.

### Upgrading from Mackeys

Mac n Keys is the new name of Mackeys. macOS treats it as a different app.

```sh
Scripts/install-app --quit                # quits Mackeys, keeps Mackeys.app
Scripts/install-app --quit --remove-old   # also deletes Mackeys.app
```

- **Permissions have to be granted again**, because the bundle ID changed. You can remove the Mackeys entries.
- Turn off Mackeys in System Settings > General > Login Items, and turn on Open Mac n Keys at login in Settings.
- On first launch, `~/.config/mackeys/config.json` is copied to `~/.config/macnkeys/config.json`. The old file is never changed. If it, or its folder, is a symlink, the new one links to the same file, so both apps share it.
- Do not run both: they would react to the same shortcuts. Mac n Keys asks you to quit Mackeys before it starts.

## Permissions

Grant these in System Settings > Privacy & Security. Plain shortcuts need none of them.

| Permission | Needed for |
| --- | --- |
| Accessibility | Moving and resizing windows; remapping key combinations |
| Input Monitoring | Remapping character keys on macOS 14.2 or later |
| Screen Recording | Area, window and screen screenshots |
| Automation > Spotify | Spotify actions; macOS asks on first use |

If a permission is on but has no effect, usually after the signature changed, remove Mac n Keys from that list and add it again.

## Config

Shortcuts and key remaps live in `~/.config/macnkeys/config.json`. The app creates it, saves edits to it, and reloads it when it changes.

```json
{
  "version": 1,
  "pausedApps": ["com.apple.ScreenSharing"],
  "shortcuts": [
    {
      "id": "safari",
      "enabled": true,
      "keys": "option+s",
      "scope": { "type": "global", "exceptApps": [] },
      "action": { "type": "openApp", "bundleId": "com.apple.Safari", "hideIfFrontmost": true }
    },
    {
      "id": "left-half",
      "enabled": true,
      "keys": "ctrl+option+left",
      "scope": { "type": "global" },
      "action": { "type": "window", "name": "leftHalf" }
    },
    {
      "id": "finder-docs",
      "enabled": true,
      "keys": "cmd+shift+u",
      "scope": { "type": "app", "apps": ["com.apple.finder"] },
      "action": { "type": "openURL", "url": "https://example.com" }
    }
  ]
}
```

`pausedApps` turns off every shortcut while one of those apps is in front. Remaps stay on.

Keys are named by their position on a US keyboard. Action names are in [ShortcutAction.swift](Sources/MacNKeysCore/Domain/ShortcutAction.swift).

### Key remaps

`remaps` is optional and sits next to `shortcuts`:

```json
"remaps": [
  { "id": "caps", "from": "capsLock", "to": "escape" },
  { "id": "fn", "from": "fn", "to": "leftControl", "device": { "type": "builtIn" } },
  { "id": "cmd-esc", "from": "cmd+escape", "to": "leftControl" },
  {
    "id": "logitech-f7",
    "from": "f7",
    "to": "previousTrack",
    "layer": "media",
    "device": { "type": "device", "vendorId": 1133, "productId": 45929 }
  }
]
```

- `id` must be unique. A config with a repeated ID is not loaded.
- `enabled` defaults to `true`.
- `from` is a key, or modifiers plus `escape`, `tab`, `returnKey`, `space` or `delete`. Such a combo acts as the modifier in `to` while you hold it, and applies to all keyboards.
- `device` defaults to `{ "type": "all" }`. A rule for one keyboard beats one for all keyboards.
- `layer` is `standard` by default. `media` replaces what F1 to F12 do as media keys.

Key names are in [RemapKey.swift](Sources/MacNKeysCore/Remap/RemapKey.swift). They differ from the names used in shortcuts. A remap that is invalid, or that would leave no way to type a letter, digit, Return, Space or Delete, is shown with an error and not applied.

### Dotfiles

To keep the config in a dotfiles repo, symlink the file or its folder. Saving writes through the symlink:

```sh
ln -s ~/.dotfiles/macnkeys/config.json ~/.config/macnkeys/config.json
```

## Switching from Karabiner or Raycast

Two tools handling the same key conflict, so move over one tool at a time:

**Raycast**

1. Recreate the shortcuts in Mac n Keys. For a Raycast command, use a Link shortcut with its deeplink.
2. Remove the matching hotkeys in Raycast.

**Karabiner-Elements**

1. In Mac n Keys, open Key remaps and choose Import from Karabiner. It shows what it will add, and does not change Karabiner's settings.
2. Allow Accessibility for combos and Input Monitoring for character keys, in Settings.
3. Quit Karabiner-Elements from its menu bar icon or settings. Mac n Keys applies no remaps while Karabiner is running.
4. Open the Mac n Keys menu, which makes it check again. The keyboards listed under Key remaps should show active remaps.
5. Turn off Karabiner's login items, or it takes over again at the next login.

Uninstall the old tool once everything works. To go back, quit Mac n Keys and turn the old tool on again.

### If a remap goes wrong

Choose Disable Key Remaps in the Mac n Keys menu. It works with the mouse alone and stays off after a restart.

Remaps use the same macOS key mappings as `hidutil`. Mac n Keys undoes them when it quits, but they can outlive a crash or force quit until it is opened again. If keys stay remapped, quit Mac n Keys and run:

```sh
hidutil property --set '{"UserKeyMapping":[]}'
```

This clears all key mappings from every tool, not only Mac n Keys. Restarting the Mac clears them too, until a tool sets them again.

## Development

```sh
swift build
swift test
Scripts/build-app                                     # uses .build/packaging, separate from the builds above
Scripts/generate-icon Packaging/MacNKeysIcon.icns     # after replacing Packaging/Brand/AppIcon.png
```

The logo above is `docs/brand/app-icon.png`, the 256 px image from that icon.

### Releasing

```sh
Scripts/release 0.2.0             # test, sign and notarize into dist/release
Scripts/release 0.2.0 --publish   # also tag, create the GitHub release and update the cask
```

Publish from a clean `main` that is pushed. The version comes from the command, not from `Info.plist`. One like `0.2.0-beta.1` becomes a GitHub pre-release, and the cask offers it to everyone. It needs a Developer ID Application certificate and a notarization login saved with `xcrun notarytool store-credentials macnkeys`. The cask in [homebrew-tap](https://github.com/bcbogdan/homebrew-tap) is generated from `Packaging/Homebrew/macnkeys.rb`, so change it here.

Release builds and `Scripts/install-app` builds are signed differently, so macOS may ask for permissions again when you switch between them.

Titles use [Fredoka](https://github.com/hafontia/Fredoka-One) from `Packaging/Fonts`, under the SIL Open Font License. Only the packaged app has it: tests and `swift run` fall back to the rounded system font.

Test anything that needs permissions with the packaged app. Under `swift run`, macOS may assign them to your terminal instead.
