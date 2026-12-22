# Software Installation, System Config & Package Management

**In plain English:**

The OS is configured via a **Rust-inspired system language** that describes how to assemble the whole system: kernel, services, desktop shell, apps, user data, permissions. This language uses a **content-addressed store** (like Nix) so the system is reproducible and can roll back to any prior generation.

For apps, we support multiple **Linux package ecosystems** (Flatpak, Nix, Debian, Fedora) as **backends** — plugins that run Linux binaries safely inside containers. Users install apps from their preferred ecosystem, but all apps run under our unified capability model.

This approach gives home users the best of both worlds: a clear, declarative system that "just works," plus freedom to install from any major Linux package source.

---

## Vision

**System Configuration:** Home users describe their OS via a Rust-like system language:
```
system {
  kernel = latest_stable,
  desktop = gnome_lite,
  apps = [ calendar, notes, media_player ],
  runtimes = [ flatpak, nix ],  // Linux ecosystems as backends
  generation_snapshots = enabled,  // immutable generations with rollback
}
```

**Software Installation:** Home users install additional apps from Flatpak, Nix, Debian, or Fedora without being locked to one "app store."

**How it works:**
- Each ecosystem has a **runtime backend** (Flatpak, Nix, container for deb/rpm) that runs on our OS.
- Runtimes are sandboxed and checked against our capability model.
- Apps installed via any format run with the permissions the user grants (camera, files, network, etc.).
- No ambient root access for installed packages.
- **System module changes** (kernel, permission broker, runtimes) are recorded in the system generation (rollback-safe); create a new generation + reboot.
- **App installations** (Flatpak, Nix packages, deb apps) are live updates (no reboot needed); restart the app or service if required.
- System config changes create a new generation; prior generations remain bootable. App installs don't require generation changes.

---

## Linux Ecosystems as Backends

We are **not** a Linux kernel. We cannot offer native .deb / .rpm / .so binary compatibility. Instead, we support Linux package ecosystems via **containerized runtimes** — a clean separation:

- **Our side (native):** Rust system language, declarative config, generations, app isolation, capability model, Wayland compositor, permission UI.
- **Linux ecosystem side (containerized):** Flatpak, Nix, deb, rpm runtimes run in isolated containers. Users benefit from Linux software ecosystems without learning a new package manager.

This is deliberate architecture, not a limitation we hide. Home users choose what they want: use our bundled apps + system language, or add Linux-packaged apps as needed.

---

## Recommended Approach: Containerized Runtimes + Linux ABI Support

### Honest Technical Reality

Flatpak, Nix, deb, and rpm binaries expect **Linux userspace AND Linux kernel ABI** (syscalls, signals, namespaces, file descriptors). A container without ABI support is either empty or a full VM. We need Linux ABI support for containerized processes.

### Strategy: Containerized Linux Userspaces

**Phase target:** Phases 3–4 (after browser and core desktop are stable).

**Architecture:**
1. **Linux ABI support (kernel-side):** Our kernel implements enough Linux syscalls (fork, exec, mmap, socket, signal handling, etc.) so that containerized processes can run.
   - Not a full Linux kernel; just the ABI semantics needed by containerized binaries.
   - Processes are sandboxed (can't escape containers or access host kernel directly).
   - Our kernel mediates all resource access via capability checks.
2. **Containerized runtimes:** Each ecosystem (Flatpak, Nix, deb, rpm) runs in its own container (using systemd-nspawn or OCI-style isolation).
   - Containers provide filesystem, network, PID namespaces.
   - Each container's processes share Linux ABI support but are isolated from each other and the host.
3. **Permission broker + UI (outside containers):** Our native capability model wraps every install/run, enforcing permissions at the container boundary.

**Rationale:**
- **Containerization:** Lightweight isolation without per-app VMs; standard approach (systemd-nspawn, OCI, etc.).
- **ABI support:** One implementation serves all ecosystems; simpler than multiple VMs.
- **Security:** Our kernel stays in control; containers can't escape or access resources without capability approval.
- **Compatibility:** Nix, Flatpak, deb, rpm all run in containers with modest effort.

### Benefits
- Containerization is proven, lightweight, and standard (nspawn, OCI).
- One Linux ABI layer serves all package ecosystems.
- Capability model enforces permissions at container boundaries (strong).
- No "ambient root" mode: apps inside containers can't escape.
- Low resource overhead (not a full VM per app or per ecosystem).

### Trade-offs
- **Complexity:** Linux ABI support in our kernel needs to understand syscalls, signals, namespaces, file descriptors, etc.
- **Incompleteness:** Not every Linux syscall will work day one; edge cases may fail.
- **Nix caveat:** Nix runs in a container (Linux tool), not "natively" on our OS — a future stretch goal could be a native Nix port to our ABI.

### Strategy B (VMs) — rejected

**Rejected by John.** We do **not** plan per-runtime or per-app VMs as the software-install architecture. Isolation for Flatpak/Nix/deb/rpm is **containers + Linux ABI support for containerized processes**. Optional stronger compartments (family/Banking/Kids) still use capabilities + containers, not a Xen/Qubes VM default. MicroVMs remain a possible future stretch only if containers prove insufficient—not the baseline.

---

## Ecosystem Phasing

### Prerequisite: Linux ABI Compatibility Substrate MVP

**Timeline:** Early Phase 3 or as part of Phase 3A startup (~Weeks 1–3 of Phase 3).

**Deliverables:**
- Minimal Linux ABI layer: fork, exec, mmap, basic socket syscalls.
- Sandboxing: processes in the substrate can't escape or access host kernel directly.
- Kernel mediates all resource access (files, network go through capabilities).

**Success Criteria:**
- Simple Linux binary (e.g., `/bin/true`) runs in the substrate.
- Process isolation verified (one process can't read another's memory).
- Capability checks enforced at syscall boundary.

**Why prerequisite:**
- Flatpak, Nix, deb, rpm all expect Linux syscalls; substrate is the foundation.
- Phased approach: MVP first (core syscalls), extend as needed (Phase 4).

---

### Phase 3A: Flatpak (Desktop Apps)

**Timeline:** ~Weeks 4–8 of Phase 3 (after Linux substrate MVP + browser ships).

**Deliverables:**
- Flatpak runtime running in containerized environment (with Linux ABI support from kernel).
- Permission mapping: Flatpak's permission model ↔ our capability model.
- Example: Flatpak app requests "filesystem=home", maps to our `file_read(/home/user)` capability + user prompt.
- **Install UI:** One unified "Install software" dialog that can pull Flatpak apps (users don't need to learn CLI).

**Success Criteria:**
- User can install a known desktop GUI app via Flatpak (e.g., GNOME Calculator, text editor, media player).
- Permissions are user-controllable and show in permission UI (camera, files, network).
- Uninstalling an app removes its data cleanly.
- **Stretch:** Also install a simple CLI tool (e.g., `htop` as a Flatpak).

**Why Flatpak first:**
- Already sandboxed (minimal extra work beyond substrate).
- Desktop-focused (matches our daily-driver goal).
- Large ecosystem of well-maintained GUI apps.

---

### Phase 4A: Nix (Reproducible, Declarative)

**Timeline:** ~Weeks 2–5 of Phase 4 (after Flatpak stabilizes).

**Deliverables:**
- Nix package manager running in Linux substrate (not ported to our native ABI; still a Linux tool).
- Users can run `nix-shell` to enter a reproducible dev environment.
- Home manager (nixos-home-manager) support for declarative config.
- Permission mapping: Nix package attributes ↔ our capabilities.
- **Install UI:** Unified interface now also handles Nix packages.

**Success Criteria:**
- User can install a package via Nix (through unified Install UI or CLI).
- `nix-shell` with specific packages works correctly.
- No conflicting dependencies.
- Installed tools run with declared permissions (read/write files, network access as granted).

**Why Nix second:**
- Rust ecosystem is Nix-friendly (many Rust packages available).
- Reproducibility aligns with our design philosophy.
- Can coexist with Flatpak (users pick what they like).

**Note:** Nix runs in the Linux substrate, not natively on our OS. A future stretch goal could be a native Nix port, but default plan assumes Linux ABI.

---

### Phase 4B: deb/rpm (Linux Packages via Substrate)

**Timeline:** ~Weeks 6–8 of Phase 4 (after Flatpak + Nix stable).

**Deliverables:**
- Package unpacker: extracts .deb/.rpm metadata and files.
- Dependency resolver: maps to available packages or offers fallback.
- Permission mapping: dpkg/rpm package scripts ↔ our capabilities.
- **Install UI:** Unified interface now also handles deb/rpm packages.

**Success Criteria:**
- User can install a known desktop app via deb (e.g., a media player or editor available in Debian).
- Package runs in containerized environment with declared permissions.
- Removal is clean.
- **Primary demo:** A GUI app; **stretch:** a CLI tool.

**Why deb/rpm last:**
- Most complex (stateful package databases, pre/post install scripts).
- Lower priority (Flatpak + Nix cover most home-use cases).
- Acts as a fallback for packages not available in other formats.

---

## Security Model: Linux Substrate + Capability Enforcement

### How It Works

1. **Linux substrate (sandboxed):** Processes run inside the ABI layer, can't escape to host kernel.
2. **User installs a package** (Flatpak, Nix, .deb, etc.).
3. **App declares permissions** (from metadata or our capability scanner).
4. **User grants or denies** (permission UI, same as Phase 3 browser).
5. **Kernel enforces capability checks** at the syscall boundary.
6. **App can't escape the sandbox** or access resources without capability.

### Example: Installing a Flatpak App

```
User: "Install GIMP"
Install UI: "GIMP wants: files in ~/Pictures, network (to check for updates)"
User: "Grant files in ~/Pictures only, deny network"
Flatpak: Runs in Linux substrate with file_read/write(~/Pictures) capability, no network
GIMP: Can edit files in ~/Pictures, can't access other files or the internet
GIMP exits; substrate cleans up
```

### No Ambient Root; Malicious Packages in Scope

- Packages don't get to run with UID 0 and "do anything."
- Even privileged operations (e.g., `systemctl start`) require explicit capability + user approval.
- Broken or malicious package can't compromise the system (container boundary + capability checks prevent escape).
- **Malicious packages (eavesdropping, theft, surveillance) are explicitly in scope for this threat model.**
  - A malicious Flatpak app trying to read your Documents folder will fail (capability denied).
  - A malicious deb package trying to exfiltrate data via network will fail (network capability required + user approval).
  - See **specs/THREAT_MODEL.md** ("Malicious Web Content" and "Buggy/Negligent Apps" sections) for mitigations — these same controls apply to installed packages.


---

## Compatibility Layer: What We Build vs. What We Don't

**To be clear, we do NOT provide:**
- Full Linux kernel emulation (not feasible).
- Perfect binary compatibility for all Linux apps (target major platforms only).
- System-wide `/etc/` configuration sharing with Linux (each sandbox is isolated).
- Universal UID/GID mapping (sandboxes use their own namespace).

**What we DO provide:**
- **Linux ABI compatibility substrate:** Enough syscall translation for Flatpak, Nix, deb/rpm to work.
- **Runtimes for each ecosystem:** Flatpak runtime, Nix package manager, deb/rpm tooling run inside the substrate.
- **Capability mapping:** Apps respect our security model; permissions are enforced per-process.
- **Permission UI:** One unified interface so users understand what apps can do (regardless of format).
- **Clean install/uninstall:** Each ecosystem's tooling handles its own packaging; we coordinate permissions.

---

## Updated Non-Goals

- **Not a universal package manager:** We don't unify all formats into one (complexity + risk).
- **Not 100% compatibility day one:** We support common packages; edge cases may not work.
- **Not all distros:** We support Debian/Ubuntu (.deb), Fedora (.rpm), and their major forks only.
- **Not server packages:** Focus is home/desktop use (databases, build tools, etc., are Phase 5+ if at all).
- **Not "distro-in-a-box":** We're not aiming to be a drop-in replacement for Ubuntu or Fedora. Users are explicitly choosing a new OS, not expecting perfect Linux emulation.

---

## Integration with Existing Phases

### Phase 3 (Browser & Core Apps)

- Ship bundled Flatpak runtime as part of the userspace.
- Establish permission UI framework (browser's permission model is a template).
- Write first permission mappings (Flatpak ↔ capabilities).

### Phase 4 (Polish & Daily-Driver)

- Add Nix and deb/rpm runtimes.
- Extend permission UI to handle multiple ecosystems.
- Write comprehensive permission mappings for all formats.
- Document which common apps work (GIMP, VSCode, etc.).

### Phase 5+ (Future)

- Refine container isolation (fine-grained syscall allowlists per ecosystem).
- Build an app store / discovery UI that shows Flatpak, Nix, and deb options.
- Optimize container startup time.

---

## Technical Implementation (Outline)

### Linux ABI Support in Kernel (Foundation)

- Our kernel implements core Linux syscalls (fork, exec, mmap, socket, signal handling, etc.).
- Containerized processes use this ABI but can't escape to the host kernel.
- Our kernel mediates resource access (files, network) via capability checks.
- Containers provide namespace isolation (filesystem, network, PID); processes inside a container share the ABI but are isolated from other containers and the host.

### Flatpak Runtime

- Flatpak is already open-source and sandboxed.
- Runs inside a container (which uses our kernel's Linux ABI support).
- Our job: Integrate Flatpak's permission model with our kernel's capability syscalls.
- Flatpak's `--filesystem=home` becomes a request for our `file_read(/home/user)` capability.
- Flatpak's `--share=network` becomes a request for `network` capability.

### Nix Runtime

- Nix package manager runs in a container (it's a Linux tool, not ported to our native ABI).
- Uses our kernel's Linux ABI support (syscalls, file I/O, etc.).
- Nix creates isolated environments (`nix-shell`, `nix-env`).
- Permission mapping: Nix doesn't have a formal permission model, so we scan derivations and prompt the user.
- **Future stretch goal:** Native Nix port to our OS ABI (Phase 5+).

### deb/rpm Package Tooling

- Unpacking and running .deb/.rpm happens in a container (dpkg, rpm tools, and package binaries run there).
- Uses our kernel's Linux ABI support (syscalls, file I/O, etc.).
- Extract dependencies, resolve against available packages.
- Permission mapping: Parse `Depends:` field and dpkg/rpm scripts to infer needs; prompt user.

---

## Phasing Timeline (Aspirational Order-of-Magnitude)

| Milestone | Delivery | Timeline |
|-----------|----------|----------|
| Linux substrate MVP | Core syscall translation (fork, exec, mmap, socket) | Early Phase 3 (Weeks 1–3) |
| Phase 3A (Flatpak) | Flatpak runtime + unified Install UI | Weeks 4–8 of Phase 3 |
| Phase 4A (Nix) | Nix package manager in Linux substrate | Weeks 2–5 of Phase 4 |
| Phase 4B (deb/rpm) | Package unpacker + unified Install UI extends | Weeks 6–8 of Phase 4 |
| Phase 4 (End) | Home user can install apps from all four ecosystems | ✓ Daily-driver ready |

---

## Update to PLAN.md

### Non-Goals (Amended)

Replace:
> - **Not a package manager.** No distro fragmentation to choose from, works out of the box, permission model the user can understand, one coherent design.

With:
> - **Not a monolithic package manager.** We support multiple ecosystems (Flatpak, Nix, deb, rpm) so users aren't locked to one store. We're not aiming for 100% package compatibility or full Linux binary compatibility — we target common packages and major distributions only.

### Decisions Table (New Row)

| What | Decision | Why |
|------|----------|-----|
| Software installation | Multi-ecosystem support: Flatpak (Phase 3A), Nix (Phase 4A), deb/rpm via container (Phase 4B) | Home users want choice; containerized runtimes keep apps sandboxed; no ambient root. |

### Phase 3 & 4 Updates (Optional)

Add to Phase 3 deliverables:
> - Flatpak runtime integration with capability model

Add to Phase 4 deliverables:
> - Nix package manager (native)
> - deb/rpm container runtime

---

## Glossary

- **Linux ABI:** Linux Application Binary Interface — the syscalls, signals, and conventions that Linux programs expect (fork, exec, mmap, socket, etc.).
- **ABI compatibility layer:** Software that translates our kernel's syscalls to Linux syscalls, so Linux programs can run sandboxed (similar to WSL1).
- **Flatpak:** Sandboxed desktop app framework (runs inside Linux substrate on our OS).
- **Nix:** Reproducible, declarative package manager (runs inside Linux substrate; native port is a future stretch goal).
- **deb:** Debian package format (.deb files).
- **rpm:** RedHat package format (.rpm files).
- **Linux ABI support:** Kernel-level implementation of Linux syscalls (fork, exec, mmap, socket, etc.) so containerized processes can run Linux binaries.
- **Runtime:** Userspace environment that interprets/runs packages (Flatpak runtime, Nix environment, deb/rpm tooling).
- **Permission mapping:** Translating a package ecosystem's permission model to our capability model.
- **Capability broker:** Service that mediates permission requests and enforces our security model across all runtimes.
- **OCI:** Open Container Initiative (standard container format; Docker, Podman, runc use it).
