# Threat Model

**In plain English:**

This document describes who and what we are protecting against. We focus on threats that matter to home users:
- A website with malicious code trying to steal files or install malware
- An app asking for the camera but actually spying on you
- An update that breaks your system
- Your OS phoning home with private data
- A USB stick or external drive that tries to hijack your computer

We are **not** designing to defend against nation-state attackers with physical access to the machine, or sophisticated supply-chain compromises. Those are real threats, but out of scope for a home OS.

---

## Adversaries in Scope

### 1. Malicious Web Content
**Who:** A website (or ad network) hosting JavaScript, WebAssembly, or media that tries to escape the browser sandbox.

**Goals:**
- Read files from the user's disk (Documents, Photos, Downloads)
- Install malware or crypto-miners
- Exfiltrate passwords or cookies
- Access the user's camera/microphone without consent

**Mitigations:**
- Browser runs in a sandboxed process (syscall allowlist).
- Filesystem access denied by default; user must grant permission.
- Camera/microphone access requires explicit user approval (capability).
- Network access is capability-gated (kernel grants/denies network capability to the browser); URL allow/deny is the browser's own security responsibility, not the kernel's.

---

### 2. Buggy or Negligent First-Party Apps
**Who:** Apps the user trusted enough to install (email client, file manager, settings panel).

**Goals:** (Unintentional)
- Crash the system (buffer overflow, null pointer)
- Leak sensitive files to unintended processes
- Leave credentials in temp files
- Cause data corruption

**Mitigations:**
- Each app runs in its own process (memory isolation via kernel paging).
- Apps can only open files they've been granted permission to.
- No app has ambient access to system configuration or other user data.
- Kernel enforces memory boundaries; a crash in one app doesn't cascade.
- **System services run with minimal privileges** (no ambient root; see specs/AUTHORITY.md). A bug in network manager, updater, or compositor is sandboxed; can't become a system-wide exploit.

---

### 3. Supply-Chain Compromise (Low Sophistication)
**Who:** A malicious package or driver bundled in the OS or pulled during install.

**Goals:**
- Root kit or backdoor bundled into the kernel
- Fake driver that logs keystrokes

**Mitigations:**
- We ship a minimal OS with known, auditable source (all Rust or ported C/C++ from trusted upstreams).
- Drivers are isolated in userspace where possible (not kernel-level code).
- Driver faults don't crash the system (monitored and can be restarted).
- Updates are atomic; failed updates roll back automatically.
- Code review before shipping (Grok + Claude review gate).

---

### 4. Accidental Telemetry / Privacy Leaks
**Who:** The OS or bundled apps unintentionally sending data home.

**Goals:** (Unintentional)
- Crash reports with PII
- Usage statistics
- IP/location inference

**Mitigations:**
- **No telemetry by default.** The OS does not connect to any remote service without user action.
- If a crash reporter exists, it is opt-in and user reviews the report before sending.
- Network access is capability-gated; apps must ask for internet access.
- Clear permission UI: user knows which apps have network access.

---

### 5. Removable Media Exploits
**Who:** A compromised USB stick, external drive, or SD card plugged into the computer.

**Goals:**
- Trigger a kernel exploit via file I/O
- Modify the boot sector
- Read files off the user's disk

**Mitigations:**
- Filesystems are mounted as read-only by default; user must approve write access.
- Filesystem parsing happens in userspace (not kernel); parsing bugs don't crash the system.
- Boot process validated (UEFI Secure Boot, if available; else documented assumptions).
- Clear UI: user sees what device was plugged in and what it wants to do.

---

## Adversaries Out of Scope

- **Nation-state attackers** with physical access to the machine (DMA attacks, firmware modification, etc.)
- **Supply-chain attacks at the hardware level** (compromised CPUs, stolen laptops mid-transit)
- **Sophisticated firmware exploits** (Intel ME, AMD PSP) — we acknowledge these exist but cannot defend against them here
- **Cold-boot attacks** (memory readout after power loss)
- **Insider threats** (a user with legitimate admin access choosing to cause harm)

---

## Security Posture Summary

| Threat | Severity | Mitigation |
|--------|----------|-----------|
| Malicious website code | High | Browser sandbox + capability-based file/mic/camera access |
| Buggy first-party app | High | Process isolation + permission model |
| Negligent telemetry | High | No telemetry by default; opt-in + transparent |
| Low-skill supply-chain | Medium | Minimal surface, atomic updates, driver isolation |
| Removable media exploit | Medium | Readonly mounts, userspace FS parsing, clear UI |
| Nation-state hardware attack | Out of scope | Acknowledged; design does not attempt defense |

---

## Assumptions

1. **User is not malicious.** We defend against compromised apps and media, not a malicious owner.
2. **Hardware is not compromised.** We assume the CPU, RAM, and firmware have not been tampered with.
3. **Rust compiler is correct.** We rely on rustc to enforce memory safety; we do not defend against compiler bugs.
4. **Network is monitored.** Users should use VPN or take their own network-security steps; we don't provide built-in VPN or encrypted DNS.
5. **Updates are signed and verified.** Phase 4 ships signed updates with rollback capability; we defend against unsigned or tampered payloads. Full compromise of an update server (attacker gaining signing keys) is out of scope and would require incident response (revoke keys, reissue system images).

---

## Future Hardening

(Out of scope for Phase 0–4, but noted for later):
- Hardware-based capability enforcement (ARM CCA, Intel TDX)
- Formal verification of kernel critical sections
- Secure boot chain (UEFI Secure Boot, measured boot)
- Fine-grained process sandboxing via syscall allowlists
- Kernel exploit mitigations (SMEP, SMAP, CFI)
