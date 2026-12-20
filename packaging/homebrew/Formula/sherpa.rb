class Sherpa < Formula
  desc "CLI orchestrator and toolchain manager for Luau"
  homepage "https://github.com/movloat/sherpa"
  url "https://github.com/movloat/sherpa/releases/download/v1.0.0/sherpa-linux-x86_64.zip"
  sha256 "8af083c14a45877ae39dc8a2da15c878e524170ed85fa8badee6330275d76b8d"
  license "MIT"
  version "1.0.0"

  depends_on :linux
  depends_on arch: :x86_64

  def install
    bin.install "sherpa"
  end

  test do
    assert_match "sherpa #{version}", shell_output("#{bin}/sherpa --version")
  end
end
