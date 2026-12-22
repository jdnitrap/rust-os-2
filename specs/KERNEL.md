# Kernel Architecture Outline

**In plain English:**

The kernel is the core software that runs directly on the computer's CPU. It manages memory, decides which programs run when, handles hardware interrupts, and enforces permissions. We're building a small, isolated kernel in Rust that does only the essential work and lets other programs (userspace services) handle the rest.

---

## High-Level Design

### Layers (Firmware → Kernel → Userspace)

```
┌─────────────────────────────────────────┐
│ Userspace (services, apps, shell)       │
├─────────────────────────────────────────┤
│ Kernel (memory, processes, IPC, perms)  │
├─────────────────────────────────────────┤
│ Hardware (CPU, memory, devices)         │
└─────────────────────────────────────────┘
```

The kernel provides **syscalls** (function calls from userspace) to allocate memory, start processes, send messages, and access hardware.

---

## Core Responsibilities

### 1. Memory Management
**What:** Keep each process's memory isolated. Prevent one app from reading another app's data.

**Components:**
- Paging (virtual memory via CPU's memory management unit / MMU)
- Page tables (map virtual addresses → physical memory)
- Heap allocator for kernel data structures

**Decisions:**
- 64-bit virtual address space (plenty of room)
- 4 KB page size (standard, good cache locality)
- Demand paging (allocate pages only when needed)
- TBD: kernel-space memory layout (e.g., KASLR — randomized kernel address space)

---

### 2. Process & Thread Model
**What:** Run multiple programs at the same time; share CPU fairly.

**Components:**
- **Process:** An isolated environment with its own memory space and permissions.
- **Thread:** A unit of execution within a process (share memory, have separate stacks).
- **Scheduler:** Decide which thread runs at any given moment (round-robin or priority-based, TBD).

**Decisions:**
- Processes are isolated by default (one process can't see another's memory).
- Threads within a process share memory but have separate stacks.
- TBD: thread scheduling algorithm (preemptive vs. cooperative, priorities).

---

### 3. Interrupt & Exception Handling
**What:** React to hardware events (timer, keyboard, network) and software errors (division by zero, page fault).

**Components:**
- **Interrupt descriptor table (IDT):** Maps hardware events to kernel handlers.
- **Page fault handler:** When a process touches memory it doesn't have, the kernel either grants it or kills the process.
- **Timer interrupt:** Triggers the scheduler to switch threads.

**Decisions:**
- Preemptive multitasking (kernel can interrupt a thread to run another).
- Page faults are synchronous (handled immediately).
- TBD: priority of interrupt handlers (which interrupts can be delayed?).

---

### 4. Syscall Interface & Capability Enforcement
**What:** Userspace programs make syscalls to request kernel services; kernel checks permissions.

**Components:**
- **Syscall handler:** Entry point for userspace requests.
- **Capability check:** Before fulfilling a syscall, verify the process has permission.
- **Result marshaling:** Return data or error codes to userspace.

**Key Syscalls (Phase 0 outline, expanded in IPC.md):**
- `spawn()` / `create_process()` — create a new process (avoid POSIX fork baggage; we may add fork later if needed)
- `exec()` — load a new program
- `mmap()` — allocate memory
- `send_message()` / `receive_message()` — IPC (capability-shaped)
- `open()`, `read()`, `write()`, `close()` — file I/O (capability-gated; path-based stub in Phase 0, dir/file capabilities later)
- `grant_capability()` — give a process permission to something (kernel + permission broker only)

---

### 5. Task Switching & Context Save/Restore
**What:** When the scheduler decides to run a different thread, the kernel saves the old thread's state and restores the new one.

**Components:**
- **CPU context:** Registers (rax, rbx, ..., rip, rsp, etc.)
- **Page table pointer:** Point to the new process's memory.
- **Stack:** Each thread has its own kernel and userspace stack.

**Decisions:**
- Context save happens in assembly (fast path).
- **Phase 0 scheduler:** Single runnable userspace task OR simple cooperative scheduling (no preemptive multi-threading yet). Preemptive multi-thread scheduling can wait for Phase 1 or later.
- TBD: whether we use CPU features like XSAVE for vector registers.

---

## Phase 0 Deliverables (Kernel)

### 1. Boot & Early Setup
- UEFI bootloader hands off to kernel
- Kernel initializes MMU (enable paging)
- Set up interrupt descriptor table (IDT)
- Initialize BSS (zero out uninitialized data)

**Success:** Kernel prints "Hello from kernel" before hanging or crashing.

### 2. Memory Management (Minimal)
- Simple page allocator (bitmap or bump allocator for Phase 0)
- Identity map first 4 GB (virtual == physical)
- Later: virtual address space setup

**Success:** Kernel can allocate and free pages without crashing.

### 3. Single Userspace Process
- Load a minimal userspace binary (init / shell)
- Switch to user mode (CPU ring 3)
- Set up userspace stack
- Jump to entry point

**Success:** `userspace code` prints "Hello from userspace" and returns to kernel.

### 4. Minimal Syscall Handler
- One example syscall: `print(message)` (kernel prints it for now)
- Another: `exit(code)` (process cleanly terminates)

**Success:** Userspace calls `print()`, output appears.

### 5. Exception Handling Stub
- Page fault handler: print a message and kill the process
- Division by zero: same
- General exception handler (placeholder for real handling later)

**Success:** A faulting process dies gracefully (kernel keeps running).

---

## Phase 0 Architecture Decisions

- **Scheduler (locked for Phase 0):** Single runnable userspace task OR simple cooperative scheduling. Preemptive multi-threading waits for later phases.
- **Address space layout (TBD):** Where does the kernel live? Where do userspace processes get mapped?
- **Page table format (TBD):** Use direct page table setup, or a higher-level allocator?
- **Synchronization (TBD):** Spinlocks now, or single-threaded for Phase 0?

---

## IPC & Capability Model (Phase 0 Stub)

The kernel will have **stub syscalls** that implement the capability model structure but don't enforce it yet:

- `syscall_send_message(dest_cap, msg)` — sends a message, checks `dest_cap` exists (not enforced yet)
- `syscall_receive_message()` — receives a message
- `syscall_grant_capability(target_pid, resource, rights)` — adds a capability to a process's capability table

These syscalls exist in Phase 0 so userspace can call them, but enforcement and user-facing UI come in Phase 3.

**Details:** See `specs/IPC.md`.

---

## Testing Strategy (Phase 0)

- **Unit tests:** Allocator correctness, page table updates (Rust tests in kernel crate).
- **Integration tests:** Boot to shell, run a few syscalls, verify output.
- **Manual testing (when flake exists):** Boot in QEMU and check for panics. Real hardware is secondary.

**Success criteria:**
- Kernel builds with `nix develop` → `cargo build` (once flake is created)
- Kernel boots in QEMU without panicking
- Userspace shell reaches a prompt
- `ls` / `cat` commands work (basic IPC verified)

---

## Glossary

- **MMU (Memory Management Unit):** CPU hardware that translates virtual addresses to physical addresses.
- **Page table:** Data structure that tells the MMU how to translate addresses.
- **Interrupt:** A hardware signal (e.g., timer, keyboard) that interrupts the current task.
- **Exception:** A software error (e.g., page fault, divide by zero).
- **Syscall:** Function call from userspace into the kernel.
- **Context switch:** Saving one thread's state and loading another's.
- **Ring 0 (supervisor mode):** CPU mode that can execute privileged instructions (kernel runs here).
- **Ring 3 (user mode):** CPU mode with restricted instructions (userspace runs here).
