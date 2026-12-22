{
  description = "rust-os-2 Phase 0 dev shell (QEMU + UEFI + Rust nightly bare-metal)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, rust-overlay, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        overlays = [ (import rust-overlay) ];
        pkgs = import nixpkgs { inherit system overlays; };

        # Pin ≤ ~30 days from implement date (2026-12-22). Bump via Grok only.
        rustNightly = pkgs.rust-bin.nightly."2026-12-15".default.override {
          extensions = [
            "rust-src"
            "rust-analyzer"
            "llvm-tools-preview"
          ];
          targets = [ "x86_64-unknown-none" ];
        };

        ovmf = pkgs.OVMF.fd;
      in
      {
        devShells.default = pkgs.mkShell {
          name = "rust-os-2";

          packages = with pkgs; [
            rustNightly
            cargo-binutils
            qemu
            gdb
            lldb
            gnumake
            gcc
            pkg-config
            python3
            git
            # mtools/xorriso useful when building ESP / ISO images
            mtools
            xorriso
            # Limine bootloader (Phase 0 candidate; crate alternative possible)
            limine
          ];

          OVMF_FD = "${ovmf}";
          OVMF_CODE = "${ovmf}/FV/OVMF_CODE.fd";
          OVMF_VARS = "${ovmf}/FV/OVMF_VARS.fd";

          RUST_BACKTRACE = "1";
          CARGO_TARGET_DIR = "target";

          shellHook = ''
            echo "rust-os-2 nix develop"
            echo "  rustc:  $(rustc --version 2>/dev/null || echo missing)"
            echo "  target: x86_64-unknown-none (+ rust-src for -Z build-std)"
            echo "  OVMF:   $OVMF_CODE"
            echo "  limine: $(command -v limine || echo 'limine package on PATH if provided')"
            echo "Coding gate / Phase 0: see specs/PLAN.md and inbox/STATUS.md"
          '';
        };
      });
}
