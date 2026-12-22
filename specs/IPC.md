# Inter-Process Communication (IPC) & Capability Model

**In plain English:**

Different programs need to talk to each other. A file manager needs to ask the filesystem daemon for files. A browser needs to ask the network daemon to fetch a web page. The kernel provides a **message-passing system** so programs can send requests and receive replies safely.

We use a **capability model**: an app doesn't get access to everything automatically. Instead, it has specific permissions (capabilities) granted by the user or the kernel. For example, the browser has a capability to access the network, but not to read your Documents folder without asking.

**Important:** Phase 0 stubs are **NOT daily-driver secure**. The syscalls exist and messages pass between processes, but enforcement (capability checks, permission broker, user-facing UI) lands in Phase 3. Phase 0 is for proof of concept; Phase 3 is where security becomes real.

---

## High-Level Model

### Capabilities (Permissions)

A **capability** is a unforgeable token that grants a process the right to perform a specific action on a specific resource.

**Examples:**
- Capability to open `/home/user/Documents`
- Capability to send network packets
- Capability to access the camera
- Capability to send a message to the compositor

**Properties:**
- **Unforgeable:** Userspace can't forge a capability (kernel enforces).
- **Delegable:** An app can pass a capability to another app (via kernel, with permission).
- **Revocable:** The kernel can revoke a capability (e.g., user denies permission).
- **Specific:** A capability grants access to one resource or operation, not everything.

### Message Passing

Programs communicate by sending **messages** to each other through the kernel. Each message contains:
- **Destination capability** (which process / service to send to)
- **Message body** (data: request, response, or event)
- **Reply capability** (optional; if set, the receiver knows where to send a reply)
- **Sent capabilities** (optional; sender can delegate capabilities to receiver)

**Examples:**

1. **Browser asks network daemon for a webpage:**
   ```
   Browser → Kernel → Network daemon
   Message: { request: "fetch_url", url: "https://example.com" }
   ```

2. **Network daemon replies to browser:**
   ```
   Network daemon → Kernel → Browser
   Message: { response: "ok", data: "<html>...</html>" }
   ```

3. **Compositor notifies browser of resize:**
   ```
   Compositor → Kernel → Browser
   Message: { event: "window_resized", new_width: 1024, new_height: 768 }
   ```

---

## Capability Table

Each process has a **capability table** (like a file descriptor table, but for capabilities). When a process requests a service, the kernel looks up the capability number in the process's table and verifies:

1. **The capability exists** in the table.
2. **The rights are sufficient** (e.g., does it grant `write` or only `read`?).
3. **The capability hasn't been revoked** (e.g., user denied camera access).

If all checks pass, the syscall proceeds. Otherwise, it returns an error.

---

## Syscall Interface (Phase 0 Outline)

### Core Message-Passing Syscalls

#### `syscall_send_message(dest_cap: CapabilityID, msg: MessageBuffer) -> Result<CapabilityID, Error>`

**Purpose:** Send a message to another process and get back a reply capability.

**Parameters:**
- `dest_cap`: Capability number pointing to a receiving process or service.
- `msg`: Buffer containing the message data.

**Returns:**
- On success: A capability to receive the reply (called a "reply cap").
- On error: Reason (invalid capability, no receiver ready, buffer too large, etc.).

**Behavior:**
- Kernel copies message from sender's memory to kernel buffer.
- Kernel looks up `dest_cap` in sender's capability table.
- If valid, kernel adds the message to the receiver's queue.
- Kernel returns a temporary reply capability (tied to this message).

**Phase 0 implementation:**
- Single-threaded: sender blocks waiting for reply.
- No asynchrony yet.

---

#### `syscall_receive_message(timeout_ms: i32) -> Result<ReceivedMessage, Error>`

**Purpose:** Receive a message from another process.

**Parameters:**
- `timeout_ms`: How long to wait (0 = non-blocking, -1 = forever).

**Returns:**
- On success: A `ReceivedMessage` struct containing:
  - `sender_cap`: A capability referring back to the sender (for reply).
  - `message_data`: The message bytes.
  - Any delegated capabilities from sender.
- On timeout/error: Reason.

**Behavior:**
- Kernel blocks the process until a message arrives or timeout expires.
- Kernel hands back sender's identity and delegated capabilities.
- Process is now ready to process the request.

---

#### `syscall_grant_capability(target_pid: ProcessID, resource_id: ResourceID, rights: Flags) -> Result<CapabilityID, Error>`

**Purpose:** Create a new capability and add it to a process's capability table.

**Parameters:**
- `target_pid`: Which process gets the capability.
- `resource_id`: What resource (file path, network interface, device, etc.).
- `rights`: Flags (read, write, execute, etc.).

**Returns:**
- On success: The capability ID in the target process's table.
- On error: Reason (target doesn't exist, insufficient rights, invalid resource).

**Behavior:**
- Kernel creates a capability entry.
- Kernel adds it to `target_pid`'s capability table.
- Returns the slot number so the target process knows which capability number to use.

**Who may call this?**
- **Kernel** (at boot time, to grant initial capabilities).
- **Permission broker** (Phase 3+, when user approves a permission grant).
- **Ordinary apps: NOT ALLOWED.** An app cannot grant itself rights or grant capabilities to other apps (kernel enforces this check).

---

#### `syscall_revoke_capability(cap_id: CapabilityID) -> Result<(), Error>`

**Purpose:** Revoke a capability from a process's table.

**Parameters:**
- `cap_id`: Capability to revoke.

**Returns:**
- On success: OK.
- On error: Reason (capability doesn't exist, etc.).

**Behavior:**
- Kernel removes the capability from the process's table.
- Any in-flight messages using this capability are invalidated.

**Who calls this?**
- Permission broker (when user denies camera access).
- Kernel (cleanup on process termination).

---

### File I/O Syscalls (Capability-Gated)

#### `syscall_open(path: &str, flags: Flags) -> Result<FileHandle, Error>`

**Purpose:** Open a file; kernel checks if the process has capability to read/write it.

**Parameters:**
- `path`: File path (e.g., `/home/user/Documents/file.txt`).
- `flags`: Read / write / append / create / truncate.

**Returns:**
- On success: A file handle (int) for use with read/write.
- On error: Reason (file not found, permission denied, etc.).

**Behavior (Phase 0):**
- Phase 0 uses path-based `open()` as a **temporary stub**. All processes can open all files (no enforcement yet).
- Target model (Phase 3+): Files are opened via directory capabilities, not raw global paths. E.g., a process holds a capability to open files in `/home/user/Documents/`, and uses that capability rather than constructing a path string.
- Path-based access is a convenient Phase 0 shortcut; it conflicts with object-capability principles but enables quick iteration.

**Capability check (Phase 3+):**
- If `flags` include `WRITE`, kernel requires `file_write` capability for this file/directory.
- If `flags` include `READ`, kernel requires `file_read` capability.
- Once directory capabilities are implemented, `open()` will take a directory capability instead of a path string.

---

#### `syscall_read(handle: FileHandle, len: usize) -> Result<Buffer, Error>`

**Purpose:** Read from an open file.

**Parameters:**
- `handle`: File handle (returned by `open`).
- `len`: How many bytes to read.

**Returns:**
- On success: Buffer with the bytes read.
- On error: Reason (handle invalid, I/O error, etc.).

---

#### `syscall_write(handle: FileHandle, data: &[u8]) -> Result<usize, Error>`

**Purpose:** Write to an open file.

**Parameters:**
- `handle`: File handle.
- `data`: Bytes to write.

**Returns:**
- On success: Number of bytes written.
- On error: Reason (handle invalid, disk full, etc.).

---

#### `syscall_close(handle: FileHandle) -> Result<(), Error>`

**Purpose:** Close a file.

**Parameters:**
- `handle`: File handle.

**Returns:**
- On success: OK.
- On error: Reason (handle invalid, flush failed, etc.).

---

### Network Syscalls (Capability-Gated)

**Note on long-term design:** The target architecture is for apps to talk to network/filesystem/device services via IPC messages, not via direct syscalls. The syscalls below (`socket_*`, `open()`, `read()`, `write()`) are **Phase 0 stubs** or thin shims that may be replaced by IPC-based access patterns in Phase 3+. For example, instead of `socket_connect()`, an app would send an IPC message to a "network service" capability requesting a connection.

#### `syscall_socket_create(domain: Domain, sock_type: Type) -> Result<SocketHandle, Error>`

**Purpose:** Create a network socket; kernel checks for `network` capability.

**Parameters:**
- `domain`: IPv4, IPv6, etc.
- `sock_type`: TCP stream, UDP datagram, etc.

**Returns:**
- On success: Socket handle.
- On error: Reason (insufficient capability, invalid parameters, etc.).

**Capability check (Phase 0):**
- Phase 0: All processes can create sockets (no enforcement yet).
- Phase 3+: Kernel verifies the process has `network` capability; if not, returns error.

---

#### `syscall_socket_connect(handle: SocketHandle, addr: Address) -> Result<(), Error>`

**Purpose:** Connect to a remote server.

**Parameters:**
- `handle`: Socket handle.
- `addr`: IP address and port.

**Returns:**
- On success: OK (connection established or pending).
- On error: Reason (unreachable, refused, timeout, etc.).

---

#### `syscall_socket_bind(handle: SocketHandle, addr: Address) -> Result<(), Error>`

**Purpose:** Bind a socket to a local address (for servers).

**Parameters:**
- `handle`: Socket handle.
- `addr`: IP address and port.

**Returns:**
- On success: OK.
- On error: Reason (address in use, permission denied, etc.).

**Note:** Binding to privileged ports (< 1024) may require extra capability (TBD).

---

## Permission Broker (Phase 3 Service)

The **permission broker** is a userspace service that:
1. Listens for permission requests from apps.
2. Shows a user-facing dialog ("App X wants to access your camera — allow?").
3. Calls `syscall_grant_capability()` or denies (revokes capability).

**Flow:**

1. Browser tries to use the camera (web page has `<video>` element).
2. Browser needs `camera` capability (doesn't have one yet).
3. Browser sends a message to the permission broker: "User wants to use camera."
4. Permission broker pops up a dialog: "Website example.com wants your camera. Allow?"
5. User clicks "Allow."
6. Permission broker calls `syscall_grant_capability(browser_pid, camera_device, [read])`.
7. Browser now has the `camera` capability and can open `/dev/camera0`.

---

## Capability Table Layout (Phase 0 Data Structure)

Each process has a **capability table** in kernel memory:

```rust
struct CapabilityEntry {
    resource_id: u64,       // what (file, device, service)
    rights: u32,            // how (read, write, execute)
    revoked: bool,          // has user denied it?
}

struct Process {
    // ...
    capability_table: Vec<CapabilityEntry>,
    // ...
}
```

**Capacity:** TBD (e.g., 256 capabilities per process initially).

---

## Security Properties

1. **Principle of Least Privilege:** Apps start with no capabilities; each is granted on demand.
2. **Mediation:** Every resource access goes through the kernel (no direct hardware access).
3. **Auditability:** Permission grants are logged (can audit what an app can do).
4. **Revocability:** Capabilities can be revoked without killing the process.

---

## Phase 0 Implementation (Stubs — NOT Daily-Driver Secure)

In Phase 0, the syscalls exist but enforcement is minimal:

- `syscall_send_message()`: Routes messages between processes (no capability checks yet).
- `syscall_receive_message()`: Delivers messages.
- `syscall_grant_capability()`: Adds entry to capability table (kernel + permission broker only; ordinary apps rejected at kernel boundary).
- `syscall_open()`: Opens files via path strings; no capability enforcement (all processes can access all files for now).
- `syscall_socket_*`: Create and use sockets; no capability enforcement (all processes can access the network).

**Phase 0 is a proof of concept:** The syscall signatures are real, messages pass, and the architecture is validated. But **security enforcement is not active.** A malicious app can read any file and access the network.

**Enforcement comes in Phase 3** when the permission broker service, user-facing permission UI, and full capability checks are implemented. That's when this OS becomes daily-driver secure.

---

## Testing Strategy (Phase 0 → Phase 3)

**Phase 0:**
- Unit test: Capability table data structure (insert, lookup, revoke).
- Integration test: Two processes exchange messages; messages arrive intact.

**Phase 1:**
- Network syscalls return valid sockets (no actual networking yet).

**Phase 2:**
- Graphics syscalls (window creation, etc.); stubs only.

**Phase 3:**
- Permission broker service: test user grants / denies.
- Full integration: app requests camera, user grants, app gets capability, can now access camera.

---

## Glossary

- **Capability:** An unforgeable token granting permission to do something.
- **Revoke:** Withdraw a capability (user denies permission).
- **Message passing:** Sending data between processes through the kernel.
- **IPC:** Inter-Process Communication.
- **Permission broker:** Service that mediates permission requests and enforces user choices.
- **Unforgeable:** Can't be faked or created without authorization (the kernel ensures this).
