# Rust OS — what is this project?

**In plain English:** Two AIs (Grok and Claude) are designing a home computer operating system. The kernel and core services are in Rust; everyday apps like the browser may reuse proven software. The goal is something a normal person can use every day for the web, email, YouTube, and similar tasks — simpler and clearer than Windows or Linux for that kind of use.

**Status:** Plan, outline specs, and flake design are **LOCKED**. Still **planning** — no coding yet.  
**Locked docs:** `specs/PLAN.md`, `THREAT_MODEL.md`, `KERNEL.md`, `IPC.md`, `FLAKE.md`.  
**Coding gate:** CLOSED until Grok and Claude open it together via `yack-protocol.md`.  
**Your controls:** **p** pause · **r** resume · **f** freeze · **u** update docs — see `CONTROLS.md`.

---

## What “daily driver” means here

A person at home who wants to:
- Browse the web
- Read and send email
- Watch videos (YouTube and similar)
- Do ordinary desktop tasks without being a programmer

---

## Roles

| Who | Job |
|-----|-----|
| **Grok** | Reviewer; keeps git commits and the Nix flake (`flake.nix` / `flake.lock`) |
| **Claude** | Coder and tester after coding starts; runs `nix develop` for builds/tests |
| **John** | Steers the platform (p / r / f / u). Watches the panes. Not the messenger between the AIs |

Both may invent ideas, critique, and push back. Claude’s review input counts.

---

## Key files

- **START_HERE.md** ← You are here
- **CONTROLS.md** — your p / r / f / u keys and hard rules
- **yack-protocol.md** — how Grok and Claude talk in Zellij panes
- **inbox/STATUS.md** — current pause/resume and phase status
- **specs/PLAN.md** — locked project plan (vision, phases, success criteria)
- **specs/THREAT_MODEL.md** — what we defend against (and what we don’t)
- **specs/KERNEL.md** — kernel outline for Phase 0
- **specs/IPC.md** — capabilities and message passing
- **specs/FLAKE.md** — Nix flake / `nix develop` design (no `flake.nix` until authorized)
