# understand-skills

## Brief

What: Add two skills for understanding a codebase. `rederive` (vendored, runs only when the human types it) makes the human work the design out again. `system-map` (adapted from the maintainer's own skill) shows how the system works and why, on one page. The `brief` skill also starts recording the decisions behind each Small change.
Why: The human wants to understand a repository they are new to or coming back to, and to tell a recorded decision from a guess.
Out of scope: updating other projects to 3.1.0; Large changes, whose `design.md` already has a Decisions section; deleting the original `system-map`, which waits until the human confirms this copy works.
Done when: `/system-map` explains this repository with a source for every decision and `git status` stays unchanged; `/skills` shows `rederive` as user-only and `system-map` as available; a new plan lists its decisions.
Assumptions:
- `rederive` runs its script as `bash scripts/history.sh`, because `sync.sh` writes files without the executable bit.
- `/rederive <git URL>` still clones into the current folder, as upstream does, so in that case it writes outside `.rederive/`.
Decisions:
- The interactive page stays the main output of `system-map`; the chat reply only sums it up. The human turned down a text-only answer because they want to keep the page.
- The page is written to `/tmp/system-map/<repo>/`, never into the repository, so running the skill leaves `git status` unchanged. The cost: it can disappear after a restart and is then drawn again.
- The flow stays drawn on the map as a metro line. A sample that drew it as one row per step was turned down, because it looked like a sequence diagram and lost the map.
- The left column says what the system does, why it is built that way (gain, cost, source), and where to start reading. The filter by kind and the flow list went, so that the page did not get heavier.

## Flow

BEFORE
 1. The human asks "how does this system work?"
 2. The agent chooses by itself what to read, then answers
      If the reason was never recorded: it may guess without saying so
 RESULT: the human cannot tell which parts have evidence

AFTER
 1. The human asks as before, or types `/system-map`, with a part or a question if they want
 2. [NEW] The agent reads specs, plans, and designs first, then the code
 3. [NEW] The agent draws the page outside the repository: the parts, the flows, the decisions, where to start reading
      If a decision has no record: it says "inferred from the code" with file:line
 4. [NEW] The agent sums the page up in the chat and mentions `/rederive` once
 5. [NEW] The human types `/rederive`: the agent asks questions until they work each decision out
      If they stop halfway: finished problems stay in the log, the open one starts again
 RESULT: the human knows what has a source and what is a guess

## Tasks

- [x] 1. Vendor `rederive` at commit `f8f4629` into `.claude/skills/rederive/`: user-only, without the end card and post link, scripts and LICENSE unchanged. Verify: `diff` against upstream shows only those edits, and `history.sh` runs on this repository.
- [x] 2. Copy `system-map` into `.claude/skills/system-map/` and adapt it: records before code, whole system or one part, a source for every decision, failures in the flow, page in `/tmp`. Verify: the sample page builds and shows them in a browser, and the skill no longer writes to `docs/`.
- [x] 3. Make step 7 of the `brief` skill record the decisions. Verify: Grep finds "the decisions (each question answered before Stop 1".
- [x] 4. Add both skills to `README.md` and `HARNESS-SETUP.md`, and raise `.claude/HARNESS_VERSION` to 3.1.0. Verify: Grep finds both names in both files.
- [x] 5. Check the whole. Verify: `bash sync.test.sh` and `bash .claude/hooks/guard.test.sh` print no FAIL, and `/system-map` on this repository leaves `git status` unchanged.

## Review fixes

- [x] R1 The "on the map" button of a database closed the part's details as soon as they opened. Verify: a click test finds them open.
- [x] R2 An arrangement saved in the browser was applied to a redrawn map and put cards on top of each other. Verify: one saved for another grid is ignored.
- [x] R3 Resizing the window on the flow tab squeezed the map. Verify: the row gap is the same before and after.
- [x] R4 A primary key that is also a foreign key was drawn as "no foreign key". Verify: with `fk: true` its line is solid.
- [x] R5 `src` or `tech` given as text passed the build and broke the part's details. Verify: the build reports it.
- [x] R6 `history.sh` of `rederive` printed the history of the current repository when the path was wrong (the human chose to fix it, one line away from upstream). Verify: a wrong path ends with an error and no history.
- [x] R7 The page template still held code nothing used (`cellAt`, `tableCols`, three CSS rules). Verify: no function or rule is left unused, and the page works as before.

Numbers: fixes after review 7 · asked again 1
