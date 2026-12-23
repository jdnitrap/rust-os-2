# Status

**In plain English:** John hit **p**. Both agents are paused. Hit **r** to resume.

| Field | Value |
|-------|--------|
| Phase | **PAUSED** (was Phase 0 Limine/QEMU debug) |
| Coding gate | OPEN (paused — no work until **r**) |
| Pause | **yes** (since 2026-12-22T20:25:36-05:00) |
| Last freeze tag | `freeze/planning-v1` |
| Flake | nightly-2026-12-15 |
| Bootloader | Limine (locked) |
| GitHub | https://github.com/jdnitrap/rust-os-2 |

## When paused
Claude was debugging QEMU hang at firmware/Limine handoff. Serial hello not confirmed yet.
Latest tip before pause: see `git log -1`.

## git status at pause
```
## main...origin/main
 M kernel/src/main.rs
 M scripts/qemu.sh
?? scripts/create_boot_disk.py
```

## Resume (**r**)
1. Continue Limine + OVMF debug (no GRUB)
2. Success = serial `rust-os-2: hello`
3. Do not commit `target/` or `*.fd`
