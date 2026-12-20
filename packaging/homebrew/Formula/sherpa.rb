class Sherpa < Formula
  desc "CLI orchestrator and toolchain manager for Luau"
  homepage "https://github.com/movloat/sherpa"
  license "MIT"
  version "1.1.0"
  depends_on "movloat/tap/rokit"

  on_macos do
    depends_on arch: :arm64
    url "https://github.com/movloat/sherpa/releases/download/v1.1.0/sherpa-macos-arm64.zip"
    sha256 "8342c89f0759df5acf86c0dee605bab38798dac1bb6107e073a08c65e81b5883"
  end

  on_linux do
    depends_on arch: :x86_64
    url "https://github.com/movloat/sherpa/releases/download/v1.1.0/sherpa-linux-x86_64.zip"
    sha256 "df2163c3fb962ed813049ffe57665d80ed2a37b8eb70325e477b2f4b527be1ff"
  end

  def install
    bin.install "sherpa"
  end

  test do
    assert_match "sherpa #{version}", shell_output("#{bin}/sherpa --version")
  end
end
