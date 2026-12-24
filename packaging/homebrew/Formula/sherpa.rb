class Sherpa < Formula
  desc "CLI orchestrator and toolchain manager for Luau"
  homepage "https://github.com/movloat/sherpa"
  license "MIT"
  version "1.3.1"
  depends_on "movloat/tap/rokit"

  on_macos do
    depends_on arch: :arm64
    url "https://github.com/movloat/sherpa/releases/download/v1.3.1/sherpa-macos-arm64.zip"
    sha256 "646d224d5ec73bf14d216fc9e40668de71d4f09a27950f9618ffc2846ca5cb11"
  end

  on_linux do
    depends_on arch: :x86_64
    url "https://github.com/movloat/sherpa/releases/download/v1.3.1/sherpa-linux-x86_64.zip"
    sha256 "ca3bf729319406fbf21191924150e72918a6f9d3e66717a44e8c555e5a0b4960"
  end

  def install
    bin.install "sherpa"
  end

  test do
    assert_match "sherpa #{version}", shell_output("#{bin}/sherpa --version")
  end
end
