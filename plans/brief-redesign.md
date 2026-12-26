# brief-redesign

## Brief

What: Rework the Brief step: decide risk before size, ask questions the human can understand and answer quickly, and show the flow before and after in plain words.
Why: Almost every change became Large (149 archived Large changes against 58 Small plans in five projects), the cap of three questions hid the agent's own guesses, and the box-and-arrow flow did not show what changes.
Out of scope: Plan, Build, Review, and Done steps; the guard; rolling the harness out to other projects; the flow rule for `design.md` in `openspec/config.yaml`.
Done when: `AGENTS.md`, the `brief` skill, and `README.md` describe the same sizes, questions, and Stop 1 layout, and `explain-back` compares by the same step numbers.
Assumptions: adding an optional field or a new endpoint does not count as high risk.

## Flow

Flow: none (instructions only)

## Tasks

- [x] 1. Define high risk, and size by risk and session instead of module count, in `AGENTS.md`. Verify: Grep finds `High risk` and no `one module` in `AGENTS.md`.
- [x] 2. Rewrite `.claude/skills/brief/SKILL.md`: size before questions, question rounds and layout, the human's guess, Stop 1 layout with Before and After, assumptions, and the pattern to follow. Verify: Read shows seven steps in order, and no step contradicts `AGENTS.md`.
- [x] 3. Make `explain-back` write the built flow in the same form with the same step numbers. Verify: Grep finds no `boxes and arrows` in `.claude/skills/`.
- [x] 4. Update `README.md` to match tasks 1 to 3. Verify: Grep finds no `three questions` rule for Large, no `One module`, and no `drawn like the planned one` in `README.md`.
- [x] 5. Dry-run the new brief on a real past change, read-only. Verify: the human reads the result and finds the questions and the flow clear. Result: the questions were approved on 2026-12-24; the flow was approved from the sample in the skill, not from the dry run, which ended after the questions.
- [x] 6. Add the two layouts the dry run lacked to the `brief` skill: the guess question, and a question that depends on another. Verify: Grep finds `your guess> 2A 3A` and `Skip this one if` in the skill.

## Review fixes

From running the skill with fresh agents, two runs each on three past requests (a bug, a small feature, a permission change), 2026-12-24. The layout held in the first two; the permission runs sent Stop 1 before the cause was confirmed.

- [x] R1 `brief` skill: one check for the human and a wait when only they can confirm a bug's cause; read earlier plans before asking; a "Not sure" option for questions about facts; name roles, not people; translate the labels; at most 45 lines with a Checked / Not checked line. Verify: Grep finds `do not send Stop 1 yet`, `Not sure`, and `at most 45 lines`.
- [x] R2 `AGENTS.md` and `README.md`: say that a new table or empty column is not high risk, and that a contract is broken only for callers the change does not update. Verify: Grep finds `a new table or an empty column is not` in both.
- [ ] R3 Run the permission request again with the changed skill. Verify: no Stop 1 before the cause is confirmed.
