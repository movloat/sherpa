class Rokit < Formula
  desc "Next-generation toolchain manager for Roblox projects"
  homepage "https://github.com/rojo-rbx/rokit"
  license "MIT"
  version "1.2.0"

  on_macos do
    if Hardware::CPU.arm?
      url "https://github.com/rojo-rbx/rokit/releases/download/v1.2.0/rokit-1.2.0-macos-aarch64.zip"
      sha256 "eb8e6b4f8026db2b80ad0887c50f342958ecdbacbdeda2fd6028b3c4f774a3ee"
    else
      url "https://github.com/rojo-rbx/rokit/releases/download/v1.2.0/rokit-1.2.0-macos-x86_64.zip"
      sha256 "9643ca30421e9c3dda1f4996bb03b3a43b08dfdc17c28198843e2233e446ba10"
    end
  end

  on_linux do
    if Hardware::CPU.arm?
      url "https://github.com/rojo-rbx/rokit/releases/download/v1.2.0/rokit-1.2.0-linux-aarch64.zip"
      sha256 "b9ba200dd70620d9dbc11bbb0b368a62c6891328e6bc5fab4b7f68200089553a"
    else
      url "https://github.com/rojo-rbx/rokit/releases/download/v1.2.0/rokit-1.2.0-linux-x86_64.zip"
      sha256 "951a7f3ec3d2a5e021fd1867d32f69f010ee4c2927f644b759578afc59c65fc0"
    end
  end

  def install
    bin.install "rokit"
  end

  test do
    assert_match "rokit 1.2.0", shell_output("#{bin}/rokit --version")
  end
end
