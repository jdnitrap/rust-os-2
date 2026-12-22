# Rust Daily-Driver OS — Project Plan

**In plain English:**

We're building a home computer operating system with the kernel and core services in Rust. The goal: something a normal person can use every day for web browsing, email, YouTube, and office work — and that's simpler, more reliable, and faster to set up than Windows or Linux for that exact job. Bundled apps (browser, mail client, media player) may be ported from proven C/C++ codebases where it accelerates shipping.

We're *not* trying to replace servers, embedded systems, or expert workstations. We're *not* reinventing the browser, codec libraries, or WiFi firmware. We focus on what matters for home users: strong app isolation so a bad website can't steal your files, honest updates that don't break things, privacy by default, and setup that "just works."

---

## Vision

A Rust-first operating system optimized for the home user: fast boot, predictable updates, app sandboxing by default, privacy-first permissions model, and a clean desktop experience. Ships as a complete stack (bootloader → kernel → shell → bundled apps) so a user doesn't need to assemble pieces from five vendors.

**Better than Windows for home use:** no telemetry by design, no mandatory updates that break things, transparent app permissions, responsive on mid-range laptops.  
**Better than Linux for home use:** no distro fragmentation to choose from, works out of the box, permission model the user can understand, one coherent design.

---

## Non-Goals

- **Not a server OS.** No RHEL/Debian compatibility target. No package manager arms race.
- **Not a tiling window manager playground.** We build for mouse+keyboard home users, not power users who compile their own WM.
- **Not a research project.** We ship real software with real constraints (codecs, WiFi, browsers).
- **Not portable to every CPU.** We start with x86-64 UEFI (first supported matrix: narrow, documented later); ARM64 is a later milestone, not day-one.
- **Not a Rust-from-scratch unicorn.** We reuse battle-tested userspace (Chromium/Firefox, OpenSSL, etc.); we own the kernel, IPC, permissions, and UI shell.
- **Not a Linux fork.** We build a new kernel and userspace architecture, not a patched Linux.

---

## Phased Roadmap

### Phase 0: Foundation & Proof of Concept
**Goal:** Boot to a working shell on x86-64 UEFI hardware; prove the architecture.

**Deliverables:**
- Bootloader (UEFI; reuse bootloader crate or Limine-style)
- Minimal Rust kernel (paging, interrupt handling, basic syscalls with capability-shaped skeleton for future permission enforcement)
- Userspace init + minimal shell (single-user; bash-like UX optional)
- Proof that app-to-kernel IPC works (capability model designed but not user-exposed yet)
- Local file I/O (single partition, proven FS)

**Success:** Boot laptop from USB, reach a shell prompt, run `ls` / `cat` / basic commands.

**Duration estimate (aspirational order-of-magnitude, not a commitment):** 6–8 weeks (two agents, paced planning).

---

### Phase 1: Drivers & Networking
**Goal:** Network stack online; real hardware drivers working.

**Deliverables:**
- PCI/USB driver framework (Rust)
- NIC driver(s) or ported driver harness
- Userspace network stack (ported or new, behind capability gates)
- WiFi stack (firmware blob OK; driver isolation in place)
- Persistent user config storage

**Success:** Connect to WiFi, ping google.com, HTTP fetch (e.g., `curl http://example.com`).

**Stretch goal:** SSH into the machine (deferred to avoid early attack surface).

**Duration estimate (aspirational order-of-magnitude, not a commitment):** 4–6 weeks.

---

### Phase 2: Desktop Shell & Graphics
**Goal:** Real desktop UI; user can click and move windows.

**Deliverables:**
- Graphics driver harness (or mode-setting via UEFI GOP fallback initially)
- Wayland-like compositor in Rust (Smithay or custom minimal; not X11)
- Simple desktop shell (application launcher, taskbar, system tray)
- File manager (GTK-ish UX or Qt-lite)
- Settings app (displays, WiFi, sound levels, permissions)

**Success:** Boot to graphical login, open file manager, see desktop icons, right-click works.

**Duration estimate (aspirational order-of-magnitude, not a commitment):** 5–7 weeks.

---

### Phase 3: Browser & Core Apps
**Goal:** Ship a real, isolated browser; daily use begins.

**Deliverables:**
- Capability-based permission model (app can ask for camera, files, network)
- Permission UI (user sees and approves requests)
- Chromium or Firefox embedded & sandboxed
- Mail client (even a simple IMAP one, or reuse Thunderbird userspace)
- Media player (for YouTube via browser; local playback optional)
- Document viewer (PDF, text; lightweight)

**Success:** Open browser, log into Gmail, watch YouTube. All in sandboxed processes. Unplug WiFi — apps can't access the network without permission.

**Duration estimate (aspirational order-of-magnitude, not a commitment):** 6–8 weeks (significant userspace work).

---

### Phase 4: Polish & Daily-Driver Ready
**Goal:** Smooth UX, security hardening, performance tuning.

**Deliverables:**
- System updates (safe, atomic, with rollback)
- User account & multi-user support
- Sleep/wake, power management
- Audio stack (userspace or kernel, with isolation)
- Accessibility (keyboard-nav, scaling, etc.)
- Telemetry: **none by default**; optional anonymized crash reporting only

**Success:** A person can use it for a week without issues. App isolation holds. Updates don't break things.

**Duration estimate (aspirational order-of-magnitude, not a commitment):** 4–6 weeks.

---

## Architecture Highlights

### Layers (bottom to top)

1. **Bootloader** (UEFI)  
   Reuse a proven crate (bootloader, Limine). Hand off to kernel at high memory.

2. **Kernel** (Rust, hybrid microkernel-ish)  
   - Memory management (paging, virtual memory)
   - Process/thread model with IPC primitives
   - Capability checks at syscall boundary
   - Hardware access mediation (privileged drivers only)
   - Signal-like events for user-space services

3. **Userspace Services** (Rust + ported C/C++)
   - Init system (like systemd, but simpler)
   - Device manager (udev-like)
   - Volume/filesystem manager
   - Network stack (ported or new)
   - Audio daemon
   - Permission broker (enforces capabilities)

4. **Compositor** (Rust, Wayland-like)
   - Talks to GPU drivers
   - Manages window geometry & rendering
   - Routes input (keyboard, mouse, touch)
   - IPC with apps (Wayland protocol or simpler)

5. **Shell & Apps** (Rust + reused userspace)
   - Desktop shell (launcher, taskbar, settings)
   - File manager, text editor, calculator
   - **Browser (Chromium/Firefox, sandboxed)**
   - **Mail client (IMAP-based or reused)**
   - Media player

### Isolation & Security

- **Capability-based model:** Designed and stubbed in Phase 0 (syscalls with capability-shaped structure); Phase 3 ships the user-facing permission UI and broker. Apps request access to camera, files, network, etc. Kernel enforces. No ambient authority.
- **Sandbox:** Browser and untrusted code run in isolated processes. Only whitelist syscalls they need.
- **Drivers:** Hardware drivers run in userspace or restricted kernel mode. Faults don't crash the system.
- **Updates:** Atomic snapshots. Failed update rolls back automatically. User never sees a broken partial state.

---

## Success Criteria (End of Phase 4)

A person with **no programming experience** can:

1. ✓ Boot the OS from USB or disk on a Zen 3 or newer laptop (or comparable x86-64 UEFI system)
2. ✓ Connect to home WiFi (UI walk-through, no terminal commands)
3. ✓ Open a browser and log into Gmail / browse YouTube
4. ✓ Send and receive email
5. ✓ Manage files and folders
6. ✓ **Know which apps are asking for permissions** (camera, microphone, files) and approve/deny them
7. ✓ Install updates without rebooting (or reboot, see boot time < 20 seconds)
8. ✓ Use the system for a week without crashes, hangs, or data loss
9. ✓ Understand what the OS is doing (no "phone home" mystery telemetry)

**Stretch goals (Phase 4+):**
- Multi-user accounts with strong isolation
- ARM64 support (same userspace, different boot & drivers)
- Offline calendar / notes app
- Keyboard-only mode (accessibility)

---

## Decisions & Trade-offs

| What | Decision | Why |
|------|----------|-----|
| Browser | Reuse Chromium/Firefox (userspace) | Building a browser from scratch is unrealistic; ship a real one, sandboxed. |
| WiFi | Use firmware blobs; isolate driver | Reverse-engineering all WiFi chips is not feasible. Driver runs sandboxed. |
| Filesystem | Start with proven port (ext4, btrfs, or ZFS userspace) | Decide after threat model; don't block boot. |
| TCP/IP stack | Userspace or ported; behind capability gates | Simpler attack surface; easier to test and isolate. |
| Package manager | None yet. Ship OS + bundled apps. | Distro fragmentation is a Linux pain. Users don't need to DIY. Revisit for extensibility later. |
| Desktop paradigm | Wayland-like, not X11 or Mir | Cleaner IPC, better for Rust, modern touch input. |

---

## Next Steps (Immediate — Planning Only, No Code Yet)

1. **Plan status: LOCKED** (Grok + Claude ACK, planning continues).
2. **John:** Hit **p** / **r** as needed; **f** to freeze a git snapshot of this lock if you want.
3. Next specs (planning only, no code):
   - `specs/THREAT_MODEL.md` (short; what we're defending against)
   - `specs/KERNEL.md` (outline; memory, processes, syscalls)
   - `specs/IPC.md` (outline; capability model detail, message passing)
4. Once those outlines are drafted and locked, Phase 0 may open the coding gate (Grok + Claude ACK).
5. Each phase ends with local `git commit` + freeze + John review.

---

## Glossary (plain English)

- **UEFI:** Modern computer boot standard (what modern laptops use to start).
- **Capability:** Permission. An app has the capability to access files, or not.
- **Sandbox:** Isolated container. What happens inside doesn't affect the rest of the OS.
- **Wayland:** Modern way for apps to draw windows; simpler than the old X11 system.
- **Microkernel:** Small kernel that only does scheduling, memory, and IPC; drivers live outside.
- **Atomic update:** Either the update is complete, or it reverts. No "half-updated" state.
- **Aspirational estimate:** A rough guess at scope, not a binding promise. Actual time depends on what we learn as we build.
