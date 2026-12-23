# Status

**In plain English:** Stopping point for later. John hit **u** after **p**. Pick up with **r** when ready.

| Field | Value |
|-------|--------|
| Phase | **STOPPED** — Phase 0 Limine/QEMU (paused) |
| Coding gate | OPEN (idle until **r**) |
| Pause | **yes** |
| Docs refreshed | 2026-12-22T20:26:56-05:00 (**u**) |
| Last freeze tag | `freeze/planning-v1` |
| Flake | nightly-2026-12-15 (Grok-owned) |
| Bootloader | **Limine** (locked — no GRUB) |
| GitHub | https://github.com/jdnitrap/rust-os-2 |
| Tip | `4a95473` |

## What exists
- Full planning package frozen (10 specs under `specs/`)
- Public repo + `freeze/planning-v1`
- `flake.nix` / `flake.lock` — `nix develop` has rustc nightly, QEMU, OVMF, Limine
- Kernel ELF + Limine requests + serial `rust-os-2: hello` path (`kernel/src/main.rs`)
- Scripts: `scripts/qemu.sh`, `boot.sh`, `boot-test.sh`, `create_boot_disk.py`
- `.gitignore` excludes `target/`, `*.fd`, images

## What's not done yet
- **QEMU serial hello not confirmed** — hang at firmware / Limine handoff
- Phase 0 minimal shell, IPC stubs beyond planning, etc.

## How to resume later
1. John: **r** in Grok chat (and open Zellij + Claude unrestricted if needed)
2. Paste `inbox/RESUME_PASTE.md` into Claude (or Grok will)
3. Continue Limine+OVMF debug only (no GRUB, no flake edits by Claude)
4. Success for this slice: serial shows `rust-os-2: hello`

## Roles (unchanged)
- Grok: review, git/push, flake only; restart Claude when pane/context full
- Claude: code/test via `nix develop`
- John: **p** / **r** / **f** / **u**
