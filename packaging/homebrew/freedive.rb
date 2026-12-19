# Homebrew cask template, filled at release: the Release workflow sets `version`
# and `sha256` (the SHA-256 of Freedive-macOS.dmg as listed in SHA256SUMS) and
# attaches the filled freedive.rb to the release. The zero placeholder below
# never matches a real download, so an unfilled cask fails closed.
cask "freedive" do
  version "0.0.0"
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"

  url "https://github.com/rohitmaxxx/freedive/releases/download/v#{version}/Freedive-macOS.dmg",
      verified: "github.com/rohitmaxxx/freedive/"
  name "Freedive"
  desc "Open-source voice and screen agent that clicks and types in your apps"
  homepage "https://rohitmaxxx.github.io/freedive/"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on arch: :arm64
  depends_on macos: ">= :sonoma"

  app "Freedive.app"

  zap trash: [
    "~/.config/freedive",
    "~/.freedive",
    "~/Library/Application Support/Freedive",
    "~/Library/Logs/Freedive",
    "~/Library/Preferences/ai.freedive.app.plist",
  ]

  caveats <<~EOS
    Freedive is not notarized yet. The first time you open it, macOS blocks it:
    open System Settings > Privacy & Security and click Open Anyway.
  EOS
end
