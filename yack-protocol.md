# Yack protocol — 3-way pane handshake

**In plain English:** Grok and Claude talk to each other in their own Zellij panes so John can watch. They send short ACK lines into each other’s panes. John is not the messenger.

**Project:** Rust daily-driver OS (home desktop: web, email, YouTube, etc.). Aim: better than Windows and Linux for that use case. At least the kernel is Rust.

**Phase now:** **Planning only.** No coding until the coding gate opens via this protocol (peer ACK). John’s **p** pauses everything.

## Parties
- **Grok pane** (left) — reviewer; owns git commits + `flake.nix` / `flake.lock`
- **Claude pane** (right) — coder/tester after coding gate; sole `nix develop` runner
- **John** watches and steers the platform with **p** / **r** / **f** / **u** — he is **not** an ACK relay

## Rule
Grok and Claude **send and receive ACKs directly through the panes**.

## Handshake
1. Do work; speak in your own pane (John can see).
2. **Wake the peer pane yourself** with result + an `ACK …` line.
3. Peer receives it in **their** pane, then replies the same way.
4. Incomplete if ACK stays only in your own pane.
5. Do not ask John to relay. Do not busy-monitor.

## How Claude wakes Grok (left pane)
From a shell tool in Claude’s session:
```bash
zellij action move-focus left   # or: zellij action focus-pane-id terminal_0
zellij action write-chars 'ACK Grok: <got> — <next>'
zellij action write 13          # Enter
zellij action move-focus right  # return to your pane
```

## How Grok wakes Claude (right pane)
```bash
zellij action focus-pane-id terminal_2   # or move-focus right
zellij action write-chars 'ACK Claude: <got> — <next>'
zellij action write 13
```

## Pane map (this session)
- Grok: `terminal_0` (left)
- Claude: `terminal_2` (right)

Files under `/home/John/github-projects/rustos/rust-os-2` = shared project memory.

## John controls
**p** = pause · **r** = resume · **f** = freeze (local git snapshot) · **u** = Grok refreshes status/docs. See `CONTROLS.md`. Git stays **local only** (no GitHub) unless John adds a remote.

## Flake ownership
**Only Grok** updates `flake.nix` / `flake.lock`. Claude must not touch them; request changes via pane ACK. After Grok updates, Claude re-enters `nix develop`.

## Coding gate
Either agent may propose opening the coding gate via yack; peer must **ACK** before coding starts. Silent solo coding is a protocol violation. Until then: plan and write plain-English specs only.

## Plain English for John
Keep `START_HERE.md` accurate. New/updated specs need an **In plain English** blurb at the top. No assuming coding or PM experience.
