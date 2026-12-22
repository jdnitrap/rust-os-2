# Authority Model: Least-Privilege Services & No Ambient Superuser

**In plain English:**

Traditional Unix/Linux has a "root" user that can do anything. Linux desktops often run half the system as root (screen locker, network manager, audio daemon, updater, etc.). This is a massive security risk: a bug in any of them becomes a system-wide compromise.

We use a **capability-based authority model** instead. Each component (service, app, daemon) gets only the specific permissions it declares. No "root superuser" that bypasses everything. No "if you need something, use sudo." Instead: **narrow roles + least privilege + clear audit trail.**

---

## Principle: No Ambient Superuser

### What We Don't Have

- **No `root` user with ambient authority.** There is no UID 0 that bypasses capability checks.
- **No `sudo` command.** Apps and services don't escalate to "do anything."
- **No ambient admin for system services.** The network daemon, updater, compositor, etc. don't run as root.

### What We Do Have

- **Narrow roles:** Permission broker, updater, device manager, user admin, recovery unlock.
- **Explicit capabilities:** Each role declares what it needs; kernel enforces the boundary.
- **Delegation, not elevation:** Services request specific actions; a broker approves and executes them (doesn't give the service root).
- **Clear audit trail:** Every privileged operation is logged (which service, what it did, what authorization was needed).

---

## Narrow Roles (Not Root)

### 1. Permission Broker

**Purpose:** Mediate permission requests from apps and services.

**Capabilities:**
- Read app manifests (what they're asking for).
- Read user preferences (what the user allowed).
- Call kernel to grant/revoke capabilities.
- Log permission changes.

**What it does NOT:**
- Run apps directly (compositor does that).
- Access user files directly (apps do that via capabilities).
- Modify system config (generations do that).

---

### 2. System Updater

**Purpose:** Download, verify, and install OS updates (new generations).

**Capabilities:**
- Download from trusted sources (GPG-verified).
- Write to `/system/generations/` (read-only except when building new generation).
- Build new generation (invoke build system).
- Modify bootloader pointers (which generation to boot next).
- Log update progress.

**What it does NOT:**
- Modify user files (rollback is non-destructive).
- Modify app installation paths (app runtimes do that).
- Execute arbitrary code (all actions are declarative via system language).

---

### 3. Device Manager

**Purpose:** Discover hardware, load drivers, manage device access.

**Capabilities:**
- Enumerate PCI/USB devices.
- Load kernel drivers (via restricted kernel paths, not arbitrary code execution).
- Create device nodes in `/dev/`.
- Grant device access to apps (via capabilities).

**What it does NOT:**
- Modify system kernel (updater does that).
- Change file permissions directly (capabilities do that).
- Run user applications.

---

### 4. User Admin

**Purpose:** Create, modify, delete user accounts; manage user data.

**Capabilities:**
- Create user home directories (allocate `/library/` space).
- Change user passwords (call OS vault service).
- Set user preferences (via system language or settings UI).
- Reset user data (destructive, requires explicit user confirmation).

**What it does NOT:**
- Access other users' encrypted data.
- Bypass permission broker.
- Modify system configuration unilaterally.

---

### 5. Recovery Unlock

**Purpose:** One-time break-glass emergency access (e.g., user forgot password).

**How it works (rarely):**
1. User boots into recovery mode (at boot menu, before OS loads).
2. Recovery subsystem asks security questions or accepts hardware token.
3. If verified, unlock one specific capability (e.g., reset password) and nothing else.
4. System returns to normal mode.

**Capabilities:**
- Very limited; one-time unlock per specific scenario.
- Requires physical access or pre-registered recovery method.
- All actions logged to tamper-evident recovery log.

**What it does NOT:**
- Grant arbitrary root access.
- Bypass the permission broker for normal operations.
- Persist across reboot (one-time only).

---

## Tiny Privileged Helpers (Narrow Kernel Paths)

A few **rarely-used, heavily-audited** kernel paths handle system-critical operations:

### 1. Generation Switch (At Boot Time)

- **Purpose:** Point bootloader to a different kernel + root fs.
- **Who can call:** System updater + user (via recovery/settings).
- **What it does:** Update a small bootloader config file (which generation to load).
- **Audit:** Logged; rollback creates a new audit entry.

### 2. Filesystem Encryption/Unlock

- **Purpose:** Unlock encrypted `/library/` on login.
- **Who can call:** Login service (after user authenticates).
- **What it does:** Provide disk encryption key to kernel; kernel mounts user volume.
- **Audit:** Logged; ties to user login session.

### 3. Driver Load (Privileged Path)

- **Purpose:** Load a hardware driver into the kernel.
- **Who can call:** Device manager (after GPG verification of driver signature).
- **What it does:** Inject driver code into kernel (dangerous; heavily scrutinized).
- **Audit:** Driver must be signed; signature verified before load; operation logged.
- **Mitigation:** Most drivers run in userspace (device drivers sandbox), not kernel-space.

### 4. Capability Grant (Kernel Syscall)

- **Purpose:** Give an app/service a new capability.
- **Who can call:** Permission broker only.
- **What it does:** Kernel updates the capability table for a process.
- **Audit:** Logged; ties to user approval.

---

## System Changes: Declarative, Not Imperative

All system changes happen through the **system language and generation mechanism**, not direct superuser commands:

### Example: Installing a New Flatpak App (Live Update)

```
# User wants to install a Flatpak app
1. User clicks "Install" in app store.
2. App metadata is downloaded and verified.
3. App is extracted to `/apps/*/` or Flatpak container space.
4. Permission broker shows permissions (network, files, camera, etc.).
5. User approves.
6. App is ready to run; existing processes see it immediately (no reboot).
```

Simple, fast, reversible. User can uninstall anytime.

### Example: Changing System Kernel or Modules (Generation-Locked Update)

```
# System updates kernel or core service (e.g., permission broker)
1. Updater fetches update (GPG-verified).
2. System language config is updated: `kernel = "rust-os-kernel-6.2"`
3. Build system evaluates the new config.
4. New generation is built (new `/system/generations/N+1/`).
5. Bootloader is updated to point to new generation.
6. User reboots; new generation loads.
7. If system is bad, user rolls back: reboot, select old generation from boot menu.
```

Safe, atomic, fully reversible.

### Example: Changing a Permission

```
# User wants to allow a camera app to access the camera
1. App requests camera capability.
2. Permission broker shows a dialog to the user.
3. User approves.
4. Permission broker calls kernel syscall: grant_capability(app_id, camera).
5. Kernel updates app's capability table.
6. App can now access camera.
7. User can revoke anytime (settings → Permissions).
```

No `chmod 777`. No `chown root:root`. Capabilities are explicit and auditable.

---

## Multi-User: Admin ≠ All-Seeing

### Admin User vs. Regular User

- **Admin:** Can install system apps (via system language), manage updates, create/delete users.
- **Regular:** Can install personal Flatpak/Nix apps, manage their own files, change their own preferences.

### Admin Cannot See Other Users' Data

- User A's `/library/documents/` is encrypted and owned by User A.
- Admin cannot read it (even as admin).
- Admin can reset User A's password (via recovery), but that's it.
- If admin needs to access User A's files, User A must grant permission (and both see it in the audit log).

---

## Containers: "Root" Inside ≠ Root Outside

### Linux Containers (Flatpak, Nix, deb/rpm)

When a containerized app runs as "root" inside its container:
- It's not real root; it's a container-namespaced UID 0.
- It can't escape the container boundary (kernel enforces namespace isolation).
- It can't access the host's `/system/` or other users' `/library/`.
- Capability checks still apply at container boundaries.

**Example:**
```
Container (Flatpak app)
  - Runs as UID 0 inside container
  - Can do anything within /app-sandbox/
  - Tries to read /library/pictures
  → Kernel: "Do you have file_read(/library/pictures)?" 
  → Capability check: NO
  → System call blocked
```

---

## Comparison: Our Model vs. Linux-Root Model

| Scenario | Our Model | Traditional Linux |
|----------|-----------|-------------------|
| App wants to log to syslog | App requests `log_write` capability; approved or denied | App runs with group rights to `/dev/log`; often unclear |
| System update fails halfway | Rollback to prior generation (all-or-nothing) | Manual recovery; might be in broken state |
| Network manager has a bug | Bug is in network manager's sandbox; can't compromise system | Bug runs as root; full system compromise |
| User wants to install a printer driver | System language config + new generation | `sudo apt-get install printer-driver` (or manual driver install) |
| Admin forgot password | Recovery mode + security questions (break-glass, logged) | Recovery mode + no checks (dangerous) |
| App asks to read all files | Permission broker shows "app wants access to /"; user denies | App has access to everything the user owns (unless sandboxed separately) |

---

## Phasing in Rust OS Roadmap

### Phase 0–1: Foundation (Single User, Root Concept Absent)

- Kernel supports capability syscalls (not enforced yet).
- Init and core services don't have a "root" mode; they're just services with declared capabilities.
- Single-user system (complexity of multi-user deferred).

### Phase 2–3: Permission Broker + Capabilities Enforced

- Permission broker service ships (Phase 3).
- Capability checks enforced at syscall boundary.
- Apps request permissions; broker mediates; user approves.

### Phase 4: System Language + Generations

- System updater service ships (Phase 4).
- Generation switching works (boot-time capability).
- Multi-user support lands (each user has separate encrypted `/library/`).
- Device manager runs least-privilege (device drivers mostly in userspace).

### Phase 5+: Formal Audit + Advanced Roles

- Formal audit system (tamper-evident logs).
- Fine-grained role definitions (per-user admin, app installer, etc.).
- Recovery mode refinements (security questions, hardware tokens, etc.).

---

## Cross-References

- **specs/MODULES.md:** System language modules declared with minimal capabilities.
- **specs/IPC.md:** Capability syscalls and how broker grants them.
- **specs/THREAT_MODEL.md:** No ambient root mitigates many threats (buggy apps, malicious packages).
- **specs/FILESYSTEM.md:** User data isolation; admin can't read other users' library/.

---

## Family PC: Friendly Isolation by Default (Optional Compartments)

### Default: Single Coherent Home Desktop

Out of the box, the OS is a friendly personal computer:
- One user (or one primary family user).
- Isolated apps (sandboxed, capability-based permissions).
- Coherent system (clear config, easy rollback).
- **Isolation happens by default; complexity is optional.**

### Optional: Compartments (Qubes-Inspired Concepts)

**For users who want compartmentalization without full Xen/Qubes complexity:**

Multi-user accounts with friendly names:
- **Personal** — user's private files, apps, browser history
- **Kids** — restricted internet, parental controls, app allowlist
- **Banking** — high-security compartment for finance/passwords (strict isolation, minimal apps)
- **Guest** — disposable session (Flatpak container, data wiped on logout)

**How it works:**
- Each compartment is a separate user account with encrypted `/user/<name>/library/`.
- Login picks the compartment; sessions are isolated.
- **Underlying Qubes ideas (via capabilities + containers):**
  - Network service separate (containers can't access network directly; must ask permission broker).
  - USB service separate (containers see devices via device manager, not direct USB).
  - Graphics service separate (compositor isolates windows).
  - Apps can't directly access hardware; all hardware access is brokered.
- **Result:** Similar isolation concepts to Qubes, but with friendly names and simpler UX (no mandatory VMs).

### Design Principle: Isolation by Default, Complexity on Request

- **Default:** Home users get strong app isolation without learning about compartments.
- **Optional:** Family or security-conscious users can enable compartments (settings → Accounts → Add compartment).
- **Not: "Assign everyone to Xen VMs."** VMs are heavy; we use containers + capabilities for the same isolation benefits.

---

## Glossary

- **Ambient authority:** Automatic "do anything" privilege (like Unix root). We don't have this.
- **Capability:** Explicit permission for a specific action on a specific resource.
- **Narrow role:** Service with one job and only the capabilities it needs to do that job.
- **Generation:** Immutable OS snapshot; changes are declarative (system language), not imperative (sudo commands).
- **Break-glass:** Emergency one-time unlock (recovery mode); logged and limited.
- **Namespace:** Container isolation (e.g., container's UID 0 ≠ host UID 0).
- **Audit trail:** Log of all privileged operations (who, what, when, authorization).
