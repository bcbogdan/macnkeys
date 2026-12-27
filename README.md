# Mackeys

A macOS 13+ menu bar app that binds global or per-app keyboard shortcuts to actions: open an app or URL, arrange windows, control Spotify, take screenshots. It also remaps keys, such as Caps Lock to Escape.

## Install

Needs Xcode or its command line tools.

```sh
Scripts/install-app          # build, sign, copy to /Applications
Scripts/install-app --user   # ~/Applications instead
Scripts/install-app --quit   # quit a running Mackeys first
```

Neither script launches the app. `Scripts/build-app` only builds `dist/Mackeys.app`.

macOS ties permissions to the bundle ID and signature. The build signs with your Apple Development certificate, so permissions survive rebuilds. Without one it signs ad hoc, and you have to grant them again after each rebuild. If you have several certificates, set `MACKEYS_SIGN_IDENTITY`. If macOS asks for keychain access, choose Always Allow. Other options are in `Scripts/build-app --help`.

## Permissions

Grant these in System Settings > Privacy & Security. Plain shortcuts need none of them.

| Permission | Needed for |
| --- | --- |
| Accessibility | Moving and resizing windows; remapping key combinations |
| Input Monitoring | Remapping character keys on macOS 14.2 or later |
| Screen Recording | Area, window and screen screenshots |
| Automation > Spotify | Spotify actions; macOS asks on first use |

If a permission is on but has no effect, usually after the signature changed, remove Mackeys from that list and add it again.

## Config

Shortcuts and key remaps live in `~/.config/mackeys/config.json`. The app creates it, saves edits to it, and reloads it when it changes.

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

Keys are named by their position on a US keyboard. Action names are in [ShortcutAction.swift](Sources/MackeysCore/Domain/ShortcutAction.swift).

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

Key names are in [RemapKey.swift](Sources/MackeysCore/Remap/RemapKey.swift). They differ from the names used in shortcuts. A remap that is invalid, or that would leave no way to type a letter, digit, Return, Space or Delete, is shown with an error and not applied.

### Dotfiles

To keep the config in a dotfiles repo, symlink the file or its folder. Saving writes through the symlink:

```sh
ln -s ~/.dotfiles/mackeys/config.json ~/.config/mackeys/config.json
```

## Switching from Karabiner or Raycast

Two tools handling the same key conflict, so move over one tool at a time:

**Raycast**

1. Recreate the shortcuts in Mackeys. For a Raycast command, use a Link shortcut with its deeplink.
2. Remove the matching hotkeys in Raycast.

**Karabiner-Elements**

1. In Mackeys, open Key Remaps and choose Add > Import from Karabiner-Elements. It shows what it will add, and does not change Karabiner's settings.
2. Allow Accessibility for combos and Input Monitoring for character keys, in Permissions.
3. Quit Karabiner-Elements from its menu bar icon or settings. Mackeys applies no remaps while Karabiner is running.
4. Open the Mackeys menu, which makes it check again. The keyboards listed under Key Remaps should show active remaps.
5. Turn off Karabiner's login items, or it takes over again at the next login.

Uninstall the old tool once everything works. To go back, quit Mackeys and turn the old tool on again.

### If a remap goes wrong

Choose Disable All Remaps in the Mackeys menu. It works with the mouse alone and stays off after a restart.

Remaps use the same macOS key mappings as `hidutil`. Mackeys undoes them when it quits, but they can outlive a crash or force quit until it is opened again. If keys stay remapped, quit Mackeys and run:

```sh
hidutil property --set '{"UserKeyMapping":[]}'
```

This clears all key mappings from every tool, not only Mackeys. Restarting the Mac clears them too, until a tool sets them again.

## Development

```sh
swift build
swift test
Scripts/build-app                                # uses .build/packaging, separate from the builds above
Scripts/generate-icon Packaging/AppIcon.icns     # after editing the icon drawing
```

Test anything that needs permissions with the packaged app. Under `swift run`, macOS may assign them to your terminal instead.
