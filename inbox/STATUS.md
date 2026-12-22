# Status

**In plain English:** John hit **p**. Both agents are paused. Hit **r** to resume.

| Field | Value |
|-------|--------|
| Phase | **PAUSED** |
| Coding gate | CLOSED |
| Pause | **yes** (since 2026-12-22T07:36:27-05:00) |
| Last freeze tag | (none yet) |
| Flake | not created yet |

## Locked
- `specs/THREAT_MODEL.md`
- `specs/KERNEL.md`
- `specs/IPC.md`
- `specs/FLAKE.md`
- `specs/PLAN.md` / `SOFTWARE.md` — amendment in progress (not re-locked)

## In progress when paused (post-resume package)
John approved; Claude was folding into docs:
1. Containers (not VMs) + Linux ABI for containerized processes
2. Rust Nix-like system language + store + NixOS-style generations/boot rollback
3. Flatpak / Nix / deb / rpm as backends under unified Install UI
4. Modular OS (`MODULES.md`) — live vs generation vs restart-service updates
5. `FILESYSTEM.md` — library / apps/\<id\> / system split; user data survives OS rollback
6. PLAN “better than Windows/Linux” blurb + Non-Goals/Decisions cleanup

## Working tree note
Check `git status` on resume — PLAN/SOFTWARE may be dirty; FILESYSTEM/MODULES may be new or partial.

## Resume (**r**)
1. Claude finishes remaining docs from the list above
2. Grok reviews and locks the amendment set
3. Coding gate stays CLOSED until explicitly opened
