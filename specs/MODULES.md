# Whole-OS Modularity & System Language

**In plain English:**

The OS is built from **sealed modules** (boot, kernel, services, desktop, runtimes, apps) described in a **Rust-inspired system language**. Users pick a preset profile ("Home Desktop," "Minimal," "Dev Workstation") and get a complete, coherent system. Advanced users can customize by editing the system config. All changes create a new generation with rollback capability.

---

## System Language Overview

The OS is configured via a Rust-like declarative language (name TBD; e.g., `OSLang`):

```rust
// Example: Home Desktop profile
system {
    version = "latest",
    
    boot {
        bootloader = "limine",
        kernel = "rust-os-kernel-6.1",  // Our Rust OS kernel, not Linux
        kernel_params = ["quiet", "acpi=on"],
    },
    
    core {
        init = "our-init",
        broker = "permission-broker",
        compositor = "wayland-compositor",
    },
    
    filesystem {
        root_fs = "ext4",          // Could be btrfs, zfs later
        user_volume_encrypted = true,
    },
    
    runtimes {
        enable = ["flatpak", "nix"],  // Linux ecosystem backends
    },
    
    desktop {
        theme = "light",
        wallpaper = "default-blue",
        taskbar = "simple",
    },
    
    apps {
        bundled = [
            "browser:firefox",         // Browser (Firefox)
            "mail:thunderbird",        // Mail client
            "files:nautilus",          // File manager
            "terminal:gnome-terminal", // Terminal (optional)
        ],
        flatpak = [
            "org.gnome.Calendar",
            "org.gnome.Notes",
        ],
    },
    
    permissions {
        // Default deny all (principle of least privilege)
        defaults = "deny",
        
        // Browser gets network + media (camera/microphone for video calls)
        "firefox" = {
            network = "allow",
            camera = "ask",
            microphone = "ask",
        },
    },
    
    updates {
        check_interval = "weekly",
        auto_download = true,
        apply_on_reboot = true,     // Creates new generation
    },
}
```

**Key Properties:**
- **Declarative:** System state is defined explicitly; no imperative scripts.
- **Reproducible:** Given the same config + source, two machines produce identical systems.
- **Sealed:** The language prevents "escape hatches" (no arbitrary shell commands at build time).
- **Stateless:** System logic is in the config; state is in `/system/generations/`.

---

## Sealed Modules

The OS is composed of **sealed modules** — building blocks with well-defined inputs and outputs:

### Module Types

1. **boot** — Bootloader + kernel + initramfs
2. **kernel** — Our Rust OS kernel (versioned module; not Linux)
3. **services** — Daemons (init, permission broker, compositor, network stack)
4. **desktop** — Window manager, shell, themes
5. **runtimes** — Flatpak, Nix, deb/rpm containers
6. **apps** — Bundled applications (browser, mail, file manager, etc.)
7. **filesystem** — FS type, encryption, mount points
8. **permissions** — Default policy + per-app rules

### Module Properties

Each module declares:
- **Inputs:** Dependencies (e.g., `desktop` needs `services` for IPC).
- **Outputs:** Binaries, config files, metadata.
- **Config:** Options (e.g., theme, color scheme).
- **Permissions:** What capabilities it needs to run.

### Sealed = Reproducible

- Module builds are hermetic (all dependencies included, no network access during build).
- Same inputs → same outputs (bit-identical).
- Modules are versioned and content-addressed.

---

## Profiles: Pre-Built OS Configurations

Users choose a **profile** at install time or change it later:

### "Home Desktop" (Default)

```
boot + kernel + services + desktop + flatpak + nix + bundled apps
(browser, mail, files, calculator, notes, media player)
Encrypted user volume; updates on reboot; rollback available.
```

### "Minimal"

```
boot + kernel + services + files + bundled browser only
No desktop GUI (use terminal for now); no runtimes.
Faster boot, smaller disk footprint.
```

### "Dev Workstation"

```
boot + kernel + services + desktop + flatpak + nix + all runtimes
+ terminal + text editor + git + build tools
Preconfigured for development; updates on reboot.
```

### Custom

Users edit the system config file directly to mix and match modules.

---

## Generations & Immutable System State

### What is a Generation?

A **generation** is a complete snapshot of the OS state:
- Kernel version
- Service versions
- Desktop configuration
- Installed apps
- Permissions policy

### Creating a Generation

When a user changes the system config:
1. System language parser validates the config.
2. Build system (Nix-like) evaluates the config to produce a new generation.
3. New generation is added to `/system/generations/`.
4. Symlink `/system/generations/current` points to the new one.
5. On next reboot, bootloader loads the new kernel + new services.

### Rollback

User can:
- Reboot and select an older generation from the boot menu.
- Or, in OS settings, choose a prior generation and reboot.

Rollback is **fast:** Just repoint boot files and reboot. User data in `/library/` is untouched.

---

## Two Update Speeds

Different parts of the OS need different update cadences:

### Speed 1: Generation-Locked (Full System Update)

Changes require a new generation + reboot:
- **Kernel updates** (security patches, bug fixes)
- **Permission broker** (security-critical)
- **Compositor** (core UI; reboot needed to swap)
- **Core services** (init, device manager)

**Workflow:**
1. User checks for updates.
2. System builds a new generation (new kernel, new broker, etc.).
3. User reboots; new generation loads.
4. If problems, user reboots again and picks old generation.

### Speed 2: Live Update (Restart-Free)

No reboot needed; just restart affected services:
- **Library files** (libc, graphics libraries, etc. shared by multiple apps)
- **App updates** (new browser version, new mail client)
- **Configuration files** (themes, shortcuts, etc.)
- **User preferences**

**Workflow:**
1. User checks for app updates.
2. Download and prepare new files.
3. Coordinator service restarts affected apps.
4. Apps start with new code, no reboot.

**Caveat:** If an app crashes after a live update, rollback is to the last generation (which may be an hour old if live updates happened since boot). That's tolerable for a home user.

### Speed 3: Service Restart (In-Session)

Restart a single service without full reboot:
- **Network manager** (reconnect WiFi after a driver update)
- **Audio daemon** (switch audio output)
- **Permission broker** (reload policies)

**Workflow:**
1. Change affects a single service.
2. Kill the service and restart it.
3. Dependent apps reconnect automatically (via IPC).

---

## Declaring Module Metadata

Modules declare metadata so the system can orchestrate them:

```rust
module "firefox" {
    version = "latest",
    updates {
        speed = "live",        // No reboot needed
        restart_on_update = true,  // Restart app after update
    },
    capabilities {
        requires = [
            "network",         // Can access the internet
            "audio",          // Can play sound
            "camera",         // Can access camera (ask user first)
        ],
    },
}
```

```rust
module "rust-os-kernel" {
    version = "6.1-stable",
    updates {
        speed = "generation",  // Requires reboot
        atomic = true,         // All-or-nothing; no half-updates
    },
    // Other modules depend on kernel, so changing kernel = new generation
}
```

---

## System Language: Implementation Strategy

### Phase 1 (Phase 0 of Rust OS): Parser + Validator

- Write a Rust parser for the language.
- Validator checks for semantic errors (missing dependencies, conflicting flags, etc.).
- Output: validated AST (abstract syntax tree).

### Phase 2 (Phase 1 of Rust OS): Evaluator + Build

- Evaluator transforms the AST into a build plan.
- Build system (like Nix) constructs modules and their dependencies.
- Output: a generation directory with all binaries, config, metadata.

### Phase 3 (Phase 3 of Rust OS): System Language MVP + Boot & Runtime

- Bootloader uses generation metadata to load the right kernel and services.
- Init service orchestrates generation switching and updates.
- System language parser + evaluator ship in Phase 3 (MVP: MVP proof that it works; full features Phase 4).
- Output: a running OS that can roll back to prior generations.

---

## Default Profiles Included at Ship

**Goal:** Home users don't assemble OS themselves unless they want to.

### At Install

User chooses:
- Language (English, etc.)
- Timezone
- Disk encryption (yes/no)
- **Profile:** Home Desktop / Minimal / Dev / Custom

### Post-Install

User can:
- Switch profiles (settings UI)
- Customize config (advanced users)
- Update or rollback generations

---

## Comparison to Existing Systems

| Aspect | Our OS | NixOS | Fedora | Ubuntu |
|--------|--------|-------|--------|--------|
| System config language | Sealed Rust-like | Nix (unrestricted) | Imperative scripts | Imperative, unsystematic |
| Rollback? | Yes (boot menu) | Yes (manual) | No | No |
| Reproducible? | Yes (sealed) | Yes | No | No |
| Multi-ecosystem apps? | Yes (Flatpak, Nix, deb) | Via nixpkgs | Via distro only | Via distro only |
| Encrypted by default? | Yes | No | No | No |
| App isolation by default? | Yes (capabilities) | No | No | No |
| "Pick a profile"? | Yes | No (all manual) | Spins (fedora editions) | Flavors (ubuntu flavors) |

---

## Phasing in Rust OS Roadmap

### Phase 1 (Boot → Shell)

- Kernel + init (basic process management).
- System language: **not needed yet** (ship hardcoded defaults).
- Manual config changes via config file (no UI).

### Phase 2 (Desktop UI)

- Compositor + desktop shell.
- System language: **stub** (parse but don't execute).

### Phase 3 (Browser + Apps)

- Bundled apps, Flatpak runtime.
- System language: **MVP** (parse, validate, build one generation).
- Settings UI: pick profile, change theme.

### Phase 4 (Multi-Ecosystem + Polish)

- Nix and deb/rpm runtimes.
- System language: **full** (parser, evaluator, boot support).
- Rollback UI: select prior generation, reboot.
- Live updates: restart services without full reboot.

### Phase 5+ (Advanced)

- Fine-grained module customization.
- Build your own modules (community packages).
- Formal verification of system configs.

---

## Glossary

- **Module:** A sealed building block (kernel, desktop, app, runtime, etc.).
- **Generation:** Immutable snapshot of complete OS state.
- **Sealed:** No escape hatches (config is declarative, not imperative).
- **Profile:** Preconfigured OS preset (Home Desktop, Minimal, Dev, etc.).
- **System language:** Declarative Rust-like language that describes how to assemble the OS.
- **Rollback:** Boot a prior generation (undo recent system updates).
- **Live update:** App or library update without reboot (affects running processes or requires service restart).
- **Generation-locked update:** Kernel or core service update that requires a new generation + reboot.
- **Atomic:** All-or-nothing (update either fully applies or fully reverts; no broken intermediate state).
