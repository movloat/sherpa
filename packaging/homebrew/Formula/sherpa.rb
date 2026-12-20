class Sherpa < Formula
  desc "CLI orchestrator and toolchain manager for Luau"
  homepage "https://github.com/movloat/sherpa"
  license "MIT"
  version "1.0.0"
  depends_on "movloat/tap/rokit"

  on_macos do
    depends_on arch: :arm64
    url "https://github.com/movloat/sherpa/releases/download/v1.0.0/sherpa-macos-arm64.zip"
    sha256 "0cfa6f1c75608810b93083230464a4476bbb5fbb4c15eeacbfb540047568eb56"
  end

  on_linux do
    depends_on arch: :x86_64
    url "https://github.com/movloat/sherpa/releases/download/v1.0.0/sherpa-linux-x86_64.zip"
    sha256 "4994bd63eb3643f8f891a4fc323ee4047c590e2267ebba3b0512769830f66f86"
  end

  def install
    bin.install "sherpa"
  end

  test do
    assert_match "sherpa #{version}", shell_output("#{bin}/sherpa --version")
  end
end
