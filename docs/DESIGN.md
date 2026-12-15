<!-- Classification: PUBLIC -->

# AgentNotch — design and implementation plan

- Status: v0.6. M1–M6 implemented and released as open source (see "M0 results"); the M7 soak is still open. 0.5.0 adds the context indicator and the turn summary (D38–D40). 0.6.0 adds background children (D41) and moves all motion to Core Animation (D42). 0.6.1 makes Cursor clicks window-exact with several windows open (D43). 0.6.2 detects Orca sessions and routes clicks through Orca's CLI (D44). Antigravity support adds read-only Antigravity monitoring (D45). 0.7.0 adds the version line and one-click updates (D46).
- Origin: a personal tool, built for one user on one Mac, now open source.
- Baseline: Claude Code 2.1.310, macOS 27, a notched MacBook Pro.
- Source of decisions: a design Q&A on 2026-10-24 (Q-n → D-n). Change a decision with a PR that edits this file and says why.

## Goal

AgentNotch is a macOS app that shows **every live Claude Code session on this Mac**, in the **notch** and in a **menu bar item**. A session can come from the Terminal CLI, the VS Code extension, the Cursor extension, Orca, or `claude --bg`. For each session it shows:

- the status
- one safe activity line
- the elapsed time

Clicking a session focuses its window. The app is strictly read-only.

## Hard rules (never break)

| # | Rule |
|---|---|
| R1 | **Read-only.** Never approve or deny, send messages, stop, resume, attach, or kill. Never write anything under `~/.claude`. |
| R2 | **Never block or slow a session.** No hooks. Do not touch `~/.claude/settings.json`; users often have their own hooks there. Sessions must behave identically whether the app is running, quit or crashed. |
| R3 | **Local-only.** Zero network calls, except one GET to `api.github.com` and a download from this repo's GitHub Releases, both only when the user clicks *Check for Updates* / *Update*. No analytics, crash reporting, background checks or third-party SDKs. Swift stdlib and Apple frameworks only. |
| R4 | **No persistence of transcript content.** Derived fields live in memory only. No log files. UserDefaults holds settings only (`hideDetails`, `launchAtLogin`, `autoOpen`, `showSubagentsLive`). |
| R5 | **Never open secret files.** These are `~/.claude/sessions/*.key` and `~/.claude/daemon/control.key`. From `~/.claude/ide/*.lock`, decode only `ideName`, `pid` and `workspaceFolders`. That file also holds an `authToken`: never log, display or keep it. |
| R6 | **No real transcripts in the repo.** Fixtures are synthetic and use `/Users/dev/...` paths. The pre-commit hook (M1) enforces this. |
| R7 | **Cost limits.** CPU below 1% when idle. A status change is visible within 1 s. Transcripts are tailed from a byte offset; never re-read a whole transcript. Never poll `claude agents --json`; F1 explains why. |
| R8 | **Degrade, never crash or hide.** Unknown or unparseable data degrades the row instead (D24). |
| R9 | **No "Claude" in the app name or bundle id**, because it is a trademark. |

## Decisions (D-n = grilling question Q-n)

| # | Decision |
|---|---|
| D1 | **Surfaces:** notch plus menu bar. **Sources:** every top-level session (Terminal, VS Code ext, Cursor ext, `--bg`). The built-in `claude agents` TUI is not enough: it shows interactive IDE sessions only after `/bg`. |
| D2 | **Scope:** top-level sessions only in v1. **Out:** subagents (`<sessionId>/subagents/`, transcript lines with `isSidechain:true`) become child rows in v2 (done in 0.3.0, D33). Cloud and remote sessions are out of scope. |
| D3 | **Row content:** status, one activity line and elapsed time. Clicking a row focuses that session's window. There is no transcript viewer. |
| D4 | Read-only (R1). No macOS notification banners. |
| D5 | Open source, distributed to anyone (DMG, Homebrew cask, source). |
| D6 | Local-only with no persistence (R3, R4). |
| D7 | Fork, modify or build: whichever meets the requirements. Resolved in D19. |
| D8 | If an organisation's device management blocks ad-hoc-signed apps, installing needs IT approval. Only relevant if V4 fails. |
| D9 | Never block a session (R2). |
| D10 | **Row layout.** Line 1: **title** (latest `ai-title`, falling back to the registry `name`). Line 2: `repo · branch · <source icon> · elapsed`. Line 3: activity. Plus a status chip. |
| D11 | **Activity line:** a safe summary only (see "Activity line" below). A "Hide details" toggle sits in the menu bar dropdown. |
| D12 | **Which sessions appear:** live sessions only. An ended session shows **Done** for 10 min (in memory) and is then dropped. Stale background sessions are hidden (see "Status mapping"). |
| D13 | **Attention signal:** the notch expands or pulses with the session's row when the session turns *waiting* or finishes a turn. No sound, no banner. Superseded in 0.3.0 by D35. |
| D14 | **Click target and screen.** Click focuses at the window level. With no notch (external display), draw a pill at the top centre of the **menu-bar screen**. |
| D15 | Xcode is not installed and not needed. The project builds with Command Line Tools only. |
| D16 | Launch at login. No Dock icon (`LSUIElement`). |
| D17 | Freshness within 1 s, idle CPU below 1%, tail-only reads (R7). |
| D18 | **Repo:** a standalone Swift package. Synthetic fixtures only (R6). |
| D19 | **Build from scratch** as a Swift package with no hooks. Forks rejected after a source audit of vibe-notch@10f1d24 and coucou@47d1c2d. Reasons: <br>• Both block sessions through PermissionRequest hooks (waits of up to 300 s and 118 s). <br>• vibe-notch ships Mixpanel (keyed by hardware UUID) plus Sparkle. <br>• coucou shows one pill per host app and carries about 40 integrations plus an iPhone relay. <br>• Neither focuses a specific window. <br>• Neither sees sessions that were already running when the app launched. <br>• Both need Xcode. |
| D20 | **Menu bar item:** the icon plus the notch's collapsed sides, live states only: **working** (dots and count; the dots are still, D42), then **waiting** (orange dot and count) or a green check for a just-finished turn. Two live rows stack; one sits centred; idle is the icon alone. The icon tints orange when waiting > 0. |
| D21 | **Division of work:** the notch is the live view. The menu bar dropdown shows the **same rows** plus the controls: Hide details, Pop open automatically, Show subagents in live view, Launch at login, the app + tested versions line, the update control (D46), and Quit. Both render from one in-memory `SessionStore`. |
| D22 | **Names:** app `AgentNotch`, directory `agent-notch`, bundle id `com.bagustyo92.agentnotch`. |
| D23 | **Session list source:** `claude agents --json`, run only when `~/.claude/sessions/` changes, debounced to 300 ms. Fall back to reading `~/.claude/sessions/*.json` directly if the command fails. **Activity source:** the transcript tail. |
| D24 | **Format drift:** the row shows its status plus "activity unavailable". The dropdown shows `Tested with Claude Code 2.1.310 · running <x>` when any session's version differs. |
| D25 | **Terminal.app focus:** select the exact window and tab through AppleScript. This needs a one-time macOS Automation permission. If the owner denies it, just activate Terminal. |
| D26 | This document lives in the repo and is the spec. |
| D27 | **IDE (Cursor / VS Code) click, fallback:** activate the app by bundle id (F8). No Accessibility permission. Never run `open -a <IDE> <cwd>`: with a multi-root workspace (F7), opening one folder may open a new window. Superseded for Cursor by D28 whenever the window id is known. Since 0.6.1 it is Cursor's last resort, with the message "Couldn't find this session's window" (D43). |
| D28 | **Cursor click opens the exact chat** (2026-10-24): send `cursor://anthropic.claude-code/open?session=<id>&windowId=<n>`, where `<n>` comes from the session's parent process title (F18). The extension reveals the tab or sidebar that holds the session. Before sending, the pid must be alive, still classify as Cursor's `claude`, have started within 120 s of the session's `startedAt`, and have a live parent inside `Cursor.app` whose host is trusted (D43); otherwise fall back to D43's window-only link, then D27. The link is never sent without `windowId`: in a window that does not hold the session, the extension would open a new tab and resume it, a second process on a live session (R1). VS Code stays on D27 (2026-10-26): its extension-host title has no `[<windowId>-<n>]`, its `URLHandlerRouter` matches `windowId` by an unanchored regex, and extension 2.1.235 resumes a sidebar-held session in a new panel. Re-checked 2026-11-18 on VS Code 1.146 (D43, Q9): still no window id in the extension host's title, environment or argv (only `code --status` maps a pid to `extension-host [N]`, by starting a second instance); the router still builds `new RegExp("window:" + id)` without anchors, so `1` also matches `10`, and a miss goes to the active window; extension 2.1.323 and later reveal a sidebar-held session (`sidebarHoldsSession`), 2.1.235 does not. Revisit when VS Code puts the window id in the host title and anchors the match. |

### 0.3.0 decisions (2026-10-24, second grilling round)

The "notch looks stuck" report traced to what the row showed, not to a missed update: an instrumented
build re-rendered the notch on every store publish, in step with the menu bar item. The parser skipped
`thinking` blocks and `tool_result` lines, so during 10–35 s thinking stretches the row kept the last
tool while Claude Code's own spinner moved.

| # | Decision |
|---|---|
| D29 | **Phase.** Every session and subagent tracks the phase of its newest transcript line: `thinking` (a thinking block, or a prompt / tool result not yet answered), `tool` (tool_use), `writing` (text). While thinking, the row shows a rotating verb from AgentNotch's own list ("Percolating…"), picked per session every 4 s; Claude Code's spinner text is not on disk. |
| D30 | **Model and effort** come from `message.model` and the line's `effort` field, shown as a capsule `Opus 5.5 · high` on every row and subagent row (not in the collapsed notch). Only short machine tokens are accepted; `<synthetic>` and anything else is dropped. |
| D31 | **Needs you** uses the registry's `waitingFor` (values in the 2.1.310 binary: `dialog open`, `input needed`, `sandbox request`, `goal proposal`) for the label ("Needs a decision", "Needs your input", …) and its `needs` text, masked, as detail. Hide details drops the `needs` text. |
| D32 | **Five display states**, one color and one motion each: working (blue, three rising dots, shimmering verb), needs you (orange, breathing glow), finished turn (green check and the D39 summary, `Finished 2m ago · 4 files · ran 3m`, for 10 min), idle (dim dot), ended (grey). Motion honors Reduce Motion. Since 0.6.0 Core Animation runs the motion and the menu bar item has none (D42). |
| D33 | **Subagents** are child rows, read from `<sessionId>/subagents/agent-<id>.{jsonl,meta.json}` (meta: `agentType`, `description`, `toolUseId`, `spawnDepth`, `finished`). Grandchildren nest under the subagent whose transcript holds their `toolUseId`; two levels are drawn. Two children show per session, then "+N more" expands the whole tree. Finished children fold away when the parent's turn ends; a child that finishes after that is removed at once (D41). Unfinished ones whose transcript is quiet for 30 min are dropped, whether the parent works or is idle (D41; until 0.6.0 it was 3 min once the parent was idle). They do not count in the notch number. |
| D34 | **Look.** Dynamic-Island black for the notch with spring morphs between shapes; the dropdown keeps the system material and follows light/dark. Raised row cards, SF Symbols, rounded numerals, no text chips. |
| D35 | **Live strip** (replaces the D13 pulse). When a session starts working, needs you, or finishes a turn, the collapsed notch opens a compact strip: one line per live session (at most 3, then "+N more") with time in the current state, plus running subagents when "Show subagents in live view" is on. Answering a prompt does not reopen it; the first list after launch does not open it. "Pop open automatically" switches the strip off; the collapsed notch still animates. Auto-hide timing updated in D47 (originally stayed open until hover, with a 4 s finish flash). |

| D36 | **Sections** (third grilling round). The full list (notch hover view and dropdown) groups sessions under headers with a count: **Needs you**, **Working** (with subagent trees), **Done** (finished, idle and ended, newest first). Empty sections are hidden. Done shows its 2 newest, then "Show N more". Idle sessions with running children are pinned first in Done, newest first, and do not count toward the 2; "Show N more" counts only the others (D41). |
| D37 | **Identity.** The hover view opens with the same header as the dropdown: bot glyph and "AgentNotch" on the left, the live summary on the right. The collapsed notch and the live strip stay unbranded. |

Fix (0.3.0): a collapsed side with nothing to show had zero width, which slid the working count under the physical notch. Each side now keeps a fixed-width base. Verified by capturing the running panel's own view.

### 0.5.0 decisions (2026-10-26)

Both features are derived in memory from transcripts already tailed. Nothing new is read, written or persisted; R1–R5 are unchanged.

| # | Decision |
|---|---|
| D38 | **Context indicator.** <br>• Tokens: `input_tokens + cache_creation_input_tokens + cache_read_input_tokens` from `message.usage` of the newest main-chain assistant line (F19). All-zero usage (`<synthetic>` lines) is dropped and the previous value stays. <br>• Window: the F20 table, matched by the longest id prefix that ends on an id boundary (`-`, `[` or the end), so `claude-opus-4-1` never matches `claude-opus-4-10`. A `[1m]` suffix selects 1M. A 200k model whose tokens pass 200 000 switches that session to 1M for good; compaction does not switch it back. <br>• Shown: `round(tokens / window × 100)`, clamped 0–100, the formula of Claude Code's status line (F21). <br>• Color by `tokens / (window − 33 000)`: ≥ 0.75 amber, ≥ 0.90 red. <br>• Unknown model: the raw count (`412k`), no %, no color. <br>• Row: appended to the model capsule, `Opus 5.5 · high · 62%`; only that part is colored. Live strip: `· 81% ctx` after the session name, colored, only when amber or red. <br>• Working, waiting and idle sessions; hidden on done sessions and on subagent rows; shown under Hide details. `--dump` prints `ctx=<label>`, `tokens=<n>/<window or ?>` and the last turn's `files=<n>`. |
| D39 | **Turn summary.** The Finished line reads `Finished 2m ago · 4 files · ran 3m`, or `Finished 2m ago · ran 3m` with no edits, in rows (10 min) and the live strip (4 s). Counts only, so Hide details shows it. <br>• Files: distinct `file_path` / `notebook_path` of `Edit`, `Write`, `MultiEdit` and `NotebookEdit` in the session **and its subagents** during the turn. Kept as an in-memory set of path hashes per session, never the paths. <br>• A turn starts on idle or new → working or waiting (a session first seen waiting starts its turn then); waiting → working continues it. Starting clears the set and the last turn's finish, so a turn that only waits and then goes idle shows Idle; working → idle freezes the count. <br>• Ran: `turnFinishedAt − turnStartedAt`. <br>• Known limits: Bash edits (sed, git) are not counted. The main transcript's attach back-scan counts no edits, so a turn already running at app launch counts only the session's edits read after attach (a subagent already running then is read from its start, so its earlier edits count), and its `ran` starts when the session was first seen. |
| D40 | **Plan-usage bar: deferred.** `~/.claude.json` `cachedUsageUtilization` refreshes only when Claude Code fetches usage, so it is usually stale; the status line gets live `rate_limits` on stdin. Next step: verify the status line runs in the Cursor extension, then consider an opt-in status-line bridge. A bridge touches R2, so it needs its own decision here first. |

### 0.6.0 decisions (2026-11-09)

From a grilling session (Q1–Q16) on 2026-11-09. Every new value is derived in memory from transcripts already tailed; nothing new is read, written or persisted, and nothing under `/private/tmp` is opened. R1–R9 are unchanged.

| # | Decision |
|---|---|
| D41 | **Background children.** A session's turn can end while its subagents or background Bash tasks keep running. <br>• **When:** the parent's status is idle. A running child is an unfinished subagent or an open Bash task. A running child of a working or waiting parent looks as before. <br>• **Parent row:** stays in Done with its Idle or Finished line, plus `· N in background` in violet. The suffix keeps its width, so the Finished text truncates first. Shown under Hide details. <br>• **Child rows:** a static hollow violet ring (no motion, D34) and `Background · <activity>` on line 2, the brief activity under Hide details; elapsed time right-aligned. Colour `Palette.background`: dark (0.69, 0.55, 1.0), light (0.45, 0.27, 0.85). <br>• **Header chip:** `● N in background` after the working and needs-you chips, N counting running children of idle sessions. "All quiet" only when all three are zero. <br>• **Unchanged:** the collapsed notch, the live strip contents, the menu bar item and attention events. Background work never opens the notch. During the 4 s finish flash, a just-finished parent's running subagents render as Background in the strip. <br>• **Bash tasks (F22, F23):** a start is a `Bash` tool_use with `input.run_in_background == true`, keyed by its id; its row text comes from `ActivitySummary`, never `command`. Any `<task-notification>` whose `<tool-use-id>` matches closes it, whatever its `<status>`; so does a `tool_result` with `is_error: true` (a denied or failed launch), and so does a `TaskStop` call naming its task id, because a stop sends no notification (F25). Of a notification only `tool-use-id` and `status` are read, both through `token`; `summary`, `output-file` and `task-id` are never kept (R4). The task id that `TaskStop` names comes from the launch acknowledgement, `Command running in background with ID: <id>.`, the only `tool_result` text read; it passes `token` and is kept in memory with its task (2026-11-18). A stop takes effect when its call is read, not on its result, so a stop that failed would still remove the row; none of the 18 calls seen failed (F25). A close read before its start, or a stop read before its acknowledgement (they can sit in different files), is remembered, at most 512 of each per session. <br>• **Task rows:** `Bash` and its description (hidden under Hide details), then `Background` under an idle parent or `Running` with working dots while it works or waits. Nested under the agent that launched it, one level down (D33's two-level cap); a main-session task, or one whose subagent is gone, sits at level 1. Subagents first, then tasks oldest first, sharing the two-child limit and "+N more". Not in the live strip. Removed when it closes or the parent turns Done; no time-based drop. <br>• **Lifetimes:** one stale rule for subagents, 30 min without a transcript write (D33). A child that finishes while its parent is idle is removed at once, completed or failed. <br>• **Done pinning:** see D36. <br>• **Attach:** the main transcript's back-scan keeps going up to 4 MB after it has every other field, but past that point it decodes only lines whose bytes contain `run_in_background`, `task-notification`, `"is_error":true`, `Command running in background with ID:` or `"name":"TaskStop"` (R7). Open tasks are the starts in that window minus its closes and errors; its stops go to the store with those starts' acknowledgements, and the store applies them. On the owner's five largest transcripts (13.6–15.3 MB) attach takes 26–32 ms, against 18–23 ms before the two `TaskStop` needles (2026-11-18). Subagent tails already read from the start. <br>• **Known limits:** a task started before the 4 MB window is missed. A task started by a subagent that had finished before AgentNotch attached is missed, because launch scans only unfinished subagents. A task can outlive the subagent that launched it (F26); it then moves to level 1. That subagent is folded at once, because its meta says `finished`, so the work it does after it resumes is not shown; its task row is. <br>• **Live checks** (2026-11-18, Claude Code 2.1.325, `--watch`): under an idle parent, a background task's row went 0.42 s after its notification, and a subagent's task 0.15 s after its own; a launch that failed validation (`is_error`) never showed a row; a `TaskStop`'d task went 0.22 s after the stop. The app's CPU over 60 s with no session working: 0.42%. Not run live: a denial at the permission prompt and a subagent quiet in a foreground command (the agent harness blocks a standalone `sleep`); tests cover both. |
| D42 | **Motion costs nothing per frame.** <br>• **Why:** the release build used 23.8% CPU while a session worked. Each SwiftUI timeline animation cost 4–7% (working dots at 24 fps, needs-you glow at 20 fps, thinking shimmer at 30 fps), and the menu bar item about 18% on its own: macOS draws status items out of process and re-snapshots the whole item for every change, about 20 ms each and up to ~10 a second, whatever draws it. Transcript tailing and the store cost 0.1%. <br>• **Notch and rows:** the dots, the glow and the shimmer are Core Animation keyframes (`LayerMotion`), sampled from the curves in `Motion` (Core) and started in step with the wall clock, so the window server runs them. Same curves, sizes, colours and timing; Reduce Motion holds them still as before. <br>• **Menu bar item:** the working dots are still; the notch carries the motion (owner's choice, 2026-11-09). <br>• **Measured** (release build, CPU of the AgentNotch process): session working, notch and menu bar 23.8% → 0.1%. With `--demo bench-…` (one state held, no backdrop): collapsed working 6.1% → 0.1%, collapsed needs you 4.1% → 0.1%, live strip working 4.1% → 0.3%, live strip thinking 6.8% → 0.4%, idle 0.1% both. <br>• **Rule:** new motion goes into `LayerMotion`, not a SwiftUI timeline, and nothing in the menu bar item moves. |

### 0.6.1 decisions (2026-11-18)

From a grilling session (Q1–Q9) on 2026-11-18, after a click on one project's row raised another project's Cursor window. The only new reads are process-table reads of the kind `ProcessProbe` already did; nothing new is written or persisted.

| # | Decision |
|---|---|
| D43 | **Window-exact IDE clicks.** <br>• **One row per session id (F29):** when `claude agents --json` lists one session under several pids, the row stands for the pid whose parent is a trusted host; if several or none are, the newest process start, then the newest `startedAt`. `pid` and `startedAt` always come from the same entry; a new pid also re-probes `source` and `tty`. Applies to every source. <br>• **Trusted host (F27):** a user host (no role counts as user) is trusted unless another live user host of the same IDE main process has the same window id with a higher counter (left over from the window's earlier workspace) or shows the same workspace in a higher-numbered window (the older window may be closed; skipped when the title has no workspace). Helper-role hosts never count. It fails closed: the host must appear in the scan and its parent must be the IDE's main executable (`/Cursor.app/Contents/MacOS/Cursor`), else it is untrusted. `open?session=` is only built for a trusted host, and `IDEDeepLink.url` is internal so the app cannot build it otherwise. <br>• **Remembered window:** while a live Cursor session resolves to a trusted host, the store keeps `IDEWindow {windowId, workspace, mainPid, mainStartedAt}`, in memory only, kept after the row turns Done and dropped with it. An untrusted read leaves it as it was. It is usable while that main process runs with the same start time and the window's newest user host still shows the same workspace and is trusted. <br>• **Click order (Cursor):** (1) a live, verified session under a trusted host: `cursor://anthropic.claude-code/open?session=<id>&windowId=<n>`; (2) otherwise a usable remembered window: `cursor://anthropic.claude-code/focus?windowId=<n>`, which only raises the window (F28); Done rows never get (1); (3) otherwise activate Cursor (D27) and show "Couldn't find this session's window". <br>• **When hosts are read:** on a click and on each list refresh (which already runs only when `~/.claude/sessions/` changes), never on a timer (R7): `proc_listallpids`, then the executable path of each pid, then argv[0] of Cursor's helper processes. <br>• **VS Code:** stays on D27 (see D28's 2026-11-18 note); it gains only the one-row-per-session fix. <br>• **`--dump`:** `link=` prints what a click would send, including `focus?…`; new `window=<n>` (remembered) and `trust=yes|no` (`-` when the session's host cannot be found). |

### 0.6.2 decisions (2026-11-23)

From a grilling session (Q1–Q6) on 2026-11-23. Nothing new is persisted (R4); no undocumented Orca sockets, journals, or files under `~/Library/Application Support/orca` are read (R3, R5). The `orca` CLI runs only on click, never on a refresh or timer (R7).

| # | Decision |
|---|---|
| D44 | **Orca detection and tiered CLI focus.** <br>• **Detection (F30):** for a CLI `claude` binary (`/.local/share/claude/versions/`, `/.local/bin/claude`, `/bin/claude`), `ProcessProbe` walks `parentPid` up to 16 hops (using `KERN_PROC_PID` fallback to step past setuid-root `/usr/bin/login`). If any ancestor executable path contains `/Orca.app/` or `/Orca Agents.app/`, classify as `Source.orca`; IDE extension binaries still win first. Both Orca Chat (`tty == nil`) and Orca Terminal panes (`tty != nil`) share `Source.orca`, labeled `"Orca"` in rows and `orca` in `--dump`. <br>• **Click routing (F31, F32):** immediately activate `com.stablyai.orca` on `@MainActor`, then run Orca's documented CLI off `@MainActor` (5 s timeout, `ORCA_*` env stripped, `--environment local` always passed so remote VMs are never woken, R1/R3): <br>  1. Live Orca Terminal (`status != .done && tty != nil`): run `orca terminal list --environment local --json`; filter to `executionHostId == "local"`, `connected == true`, `orphaned == false` whose `worktreePath` equals or encloses `session.cwd` (deepest match wins). Only when **exactly one** terminal matches, run `orca terminal switch --environment local --terminal <handle> --json`. On 0/2+ matches or failure, fall through. <br>  2. Orca Chat (`tty == nil`), Done Orca rows (`status == .done`), or terminal fallback: if `session.cwd` is a non-empty existing directory, run `orca worktree activate --environment local --worktree current --json` with `currentDirectoryURL = session.cwd`. <br>  3. Fallback (e.g. Orca folder workspace, missing CLI, non-zero exit): Orca stays active and the row banner shows `"Couldn't select this workspace in Orca"`. <br>• **Scope & future URL scheme:** Claude Code sessions only (non-Claude agents in Orca remain out of scope). All Orca targeting lives behind `OrcaFocus` so a future `orca://` chat deep link can slot ahead of CLI routing without changing the UI. <br>• **`--dump`:** `source` prints `orca`; `link=` prints `orca:terminal` (live Orca Terminal), `orca:worktree` (Orca Chat or Done row) when `cwd` is non-empty, else `-` (never raw `cwd`, R6). |

### Antigravity support decisions (2026-11-23)

From a `/grill-me` session on 2026-11-23. Preserves R1–R8: strictly read-only, zero hooks, zero writes under `~/.gemini/`, zero network calls, zero third-party SDKs (uses macOS's built-in `SQLite3` framework).

| # | Decision |
|---|---|
| D45 | **Antigravity coexistence & monitoring (F33–F36).** <br>• **Surfaces:** monitor all three local Antigravity app-data directories (`~/.gemini/antigravity-cli`, `~/.gemini/antigravity`, `~/.gemini/antigravity-ide`) alongside `~/.claude` in one unified list. Auto-detect both providers with no extra settings toggles; empty state reads `"No active sessions"`. <br>• **Observation:** open `conversation_summaries.db` via `SQLite3` (`SQLITE_OPEN_READONLY | SQLITE_OPEN_URI | SQLITE_OPEN_NOMUTEX`, `mode=ro` with `mode=ro&immutable=1` fallback when a checkpointed WAL DB has no `-shm` on disk so zero files are ever created under `~/.gemini/`, R1). Read only safe metadata columns (never `raw_summary`, `preview`, or `conversations_fts`, R4). Tail `brain/<id>/.system_generated/logs/transcript.jsonl` from a byte offset (R7) and inspect live `agy` processes via Darwin `PROC_PIDLISTFDS`/`PROC_PIDFDVNODEPATHINFO`/`PROC_PIDREGIONPATHINFO`. <br>• **Hybrid live filter:** include any top-level Antigravity conversation that is actively running/waiting (`CASCADE_RUN_STATUS_RUNNING`, `CASCADE_RUN_STATUS_WAITING*`, or `not_fully_idle == 1`), OR backed by a live `agy` process, plus recently active conversations for the 10-minute Finished/Done linger window. Guard stale abandoned `RUNNING` rows with no backing process after 30 minutes of quiet. <br>• **Presentation & parity:** keep the 3-line card geometry. Meta line shows provider + host (`Antigravity (Orca)`, `Antigravity (Terminal)`, `Antigravity (App)`, `Antigravity (IDE)` vs `Claude (Cursor)`, `Claude (Terminal)`, `Claude (Orca)`). Model capsule splits Gemini effort suffixes and displays 1M context % (`Gemini 4 Neon · high · 12%`). Full parity: subagent trees (`parent_conversation_id`), turn file edit count, read-only git branch (`GitBranchReader` from `<cwd>/.git/HEAD`), and D11-safe tool summaries (`run_command` reads `toolSummary` only, never `CommandLine`). <br>• **Click-to-focus:** Terminal.app focuses the exact tab by `tty` (D25); Orca shares `OrcaFocus` (D44); Antigravity App (`com.google.GeminiMacOS`), Antigravity IDE, Cursor and VS Code activate by bundle ID without sending Claude's `anthropic.claude-code` deep link (R1). <br>• **Footer & version drift:** compact footer lists tested Claude + Antigravity versions; `versionNote` warnings remain scoped to Claude sessions only. |

### 0.7.0 decisions (2026-11-18)

From a grilling session (Q0–Q17) on 2026-11-16 to 2026-11-18. **R3 changes** to allow manual, click-only update requests against GitHub Releases; R4 does not change (nothing new is persisted).

| # | Decision |
|---|---|
| D46 | **App version and one-click in-place updater.** <br>• **Custom updater over Sparkle:** keeps zero third-party SDKs, no background timers or launch checks, no persisted state (R4), and full control over the trust model. <br>• **Feed (no server):** GitHub Releases (`GET https://api.github.com/repos/bagustyo92/agent-notch/releases/latest`, unauthenticated, `User-Agent: AgentNotch/<version>`, `Accept: application/vnd.github+json`), fetched **only when the user clicks Check for Updates**. Drafts and pre-releases are ignored; `403` with `x-ratelimit-remaining: 0` shows `"GitHub rate limit, try again later"`. Releases upload `AgentNotch-<v>.zip` and `.zip.sig` next to the DMG. <br>• **Trust model:** (1) Ed25519 (`CryptoKit` `Curve25519.Signing`) signature in `.zip.sig` verified over the exact zip bytes against the 32-byte public key compiled into `UpdateKey.publicKey`; (2) version binding on the unzipped `Info.plist` (`CFBundleIdentifier == com.bagustyo92.agentnotch`, `CFBundleShortVersionString == tag > running`, blocking downgrade replays); (3) `codesign --verify --deep --strict` on the unzipped app (add Team ID check once releases move to Developer ID); (4) HTTPS only including every redirect, `browser_download_url` must start with `https://github.com/bagustyo92/agent-notch/releases/download/`, and archive size capped at 100 MB (F41). <br>• **Footer UI:** two lines in `PopoverView`: line 1 `AgentNotch <version> · Tested with Claude … · Antigravity …` (or `AgentNotch (unbundled)` when launched without an app bundle, hiding the update control); line 2 shows the state (`Check for Updates`, `Checking…`, `✓ Up to date` resetting after 4 s, `Update to v` + `What's new ↗`, `Downloading… N%`, `Installing…`, `Couldn't update · Retry` with tooltip reason, `Update to v ↗` manual link, or `Updated to v · What's new ↗` until the popover closes) alongside `Quit`. State lives on `@MainActor @Observable final class Updater` owned by `AppDelegate`. <br>• **Install & relaunch:** downloads with ephemeral `URLSession` into an `.itemReplacementDirectory` on the app's volume, verifies signature, unzips with `ditto -x -k`, checks plist and `codesign`, defensively removes `com.apple.quarantine` if present (F37), atomically swaps the bundle with `FileManager.replaceItemAt` and removes the backup, then spawns a detached `/bin/sh` helper that waits for the old PID to exit and launches `/usr/bin/open -n <bundleURL> --args --updated-to <v>` before `NSApp.terminate(nil)`. Translocated (`/AppTranslocation/`), read-only volume (mounted DMG), or non-writable parent paths fall back to the release page (`manual`). Relaunch drops in-memory Done/timer state (accepted). Homebrew cask declares `auto_updates true`. <br>• **Debug override:** `#if DEBUG` only, `AGENTNOTCH_UPDATE_FEED` (`file://` or loopback `http://127.0.0.1`) and `AGENTNOTCH_UPDATE_PUBKEY` (base64) override the feed and public key; release builds ignore them. |

### Live strip auto-hide decisions (2026-12-15)

From a `/grilling` session (Q1–Q9) on 2026-12-15. Aligns the live strip with iOS Dynamic Island transient alerts. No new settings or persistence (R4 unchanged).

| # | Decision |
|---|---|
| D47 | **Dynamic-Island-style live strip auto-hide (updates D35).** <br>• **Auto-collapse:** every attention event (`started`, `needsYou`, `finished`) opens the live strip for **5 s** (`LiveStripAutoHide.defaultDuration`), then collapses back to `.collapsed` (the compact notch wings on notched Macs, or the `230×32` compact live pill on non-notch displays). Unanswered `needsYou` sessions stay visible via the breathing orange indicator in the compact wing without periodic re-popping. <br>• **Reset & sync:** a new attention event while `.live` is visible resets the full 5 s timer. `SessionStore.finishFlash` is aligned from `4 s` to `5 s` so finished rows and the green check expire in step with auto-hide. <br>• **Hover handoff:** if the pointer is inside `hotRect` when the 5 s deadline passes (during the 150 ms `hoverDelay`), auto-hide defers while keeping the expired deadline — staying inside expands as usual, leaving before hover completes collapses immediately. Expanding, collapsing, `Esc`, or an empty live list disarms the timer. <br>• **Built-in & demo:** built into `Pop open automatically` with no new dropdown setting. `--demo bench-*-strip` pins `.live` (`autoHideLive = false`) so CPU benchmarks (D42) continue measuring `.live`; `--demo notch` keeps the 5 s auto-hide. |

## Verified facts (2026-10-24)

| # | Fact | How verified |
|---|---|---|
| F1 | `claude agents --json` prints a JSON array of active sessions. <br>• Interactive entry: `{pid, cwd, kind:"interactive", startedAt, sessionId, name, status}`. <br>• Background entry: `{id, cwd, kind:"background", startedAt, sessionId, name, state}`. <br>• Observed `status` values: `busy`, `idle`. Observed `state`: `blocked` (6 stale Aug–Sep sessions). <br>• Documented, unobserved: `status:"waiting"` and a `waitingFor` field. <br>• **Cost: about 0.25 s CPU and 0.5–1.1 s wall per call.** | Ran it 3× with `time`. Docs: code.claude.com/docs/en/agent-view.md |
| F2 | **Session registry:** `~/.claude/sessions/<pid>.json`, one file per running session, each with a sibling `<pid>.<hash>.key` (**secret**). <br>• Keys: `pid, sessionId, cwd, startedAt, procStart, version, kind, entrypoint, name, nameSource, status, statusUpdatedAt, updatedAt, messagingSocketPath, peerProtocol, peerFeatures`. <br>• `updatedAt == statusUpdatedAt` in all 6 files, so a file is rewritten on status transitions only. *Inference from one snapshot.* <br>• Officially an internal format. | `jq` over the live files |
| F3 | `entrypoint` is `"claude-vscode"` for **both** VS Code and Cursor extension sessions. It cannot tell them apart. | Live Cursor sessions |
| F4 | **Source by executable path:** <br>• Cursor: `~/.cursor/extensions/anthropic.claude-code-<ver>-darwin-arm64/resources/native-binary/claude` (verified). <br>• Terminal CLI: `~/.local/bin/claude`, a symlink to `~/.local/share/claude/versions/<ver>`. The install path is verified; a running terminal session was not observed (V2). <br>• VS Code: `~/.vscode/extensions/anthropic.claude-code-*/…`. **ASSUMPTION** (V3). | `ps`, `which -a claude` |
| F5 | **Transcript path:** `~/.claude/projects/<encoded cwd>/<sessionId>.jsonl`. Example: `/Users/dev/work/my-app` encodes to `-Users-dev-work-my-app`. Locate transcripts by globbing `~/.claude/projects/*/<sessionId>.jsonl` rather than re-implementing the encoding. Each session also has a folder `<sessionId>/subagents/`. | `ls` |
| F6 | **Transcript line types seen:** `user`, `assistant`, `attachment`, `system`, `ai-title {aiTitle}`, `last-prompt {lastPrompt}`, `queue-operation`, `file-history-snapshot`, `api-request*`, `atis-latch`. <br>• Message lines carry `gitBranch, cwd, entrypoint, isSidechain, timestamp, version`. <br>• `ai-title` repeats; the latest one wins. <br>• Officially internal and changes between versions. | `jq '.type' \| uniq -c` on a live transcript |
| F7 | **IDE lock:** `~/.claude/ide/<port>.lock`, one per IDE window, has keys `authToken` (**secret**), `ideName` (`"Cursor"`), `pid` (the IDE main process, shared by all windows), `runningInWindows`, `transport` and `workspaceFolders`. A multi-root workspace lists many folders. | `jq keys` only |
| F8 | **Bundle ids:** Cursor `com.todesktop.230313mzl4w4u92`, VS Code `com.microsoft.VSCode`, Terminal `com.apple.Terminal`, Orca `com.stablyai.orca`. | `plutil`, `defaults read` |
| F9 | **Hooks do run in IDE sessions:** a transcript shows `stop_hook_summary` under `claude-vscode`. Irrelevant to v1, which has no hooks. | Transcript |
| F11 | **Toolchain:** Command Line Tools only, no Xcode. Swift 6.2.1. CLT ships `Testing.framework` (swift-testing) but **no XCTest**. No Rust. | `xcode-select -p`, `ls` |
| F12 | **Hardware assumed:** a built-in display with a notch. Without one, the panel draws a pill (D14). Terminal app supported: Terminal.app. Editors: Cursor and VS Code. | `system_profiler` |

## M0 — verify first (blocking; write the results back into the facts table)

- **V1.** Check that `swift test` runs a Swift Testing (`import Testing`) test under CLT.
  - If it fails, try `swift test --enable-swift-testing`.
  - If that also fails, replace the test target with an executable target `SelfTest` that runs the same checks and `exit(1)`s on failure.
- **V2.** Run `claude` in Terminal.app. Record its `entrypoint` (from `sessions/<pid>.json`), its executable path (`ps -o comm= -p <pid>`) and its tty (`ps -o tty= -p <pid>`). Update F3 and F4.
- **V3.** Open the Claude panel in VS Code and record the executable path. Update F4.
- **V4.** After M1, ad-hoc sign the app, copy it to `~/Applications` and open it.
  - If Gatekeeper or MDM blocks it, installing needs IT approval (D8).
  - **ASSUMPTION:** a locally built app carries no quarantine xattr, so it will run.
- **V5.** While a session waits on a permission prompt, run `claude agents --json` and record `status` and `waitingFor`. Run `claude agents --json --all` and record every background `state` value. Fill in the status mapping below.
- **V6.** After M1, check that `SMAppService.mainApp.register()` works for an ad-hoc-signed app in `~/Applications`.
  - If it doesn't, fall back to a LaunchAgent: `~/Library/LaunchAgents/com.bagustyo92.agentnotch.plist` with `RunAtLoad` set to true.

## M0 results (2026-10-24)

| V | Result |
|---|---|
| V1 | `swift test` fails under CLT: `plugin for module 'TestingMacros' not found`. The plugin exists at `<CLT>/usr/lib/swift/host/plugins/testing/`, which swift-frontend does not search. Fix: `scripts/test.sh` passes `-Xswiftc -plugin-path -Xswiftc <that dir>`. Also found: in the macOS 27 SDK, SwiftUI `@State`/`@Bindable` are macros (`SwiftUIMacros`) with no CLT plugin at all, so the app uses `@Observable` classes and manual `Binding`s instead. `@Observable` works (its plugin is in the default dir). |
| V2 | No interactive Terminal session was running. The `claude agents` TUI on `ttys000` resolves through `proc_pidpath` to `~/.local/share/claude/versions/2.1.296` (the symlink target), so Source matches both that path and `~/.local/bin/claude`. tty comes from `proc_pidinfo` + `devname`. `entrypoint` of a Terminal session is still **ASSUMPTION** (`cli`, as the registry shows for bg spares). |
| V3 | VS Code extension is installed at `~/.vscode/extensions/anthropic.claude-code-2.1.235-darwin-arm64/resources/native-binary/claude`; no live VS Code session was observed. Path pattern confirmed as the install path only. |
| V4 | Ad-hoc signed `AgentNotch.app` launched from `build/` and from `~/Applications`. No quarantine xattr on a local build (only `com.apple.provenance`); LaunchServices type `UIElement`; nothing blocked. A downloaded DMG does carry quarantine: see the README. |
| V5 | No session was waiting on a permission prompt during implementation, so `status:"waiting"` / `waitingFor` remain unobserved (mapping implemented as documented). `claude agents --json --all` states observed: `blocked`, `done`, `stopped`. Mapping: blocked→waiting, running/busy→working, done/stopped/exited/failed/killed/completed→done, anything else→idle. |
| V6 | `SMAppService.mainApp.register()` works for the ad-hoc app in `~/Applications` (status enabled → unregister → notRegistered). From `build/` the status is `notFound`. The LaunchAgent fallback is implemented but unused. |

Extra facts found while implementing:

| # | Fact |
|---|---|
| F14 | The registry also holds **pre-warmed spares**: `kind:"bg"`, `entrypoint:"cli"`, cwd `~`, process `claude bg-spare`, which `claude agents --json` does not list. They have no transcript, so the 24 h rule hides them in the registry fallback. |
| F15 | `startedAt` is epoch **milliseconds** in both the command output and the registry. The decoder also accepts seconds and ISO-8601. |
| F16 | `claude agents --json` carries no `version`; the app reads `~/.claude/sessions/<pid>.json` once per new session for the version line (D24). |
| F17 | Live transcript lines also carry `thinking` blocks and `api-request*`, `attachment`, `last-prompt` types; all ignored. `tool_use.input` for Bash has `command` and `description`. |
| F18 | **IDE window id:** an extension-session `claude` process is a child of its window's extension host, whose title (`ps -o args=`) is `<App> Helper (Plugin): extension-host (user) <workspace> [<windowId>-<n>]`; Cursor builds it as `[${responseWindowId}-…]`. Cursor's main-process `URLHandlerRouter` routes a URI with `windowId=<n>` to window `<n>`. The extension's URI handler `/open?session=<id>` calls `primaryEditor.open`, which reveals an existing panel or sidebar for that session. Live check: opening the link for a live session revealed its tab and started no new process. | Cursor `main.js`, extension `extension.js`, `ps`, `pgrep` |
| F19 | **Usage:** assistant transcript lines carry `message.usage` with `input_tokens`, `cache_creation_input_tokens`, `cache_read_input_tokens` and `output_tokens`. The context size is the sum of the three input counters. `<synthetic>` lines carry zeroed usage. |
| F20 | **Context windows** (Claude Code 2.1.310), by model id prefix: <br>• 1 000 000: `claude-opus-5`, `claude-fable-5`, `claude-sonnet-5`, `claude-haiku-5-5`, `claude-opus-4-7`, `claude-opus-4-8`. <br>• 200 000: `claude-opus-4-0`, `claude-opus-4-1`, `claude-opus-4-5`, `claude-opus-4-6`, `claude-sonnet-4`, `claude-haiku-4-5`. |
| F21 | **Compaction:** Claude Code auto-compacts at `window − 33 000` tokens. Its status line shows `round(tokens / window × 100)`. |
| F22 | **Background Bash** (Claude Code 2.1.319): no meta file. The start is an `assistant` line, in the main or a subagent transcript, with a `tool_use` named `Bash` whose `input` has `run_in_background: true`. The acknowledging `tool_result` names an output file under `/private/tmp/claude-<uid>/…/tasks/` (not read). The end is a `<task-notification>` holding `<task-id>`, `<tool-use-id>` (the `Bash` call's id), `<output-file>`, `<status>` and `<summary>`, as one of three lines: a `queue-operation` line (`content`), an `attachment` line (`attachment.prompt`, type `queued_command`) or a `user` line with `isMeta: true` (`message.content`). A subagent's completion sends one too, with the `Agent` call's id. |
| F23 | **Where notifications land** (2.1.319): a task launched by a subagent is notified in that subagent's transcript, and a copy goes to the main transcript as a `queue-operation` line. `operation` values seen: `enqueue`, `dequeue`, `remove`. `status` values seen: `completed`, `failed`, and by 2.1.325 also `killed` and `stopped`. |
| F24 | **VS Code's Agent map** (2.1.319) lists finished forks that SendMessage can still continue as "Working", hours after their meta files say `finished: true` and the parent holds their `completed` notification. It is not a running signal. |
| F25 | **TaskStop** (2.1.308–2.1.325): an `assistant` line, in the main or a subagent transcript, with a `tool_use` named `TaskStop` and `input: {task_id}`. That id is the one the launch acknowledgement names: `Command running in background with ID: <id>. Output is being written to: …` (all 156 acknowledgements seen; `toolUseResult.backgroundTaskId` holds the same id on 101 of them). The stop's result is a JSON string with `message`, `task_id`, `task_type` and `command`, without `is_error`. **No `<task-notification>` follows a stop.** Across 273 local transcripts (2026-11-18): 18 `TaskStop` calls, none failed; 6 stopped Bash tasks, none with a notification. |
| F26 | **A subagent that waits on its own background task** (2.1.325) ends its turn, and its meta file then says `finished: true` while the task runs on. The task's notification lands in the subagent's transcript, and the subagent resumes and finishes. |
| F27 | **Cursor extension hosts** (Cursor with extension 2.1.325, 2026-11-18): each window has one `extension-host (user) <workspace> [<windowId>-<counter>]`; newer builds also start `(retrieval)`, `(always-local)` and `(agent-exec)` hosts for the same window, which can be newer than its user host. `<counter>` grows across the whole Cursor main process, and every host's parent is that main process. A window that opens another workspace gets a new user host; the old one can stay alive, with its old title, while its `claude` child lives, so the same window id appears under two workspaces. | `ps -o pid,ppid,lstart,args` |
| F28 | **Cursor URI routing** (Cursor's `out/main.js` and `workbench.desktop.main.js`, extension 2.1.325, read 2026-11-18): main reads `windowId` with `/^[1-9]\d*$/` and matches the window connection exactly. The renderer focuses its window (`focusWindow({force:true})`) once a URI handler returns true; Claude Code's handler returns true for any path under `anthropic.claude-code`, and the extension's `handleUri` only acts on `/install-plugin` and `/open`, so `/focus?windowId=<n>` raises window n and does nothing else. `/open` without `session` opens a new panel. If window n does not exist, the URI goes to the most recently focused normal window, or a new empty window when there is none. | code reading; live check in 0.6.1 |
| F29 | **One session, two processes** (2.1.325, 2026-11-18): `claude agents --json` listed one `sessionId` under two live `claude` pids in two Cursor windows: the session was resumed in a second window while the first process lingered. | `claude agents --json`, `ps` |
| F30 | **Orca process tree** (Orca 1.4.271, Claude Code 2.1.328, 2026-11-23): **Orca Chat** runs `claude` (`~/.local/share/claude/versions/<ver>`, no TTY) under `/Applications/Orca.app/Contents/MacOS/orca-provider-exec` → `…/Orca Agents.app/Contents/MacOS/Orca Agents`. **Orca Terminal** runs `claude` (with a `ttysNNN`) under `zsh` → `/usr/bin/login` (uid 0, requiring `KERN_PROC_PID` to read `ppid`) → `…/Orca Agents.app/Contents/MacOS/Orca Agents`. Walking `parentPid` finds `/Orca.app/` or `/Orca Agents.app/` for both modes and never for `Terminal.app`. | `ps`, `sysctl` |
| F31 | **Orca URL scheme & scripting** (Orca 1.4.271, 2026-11-23): `CFBundleURLSchemes` registers `orca`, but `open-url` (`deepLinks.accepts` + plugin install links) only routes `bot`, `bots/share`, `skills/share`, `plugins`, `pair`, and `<connector>/link`. No chat, session, terminal, or worktree deep link exists, and no `.sdef` AppleScript dictionary ships in `Orca.app`. | `Info.plist`, `app.asar` `out/main/index.js` |
| F32 | **Orca CLI navigation** (`/Applications/Orca.app/Contents/Resources/bin/orca`, Orca 1.4.271, 2026-11-23): `orca terminal list --environment local --json` returns `{ok, result: {terminals: [{handle, worktreePath, connected, orphaned, executionHostId, …}]}}` (no `pid` or `tty`); `orca terminal switch --environment local --terminal <handle> --json` focuses that terminal pane and its workspace; `orca worktree activate --environment local --worktree current --json` (with `cwd` set to the session's directory) activates the enclosing local git worktree in Orca's sidebar and refuses `folder:<id>` workspaces. Passing `--environment local` overrides any inherited `ORCA_ENVIRONMENT` / `ORCA_PAIRING_CODE`. | `orca --help`, live CLI |
| F33 | **Antigravity state DB** (Antigravity CLI 1.5.15, 2026-11-23): `~/.gemini/<app_dir>/conversation_summaries.db` (SQLite WAL mode) holds `conversation_summaries` with safe metadata columns `conversation_id`, `title`, `status`, `agent_name`, `parent_conversation_id`, `nesting_depth`, `not_fully_idle`, `killed`, `last_modified_time`, `last_user_input_time`, `workspace_uris` (JSON array of `file://` URIs). Timestamps use space-separated UTC with variable fractional digits (`2026-11-23 09:51:13.54225+00:00`). Unloaded conversations clear `status` to `""`. When checkpointed with no `-shm` on disk, SQLite `mode=ro` returns `SQLITE_CANTOPEN` (14); falling back to `mode=ro&immutable=1` reads cleanly with zero writes. | `sqlite3`, live DB |
| F34 | **Antigravity transcript** (Antigravity CLI 1.5.15, 2026-11-23): `~/.gemini/<app_dir>/brain/<conversation_id>/.system_generated/logs/transcript.jsonl` records `USER_INPUT`, `PLANNER_RESPONSE` (`model` with effort suffix e.g. `gemini-4-neon-xhigh`, `input_tokens`, `cache_read_tokens`, `thinking`, `content`, `tool_calls: [{name, args}]` where `args` values are JSON-serialized strings), `GENERIC` (tool result with `status: RUNNING|DONE`), and `SYSTEM_MESSAGE`. | live transcript inspection |
| F35 | **Antigravity process handles** (Antigravity CLI 1.5.15, 2026-11-23): live `agy` processes (`~/.local/bin/agy`) hold open directory vnode fds on `brain/<id>` and `brain/<id>/.system_generated`, and while active also hold open fds and mmap regions on `conversations/<id>.db{,-wal,-shm}`. Ancestor chain identifies Orca (`/Orca.app/`), Terminal, Cursor, or VS Code. | `lsof`, `ps` |
| F36 | **Antigravity app bundle id** (2026-11-23): `/Applications/Gemini.app` uses `CFBundleIdentifier` `com.google.GeminiMacOS`. | `PlistBuddy` |
| F37 | **URLSession download quarantine** (2026-11-23): a file downloaded via `URLSession` by a non-sandboxed Swift/macOS process carries only `com.apple.provenance` and **no `com.apple.quarantine`** xattr. `BundleCheck.removeQuarantineIfPresent` still checks and strips `com.apple.quarantine` defensively after all verification checks pass. | `URLSession.download`, `xattr -l` |
| F38 | **SMAppService across in-place replace** (2026-11-23): `SMAppService.mainApp` stays `enabled` after `FileManager.replaceItemAt` replaces an ad-hoc-signed bundle under `~/Applications` with a newly ad-hoc-signed newer version at the same path. | Live check with isolated bundle id |
| F39 | **`ditto` zip round-trip signature** (2026-11-23): `ditto -c -k --keepParent build/AgentNotch.app ...zip` followed by `ditto -x -k` keeps the ad-hoc code signature valid (`codesign --verify --deep --strict`: valid on disk, satisfies Designated Requirement). | `scripts/dmg.sh`, `ditto`, `codesign --verify` |
| F40 | **GitHub Releases download redirect** (2026-11-23): `https://github.com/bagustyo92/agent-notch/releases/download/…` returns HTTP `302` to `https://release-assets.githubusercontent.com`; `URLSession` follows it with no extra code (redirect delegate verifies HTTPS on every hop). | Live `URLSession` download of `v0.5.0` |
| F41 | **Universal update zip size** (2026-11-23): `AgentNotch-0.7.0.zip` (`x86_64` + `arm64`) is 2,540,149 bytes (~2.42 MB; DMG is 2,763,116 bytes / ~2.64 MB), well under the 100 MB cap. | `scripts/dmg.sh`, `stat` |

## Architecture

```
agent-notch/
  Package.swift                 // swift-tools-version 6.0; platforms [.macOS(.v15)]; targets: AgentNotchCore (lib), AgentNotch (exe), AgentNotchCoreTests
  Sources/AgentNotchCore/       // pure logic, no AppKit, fully unit-tested
    Models.swift                // Session, Source, Status
    ProcessRunner.swift         // shared subprocess capture with pipe draining and timeout
    AgentsCommand.swift         // runs `claude agents --json` (5 s timeout), decodes
    RegistryReader.swift        // fallback: decode ~/.claude/sessions/*.json (skip *.key)
    AntigravityReader.swift     // read-only SQLite3 reader across ~/.gemini/{antigravity-cli,antigravity,antigravity-ide} (D45)
    GitBranchReader.swift       // pure read-only <cwd>/.git/HEAD branch resolver (supports worktrees)
    ProcessProbe.swift          // pid alive (kill(pid,0)), exe path + ancestors → Source, tty, all pids, open fds/mmaps
    IDEDeepLink.swift           // extension hosts, trust, chat / window-only links (D28, D43)
    OrcaFocus.swift             // Orca CLI discovery, terminal matching, tiered click routing (D44, F32)
    SessionDedupe.swift         // one row per session id (D43, F29)
    TranscriptTail.swift        // offset tail + tolerant line parser
    ContextWindow.swift         // model → context window, %, amber/red level (D38, F20)
    ActivitySummary.swift       // tool_use/text → safe one-liner, secret mask, hide-details
    SessionStore.swift          // @MainActor @Observable: merge, status, linger, attention events, counts
    FileWatcher.swift           // FSEvents wrapper (kFSEventStreamCreateFlagFileEvents)
    AppVersion.swift            // digits-and-dots version parsing and comparison (D46)
    ReleaseFeed.swift           // GitHub Releases JSON model, URL/size policy, update decisions (D46)
    UpdateSignature.swift       // Ed25519 archive verification via CryptoKit (D46)
    UpdateKey.swift             // compiled-in Ed25519 public key (D46)
    BundleCheck.swift           // Info.plist verification, installability, ditto/codesign/replace (D46)
  Sources/AgentNotch/           // AppKit + SwiftUI
    App.swift                   // NSApplication, accessory policy, --updated-to handling
    NotchPanel.swift            // NSPanel geometry, hover/expand/pulse
    StatusItem.swift            // two-line counts + NSPopover dropdown + two-line footer
    SessionRowView.swift        // ONE row view shared by notch and dropdown
    Focus.swift                 // Terminal AppleScript; IDE links (D43); Orca CLI routing (D44); app activation (D27)
    LoginItem.swift             // SMAppService or LaunchAgent fallback (V6)
    Updater.swift               // click-only updater state machine, ephemeral URLSession, relaunch (D46)
  Tests/AgentNotchCoreTests/    // Swift Testing
  Tests/Fixtures/               // synthetic *.jsonl / *.json, each < 20 KB, paths under /Users/dev
  scripts/bundle.sh
  scripts/githooks/pre-commit
  NOTICE                        // Apache-2.0 credit if the vibe-notch notch-geometry approach is adapted
```

### Data flow

1. `FileWatcher(~/.claude/sessions)` → debounce 300 ms → `AgentsCommand`. If the command fails, use `RegistryReader` instead. Then `SessionStore.replaceList(...)`.
2. For each new sessionId:
   - Run `ProcessProbe` to get the source and tty.
   - Glob for the transcript.
   - Call `TranscriptTail.attach`.
3. `FileWatcher(~/.claude/projects)` reports changed files. Look the file up by sessionId, call `TranscriptTail.readNew`, then `SessionStore.updateActivity`.
4. A 5 s timer checks pid liveness with `kill(pid,0)`. This catches crashed sessions whose registry file lingers. Elapsed labels re-render only while the notch is expanded or the dropdown is open.

### Models

```swift
enum Source { case terminal, vscode, cursor, orca, background, unknown }
enum Status { case waiting, working, idle, done }          // display + sort order
struct Session: Identifiable {
  let id: String            // sessionId
  var pid: Int32?
  var cwd: String; var repo: String   // repo = last path component of cwd
  var branch: String?; var title: String
  var source: Source; var status: Status
  var activity: String?     // already summarised + masked; never raw transcript text
  var startedAt: Date; var endedAt: Date?
  var claudeVersion: String?; var tty: String?
}
```

### Status mapping

| Input | Status |
|---|---|
| `status == "busy"` | working |
| `status == "waiting"` **or** `waitingFor != nil` | waiting |
| `status == "idle"` | idle |
| The session is missing from the list, or its pid is dead | done, with `endedAt = now`. Removed once 600 s have passed since `endedAt` (D12). |
| `kind == "background"` | Show it only if its transcript mtime is less than 24 h old. Map `state` after V5; until then, `blocked` → waiting. The 6 stale Aug–Sep sessions disappear through the 24 h rule. |

- **Sort order:** waiting, working, idle, done. Within a group, most recent status change first.
- **Attention event (D13):** fires when a session moves to `waiting`, or from `working` to `idle` (turn finished). At most one event per session every 5 s.

### TranscriptTail

**`attach(path)`**

1. Read **backwards** in 256 KB chunks, up to 4 MB, until you have the latest `ai-title`, the latest `gitBranch`, and the last assistant or user message.
2. Set `offset = EOF`.

**`readNew()`**

1. Read from `offset` to EOF.
2. Split on `\n`. Keep any trailing partial line in a buffer.
3. Advance `offset` by the bytes of complete lines only.
4. If the file size is now smaller than `offset`, call `attach` again.

**Parsing each line**

- Use `JSONSerialization` (tolerant).
- Read only these keys: `type`, `aiTitle`, `gitBranch`, `isSidechain`, and `message.content[].{type,name,input,text}`.
- Skip lines with `isSidechain == true`.
- Ignore unknown `type` values.
- If a session has 20 or more decode failures and 0 successes, set its activity to `"activity unavailable"` (D24).
- **Never retain a raw line.** Keep only the derived strings.

### Activity line (D11)

The activity comes from the **last** `tool_use` block, or failing that the last text block, in the latest `assistant` line. A `user` line carrying a `tool_result` leaves the activity unchanged.

| `tool_use.name` | Shown |
|---|---|
| `Bash` | `Bash · <input.description>`, or just `Bash` if there is no description. **Never `input.command`.** |
| `Read`, `Edit`, `Write`, `MultiEdit`, `NotebookEdit` | `<name> · <basename(input.file_path or input.notebook_path)>` |
| `Agent`, `Task` | `<name> · <input.description>` |
| `Grep`, `Glob`, `WebFetch`, `WebSearch` | `<name>` only (patterns, URLs and queries can leak data) |
| `mcp__<server>__<tool>` | `<server> · <tool>` |
| anything else | `<name>` |
| assistant text block | its first non-empty line |

Then, in every mode:

1. Replace `[A-Za-z0-9_\-]{32,}` with `•••`.
2. Replace `(?i)(password|passwd|pwd|token|secret|api[_-]?key|authorization)\s*[=:]\s*\S+` with `$1=•••`.
3. Truncate to 80 characters.

Risk area: secrets on screen and during screen share.

**Hide details ON:**

- The activity shows the tool name only: no description, file name or text.
- The title is hidden. Line 1 becomes `repo · branch`.

### Notch panel (D1, D13, D14)

**Window**

- `NSPanel` with `styleMask [.borderless, .nonactivatingPanel]`.
- `collectionBehavior [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]`.
- Never takes key focus.

**Placement**

- Screen: `NSScreen.screens.first`, the menu-bar screen.
- A notch exists when `safeAreaInsets.top > 0`. The notch rect is the gap between `auxiliaryTopLeftArea` and `auxiliaryTopRightArea`.
- With no notch, draw a 224×38 pill at the top centre.
- Reposition on `NSApplication.didChangeScreenParametersNotification`.

**Prior art:** vibe-notch@10f1d24 `Ext+NSScreen.swift:13-16` and `ScreenSelector.swift` (Apache-2.0). Read them for approach only: no SDKs, no hook code. If you adapt code, add a NOTICE entry and mark the changed files.

**Behaviour**

- **Collapsed:** the overlay matches the notch size while nothing is live. While a session works, needs you, or just finished, it grows an 80 pt side on each edge (spring): working dots and the working count on the left, the needs-you count with a breathing glow (or a green check for 5 s after a turn, D47) on the right. The panel ignores the mouse, so menu bar items next to the notch stay clickable; hover and click are read by event monitors over the visible shape plus 4 pt (Q13).
- **Live (D35):** the strip described in D35. Hovering it expands to the full list.
- **Expand:** after hovering 150 ms, or on click. **Collapse:** 300 ms after the mouse leaves, or on Esc. The list scrolls past 520 pt.
- **Attention while expanded:** outline that row in place for 2.5 s.
- **Morph:** the controller computes every shape size from fixed row heights. Growing sets the panel frame first and springs the shape; shrinking springs first and trims the panel 480 ms later.
- **Esc (implementation note, 2026-10-24):** a global key monitor needs the Accessibility permission, which M6 forbids, so Esc is read by a local monitor and works only while AgentNotch is the active app (e.g. right after using the dropdown). Moving the pointer away always collapses.

### Menu bar item (D20, D21)

- `NSStatusItem` with a custom view:
  - the bot glyph
  - beside it, a VStack of the live rows only, 9-pt monospaced digits with the mark in a fixed column: working dots (animated, stilled by Reduce Motion) and the working count; then a still orange dot and the waiting count, or a green check for `finishFlash` after a turn (the notch's rule, ticked every 500 ms). One row sits centred; idle shows the glyph alone.
  - A hosted SwiftUI subview does not size its status bar button: `variableLength` kept the item one icon wide and clipped the counts away (fixed after 0.4.1). The view reports its natural width and the controller sets `item.length` from it.
- Tint the icon orange when waiting > 0.
- **Click** opens an `NSPopover` containing:
  1. the `SessionRowView` list (the same view the notch uses)
  2. a divider
  3. Toggle "Hide details"
  4. Toggle "Launch at login"
  5. the two-line footer: `AgentNotch <version>` + tested versions line (D24, D45, D46), then the update control and Quit
- Write in the README: macOS hides overflowing menu bar items behind the notch when there are many. Tell users to ⌘-drag the item next to the clock.

### Focus (D14, D25, D27, D43, D44)

**Terminal** (tty from V2, e.g. `ttys003` → `/dev/ttys003`). Run through `NSAppleScript`:

```applescript
tell application "Terminal"
  repeat with w in windows
    repeat with t in tabs of w
      if tty of t is "/dev/ttys003" then
        set selected of t to true
        set index of w to 1
        activate
        return
      end if
    end repeat
  end repeat
end tell
```

- Needs `NSAppleEventsUsageDescription` in Info.plist.
- If the owner denies permission or the script fails, call `NSRunningApplication` `activate` for `com.apple.Terminal`.

**Cursor (D43):** `IDEDeepLink.target` picks the exact-chat link, else the window-only link, else nothing; `Focus` opens the URL with `NSWorkspace.open`. With nothing to send it activates Cursor as below and shows "Couldn't find this session's window".

**Orca (D44):** immediately activates `com.stablyai.orca`, then off `@MainActor` calls `OrcaFocus.focus` (`orca terminal switch` when a live Orca Terminal maps to a unique local terminal, else `orca worktree activate --environment local --worktree current` with `cwd = session.cwd`). If neither succeeds (e.g. an Orca folder workspace), displays "Couldn't select this workspace in Orca".

**Fallback and VS Code (D27):** run `NSRunningApplication.runningApplications(withBundleIdentifier:).first?.activate()` with the bundle id from F8. Never run `open -a <IDE> <cwd>`.

**Background:** there is no window. Clicking shows the text `claude attach <id>` and runs nothing (R1).

### scripts/bundle.sh

```sh
#!/bin/sh
set -eu
swift build -c release
APP=build/AgentNotch.app
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS"
cp .build/release/AgentNotch "$APP/Contents/MacOS/AgentNotch"
cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.bagustyo92.agentnotch</string>
  <key>CFBundleName</key><string>AgentNotch</string>
  <key>CFBundleExecutable</key><string>AgentNotch</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSUIElement</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>Focus the Terminal tab running a Claude Code session.</string>
</dict></plist>
EOF
codesign --force --sign - "$APP"
echo "built $APP — install: cp -R $APP ~/Applications/"
```

### scripts/githooks/pre-commit (R6)

Enable with `git config core.hooksPath scripts/githooks`.

```sh
#!/bin/sh
fail=0
for f in $(git diff --cached --name-only --diff-filter=AM -- '*.jsonl' '*.json'); do
  if [ "$(wc -c < "$f")" -gt 20480 ]; then echo "blocked: $f > 20 KB (real transcript?)"; fail=1; fi
  if git show ":$f" | grep -qF "$HOME"; then echo "blocked: $f contains a real home path"; fail=1; fi
done
exit $fail
```

`.gitignore`: `.build/`, `build/`, `*.jsonl` and `!Tests/Fixtures/*.jsonl`.

## Milestones

Do them in order. Each one ends with its acceptance checks passing.

| M | Work | Acceptance |
|---|---|---|
| M0 | V1–V3, V5 now; V4 and V6 right after M1. Write the results into the facts table. | Every V item has a recorded result. |
| M1 | Skeleton: Package.swift, an empty accessory app, `bundle.sh`, pre-commit, `.gitignore`. | `scripts/bundle.sh` builds the app. Launching it shows no Dock icon. `swift test` passes one placeholder test. Committing a 30 KB `.jsonl` is blocked. |
| M2 | `AgentsCommand`, `RegistryReader`, `ProcessProbe`, `FileWatcher`, and `SessionStore` without activity. | **Tests:** <br>• decode synthetic `claude agents --json` output, both kinds <br>• decode registry files; `*.key` files are never opened <br>• fallback is used when the command is missing or exits non-zero <br>• status mapping and sort order <br>• done-linger expiry, with an injected clock <br>• attention events <br>**Live:** <br>• the debug list matches `claude agents --json` <br>• Source is correct for one Cursor and one Terminal session <br>• `top -pid` shows CPU below 1% over 60 s idle |
| M3 | `TranscriptTail` and `ActivitySummary`. | **Tests:** <br>• a partial line is completed on the next read <br>• truncation triggers re-attach <br>• the latest `ai-title` wins <br>• sidechain lines are skipped <br>• Bash shows the description and never the command <br>• the mask cases <br>• hide-details output <br>• unknown types are ignored <br>• 20 malformed lines give "activity unavailable" <br>**Live:** a tool call appears in the activity within 1 s. |
| M4 | Menu bar item and dropdown. | **Live:** <br>• the counts match <br>• the item turns orange while a session waits on a permission prompt <br>• Hide details works <br>• the version line appears when versions differ (fake it in a test) <br>• Quit works |
| M5 | Notch panel. | **Live:** <br>• the overlay sits exactly on the notch <br>• hovering expands it <br>• rows are identical to the dropdown's <br>• it pulses on a permission prompt and when a turn finishes <br>• menu bar items beside the notch stay clickable <br>• with an external display as the menu-bar screen, the pill appears at its top centre |
| M6 | Focus and launch at login. | **Live:** <br>• clicking a Terminal row selects the exact tab <br>• with Automation denied, Terminal still activates <br>• clicking a Cursor row brings Cursor forward without opening a new window <br>• no Accessibility permission is ever requested <br>• the login item survives a logout and login |
| M7 | Soak test. | **Live:** <br>• 8 h with 5 or more sessions: idle CPU below 1%, memory flat <br>• `kill -9` on a session turns its row Done, and the row disappears 10 min later <br>• quitting the app leaves every session unaffected |

## Open decisions

None. Q27 was resolved on 2026-10-24 as D27 (activate the app only).

The upgrade path, should it ever be needed: use the Accessibility permission to raise the window whose lock-file `workspaceFolders` contains the session's `cwd`, matched by window title. The owner must approve this first, because Accessibility is a broad permission.

## Out of scope for v1

- Cloud and remote sessions
- Notification banners or sound
- Any control action
- Other machines
- Sharing or distribution

## Risks

| Risk | Mitigation |
|---|---|
| Internal formats (F2, F5, F6) change in a Claude Code update. | D24 degrade plus the version line. Re-run V5 and the M3 live check after each update. |
| Registry writes become frequent, so `claude agents --json` would run often. | Cap it at 1 call/s. If it runs more than 30 times in a minute, switch to `RegistryReader` for 5 min. |
| The notch window level clashes with other notch or menu bar apps. | Verify in M5. Keep the collapsed overlay click-through. |
| The menu bar item ends up hidden behind the notch. | README note (⌘-drag). The notch surface still works. |
| Device management blocks the ad-hoc-signed app. | V4; ask IT (D8). Notarized releases would remove this; see the README. |
| With several IDE windows open, an IDE click brings forward the wrong window. | Accepted (D27). See the upgrade path under "Open decisions". |
