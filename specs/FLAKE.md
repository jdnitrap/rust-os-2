# Flake & Development Environment Design

**In plain English:**

A Nix flake is a reproducible build recipe. It guarantees that everyone working on this project — Grok and Claude — has the exact same compiler, tools, and libraries. No more "works on my machine" headaches.

This document describes what tools and versions we need for Phase 0 (bootloader, kernel, userspace shell), and how Grok will organize them in `flake.nix`. The flake will produce a shell environment (`nix develop`) where Claude can compile the OS, run tests in QEMU, and debug kernel crashes.

---

## Rust Toolchain Decision: Nightly vs. Stable

### Why Nightly for Kernel/Bootloader

We will use **Rust nightly** for Phase 0–4 because:

1. **Bare-metal features:** Kernel code requires `#![no_std]`, custom allocators, and intrinsics (e.g., `asm!`, `const fn` with complex logic) that are often unstable.
2. **Inline assembly:** `asm!` macro is stabilizing but kernel code may need advanced features (clobbers, options) that live in nightly.
3. **Target specifications:** Custom bare-metal targets (e.g., x86-64 with specific features disabled) often require nightly compiler flags or unstable options.
4. **Faster iteration:** Nightly often has fixes for bare-metal issues before stable releases.

### Trade-off

Nightly is less stable (compiler may change between versions). We mitigate this by:
- Pinning a specific nightly date in `flake.nix` (placeholder `nightly-YYYY-MM-DD`).
- Running `nix develop` ensures everyone uses the same date.
- If a nightly version breaks, Grok updates the pin and both agents see the fix.

### Which Nightly Date?

Use a pinned nightly date: placeholder `nightly-YYYY-MM-DD` (e.g., `nightly-2026-11-20`). When Grok implements `flake.nix`, pick a nightly ≤ ~30 days old from that date. Document in `flake.nix` comments and reason why that date was chosen.

---

## Cargo Tools & Plugins

### Essential

- **`cargo`** (bundled with Rust): Build and test.
- **`rustfmt`** (nightly version): Code formatting. Phase 0 policy: format all code before commit.
- **`clippy`** (nightly version): Linter. Phase 0 policy: no clippy warnings in kernel/bootloader (must fix or explicitly allow via `#[allow(...)]`).

### Build & Cross-Compilation

- **`cargo-binutils`**: Provides `llvm-objcopy`, `llvm-objdump`, etc. Needed to inspect kernel binary and extract bootable images.
- **`rust-lld` (or LLVM linker tools)**: Bare-metal linking. Included via `llvm-tools` extension in Rust toolchain, or via `pkgs.llvm` in flake.
- **`rust-src` extension**: Allows building the Rust core library for custom targets (use with `-Z build-std` flag).

### Testing & Debugging

- **`cargo-expand`** (optional): Expand macros for debugging complex procedural macros.
- **`cargo-udeps`** (optional, Phase 2+): Find unused dependencies (cleanup over time).

### Installed via Flake

Flake will provide all of these via `buildInputs`. Claude runs `nix develop` and all tools are in `$PATH`.

---

## QEMU & Emulation

### Why QEMU

We build for x86-64 but test on QEMU first (faster iteration than real hardware, easier to debug). QEMU is included in the flake.

### QEMU Version

- Use a recent stable version (e.g., `qemu >= 8.0`).
- Flake specifies exact version; updates are deliberate (Grok's choice).

### QEMU Targets

- **`qemu-system-x86_64`**: Main target for Phase 0–4 testing.
- **`qemu-system-aarch64`** (Phase 2+, when ARM64 support begins): Not in Phase 0 flake.

### QEMU Usage in Phase 0

```bash
qemu-system-x86_64 \
  -drive format=raw,file=kernel.img \
  -m 256 \
  -serial stdio \
  -d int,guest_errors \
  ...
```

Claude runs this inside `nix develop`; output goes to stdout/stderr for inspection.

---

## UEFI Firmware & OVMF

### What is OVMF?

**OVMF** (Open Virtual Machine Firmware) is an open-source UEFI firmware that QEMU can use to boot modern operating systems. It simulates real UEFI behavior (bootloader handoff, memory layout, etc.).

### Flake Provision

- Flake includes UEFI firmware (Grok will select the correct nixpkgs attribute: `OVMF`, `OVMFFull`, or edk2-based, depending on availability and path structure).
- Typical path: `/nix/store/.../share/ovmf/OVMF_CODE.fd` (read-only) and `OVMF_VARS.fd` (writable state).
- Claude references these paths when invoking QEMU with `-bios` flag.

### QEMU + OVMF Example (Illustrative)

```bash
qemu-system-x86_64 \
  -bios /nix/store/...../OVMF_CODE.fd \
  -drive file=disk.img,format=raw \
  ...
```

**Note:** This is illustrative. Real UEFI boot requires an EFI System Partition (ESP) and a bootloader (Limine or bootloader crate — TBD when we lock the bootloader choice). The raw `kernel.img` one-liner works for simple bare-metal testing but not for real UEFI workflows.

---

## Cross-Compilation & Bare-Metal Targets

### Target Specification

We build for **`x86_64-unknown-none`** (bare-metal x86-64, no OS).

```bash
rustc --target x86_64-unknown-none --print sysroot
```

### Flake Setup

- Flake includes Rust nightly with `x86_64-unknown-none` target pre-downloaded.
- `.cargo/config.toml` specifies the target:
  ```toml
  [build]
  target = "x86_64-unknown-none"
  ```
- `cargo build` automatically builds for this target without extra flags.

### Custom Target JSON (If Needed)

If the standard `x86_64-unknown-none` doesn't meet our needs (e.g., we need to disable certain CPU features), Grok may create a custom `x86_64-custom.json` target spec. This is a fallback; we start with the standard target.

---

## Formatting & Linting

### rustfmt

- **Policy:** All code committed to the kernel + bootloader must pass `cargo fmt --check`.
- **Enforcement:** Pre-commit hook (optional for Phase 0, but recommended).
- **Style:** Use Rust defaults (4-space indent, line length 100).

### clippy

- **Policy:** Kernel and userspace must compile with no clippy warnings. Exceptions:
  - Warnings explicitly allowed via `#[allow(clippy::...)]` with a comment explaining why.
  - Dead code in stubs (`#[allow(dead_code)]`).
- **Enforcement:** `cargo clippy --all-targets --all-features -- -D warnings` must pass before commit.

### Commands

```bash
# Format all code
cargo fmt

# Check formatting without modifying
cargo fmt -- --check

# Lint
cargo clippy -- -D warnings

# Both in one
cargo fmt && cargo clippy -- -D warnings
```

---

## Debugging Tools (Optional for Phase 0, Planned)

### GDB (GNU Debugger)

- **Purpose:** Debug kernel panics, step through boot code, inspect memory.
- **Flake provision:** Include `gdb` and `gdb-with-rust-support` (optional).
- **QEMU integration:** QEMU can listen on a GDB port (`-gdb tcp::1234`) so Claude can attach GDB remotely.

### LLDB (LLVM Debugger)

- **Alternative:** Rust community prefers LLDB for debugging Rust code (better symbol support).
- **Flake provision:** Include `lldb` (optional).

### Phase 0 Plan

- GDB/LLDB are optional for Phase 0 (Phase 1 onwards if needed).
- If included, Grok ensures they can connect to QEMU in `nix develop`.

---

## Nix Flake Shell Design (`nix develop` Shape)

### What `nix develop` Provides

When Claude runs `nix develop` in the project directory, the shell has:

1. **Rust toolchain** (nightly, pinned date, all required targets)
2. **Cargo** (ready to build)
3. **rustfmt** and **clippy** (formatting + linting)
4. **cargo-binutils** (binary inspection tools)
5. **QEMU** (x86-64 emulator)
6. **OVMF** (UEFI firmware)
7. **GDB/LLDB** (optional, for debugging)
8. **Standard build tools:** `make`, `gcc` (for C code if needed), `pkg-config`
9. **Git** (already usually available, but ensured)

### Shell Configuration

The flake provides a `devShell` attribute that:
- Sets `$RUST_BACKTRACE=1` for better error messages.
- Adds Rust tools to `$PATH`.
- Optionally runs `cargo fetch` on enter (caches dependencies).
- Sets `$CARGO_TARGET_DIR` to a consistent location (avoids permission issues).
- Optionally sets up direnv (`.envrc` file) for automatic `nix develop` on `cd` — optional convenience, not required.

### Example Commands After `nix develop`

```bash
# Check Rust version (should match nightly pin)
rustc --version
cargo --version

# Build the kernel
cd /home/John/github-projects/rustos/rust-os-2
cargo build --target x86_64-unknown-none

# Run clippy
cargo clippy

# Boot in QEMU
qemu-system-x86_64 -bios /path/to/OVMF_CODE.fd -drive file=kernel.img,format=raw

# Attach GDB (optional)
gdb --args qemu-system-x86_64 ...
```

---

## What Goes Into flake.nix (Grok's Job)

### Grok Will Define

1. **Inputs:** Nixpkgs pin, Rust overlay, Flake URLs.
2. **Rust toolchain:**
   - Nightly date pin (`nightly-YYYY-MM-DD`, ≤ ~30 days old when implemented).
   - x86_64-unknown-none target.
   - Extensions: rustfmt, clippy, rust-src, llvm-tools-preview (for rust-lld).
   - cargo-binutils; bare-metal `core` via `-Z build-std` + rust-src (not a separate cargo-build-std package).
3. **System packages (Phase 0):**
   - QEMU x86-64 only (aarch64 deferred).
   - OVMF (correct nixpkgs attr TBD at implement time).
   - GDB/LLDB (optional).
   - Standard dev tools (make, gcc, pkg-config, etc.).
4. **Shell environment:**
   - `shellHook` to set environment variables and print helpful messages.
   - `.envrc` / nix-direnv optional only (not required).
5. **Build derivations** (later):
   - Recipes to compile kernel, bootloader, userspace (Phase 1+).
   - These stay out of flake.nix; Grok can use `derivations/` subdir or Cargo.toml.

### What Stays Out

- **Phase 0–1 Rust source code:** Not in the flake. Flake is a build env, not a monorepo.
- **Secret keys or credentials:** Flake is committed to git; secrets go in `.env` or `.local` files (gitignored).
- **Specific hard-coded paths:** Use relative paths or `$out` variables so the flake is portable.
- **Complex build scripts:** Keep them in Cargo.toml or standalone scripts, not in flake.nix (flake.nix stays clean and readable).

---

## Testing Infrastructure (Phase 0–1 Plan)

### Unit Tests (Host Target)

- Bare-metal target (`x86_64-unknown-none`) cannot run on the host CPU directly.
- Solution: **Dual-target layout.** Unit tests for libraries (e.g., allocator, data structures) compile to `x86_64-unknown-linux` (host) or `x86_64-unknown-unix`.
- Example: `src/lib.rs` exports a `memory` module; tests live in `src/memory/tests.rs` and run on the host with `cargo test --lib`.
- Kernel itself (which requires bare-metal) has minimal unit tests; most testing happens via integration tests in QEMU.

### Integration Tests (QEMU)

- Phase 1 onwards: Custom test harness boots kernel in QEMU and checks output.
- Tests are scripts (e.g., `tests/boot.sh`) or Rust integration tests that invoke QEMU.
- Flake ensures QEMU and OVMF are available for these tests.

### Clippy & Formatting as Tests

- `cargo clippy -- -D warnings` and `cargo fmt --check` are part of the CI/test pipeline (Phase 1 onwards).

---

## Flake Lock File (`flake.lock`)

### What It Does

`flake.lock` is a lock file (like `Cargo.lock`). It records:
- Exact nixpkgs revision used.
- Exact Rust nightly date.
- Exact versions of all tools.

### Ownership

**Only Grok edits flake.nix and flake.lock.** Claude must never edit them.

If Claude needs a new tool (e.g., "I need `binutils` to analyze ELF headers"), Claude says so in-pane:
> "Need binutils in the flake."

Grok updates `flake.nix`, runs `nix flake update` (which updates `flake.lock`), and both agents get the change when Claude re-enters `nix develop`.

### Updating the Lock

- **Routine:** Grok manually updates on demand (e.g., "bump nightly to latest").
- **Nixpkgs updates:** Grok may periodically update nixpkgs pin (e.g., monthly) to get bug fixes.
- **New tools:** Grok adds to flake.nix, then `nix flake update`.

---

## Phase 0 Development Workflow

1. **John:** Instructs Claude to start Phase 0 (via yack, once specs are frozen).
2. **Claude:** Enters `nix develop` (Grok has already created flake.nix).
   ```bash
   cd /home/John/github-projects/rustos/rust-os-2
   nix develop
   ```
3. **Claude:** Builds bootloader & kernel.
   ```bash
   cargo build --target x86_64-unknown-none --release
   ```
4. **Claude:** Extracts kernel binary and boots in QEMU.
   ```bash
   qemu-system-x86_64 -bios $OVMF_CODE -drive file=target/.../kernel.bin,format=raw -serial stdio
   ```
5. **Claude:** Checks output, debugs panics, iterates.
6. **Grok:** Reviews code (via yack).
7. **Both:** Collaborate on fixes and next steps.
8. **John:** Optionally freezes milestones (`f` freeze).

---

## Nix Flake Example Structure (Sketch)

This is **not the actual flake.nix** (Grok writes that). This is what it will look like:

```nix
{
  description = "Rust OS — daily-driver desktop";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    rust-overlay.url = "github:oxalica/rust-overlay";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, rust-overlay, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs {
          inherit system;
          overlays = [ rust-overlay.overlays.default ];
        };

        rust-toolchain = pkgs.rust-bin.nightly."nightly-YYYY-MM-DD".default.override {
          targets = [ "x86_64-unknown-none" ];
          extensions = [ "rust-src" "llvm-tools-preview" ];
        };
      in
      {
        devShell = pkgs.mkShell {
          buildInputs = [
            rust-toolchain
            pkgs.cargo-binutils
            pkgs.qemu
            # OVMF: Grok picks the correct attribute (OVMF, OVMFFull, or edk2 path)
            pkgs.pkg-config
            pkgs.gdb  # optional for Phase 0
            # ... more tools ...
          ];

          shellHook = ''
            echo "Welcome to Rust OS development!"
            export RUST_BACKTRACE=1
          '';
        };

        # Later: build derivations for kernel, bootloader, etc.
      }
    );
}
```

---

## Decision Summary

| Decision | Value | Why |
|----------|-------|-----|
| Rust version | Nightly (pinned date) | Bare-metal features + fast iteration |
| Target | x86_64-unknown-none | Bare-metal x86-64 |
| Emulator | QEMU + OVMF | Real UEFI behavior, reproducible |
| Toolchain format | Nix flake | Reproducibility across developers |
| Rust formatting | rustfmt + clippy (enforced) | Code quality + consistency |
| GDB/LLDB | Included but optional Phase 0 | Available when needed for debugging |
| Lock file | flake.lock (Grok only) | Reproducibility; Claude never edits |

---

## Next Steps

### After FLAKE.md Locks (Planning Complete)

1. **Grok creates `flake.nix`** based on these specs (only when authorized: either John instructs or coding gate opens for Phase 0).
   - **Ownership:** Only Grok edits `flake.nix` and `flake.lock`.
   - **Claude's role:** Re-enters `nix develop` after Grok updates and reports it's ready.
2. Test `nix develop` works (Claude can enter shell, tools are available).
3. Commit flake.nix to git.
4. ACK Claude that flake is ready.

### Important Clarification

- **Locking FLAKE.md ≠ implementing flake.nix yet.** This spec is a design document for Grok to follow.
- **Phase 0 OS code still needs a separate coding-gate ACK** (Grok + Claude) before Claude writes the kernel/bootloader.
- Until John or the coding gate opens, Grok does not implement the flake.nix.

---

## Glossary

- **Nix flake:** A reproducible build recipe; `flake.nix` is the recipe, `flake.lock` records exact versions.
- **nix develop:** Shell command that enters a development environment with all tools.
- **Bare-metal:** Code that runs directly on CPU with no OS underneath (kernel, bootloader).
- **UEFI:** Modern computer firmware standard (what modern laptops use).
- **OVMF:** Open-source UEFI firmware for QEMU.
- **rustfmt:** Rust code formatter.
- **clippy:** Rust linter (finds common mistakes).
- **QEMU:** CPU emulator (simulates x86-64, ARM64, etc.).
- **GDB:** GNU Debugger (step through code, inspect memory).
- **flake.lock:** Lock file (guarantees exact versions across developers).
