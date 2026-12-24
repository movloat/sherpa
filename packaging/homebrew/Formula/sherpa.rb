class Sherpa < Formula
  desc "CLI orchestrator and toolchain manager for Luau"
  homepage "https://github.com/movloat/sherpa"
  license "MIT"
  version "1.3.0"
  depends_on "movloat/tap/rokit"

  on_macos do
    depends_on arch: :arm64
    url "https://github.com/movloat/sherpa/releases/download/v1.3.0/sherpa-macos-arm64.zip"
    sha256 "caa61a41ad75002d4cdfe2f91774ddebf233a51018e2994c57a57dc4d5618f35"
  end

  on_linux do
    depends_on arch: :x86_64
    url "https://github.com/movloat/sherpa/releases/download/v1.3.0/sherpa-linux-x86_64.zip"
    sha256 "59e2db62460c2759af2536cb12ff71011e0ebeaf08fcf65a062d88ae181f1599"
  end

  def install
    bin.install "sherpa"
  end

  test do
    assert_match "sherpa #{version}", shell_output("#{bin}/sherpa --version")
  end
end
