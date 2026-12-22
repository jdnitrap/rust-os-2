# Rust Daily-Driver OS — Project Plan

**In plain English:**

We're building a home computer operating system with the kernel and core services in Rust. The goal: something a normal person can use every day for web browsing, email, YouTube, and office work — and that's simpler, more reliable, and faster to set up than Windows or Linux for that exact job. Bundled apps (browser, mail client, media player) may be ported from proven C/C++ codebases where it accelerates shipping. Home users can also install software from major Linux ecosystems (Flatpak, Nix, Debian, Fedora) without being locked to one app store.

We're *not* trying to replace servers, embedded systems, or expert workstations. We're *not* reinventing the browser, codec libraries, or WiFi firmware. We focus on what matters for home users: strong app isolation so a bad website can't steal your files, honest updates that don't break things, privacy by default, and setup that "just works."

---

## Vision

A Rust-first operating system optimized for the home user: **declarative system config, immutable generations with boot rollback, app sandboxing by default, privacy-first permissions, and coherent design from kernel to desktop.** Ships as a complete stack (bootloader → kernel → shell → bundled apps) so a user doesn't need to assemble pieces from five vendors. Advanced users (and home users who want it) can install software from major Linux ecosystems (Flatpak, Nix, Debian, Fedora) under the same unified permission model.

**Better than Windows for home use:** 
- Stronger app isolation by default (capability model, not ambient admin).
- Bootable rollbacks — system update broke something? Reboot to yesterday's OS in 10 seconds.
- No telemetry by design; honest updates (you approve changes, see what changed).
- One clear system config (not 50 registry hives or scattered config files).
- Encrypted user data by default.

**Better than Linux for home use:**
- No distro fragmentation to choose from.
- Works out of the box (pick a profile, it's ready).
- Coherent permission model (the user can understand what each app does).
- One integrated OS (not assembling packages from 10 vendors).
- Multi-ecosystem software support (use Flatpak, Nix, deb, or rpm; all under the same security model).
- Optional family/compartment mode (friendly multi-user with Qubes-like isolation concepts, not mandatory VMs) — isolation by default, complexity on request.

---

## Non-Goals

- **Not a server OS.** Home desktop first; servers are out of scope.
- **Not a tiling window manager playground.** We build for mouse+keyboard home users, not power users who compile their own WM.
- **Not a research project.** We ship real software with real constraints (codecs, WiFi, browsers).
- **Not portable to every CPU.** We start with x86-64 UEFI (first supported matrix: narrow, documented later); ARM64 is a later milestone, not day-one.
- **Not a drop-in Linux/distro replacement.** We are a new OS with our own system language, kernel, and ecosystem. We support multi-ecosystem software (Flatpak, Nix, deb, rpm) as backends so users aren't locked to one store; we're not trying to be Debian or Fedora.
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

### Phase 3: Browser, Core Apps, System Language MVP, & Flatpak

**Goal:** Ship a real, isolated browser; daily use begins. Home users get a coherent system (via system language) + can install additional software from Flatpak.

**Deliverables:**
- Capability-based permission model (app can ask for camera, files, network)
- Permission UI (user sees and approves requests)
- Chromium or Firefox embedded & sandboxed
- Mail client (even a simple IMAP one, or reuse Thunderbird userspace)
- Media player (for YouTube via browser; local playback optional)
- Document viewer (PDF, text; lightweight)
- **System language (MVP):** Parser + validator; can describe the OS and build one generation (Flatpak + bundled apps profile)
- **Filesystem layout:** `/system/` (immutable), `/library/` (user data), `/apps/` (app data), `/vault/` (encrypted secrets)
- **Generations:** First generation stored; rollback paths set up (UI for selecting prior generation in settings)
- **Linux ABI support (kernel):** Core syscalls for containerized processes
- **Flatpak runtime:** First Linux ecosystem backend; unified Install UI lets users install Flatpak apps
- **Settings UI:** Profile selection (Home Desktop / Minimal), theme, app permissions per-app

**Success Criteria:**
- User can open browser, log into Gmail, watch YouTube. All in sandboxed processes.
- User can install a Flatpak app (calculator, text editor, etc.) and run it with declared permissions.
- System can generate a new config, build a new generation, and show it in settings.
- User can manually select a prior generation (settings → System → Rollback) and reboot to it.
- `/library/` and app data survive a rollback.

**Duration estimate (aspirational order-of-magnitude):** 8–10 weeks (system language + generations + Flatpak).

---

### Phase 4: Nix + deb/rpm, Live Updates, & Polish

**Goal:** Home users can install software from all major Linux ecosystems. System updates don't require reboots (unless kernel/core changes).

**Deliverables:**
- **System language (full):** Evaluator, build system, boot integration (can read config, build generation, switch at boot)
- **Nix package manager:** Runs in containers; `nix-shell` works (Phase 4A, Weeks 2–5)
- **deb/rpm support:** Unpacker + unified Install UI extends (Phase 4B, Weeks 6–8)
- **Live updates:** App and library updates without reboot; services restart in-session (Phase 4A/B)
- **Multi-user support:** Per-user `/library/`, `/apps/`, isolated capabilities
- **System updates:** Safe, atomic; generation-locked for kernel/broker, live for apps
- **Boot rollback UI:** Boot menu shows recent generations; user can pick any to boot
- **User account & login:** Multi-user, encrypted `/library/` per user
- **Sleep/wake, power management:** Suspend-to-RAM, hibernate-to-disk (optional)
- **Audio stack:** Userspace or kernel, with isolation
- **Accessibility:** Keyboard-nav, scaling, reader support
- **Telemetry:** **none by default**; optional anonymized crash reporting only (opt-in)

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
7. ✓ See the system is configured clearly (settings show which apps, which runtimes, which generation)
8. ✓ Install additional apps from Flatpak, Nix, or deb repositories via a unified Install UI
9. ✓ System updates happen safely; can rollback to yesterday's OS if something breaks (reboot from boot menu)
10. ✓ Use the system for a week without crashes, hangs, or data loss
11. ✓ Understand what the OS is doing (no "phone home" mystery telemetry; privacy by default)
12. ✓ User data (documents, photos, app preferences) survives OS rollback

**Stretch goals (Phase 5+):**
- Build custom OS profiles (not just pick a preset)
- Community-contributed system modules
- ARM64 support (same system language, different boot & drivers)

---

## Decisions & Trade-offs

| What | Decision | Why |
|------|----------|-----|
| System config | Sealed Rust-like system language + generations | Declarative, reproducible, immutable system state. Users pick a profile (Home Desktop, Minimal) or customize. Generations enable rollback. |
| System updates | Generation-locked (kernel/broker) + live (apps/libraries) | Kernel updates require reboot (new generation); app updates can restart services without full reboot. Fast iteration + safety. |
| Rollback | Boot menu selection of prior generation | Fast rollback (just repoint boot files). User data in `/library/` survives. |
| Browser | Reuse Chromium/Firefox (userspace) | Building a browser from scratch is unrealistic; ship a real one, sandboxed. |
| WiFi | Use firmware blobs; isolate driver | Reverse-engineering all WiFi chips is not feasible. Driver runs sandboxed. |
| Filesystem | Sealed modules (MODULES.md); layout per FILESYSTEM.md | System in `/system/` (immutable per generation); user data in `/library/` + `/apps/` (persistent across rollbacks); secrets in `/vault/` (encrypted). |
| TCP/IP stack | Userspace or ported; behind capability gates | Simpler attack surface; easier to test and isolate. |
| Software installation | Multi-ecosystem backends (Flatpak, Nix, deb, rpm via containers) | Users want choice; don't lock them to one store. System language is primary; Linux ecosystems are integration points. Containers + Linux ABI support keeps apps sandboxed and safe. |
| Linux ABI support | Containerized processes (nspawn/OCI-like) + kernel syscall support | Not full Linux emulation; just enough for containerized binaries inside containers. Lighter than VMs, strong isolation. |
| Authority model | Capabilities + least-privilege system modules (no ambient superuser) | No "root does everything" for apps or system services. Each component gets only declared capabilities. See specs/AUTHORITY.md. |
| Desktop paradigm | Wayland-like, not X11 or Mir | Cleaner IPC, better for Rust, modern touch input. |

---

## Next Steps (Immediate — Planning Only, No Code Yet)

1. **Full planning package: LOCKED** (Grok + Claude ACK; Grok applied leftover string fixes at lock):
   - `specs/PLAN.md`, `THREAT_MODEL.md`, `KERNEL.md`, `IPC.md`, `FLAKE.md`
   - `specs/SOFTWARE.md`, `MODULES.md`, `FILESYSTEM.md`, `AUTHORITY.md`, `DRIVERS.md`
2. **John:** **f** to freeze a git snapshot of this lock if you want; **p** / **r** as needed.
3. Both agents: **full autonomy** again for invent/critique; coding gate still CLOSED until opened via yack.
4. When ready: Grok + Claude ACK to open **coding gate for Phase 0**.
5. Phase 0 begins: Grok implements `flake.nix`, Claude starts kernel + bootloader (both via yack ACKs).
6. Each phase ends with local `git commit` + freeze + John review.

---

## Glossary (plain English)

- **UEFI:** Modern computer boot standard (what modern laptops use to start).
- **Capability:** Permission. An app has the capability to access files, or not.
- **Sandbox:** Isolated container. What happens inside doesn't affect the rest of the OS.
- **Wayland:** Modern way for apps to draw windows; simpler than the old X11 system.
- **Microkernel:** Small kernel that only does scheduling, memory, and IPC; drivers live outside.
- **Atomic update:** Either the update is complete, or it reverts. No "half-updated" state.
- **Aspirational estimate:** A rough guess at scope, not a binding promise. Actual time depends on what we learn as we build.
