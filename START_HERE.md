# Rust OS — what is this project?

**In plain English:** Two AIs (Grok and Claude) are designing a **friendly family PC** operating system. The kernel and core services are in Rust. A small Nix-like system language describes the machine; updates use bootable **generations** you can roll back. Apps are sandboxed; you can also install from Flatpak, Nix, Debian, and Fedora via **containers** (not VMs). Optional “Kids / Banking / Guest” compartments exist for people who want them—everyday use stays simple.

**Status:** Stopping point for later. Planning is **FROZEN** (`freeze/planning-v1`). Phase 0 coding gate is OPEN but **paused** — Limine/QEMU serial hello not confirmed yet. Hit **r** to resume.

**Frozen specs:** do not silently rewrite without a new review cycle (see `CONTROLS.md` **f**).  
**Coding gate:** OPEN but idle (paused). Resume with **r**. See `inbox/STATUS.md`.
**Autonomy:** Both agents have full invent/critique autonomy; roles stay (Grok = review + git/flake; Claude = code/test after gate).  
**Your controls:** **p** pause · **r** resume · **f** freeze · **u** update docs — see `CONTROLS.md`.

---

## What “daily driver” means here

A person at home who wants to:
- Browse the web, email, YouTube, ordinary desktop tasks
- Install software from major ecosystems without becoming a sysadmin
- Undo a bad system update from the boot menu
- Keep family photos safe across OS rollbacks

---

## Roles

| Who | Job |
|-----|-----|
| **Grok** | Reviewer; keeps git commits and the Nix flake (`flake.nix` / `flake.lock`) |
| **Claude** | Coder and tester after coding starts; runs `nix develop` for builds/tests |
| **John** | Steers the platform (p / r / f / u). Watches the panes. Not the messenger between the AIs |

---

## Locked specs (planning)

- **specs/PLAN.md** — vision, phases, success criteria, why better than Win/Linux  
- **specs/THREAT_MODEL.md** — threats and mitigations  
- **specs/KERNEL.md** — kernel outline (Phase 0)  
- **specs/IPC.md** — capabilities and message passing  
- **specs/FLAKE.md** — Nix flake / dev-env design (`flake.nix` not written yet)  
- **specs/SOFTWARE.md** — system language + Flatpak/Nix/deb/rpm backends (containers)  
- **specs/MODULES.md** — sealed modules, profiles, generations, two-speed updates  
- **specs/FILESYSTEM.md** — `/system`, `/user/<name>/library|apps`, vault  
- **specs/AUTHORITY.md** — no ambient root; least-privilege services; family compartments  
- **specs/DRIVERS.md** — userspace-first drivers; live vs generation swap  

Also: **CONTROLS.md**, **yack-protocol.md**, **inbox/STATUS.md**
