class Sherpa < Formula
  desc "CLI orchestrator and toolchain manager for Luau"
  homepage "https://github.com/movloat/sherpa"
  url "https://github.com/movloat/sherpa/releases/download/v0.1.4/sherpa-linux-x86_64.zip"
  sha256 "34413238c2e119aca8e2f1dac5b7bbc58b69c446a7dd79bccfe13fc13105c458"
  license "MIT"
  version "0.1.4"

  depends_on :linux
  depends_on arch: :x86_64

  def install
    bin.install "sherpa"
  end

  test do
    assert_match "sherpa #{version}", shell_output("#{bin}/sherpa --version")
  end
end
