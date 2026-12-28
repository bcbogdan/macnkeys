cask "macnkeys" do
  version "@VERSION@"
  sha256 "@SHA256@"

  url "https://github.com/bcbogdan/macnkeys/releases/download/v#{version}/MacNKeys-#{version}.zip"
  name "Mac n Keys"
  desc "Keyboard shortcuts and key remaps from the menu bar"
  homepage "https://github.com/bcbogdan/macnkeys"

  depends_on arch: :arm64
  depends_on macos: :ventura

  app "MacNKeys.app"

  uninstall quit: "com.bcbogdan.macnkeys"

  # The config in ~/.config/macnkeys is written by the user, so it is kept.
  zap trash: "~/Library/Preferences/com.bcbogdan.macnkeys.plist"
end
