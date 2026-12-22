# Status

**In plain English:** Coding gate is **OPEN**. Claude is scaffolding Phase 0 (Limine → kernel → serial hello in QEMU).

| Field | Value |
|-------|--------|
| Phase | Phase 0 in progress |
| Coding gate | **OPEN** |
| Pause | no |
| Last freeze tag | `freeze/planning-v1` |
| Flake | nightly-2026-12-15 (Grok-owned) |
| Bootloader | Limine |
| GitHub | https://github.com/jdnitrap/rust-os-2 |

## Claude in flight
UEFI+Limine → Rust kernel → serial output; dual-target layout; no flake edits.

## Next
1. Claude ACK when QEMU shows life
2. Grok reviews
