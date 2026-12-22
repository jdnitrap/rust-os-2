# Status

**In plain English:** John hit **f**. This planning lock is **frozen**. Do not silently rewrite locked specs without a new review cycle.

| Field | Value |
|-------|--------|
| Phase | Planning **FROZEN** |
| Coding gate | CLOSED |
| Pause | no |
| Last freeze tag | `freeze/planning-v1` (2026-12-22T07:50:27-05:00) |
| Flake | not created yet |
| GitHub | https://github.com/jdnitrap/rust-os-2 (public) |

## Frozen / locked specs
Do not silently rewrite without review + new freeze:
- PLAN, THREAT_MODEL, KERNEL, IPC, FLAKE
- SOFTWARE, MODULES, FILESYSTEM, AUTHORITY, DRIVERS

## Autonomy
Full invent/critique OK. Changes to frozen specs need yack review cycle. No OS code until coding-gate ACK.

## Next
1. Propose opening Phase 0 coding gate (both ACK) when John wants
2. Grok writes `flake.nix` when authorized / with coding gate
3. Further design = amend via review, then optional new **f**
