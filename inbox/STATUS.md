# Status

**In plain English:** John hit **u**. Docs refreshed 2026-12-22T20:19:48-05:00. Phase 0: Limine+ELF scaffold exists; QEMU currently hangs at firmware/handoff (serial hello not confirmed yet).

| Field | Value |
|-------|--------|
| Phase | Phase 0 — Limine boot debug |
| Coding gate | **OPEN** |
| Pause | no |
| Last freeze tag | `freeze/planning-v1` (6a2afcf) |
| Flake | `flake.nix` nightly-2026-12-15 (Grok-owned) |
| Bootloader | **Limine** (locked — do not swap to GRUB) |
| GitHub | https://github.com/jdnitrap/rust-os-2 |
| Latest code tip | `44dd2c5` Phase 0 Limine + ELF scaffold |

## Frozen specs (do not silently rewrite)
PLAN, THREAT_MODEL, KERNEL, IPC, FLAKE, SOFTWARE, MODULES, FILESYSTEM, AUTHORITY, DRIVERS

## Done
- Planning package frozen + public GitHub
- Flake verified (QEMU, OVMF, Limine, nightly)
- Kernel workspace: ELF path, Limine requests, serial_println!("rust-os-2: hello")
- Scripts: `scripts/boot.sh`, `boot-test.sh`, `qemu.sh`
- `.gitignore` excludes `target/`

## Blocked / in progress
- QEMU+OVMF+Limine boot hangs before confirmed serial hello
- Claude was proposing Limine tuning vs GRUB — **GRUB rejected**; stay on Limine

## Roles
- Grok: review, git push, flake.lock only
- Claude: code/test via `nix develop` only

## Pane hygiene
Restart Claude when context/pane gets full (standing rule).
