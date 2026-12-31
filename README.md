# Human-Gated Agent Harness

A setup for building software with Claude Code where **you decide and the agent does the work in between**. You say what to build, approve the plan, and confirm you understand the result. The agent reads the code, plans, builds, tests, reviews, explains, and ships through a pull request.

This repository is the template. You copy it into a real project and then work there.

- **Rules:** `AGENTS.md` is the only rulebook the agent follows. This README explains how the pieces fit, how to install them, and where to change them.
- **Tools:** Claude Code, [OpenSpec](https://github.com/Fission-AI/OpenSpec) for planning larger changes, and Orca for handing a Large build to a worker agent.

---

## At a glance

```
  YOU                         AGENT                                   YOU
  ───                         ─────                                   ───
  one sentence      ──►  reads code, asks what is unclear,
                         proposes size + flow before/after     ──►  ■ Stop 1  "ok"
                         (Large only: writes an OpenSpec plan) ──►  ■ Stop 2  answers + "ok"
                         builds, runs tests, reviews itself,
                         tries the change for real,
                         explains what it built                ──►  ■ Stop 3  answers + "done"
                         archives, pushes, opens the PR,
                         watches the pipeline;
                         the PR merges by itself
                         (high risk: it waits for you)         ──►  you merge
                         cleans up, checks production
```

You type only at the stops: answers, questions, "ok", and "done". A high-risk change also waits for you to merge it. Between the stops the agent runs every step by itself.

---

## Quick start

### 1. Machine (once)

| Need | Why |
| --- | --- |
| Linux or macOS with `bash` and `jq` | The guard hook runs on every shell command and needs both |
| Node.js 20.19+ and `npm install -g @fission-ai/openspec@latest` | The `/opsx:*` commands call the `openspec` CLI |
| `gh` (GitHub) or `glab` (GitLab), logged in | Checking open PRs, opening PRs, watching pipelines |
| Orca app with Orchestration on (Settings → Experimental) | Large changes are built by a worker started through Orca |

### 2. Install into a project

1. Copy `.claude/` (without `settings.local.json`), `AGENTS.md`, and `HARNESS-SETUP.md` into the project.
2. Open Claude Code there and say: *"Read `HARNESS-SETUP.md` and follow it."* The agent then:
   - initializes OpenSpec;
   - removes the extra files OpenSpec generates;
   - hides unused skills;
   - asks you what the project is, which command checks it (tests, lint), and which rules the code does not show;
   - reports on your CI;
   - deletes `HARNESS-SETUP.md` when it is done.
3. Restart Claude Code and run the checks below.

To update a project that already has the harness, see [Updating a project](#updating-a-project).

### 3. Check it works

- `/memory` lists `AGENTS.md`. Never run `/init`: it creates a `CLAUDE.md`, and Claude Code then stops reading `AGENTS.md`.
- `/skills` shows `opsx:update` as user-only, and `opsx:propose`, `opsx:apply`, `opsx:archive` as available to Claude.
- `bash .claude/hooks/guard.test.sh` prints no `FAIL`. Ask Claude to run `cat .env`: the hook blocks it. Ask for `git push --dry-run`, then for `rm -rf` of a folder you made for the test: an approval prompt appears each time.
- In auto mode (`Shift+Tab`), ask for a tiny change in one plain sentence. The agent starts the brief by itself, and you should only need to answer at Stop 1 and Stop 3.
- On GitHub or GitLab, protect `main`: changes only through PR/MR, required pipeline, auto-merge allowed. This is the only guard nothing can bypass.

---

## The workflow, step by step

### Choosing the size

| Size | When | Who builds | Plan lives in | Stops |
| --- | --- | --- | --- | --- |
| **Trivial** | A typo, a rename, one line, and not high risk | Agent, directly | Nowhere | None |
| **Small** | It fits in one session, however many modules it touches | The agent in your session | `plans/<name>.md` | 1 and 3 |
| **Large** | Too big for one session | A worker through `orca-delegate` | `openspec/changes/<name>/` | 1, 2 and 3 |

**High risk**, even in one line: changing or deleting data already stored (a new table or an empty column is not), auth or permissions (who may see or do what), a breaking change to an API or contract whose callers this change does not update, payments, or security settings. Adding an optional field or a new endpoint is not a breaking change.

Size decides the path, and risk decides the care. High risk does not make a change Large; it adds these to either size:

| | Not high risk | High risk |
| --- | --- | --- |
| Before you approve | The flow and what can go wrong | Also the way back, and what cannot be undone (Stop 1 for Small, Stop 2 for Large) |
| Questions on a Small change | One round of at most three | More rounds, until every choice that is hard to undo is made |
| Review | `/code-review low` on Small, `medium` on Large | `/code-review medium` |
| Merge | By itself when the pipeline is green | You merge |

When a change turns out high risk only while it is being built, the agent stops and shows you the way back before it goes on.

A Small change that alters behavior described in `openspec/specs/` updates that spec in the same change.

### ① Brief: one plain sentence, or an issue link

Say what you want the way you would tell a colleague: "the order button sends two mails, fix it". You do not need to say where, when, or why: the agent looks that up in the code and asks only what it cannot find. Typing `/brief` in front works too, and starts the brief when the agent did not.

The agent:
1. **Checks what is still open.** A PR/MR that waits for its merge, or an unrelated file with uncommitted changes, does not stop it: it names them in one line and goes on. It asks you only when the new change needs one of the same files, or when the current branch holds a change that is not pushed yet. If the previous PR has merged, it cleans up the old branch.
2. **Reads** the code, `openspec/specs/`, and open changes, read-only. For a **bug**, it finds the root cause with evidence (`file:line`, input, wrong output). It never plans a fix for a guessed cause.
3. **Asks** only what changes the plan and what the code does not answer. Small: at most three questions. Large or high risk: rounds of up to three, until nothing open would change the plan. For a bug or a Large change it first asks for your own guess, so you think before you see the answer ("skip" is fine). Every question looks like this:

```
---

### ❓ 1. What about old orders that already got two mails?

The fix only covers new orders.

- **A. Leave them** (recommended): customers get no extra mail
- **B. Send an apology**: customers get a third mail

---

Answer `1A 2A`, or `ok` to take every recommendation. Type `2?` when question 2 is unclear.
```

4. **Sends Stop 1** in your language, in at most 45 lines, in a fixed layout. When only you can confirm the cause of a bug (live data, a setting), it first gives you one check to do and waits:

````
## duplicate-order-mail · Small · low risk (fits in one session)

Each order sends one confirmation mail, because customers complain about getting two.

**Cause:** a slow send is retried without checking whether the mail went out, src/mail.ts:42
**Your guess:** right that it is sent twice; the retry causes it, not the button

```
BEFORE
 1. The customer places an order
 2. The system saves the order
 3. The system sends the confirmation mail
      If sending takes too long: it assumes the mail was not sent, and sends it again
 RESULT: the customer gets two mails

AFTER
 1. The customer places an order
 2. The system saves the order
 3. [NEW] The system checks: was a mail already sent for this order?
      Yes: it stops here
      No:  it goes on to step 4
 4. [CHANGED] The system sends the mail and records "sent"
      If sending fails: nothing is recorded, and it tries again later
 RESULT: the customer gets one mail
```

Technical names: step 3 is an idempotency check

**Please check**
- Assumption: old orders that got two mails are left alone
- Follows: the duplicate check of the invoice export, src/invoice.ts:88
- Risk: a crash between sending and recording can still send a second mail
- Out of scope: the wording of the mail

**Done when:** a slow mail service still leads to one mail per order

**Tasks**
1. Add a test that sends twice after a timeout. Verify: npm test -- mail fails on it
2. Check and record "sent". Verify: npm test -- mail passes

**Checked:** read the code and traced the retry. **Not checked:** the live mail service

Say ok and I will build it.
````

**The flow** is written for someone who does not read code: before and after, one "who does what" per step, what happens when something fails, and what the user sees at the end. Technical terms sit in one line below it. The step numbers stay the same until Stop 3, so you can say "step 3 is wrong". When nothing changes for a user or for the data, it says `Flow: none (<reason>)`.

**Please check** holds what is easy to miss: what the agent decided without asking, which existing code it will imitate, and what can still go wrong.

**■ Stop 1.** You check the flow, the points under "Please check", and the size (for Small, also the tasks, and the way back when it is high risk), then say "ok". After that, the agent cuts the branch `feat|fix|chore/<name>` from an up-to-date `main`.

### ② Plan (Large only): `/opsx:propose <name>`

The agent writes `openspec/changes/<name>/`:
- `proposal.md`: the problem, the intent, what is out of scope, and "Done when";
- `specs/`: requirements, each with WHEN/THEN scenarios;
- `design.md`: hard-to-reverse decisions, the flow before and after, and the rollback;
- `tasks.md`: small tasks, each with a check.

The rules for these files live in `openspec/config.yaml`.

**■ Stop 2.** `present-plan` shows the plan in the same form as the brief:

````
## 📋 delete-account · Plan · Large, high risk (deletes data)

Customers can delete their own account. It is locked for 30 days before it is really deleted, so they can still change their mind.

### 🔀 Planned flow

```
 1. The customer clicks "Delete account" and types the password again

 2. The system checks: does the customer have an order on its way?
      Yes: it says the account cannot be deleted yet, and stops here
      No:  it goes on to step 3

 3. The system locks the account and sends a mail
      ⚠ New since the brief: the mail has a link to get the account back

 4. After 30 days, the system deletes the name, phone number, and address
      If deleting fails halfway: the account stays locked, and it goes on the next day

 RESULT: the system no longer holds the customer's personal data
```

### ❓ 1. What happens to the customer's old orders?

- **A. Keep the orders, delete the name** (recommended): revenue stays right, but nobody can tell whose order it was
- **B. Delete the orders too**: nothing is left, but old revenue reports become wrong

⚠️ Hard to change later: what is deleted cannot be brought back

### ↩️ If it goes wrong

- Turn off the delete button: no more accounts are deleted
- Accounts locked for less than 30 days: can be unlocked
- **Cannot be undone:** accounts older than 30 days are gone

### 🔨 What will be built

6 tasks, touching: the account page, login, mail

**Worker:** Sonnet 5.6, medium

Type `ok` to take the recommendation and start building, `1B` to choose otherwise, or `ok opus high` to change the model. Type `1?` when question 1 is unclear, or `details` to see the tasks.
````

- **The flow** keeps the step numbers you approved at Stop 1. Each `⚠` marks what the plan added or changed since then.
- **The questions** are only the choices that are hard to undo or had a real alternative, three at most. Type `details` for the other decisions and the tasks.
- **If it goes wrong** is always there when the change touches stored data, and says what cannot be undone.
- **The worker** builds the change. The choice is saved in the first line of `tasks.md`, and the agent offers it again for the next Large change in the same session.

Your answers are written into the plan before the build starts. After Stop 2 it is a good moment to `/clear`: the plan holds the state.

### ③ Build

- **Small:** the agent builds it in your session.
- **Large:** `orca-delegate` starts the worker you chose at Stop 2 (default Sonnet 5.6, `medium`), which runs `/opsx:apply`. The agent answers the worker's questions and checks that the worker only touched the files the plan lists. When Orca is not available, the agent says so and, after your ok, uses a Claude Code subagent with the same spec.

Either way:
- only the tasks in the plan are touched;
- a task is ticked only after its `Verify:` passes, then committed as `feat: <task>`, `fix: <task>` or `chore: <task>`;
- the agent stops at once if the plan and the code disagree;
- a bug starts with a test that reproduces it and fails, before the fix;
- after the last task, the agent runs the project's `Verify:` line from `AGENTS.md` and fixes any failure.

### ④ Review

1. `/code-review low`, or `/code-review medium` when the change is Large or high risk, looks for correctness bugs.
2. `/ponytail-review` looks for over-engineering: what can be deleted or replaced by something that already exists.
3. **Tries it for real** against each "Done when" of the brief: opens the screen, calls the endpoint, or runs the job on local or test data, and notes what it saw. Passing tests do not count. When it cannot run the change, or cannot tell that it stays away from production, it does not run it: it says so at Stop 3 and gives you the steps to try.

Confirmed bugs, and anything the try-out shows is wrong, are fixed without asking: they are written under `## Review fixes` in the plan and built, two rounds at most. Design, scope, and deletion findings wait for you at Stop 3.

### ⑤ Explain: `/explain-back <name>`

One message, in your language, laid out with the same space as the brief:

````
## ✅ duplicate-order-mail · built

Before it sends a mail, the system checks whether this order already got one. Each order now sends one mail.

### 🔀 Flow

```
BEFORE

 1. The customer places an order

 2. The system saves the order

 3. The system sends the confirmation mail
      If sending takes too long: it assumes the mail was not sent, and sends it again

 RESULT: the customer gets two mails


NOW

 1. The customer places an order

 2. The system saves the order

 3. [NEW] The system checks: was a mail already sent for this order?
      Yes: it stops here
      No:  it goes on to step 4

 4. [CHANGED] The system sends the mail, then records "sent"
      If sending fails: nothing is recorded, and it tries again later, at most 5 times
      ⚠ Differs from the plan: the plan does not say how many times to retry

 RESULT: the customer gets one mail
```

### 🧪 Tried

- Placed an order while the mail service was slow: only 1 mail ✓
- Automated tests: 42 passed ✓
- **Not tried:** the real mail service

### 💡 1. Quiz: the mail is sent, then the machine crashes before it records "sent". What happens?

- **A.** The customer still gets one mail
- **B.** The customer may get two mails

### ❓ 2. How many times should it retry when sending fails?

- **A. 5 times** (recommended, as built): when the failure lasts long, the customer gets no mail
- **B. Forever** (changes the code): more certain, but mails pile up while the mail service is down

Answer `1B 2A`, or `done` to skip question 1, take the recommendations, and push. Type `2?` when question 2 is unclear, or `details` to see which file holds each step.
````

**The flow** shows what the built code does, with the step numbers you approved at Stop 1. Each `⚠` marks a difference from the plan, right under its step, and comes back as a question.

**■ Stop 3.**
- **Quiz:** one situation about the riskiest part, to check that the flow is clear to you. The agent then says what really happens, with the `file:line` to read. It is optional: `done` skips it.
- **Decide:** each review finding kept for you, and each difference from the plan, is a question with a recommendation. An option marked "changes the code" goes back to Build, and you see the result at Stop 3 again before anything is pushed, even when you said `done`.
- **Details:** type `details` for the table of steps with their `file:line` and a mark (`✓` as planned, `⚠` differs, `+` added, `−` missing), the key decisions, and the technical names.
- **Re-explain:** if something does not land, say so or type `/wait-what`, and the agent re-explains it more simply.

### ⑥ Release

When you say "done", the agent first writes one line at the end of the plan, then follows the `release` skill:

```
Numbers: fixes after review 2 · asked again 1
```

See [Is the harness helping?](#is-the-harness-helping) for what to do with it.

1. A Large change is archived (`/opsx:archive <name>`, "Sync now"), which merges its specs into `openspec/specs/`, and the archive is committed.
2. The agent pushes the branch (you approve the push) and opens a PR/MR with auto-merge, or without it when the change is high risk.
3. It watches the pipeline and reports. If the pipeline fails, it fixes it on the same branch.
   - **High risk: you merge.** When the pipeline is green, the agent stops and tells you what will change on production, how to go back, and what data to back up first. You press merge when it suits you, then tell the agent.
4. After the merge, it switches to `main`, pulls, and deletes the local branch.
5. When the merge deploys, it waits for the deploy and checks production before it says the change is done:

| How it checks | When |
| --- | --- |
| Requests the address with one command | An API, or to see that the page is up |
| Opens the page in Orca's or the app's own browser | The screen matters and needs no login |
| Gives you one or two steps, or uses Claude in Chrome if you allow it for that check | The page needs your login |

It only looks, and never changes anything on production. When something is broken, it tells you at once and proposes a rollback. To save it from searching for the address, add a line `Production: <address>` to `AGENTS.md`.

Then `/clear` before the next change.

---

## What you type

| You type | When | What happens |
| --- | --- | --- |
| one plain sentence, or an issue link (`/brief` in front is optional) | Starting any non-trivial change or bug | Brief, questions, Stop 1 |
| `1A 2B`, or `ok` for every recommendation | When the brief asks questions | The agent goes on to Stop 1; `2?` explains question 2 again |
| your guess, or `skip` | Before a bug's cause or a Large flow is shown | Stop 1 says what was right and what differs |
| `ok` | At Stop 1 and Stop 2 | The agent continues to the next step |
| `ok <model> <effort>`, for example `ok opus high` | At Stop 2 | Approves the plan and builds it with that model |
| `1B`, or any question | At Stop 2 | Picks that option, writes it into the plan, and starts the build; a question is answered first |
| `1B 2A`, or any question | At Stop 3 | Answers the quiz and your questions; an option that changes the code is built, then shown to you again |
| `details` | At Stop 2 and Stop 3 | Shows the tasks (Stop 2) or the file and line of each step (Stop 3), and the other decisions |
| `/wait-what` | Any time an answer is unclear | The agent re-explains its last message more simply |
| `done` | At Stop 3 | Skips the quiz and takes the recommendations; then archive, push, PR with auto-merge (high risk: you merge), cleanup, a look at production |
| `merged` | After you merge a high-risk PR/MR | The agent cleans up and checks production |
| `promoted` | After you promote a stage to production (projects with a `Deploy:` line) | The agent checks production |
| `/clear` | After done, or after Stop 2 on Large | Fresh context; the plan files hold the state |
| `/handoff` | The session is long but the change is not done | Writes a handoff note; paste its last line into a new session |
| `/system-map`, optionally with a part or a question | You are new to a repository, coming back to it, or want to know how or why something works | Opens a page with the parts, the flows, and the decisions with their sources; it is written to `/tmp`, never into the repository |
| `/rederive` | You want to make sure you understand the design | Asks questions until you work out each decision yourself; progress goes to `.rederive/log.md`, which git ignores |

---

## Git and deploy

```
main ──●──────────●──────────●────  production: every merge deploys
       ↑ PR/MR    ↑ PR/MR    ↑ PR/MR   auto-merge once the verify jobs pass, then the deploy job runs
                                       high risk: waits for you to merge
     feat/a     fix/b      feat/c      each cut from main; the next may start
                                       while the previous one waits for its merge
```

- `main` is the only long-lived branch, and it is production, unless the project has a `Deploy:` line (below). Nobody pushes to it or merges into it locally.
- Each change gets one branch: `feat/<name>`, `fix/<name>`, or `chore/<name>`.
- One commit per verified task, with files staged by name, so your own unfinished files never end up in a commit.
- **Two changes open at once:** the agent asks first when both need the same file, and brings the newest `main` into the branch before it pushes. Every push still asks you.
- **High risk waits for you:** a change to stored data, permissions, payments, security settings, or an API whose callers would break never merges by itself. A green pipeline only says the tests passed, and a revert brings back the code, not the data.
- **Rollback:** revert the bad merge on a `fix/` branch and ship it like any change. Use `git revert -m 1 <merge commit>`, or drop `-m 1` for a squash merge.

The commands the agent runs for one change:

```bash
git switch main && git pull --ff-only && git switch -c feat/<name>
# ... one commit per verified task ...
git push -u origin feat/<name>                        # after "done"; you approve the push
gh pr create --base main --fill && gh pr merge --auto --squash                            # GitHub
glab mr create --target-branch main --fill --yes && glab mr merge --auto-merge --squash  # GitLab
                                                      # high risk: only the create half; you merge
gh pr checks --watch     # or: glab ci status --live
git switch main && git pull --ff-only && git branch -D feat/<name>   # after the merge
```

**A stage before production.** When a merge does not go straight to production, say so in one line in the project's `AGENTS.md`:

```
Deploy: <branch> → <stage and its address> → production (<how you promote>)

Deploy: main → staging https://staging.example.com → production (I run the deploy job)
Deploy: canary → canary https://canary.example.com → production (I merge the release PR canary → main)
```

The first name is the branch every change is cut from and merged into. The agent then works like this:

```
PR/MR into <branch> ──► stage ──► agent checks the stage, tells you how to promote
                                        │
                                  you promote, then say "promoted"
                                        │
                                  production ──► agent checks production
```

It never promotes by itself, and until you do, it reports the change as waiting for promotion, not as done. High-risk changes still wait for you to merge them, because a stage can share its database with production. Without the line, a merge into `main` is production.

Without a pipeline, the agent opens the PR/MR without auto-merge and waits for you to merge it; without a remote, it commits and reports. Step 5 of `HARNESS-SETUP.md` checks that your CI has verify jobs and a deploy on `main`. The final step lists the GitHub and GitLab settings to turn on.

---

## Guardrails

| Layer | What it stops | Can be bypassed by |
| --- | --- | --- |
| **Deny rules** in `.claude/settings.json` | Claude's file tools reading or editing `.env` files (`.env.example` and `.env.sample` stay open), reading keys and credentials, and editing `CLAUDE.md`, `CLAUDE.local.md`, `.claude/settings.json` and `.claude/hooks/` | A script that opens the files itself |
| **Ask rule** in `.claude/settings.json` | Every `git push` waits for your approval | A push written in another form (the hook catches the common ones) |
| **Hook** `.claude/hooks/guard.sh` (bash + jq, runs before every shell command) | Commands that name a `.env` path (any variant except `.env.example`, `.env.sample`, `.env.template`), and `git <options> push` (for example `git -C dir push`), which would slip past the ask rule. Deletes that cannot be undone wait for your approval (list below). If the hook fails, it blocks | A script or alias that hides the path, the push, or the delete |
| **Protected `main`** on GitHub/GitLab with a required pipeline | Any direct push to `main`, and any merge whose checks fail | Only a repository admin |

Only the last layer is a hard limit. Without an OS sandbox a script can still read `.env`, so keep real secrets out of the working tree.

**Deletes that ask you first**, in auto mode and with bypass permissions too:

| Command | What would be lost |
| --- | --- |
| `rm -r` of a folder | The folder, for good |
| `git reset --hard`, `git clean -f`, `git checkout -- <file>`, `git restore <file>` | Changes that are not committed |
| `git stash drop`, `git stash clear` | Code put aside |
| `docker volume rm` or `prune`, `docker compose down -v` | Data in docker volumes |
| `DROP`, `TRUNCATE`, `DELETE FROM`, and database reset commands (`dropdb`, `alembic downgrade`, `prisma migrate reset`, ...) | Data in a database, test databases included |

These do not ask: `rm -r` inside `/tmp` or of output that a build or test makes again (`dist`, `node_modules`, `test-results`, ...), and `git branch -D`, which the harness runs after a merge. The guard reads only the command itself: it does not see a delete inside a script, or `git checkout <file>` without `--`. A worker that hits a prompt waits until you answer.

Use auto mode day to day. Use bypass permissions only for a long build you leave unattended.

The agent cannot edit `.claude/settings.json` or `.claude/hooks/` with its file tools, so you change the guardrails yourself. A shell command could still rewrite them, so review every diff to them before you commit it.

`AGENTS.md` also tells the agent: when a guardrail blocks something, report it and never work around it.

---

## What is in the repository

```
AGENTS.md                  the rulebook: sizes, workflow and stops, guardrails, git, reporting
sync.sh                    updates the harness files of a project (stays in this repository)
sync.test.sh               tests for it: bash sync.test.sh
.github/workflows/test.yml runs both tests on every PR and on main (stays in this repository)
HARNESS-SETUP.md           installer the agent follows once in a new project, then deletes
plans/<name>.md            a Small change: Brief, Flow, Rollback (high risk), Tasks (each with Verify:), Review fixes
openspec/
  config.yaml              project context and rules for Large-change documents
  specs/                   what the system does today (filled by archiving Large changes)
  changes/<name>/          a Large change: proposal, specs, design, tasks
  changes/archive/         finished Large changes
.claude/
  HARNESS_VERSION          the version a project has
  settings.json            deny and ask rules, and the hook
  hooks/guard.sh           the shell-command guard
  hooks/guard.test.sh      tests for the guard: bash .claude/hooks/guard.test.sh
  skills/                  the workflow steps (table below)
  commands/opsx/           propose, apply, archive, update (generated by OpenSpec; do not edit)
```

| Skill | Step | Started by |
| --- | --- | --- |
| `brief` | ① Brief and Stop 1 | The agent when you ask for a change, or you (`/brief`) |
| `present-plan` | ② Plan and Stop 2, Large | The agent |
| `orca-delegate` | ③ Build, Large | The agent |
| `tdd` | ③ Build: how to write tests worth keeping | The agent |
| `ponytail-review` | ④ Review: over-engineering | The agent |
| `explain-back` | ⑤ Explain and Stop 3 | The agent |
| `release` | ⑥ Push, PR/MR, merge, cleanup, production check, rollback | The agent after your `done`, `merged`, or `promoted` |
| `wait-what` | Re-explain more simply | You or the agent |
| `handoff` | Move to a new session | You (`/handoff`) |
| `system-map` | Understand the system: how it works, why, where to start reading | You (`/system-map`), or the agent when you ask |
| `rederive` | Understand the system: work its decisions out again yourself | You (`/rederive`) |

`/code-review` is built into Claude Code. So is `/ship`, which does not follow the stops of this workflow: here, use `release`. Never give a harness skill the name of a built-in command, because it would hide that command. `/opsx:*` come from OpenSpec.

---

## Context and token cost

**When to reset.** The agent cannot see how full its context is, so it suggests a reset at fixed points. You run the command, and `/context` shows usage at any time.

| When | Where the state is | Use |
| --- | --- | --- |
| After "done" | The plan and the PR | `/clear` |
| After Stop 2 on Large | `openspec/changes/<name>/` | `/clear`, then: "Build `<name>`; Stop 2 is approved." |
| Mid-Build, mid-Review, or Stop 3 half decided, when the session is long | Partly only in the conversation | `/handoff`, then paste its last line into the new session |

**What costs context, largest first:**
- **Generated `opsx` commands.** `propose.md` and `archive.md` are about 170 and 265 lines. `openspec update` regenerates them, so trimming them by hand does not last, and the default `core` profile is already the smallest set of workflows.
- **`/code-review` level.** It is pinned to `low` and `medium`; higher levels start many reviewer subagents.
- **The worker on Large.** It reads the change folder from scratch, and the agent spends turns answering it.
- **Skill descriptions.** They load every session. `HARNESS-SETUP.md` step 3 hides unneeded ones via `skillOverrides` in `.claude/settings.local.json`; hide more there or in `~/.claude/settings.json`.
- **The diff, read three times:** by `/code-review`, `/ponytail-review`, and `/explain-back`.

---

## Is the harness helping?

Every finished change ends with two numbers in its plan. Look at them after about ten changes:

```bash
grep -rH '^Numbers:' plans openspec/changes/archive
```

| Number | What it counts | When it stays high, improve |
| --- | --- | --- |
| `fixes after review` | Tasks under `## Review fixes`: what had to change after the agent thought it was done building | The brief and the plan |
| `asked again` | Times you had to ask because something was unclear (`2?`, `/wait-what`) | How the stops are written |

When both stay low, look for rules to remove. The agent counts by itself, so read them as a trend. A `+`, as in `1+`, means it could not see the whole conversation, for example after `/clear`.

---

## Updating a project

Run these from this repository:

```bash
./sync.sh <project>            # shows the version there and what would change; changes nothing
./sync.sh <project> --apply    # changes the files; you review, commit, and push in the project
```

It updates the skills, the hook, `.claude/settings.json`, and five sections of `AGENTS.md`: "Choosing the path", "Workflow", "Guardrails", "Git", and "Reporting". It uses what is committed here, on the branch you are on.

- **Replaced:** only a file or section that nobody edited in the project. It knows this because the text equals a version in this repository's history.
- **Listed, never changed:** what the project edited, and files the harness no longer has. Merge or delete those by hand. The version is written only when nothing edited is left.
- **Never touched:** the opening lines of `AGENTS.md` (`Verify:`, `Deploy:`, `Production:`), "Gotchas" and the project's own sections, its own skills, `plans/`, and `openspec/`. It tells you when the rules in `openspec/config.yaml` differ. `/opsx:*` comes from OpenSpec, not from here.

So put a project's own rules under "Gotchas" or in a section of their own, not inside the five sections.

---

## Changing the harness

With each change to a file that projects receive, raise `.claude/HARNESS_VERSION`: the last number for wording and fixes, the middle one for a new step or rule, the first one when you must do something by hand in every project.

| To change | Edit |
| --- | --- |
| What counts as Small or Large, the stops, review levels, the git rules that always apply | `AGENTS.md` (loaded every turn, so keep it short) |
| Push, PR/MR, merge, production check, stages, rollback | `.claude/skills/release/SKILL.md` |
| The brief, its questions, the Stop 1 layout, the planned flow | `.claude/skills/brief/SKILL.md` |
| Rules for Large-change documents (proposal, specs, design, tasks) | `openspec/config.yaml`, and the template copy in `HARNESS-SETUP.md` |
| The default worker (agent, model, effort); for one change or session, name it at Stop 2 instead | `.claude/skills/orca-delegate/SKILL.md` |
| The Stop 2 message | `.claude/skills/present-plan/SKILL.md` |
| The Stop 3 explanation | `.claude/skills/explain-back/SKILL.md` |
| Guardrails | `.claude/settings.json`, `.claude/hooks/guard.sh` (edit them yourself: the agent is denied). After a hook change, add a case to `.claude/hooks/guard.test.sh` and run it |

To add a step, add a line under Workflow in `AGENTS.md` and a skill in `.claude/skills/<name>/SKILL.md`. Never edit `.claude/commands/opsx/*.md`.

**Project-specific rules.** Add one only after Claude repeats the same mistake. Create `.claude/rules/<topic>.md`. Claude Code reads only the `paths` frontmatter, and a rule without `paths` loads every session.

```markdown
---
paths:
  - "src/api/**"
---
Validate every request body and return the shared error shape.
```

Hard limits belong in `.claude/settings.json` or the hook. Mechanical rules (formatting, banned imports) belong in a linter or CI.

**Upgrading a project with an older harness.** Commit first. Then:
1. Replace `.claude/settings.json`, `.claude/hooks/`, and every harness skill, and delete harness skills that no longer exist (such as `grilling`).
2. Keep `openspec/`, `.claude/rules/`, and the project's own skills.
3. Copy in `AGENTS.md` and `HARNESS-SETUP.md`, and tell the agent it is an upgrade. It merges your project text from the old `AGENTS.md` (in git) and cleans `settings.local.json`.

---

## Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| Every shell command is blocked, naming `guard.sh` | `jq` is missing, or the hook failed or timed out (it fails closed) | Install `jq`. Then `bash .claude/hooks/guard.test.sh` should print no `FAIL` |
| Claude ignores `AGENTS.md` | A `CLAUDE.md` exists here or in a parent directory (often from `/init`) | Delete it; `/memory` should list `AGENTS.md` |
| `openspec: command not found` | The CLI is not installed globally | `npm install -g @fission-ai/openspec@latest` |
| Deleted skills or commands come back | `openspec update` regenerated them | Delete them again, or change the profile with `openspec config profile` first (untested) |
| A hidden skill shows up again | Its `skillOverrides` entry is missing, misspelled, or in the wrong file | Check `/skills`; template entries are in `.claude/settings.local.json`, yours in `~/.claude/settings.json` |
| The brief says it cannot check open PRs | `gh` or `glab` is missing or not logged in | Install it and log in; until then the brief skips that check |

---

## Notes

- `HARNESS-SETUP.md` is the single source for the install steps and the `openspec/config.yaml` template. Keep this repository's `openspec/config.yaml` in sync with it.
- In a project, `openspec init` also creates `.agents/` for Antigravity. Leave it in place.
