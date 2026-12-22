# Hardware Drivers & Driver Model

**In plain English:**

Drivers let the OS talk to hardware (graphics, network, USB, printers, etc.). Most Linux systems put drivers inside the kernel, where a bug crashes everything. We prefer drivers in userspace (live swap, isolated, restartable). For hardware that needs kernel-level drivers, we keep them few and audited.

---

## Driver Principles

### 1. Prefer Userspace Drivers (Live-Swappable)

**Location:** `/system/services/drivers/`

**Benefits:**
- A driver crash doesn't crash the kernel.
- Driver can be updated without rebooting (live swap).
- Multiple versions can coexist (old + new driver).
- Easier to sandbox (capabilities).
- Easier to debug (run in debugger, not kernel).

**Examples:**
- Graphics driver (communicates with GPU, composites frames)
- USB driver (enumerates devices, talks to USB controller)
- Network driver (most of the work; actual I/O via firmware)
- Audio driver (buffer management, mixing)

### 2. Kernel-Tied Drivers (When Necessary)

**Location:** Kernel built-in or loadable module

**When needed:** Drivers that must access hardware at interrupt time or need real-time guarantees (very rare).

**Cost:** 
- Requires a new generation (reboot + rollback capability).
- Heavily audited before inclusion.
- Minimal code (most logic pushed to userspace).

**Examples:**
- Storage controller (SATA, NVMe) — sometimes kernel-tied for performance, usually userspace is OK.
- Some network adapters (if performance-critical or legacy).

### 3. Firmware Blobs (Acceptable)

**What:** Binary firmware files that hardware vendors provide (not source code).

**Examples:**
- WiFi chip firmware (vendor doesn't release source)
- GPU firmware (vendor doesn't release source)
- NVMe SSD firmware (vendor doesn't release source)

**Approach:**
- Load via userspace driver (not in kernel).
- Verify GPG signature (from vendor's public key) before loading.
- Run in isolated userspace process (capability-scoped).
- Log all firmware load operations (audit trail).

**Why acceptable:**
- Vendor won't release source (not our choice).
- Isolating firmware load in userspace mitigates risk.
- Can't do better without rewriting hardware (not feasible).

---

## Driver Lifecycle

### Install

1. **Hardware detected** (bootup, hotplug): Kernel sends event to device manager.
2. **Device manager consults allowlist** (narrow list of supported hardware).
3. **If supported:** Device manager spawns userspace driver for that hardware class.
4. **Driver initializes:** Loads firmware (GPG-verified), registers capabilities.
5. **Permission broker approves:** Driver gets specific capabilities (e.g., `gpu_control`, `usb_bus_1`).
6. **Driver is live:** Apps can use the hardware.

### Update

**Userspace driver (live swap):**
1. New driver binary is built (new generation, but doesn't require reboot).
2. Old driver is stopped (apps disconnect gracefully or fail over).
3. New driver starts.
4. Apps reconnect.

**Kernel-tied driver:**
1. New driver is built as part of a new generation.
2. Reboot required (new kernel loads at boot).
3. Old generation remains bootable (rollback available).

### Unload / Hotunplug

**Userspace driver:**
1. Hardware unplugged or user removes driver.
2. Device manager stops driver (graceful shutdown).
3. Driver exits; capabilities are revoked.

**Kernel-tied driver:**
1. Can't be unloaded without reboot.
2. If needed, requires a new generation (reboots back to prior driver).

---

## Narrow Hardware Allowlist

**Goal:** Only ship drivers for common, proven hardware. No "support everything" day one.

**Phase 0–1:** Drivers for:
- Generic storage (SATA, NVMe)
- Generic network (Intel, Broadcom; WiFi via firmware)
- Generic USB (hubs, human-interface devices)
- Generic graphics (VESA/UEFI framebuffer initially; GPU drivers Phase 2+)

**Phase 2+:** Add more:
- Specific GPU drivers (NVIDIA, AMD, Intel)
- Specific audio hardware
- Specific vendor peripherals

**Why narrow:**
- Each driver is tested + audited before shipping.
- Reduces attack surface.
- Easier to maintain.
- Clear matrix of supported hardware (no surprises).

---

## Driver Signing & Capability Scoping

### GPG Signatures (Firmware + Drivers)

All firmware and driver binaries must be:
1. **Built from verified source** (git commit hash recorded).
2. **GPG-signed** by build system (private key in secure environment).
3. **Signature verified at load time** (before running driver code).

If signature fails → driver is rejected, logged, user notified.

### Capabilities

Each driver declares what hardware it can access:

```
driver "nvidia-gpu" {
    version = "550",
    hardware = {
        vendor = 0x10de,  # NVIDIA
        device = 0x2c8a,  # Specific GPU model
    },
    capabilities {
        requires = [
            "gpu_mmap",        # Can map GPU memory
            "gpu_interrupt",   // Can handle GPU interrupts
        ],
    },
}
```

Kernel enforces: driver can only access the declared hardware via the declared capabilities.

---

## Multi-Driver, No Ambient Root

### Device Manager Arbitrates

If multiple drivers could claim the same hardware:
- Device manager asks: which driver should own this device?
- User approves (or uses default if only one option).
- Winning driver is started; others are not.

### Drivers Don't Have Ambient Root

A GPU driver doesn't get to:
- Read user files
- Access network
- Modify other hardware
- Escalate privileges

It only gets `gpu_mmap` and `gpu_interrupt` (defined in its manifest).

---

## Comparison: Our Model vs. Linux Kernel Drivers

| Aspect | Our Model | Typical Linux |
|--------|-----------|---------------|
| Driver location | Mostly userspace | Kernel |
| Driver crash | Restarts driver (app continues) | Crashes kernel |
| Driver update | Live swap (no reboot) | Reboot required |
| Driver permissions | Capability-scoped | Kernel privilege (ambient) |
| Firmware loading | Userspace, GPG-verified | Kernel, often unsigned |
| Hotplug | Yes (userspace processes are flexible) | Yes but kernel coordination |
| Debugging | Standard tools (gdb, strace) | Kernel debugging tools (harder) |

---

## Phasing in Rust OS Roadmap

### Phase 1 (Boot → Shell)

- **Minimal drivers:** Storage (SATA/NVMe), console/framebuffer, timer.
- Mostly in-kernel for boot/init; migrated to userspace Phase 2.

### Phase 2 (Desktop UI)

- **GPU driver** (Wayland compositor needs graphics).
- **USB driver** (keyboard, mouse).
- **Audio driver** (optional for now).
- Drivers are userspace, can be live-swapped.

### Phase 3 (Browser)

- **Network driver** (WiFi/Ethernet).
- Firmware loading with GPG verification.

### Phase 4 (Polish)

- **Extend hardware allowlist** (more GPUs, audio chipsets, etc.).
- **Live-swap updates** for all drivers (Phase 2+ target).

---

## Edge Cases & Notes

### What if a driver bugs out but doesn't crash?

Device manager monitors driver health (heartbeat). If driver stops responding:
- Device manager restarts it.
- Apps waiting on the device are notified (may fail or retry).

### Can a user write their own driver?

Not day one. We don't ship a "driver development kit." Phase 5+ could enable this (community drivers, sandboxed).

### What about closed-source vendor drivers?

- Treated like firmware blobs: load in userspace, GPG-verify, capability-scoped.
- If vendor refuses to sign, user accepts risk (warning shown).

### Real-time drivers (audio, haptics)?

- Userspace can achieve most latency targets (< 10ms) via priority scheduling + RT kernel params.
- If a driver needs kernel-tight guarantees, it becomes a kernel-tied driver (new generation + reboot).

---

## Glossary

- **Userspace driver:** Runs as a regular process (not in kernel). Can be restarted, debugged, isolated.
- **Kernel-tied driver:** Runs in kernel memory/execution (faster but risky if it crashes).
- **Firmware blob:** Binary-only code from hardware vendor (no source).
- **GPG signature:** Cryptographic signature proving a file hasn't been tampered with.
- **Capability-scoped:** Driver has only the specific permissions it needs (no ambient root).
- **Live-swap:** Update a driver without rebooting.
- **Hotplug:** Hardware plugged/unplugged while OS is running (like USB devices).
- **Allowlist:** Explicit list of hardware we support (narrow and audited).
