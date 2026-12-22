# Filesystem Layout & Data Organization

**In plain English:**

A home user's computer has three kinds of data: system files (OS, apps, libraries), personal files (documents, photos, downloads), and app-specific data (browser cache, game saves, settings). We organize the filesystem to keep these separate, make backups easy, and protect against system updates wiping user data.

---

## Filesystem Hierarchy

```
/
├── system/                      # OS, kernel, runtimes (managed by system language + generations)
│   ├── generations/             # Immutable snapshots of OS state (rollback targets)
│   │   ├── 1/                   # Generation 1 (oldest)
│   │   │   ├── kernel
│   │   │   ├── boot
│   │   │   ├── broker           # Permission broker
│   │   │   ├── compositor
│   │   │   ├── runtimes/        # Flatpak, Nix, deb/rpm containers
│   │   ├── 2/                   # Generation 2
│   │   ├── current -> 2/        # Symlink to current generation
│   ├── store/                   # Content-addressed store (like Nix)
│   │   ├── 7x9k.../-kernel      # Packages by content hash
│   │   ├── a3b2.../-libc
│   ├── boot/                    # EFI bootloader, kernels (read-only)
│
├── user/                        # Per-user homes (multi-user layout)
│   ├── alice/
│   │   ├── library/            # Alice's documents, downloads, pictures, etc.
│   │   │   ├── documents/
│   │   │   ├── downloads/
│   │   │   ├── pictures/
│   │   ├── apps/               # Alice's app data/config/cache
│   ├── bob/
│   │   ├── library/            # Bob's data (encrypted, Alice can't see)
│   │   ├── apps/
│
├── library/ →                   # Symlink to current user's library (session-scoped)
│   ├── documents/               # User's documents
│   ├── downloads/               # Downloads folder
│   ├── pictures/                # Photos, screenshots
│   ├── music/                   # Audio files
│   ├── videos/                  # Video files
│   ├── desktop/                 # Desktop files (optional; can be hidden by default)
│
├── apps/ →                      # Symlink to current user's apps/ (session-scoped)
│   ├── <app-id-1>/              # E.g., org.gnome.Calendar
│   │   ├── data/                # App's persistent data (notes, events, etc.)
│   │   ├── config/              # App settings
│   │   ├── cache/               # Temporary cache (can be cleared)
│   ├── <app-id-2>/              # E.g., com.example.MyGame
│   │   ├── data/
│   │   ├── config/
│   │   ├── cache/
│
├── run/                         # Runtime state (temporary, cleared on reboot)
│   ├── user/                    # User sockets, pipes, temp files
│   ├── system/                  # System services' runtime state
│
└── vault/                       # Encrypted secrets (not visible in file manager)
    ├── ssh-keys/
    ├── gpg-keys/
    ├── passwords/               # OS vault (not scattered in dotfiles)
    ├── credentials/
```

---

## Key Design Decisions

### 1. System State is Immutable (Per Generation)

- `/system/` is **read-only** for the current generation.
- System updates create a new generation; the old one stays bootable.
- Users (and apps) can't accidentally modify the OS.
- Clear separation: system = managed by OS language; user data = user owns it.

### 2. User Data Survives Generation Rollback

- `/library/` and `/apps/` are **per-user** and **persistent** across OS generations.
- When a user rolls back to an older generation, their documents, photos, and app data are intact.
- System config changes (boot kernel, services, permissions) roll back; personal files don't.

### 3. Capability Grants by Path

Apps request access to specific folders, not the whole system:
- "Can I read `/library/pictures`?" → Capability check at `/library/pictures`
- App granted `file_read(/library/pictures)` can browse photos; can't see `/library/documents`
- File picker portals route app requests through a trusted file browser UI (user picks folders)

### 4. Secrets in OS Vault, Not Dotfiles

- SSH keys, GPG keys, passwords go in `/vault/` (encrypted, OS-managed).
- Not scattered in `~/.ssh`, `~/.gnupg`, `~/.config/app/secrets`, etc.
- Vault is **hidden from file manager** by default (users don't need to manage it).
- Backups don't accidentally leak SSH keys from Documents.

### 5. User Volume Encrypted by Default

- `/library/` and `/apps/` live on an encrypted partition (LUKS, BitLocker-style).
- System `/system/` can be unencrypted (or separate encrypted partition).
- Benefit: theft-resistant personal data; OS can be audited.

### 6. No "Desktop as Dumping Ground"

- `/library/desktop/` exists but is **not visible in file manager by default**.
- Prevents cluttered desktops; files default to `/library/downloads/`.
- Advanced users can enable Desktop display if desired.

---

## Per-User Layout

**On disk:** `/user/<name>/library/` and `/user/<name>/apps/` (encrypted per user).  
**In a login session:** `/library` and `/apps` are views (symlinks) of the current user’s folders.

Each user has their own:
- `/user/<name>/library/` (documents, downloads, pictures, etc.)
- `/user/<name>/apps/` (app data, config, cache per app)
- `/run/user/$UID/` (sockets, temp files)

Multi-user systems work cleanly:
- User A's photos don't appear in User B's file manager.
- User A's browser bookmarks don't appear in User B's browser.
- User A can't read User B's encrypted library.

---

## Boot & Kernel Hierarchy

```
/system/boot/
├── efi/                         # EFI System Partition (FAT32, unencrypted)
│   ├── EFI/BOOT/bootx64.efi    # UEFI bootloader
│   ├── refind/                  # Optional boot menu
├── kernels/
│   ├── rust-os-kernel-<ver>     # Our Rust OS kernel (current generation)
│   ├── rust-os-kernel-<prev>    # Prior generation kernel (bootable rollback)
├── initrd/
│   ├── initrd-current
│   ├── initrd-prev
```

Bootable generations:
- UEFI bootloader (in EFI partition) points to current kernel.
- Boot menu can list older kernels (via refind or similar).
- User rolls back: select older kernel + older `/system/generations/N/` from boot menu.

---

## Store & Content Addressing

```
/system/store/
├── 7x9k1a2b.../-kernel-6.4.1   # kernel 6.4.1 (content hash: 7x9k...)
├── a3b2cd1e.../-libc-2.37      # libc 2.37 (content hash: a3b2...)
├── ...
```

- Packages/modules identified by **content hash** (like Nix).
- Two identical inputs always produce the same hash (reproducibility).
- Deduplication: if two generations use the same libc, they share the store file.
- Garbage collection: old generations can be pruned; store entries with no references are deleted.

---

## File Permissions & Capabilities

### System Files (Read-Only for Apps)

- System files in `/system/` are owned by the system (not root; see AUTHORITY.md for least-privilege ownership).
- Files are readable by apps but not writable; apps can't modify the OS or other apps' binaries.
- Ownership ties to the generation: changing `/system/generations/current/` requires a new generation (not direct edits).

### User Files (Capability-Gated)

- User files in `/library/` and `/apps/` are owned by the user.
- Apps request access via capabilities:
  - `file_read(/library/pictures)` → Can list and read files in pictures folder
  - `file_write(/apps/org.example.MyApp/data)` → Can write to its own data folder
  - `file_read(/apps/org.example.OtherApp/data)` → Denied (apps are isolated unless explicitly sharing)

### File Picker Portal

- Apps don't get raw file paths; they request via a **file picker portal** (like Flatpak).
- User sees a file browser dialog, picks a folder, and grants access.
- Kernel records the grant: `file_read(/library/documents)` for this app.
- App can now access that folder; user can revoke access anytime.

---

## Backups & Migration

### Backup Strategy

- Backup `/library/` (user data) + `/apps/` (app data) regularly.
- `/system/` doesn't need backup; can be regenerated from OS language config.
- Restoration: reinstall OS (via USB), restore `/library/` from backup, users are back up and running.

### Migration to New Machine

1. Create a USB stick with the latest OS image.
2. Boot on new machine, install OS (creates new `/system/`).
3. Copy `/library/` and `/apps/` from old machine's backup.
4. Users log in; find all their data intact.

---

## Comparison to Windows / macOS / Linux

| Feature | Our OS | Windows | macOS | Linux |
|---------|--------|---------|-------|-------|
| Immutable system? | Yes (generations) | No | No | No |
| Rollback to prior OS? | Yes (boot menu) | No | Time Machine (optional) | Manual snapshots |
| User data encrypted by default? | Yes | Optional (BitLocker) | Yes (FileVault) | No |
| Secrets in vault, not files? | Yes | Credential Manager | Keychain | Scattered in dotfiles |
| App data isolated? | Yes (per-app folder) | Per-user, mixed | Per-user, mixed | Per-user, mixed |
| Desktop clutter by default? | No | Yes | Optional | Varies |
| Bootable fallback on update? | Yes | No | No | No |

---

## Edge Cases & Notes

### What if an app needs to store something large?

Apps can request extra storage in `/apps/<id>/data/`. The user grants capability to that folder. App quota could be enforced later (Phase 5+).

### What if an app wants to write to `/library/documents` directly?

Apps can't. They request access via file picker. User approves once; app gets capability for that folder.

### Can users access vault files directly?

No, by design. Vault is for the OS and security-sensitive services (browser, SSH, password manager). Users interact with vault indirectly (e.g., browser auto-fills password from vault).

### What about symlinks in `/library/`?

Allowed. Users can organize their files via symlinks (e.g., `/library/documents/shortcut -> /library/external-drive/archive`).

### Encrypting `/system/` too?

Optional for Phase 5+. Defaults to unencrypted (faster boot, easier debugging). Enterprise deployments might encrypt everything.

---

## Glossary

- **Generation:** An immutable snapshot of the OS state (kernel, services, config, apps).
- **Content hash:** Unique identifier for a package based on its contents (same input = same hash).
- **Store:** Repository of packages/modules identified by content hash (like Nix's store).
- **Vault:** Encrypted, OS-managed storage for secrets (keys, passwords, credentials).
- **File picker portal:** UI that lets users grant file access to apps (similar to Flatpak/Android permissions).
- **Capability grant:** Permission for an app to access a specific resource (file folder, camera, network, etc.).
- **Rollback:** Boot an older generation of the OS (undo recent system updates).
