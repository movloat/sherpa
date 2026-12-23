class Sherpa < Formula
  desc "CLI orchestrator and toolchain manager for Luau"
  homepage "https://github.com/movloat/sherpa"
  license "MIT"
  version "1.2.0"
  depends_on "movloat/tap/rokit"

  on_macos do
    depends_on arch: :arm64
    url "https://github.com/movloat/sherpa/releases/download/v1.2.0/sherpa-macos-arm64.zip"
    sha256 "91e29d295befd5adf3ad42852d5f308e6e46ab9361af5b4162f2b0f852387b9c"
  end

  on_linux do
    depends_on arch: :x86_64
    url "https://github.com/movloat/sherpa/releases/download/v1.2.0/sherpa-linux-x86_64.zip"
    sha256 "18409a47f89cc0baad0b7de775d813cadd0014123c7a00e848de11b300531811"
  end

  def install
    bin.install "sherpa"
  end

  test do
    assert_match "sherpa #{version}", shell_output("#{bin}/sherpa --version")
  end
end
