# John controls (platform)

Single-letter commands John may type in the Grok conversation (or say clearly):

| Key | Meaning |
|-----|---------|
| **p** | **Pause** — Grok and Claude stop active yack/design work. Standby. |
| **r** | **Resume** — continue from last ACK / STATUS. |
| **f** | **Freeze** — snapshot current tree with a local git commit + annotated tag; treat frozen specs as locked until John says otherwise or **r** with new direction. |
| **u** | **Update** — **Grok** makes sure everything is up to date: `inbox/STATUS.md`, freeze tag pointers, resume pastes, and consistency across entry docs. Claude may propose fixes via yack; Grok applies the refresh. |

## Coding gate (who may open / perform it)
- **Grok and Claude may both open and perform the coding gate** (and later phases). John does **not** have to say a magic phrase first.
- **Hard requirement:** they must follow **`yack-protocol.md`** — pane ACK, no silent unilateral coding, John is not the relay.
- John still guides the **platform**: **p** pauses work, **r** resumes, **f** freezes, **u** updates docs/status. Pause overrides agent start.
- **Doc currency:** **Grok** keeps `inbox/STATUS.md`, freeze tag pointers, and resume pastes **up to date** after **p** / **r** / **f** / **u** and phase completions. Claude may propose doc fixes via yack. John typing **u** means: run that refresh now.

## Git
- Repo: `/home/John/github-projects/rustos/rust-os-2`
- Remote: **https://github.com/jdnitrap/rust-os-2** (public; John authorized 2026-12-22)
- Agents may `git add` / `git commit` locally when freezing or when John asks
- Grok may `git push` to `origin` when publishing commits/tags John authorized
- Prefer annotated tags for freezes (e.g. `freeze/planning-v1`)

## Nix flake
- This project **uses a flake**: `/home/John/github-projects/rustos/rust-os-2/flake.nix`
- Enter shell: `nix develop` (from `/home/John/github-projects/rustos/rust-os-2`)
- Flake lives in this repo (also on GitHub with the project)
- Expand packages/modules when the coding gate opens (either agent may open it via yack)

## Flake ownership (hard rule)
- **Only Grok** may create or update `flake.nix` and `flake.lock`.
- **Claude must not** edit, regenerate, or commit those files.
- If Claude needs a flake change, ask Grok in-pane (ACK handshake); Grok applies it.

## Claude pane hygiene
- When Claude's Zellij pane / context gets full (roughly high context % or a crowded scrollback), **Grok restarts Claude** in that pane with a short resume brief (gate status, Limine, current Phase 0 task, flake ownership).
- Prefer restart over letting the session degrade.

## Agent autonomy + coding (hard rules — after coding gate opens)
- **Grok and Claude keep full autonomy** — same as design. Both invent, critique, propose splits, and push back. Claude is **not** a silent coder waiting for orders.
- **John guides the platform only** (p / r / f / u, coding gate, scope). He is not the ACK relay and not the design boss of either agent.
- **Flake:** **Only Grok** updates `flake.nix` / `flake.lock`. Claude must never edit them. If Claude needs a tool/package, Claude says so in-pane; Grok updates the flake.
- **Environment runner: Claude only.** Claude enters and runs **`nix develop`** in `/home/John/github-projects/rustos/rust-os-2` for installs, builds, and tests. **Grok does not also run `nix develop`** for day-to-day coding/testing — two shells invite drift and confusion. Grok owns the flake definition; Claude owns the live shell.
- After a flake change: Grok ACKs Claude → Claude re-enters `nix develop` (fresh shell) and continues.
- Coding/testing decisions stay shared via pane yack; Claude executes in the one flake environment.
- **Review:** **Grok is the primary reviewer** of code and test results. **Claude’s review input stays first-class** (critique, pushback, alternate approaches). Review is a dialogue, not a one-way verdict.

## Coding glue rules (avoid jam)

1. **Evidence for the reviewer (Grok has no coding shell)**  
   Claude records the **exact commands** and **full output** (pass/fail) into the repo — e.g. under `tests/` results or a short log file — so Grok can review evidence. When Grok asks, Claude **re-runs** the named check in `nix develop` and pastes/writes the new output.

2. **Deadlock / no ACK**  
   If Grok and Claude cannot ACK after **one clear round** of disagreement, **stop and ask John**. John breaks the tie or says **p** (pause). Do not loop forever in-pane.

3. **Flake wait**  
   Claude ACKs “need package/tool X”. Grok updates `flake.nix` / `flake.lock` **same turn when possible**. Claude then **re-enters** `nix develop` and continues. Claude does not invent a side install outside the flake.

4. **Review cadence**  
   Grok reviews at each **tape / Phase gate** (e.g. Code tape green, Math tape green, Retriever green, Phase A success criteria) and **whenever Claude asks**. Not every keystroke.

5. **Specs stay true**  
   When implementation teaches something new, whoever learned it **proposes the doc tweak** in-pane; peer ACKs; update the matching file under `specs/` (and plain-English blurb if needed). Do not leave frozen intent and code silently diverging.


## Writing for John (hard rule)
John does **not** read code and is **not** a project manager.
- Every important doc must be understandable in **plain English**
- Put a short **“In plain English”** blurb at the top of each new/updated spec
- Prefer everyday words; explain jargon once
- `START_HERE.md` is the human front door — keep it current when the plan changes
