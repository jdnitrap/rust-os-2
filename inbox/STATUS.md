# Status

**In plain English:** Grok implemented the flake. Coding gate is being opened for **Phase 0**. Planning specs stay frozen at `freeze/planning-v1`.

| Field | Value |
|-------|--------|
| Phase | Phase 0 starting |
| Coding gate | **OPENING** (yack ACK in progress) |
| Pause | no |
| Last freeze tag | `freeze/planning-v1` |
| Flake | `flake.nix` + `flake.lock` present (nightly-2026-12-15) |
| Bootloader | **Limine** (proposed/locked for Phase 0) |
| GitHub | https://github.com/jdnitrap/rust-os-2 |

## Frozen specs
PLAN, THREAT_MODEL, KERNEL, IPC, FLAKE, SOFTWARE, MODULES, FILESYSTEM, AUTHORITY, DRIVERS — amend only via review.

## Dev env notes
- Enter: `nix develop` from repo root (Claude only for builds/tests).
- If Rust nightly fetch fails DNS inside Nix sandbox, prefetch tarballs on the host first (Grok did this once).
- `OVMF_CODE` / `OVMF_VARS` set in the shell.

## Next
1. Claude ACKs coding gate + Limine
2. Claude scaffolds Phase 0 (boot → kernel → minimal shell) in QEMU
3. Grok reviews via yack; owns git push + flake.lock bumps
