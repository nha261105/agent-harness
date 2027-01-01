---
name: brief
description: "Start any change to the code. Use when the human asks in plain words to add, change, or fix something, or gives an issue link, even without typing /brief. Not for questions, discussion, or a plainly small edit that is not high risk."
argument-hint: "one plain sentence, or an issue link"
---

Turn the human's intent into a brief they understand well enough to decide on. Follow these steps in order. Write to the human in their language, in plain words: say what happens to the user of the system first, and give the technical name after. Translate the labels of the layouts too.

1. **Check what is still open.** In a git repository, run `git status --short`, and when `origin` exists, list the human's open pull requests (`gh pr list --author @me --state open`) or merge requests (`glab mr list --author=@me`). When you are still on a branch whose pull or merge request has merged, clean up as the `release` skill says. An open one, or uncommitted changes that are not part of this change, do not stop you: name them in one line, and list the files each open one touches (`gh pr diff <number> --name-only`, or `git diff --name-only origin/main...origin/<branch>` after a fetch) for step 3. When the current branch holds a change that is not pushed yet, stop and ask whether to finish it first, except for a fix for broken production. When the tool is missing or not logged in, say so and go on.
2. **Get the intent.** One plain sentence from the human is enough ("the order button sends two mails, fix it"), or an issue or ticket link they give, which you read. Find where and why in the code yourself, draft the why and the done-when, and mark them `(proposed)`; what you still cannot tell becomes a question in step 5. Never ask the human to rewrite the request or fill in a form. When there is no "what" at all, ask for it and wait; never invent one. When the intent reports a bug, it is a fix and needs a cause (step 3).
3. **Read.** Read the code the intent touches, `openspec/specs/`, earlier plans about the same thing in `plans/`, and the open changes in `openspec/changes/` (not `archive/`), read-only. For a bug, find the root cause: reproduce it or trace it to the line that is wrong, and keep the evidence (`file:line`, input, wrong output). When you cannot find it, say what you checked and ask. When only the human can confirm it (live data, a setting, a screen you cannot see), do not send Stop 1 yet: name the likely cause in one sentence, give one check with what each result means, and wait. Prefer a check in the product's own screens to a command, and when a setting there already solves it, say so before you propose code. Never plan a fix for a guessed cause. When this change needs a file that an open request touches or that has uncommitted changes, make it a question in step 5, as the Git section of `AGENTS.md` says.
4. **Size.** Pick the risk, and separately Small or Large, by the rules in `AGENTS.md` ("Choosing the path"): high risk alone does not make a change Large, and a kebab-case `<name>` not already used in `plans/` or `openspec/changes/`. Check the size again after the answers.
5. **Ask,** in the layout under "Questions" below.
   - Ask only what changes the plan and what the code, the specs, and earlier plans do not answer. When nothing is open, ask nothing.
   - When you will build only part of what was asked (the API without the screen), say so in one line above the first question.
   - Small: one round of at most three questions. Large or high risk: rounds of at most three, each built on the last answers, until no open question would change the plan.
   - A Small high-risk change has no Stop 2, so ask here about every choice that is hard to undo.
   - Bug or Large: start the first round with a guess, before you reveal your finding: "What do you think causes it?" for a bug, "How do you expect it to work?" for a Large change. Say that "skip" is fine, and word the other questions so they do not give the answer away.
   - Everything you decided without asking, and what you will assume for every "I don't know", goes under Assumptions at Stop 1.
6. **Stop 1.** Send one message of at most 45 lines, in the layout under "Stop 1" below. Then wait. Edit no file before the human says ok.
7. **After ok.**
   - In a git repository, cut the branch first, as the Git section of `AGENTS.md` says: `git switch main`, `git pull --ff-only` (when `origin` exists), then `git switch -c <feat|fix|chore>/<name>` (`fix` for a bug). Use the branch the environment assigns instead, when it assigns one.
   - Small: write `plans/<name>.md` with `## Brief` (what, why, out of scope, done when, assumptions, the decisions (each question answered before Stop 1, with the option picked and its reason, so the reason can be found later), and the cause for a bug), `## Flow` (Before and After from Stop 1, as the human approved them), `## Rollback` (high risk only: the way back from Stop 1), `## Tasks` (the tasks as `- [ ]` checkboxes), and an empty `## Review fixes`, then continue with Build as `AGENTS.md` describes.
   - Large: run `/opsx:propose <name>` with the brief, the assumptions, the cause for a bug, and the planned flow as input, then show the plan with the `present-plan` skill and wait for the human to approve it (Stop 2).

## Questions

The human must understand the situation before they can choose, so each question carries its own context. Separate the questions with `---` and an empty line on both sides:

```
---

### ❓ 1. What about old orders that already got two mails?

The fix only covers new orders.

- **A. Leave them** (recommended): customers get no extra mail
- **B. Send an apology**: customers get a third mail

---

### ❓ 2. What if the mail service is down?

The order is saved, but the customer has no mail yet.

- **A. Retry for one hour** (recommended): the mail may arrive late
- **B. Alert the staff**: more certain, but it takes someone's time

---

Answer `1A 2A`, or `ok` to take every recommendation. Type `2?` when question 2 is unclear.
```

- One question is one decision. The heading asks about the outcome, not the technique: "What about old orders that got two mails?", not "Do we need a backfill?".
- One line of context, then two or three options. Each option says what it leads to, good or bad, and says so when it departs from what the project's documents decided.
- When the question asks for a fact and not a choice (who is affected, what the screen showed), recommend nothing. Make the last option "Not sure": it is what `ok` picks, and it says what you will do then.
- When a choice is hard to undo later, add a line `⚠️ Hard to change later: <why>`.
- For `<number>?`, explain that question again in simpler words with an example, then ask it again.
- The guess question has no options: describe only what the user sees, never the cause, and end with "One sentence is enough, or type `skip`." The closing line is then "Answer `1: <your guess> 2A 3A`, or `ok` to skip the guess and take every recommendation. Type `2?` when question 2 is unclear."
- When a question matters only for one answer to another, say so in its context line: "Skip this one if you choose B in question 2."
- Keep it matter-of-fact: no invented people, no stories. Name people by their role ("the user"), not by a name from the documents.

## Stop 1

````
## <name> · <Small or Large> · <low or high> risk (<why, in a few words>)

<One sentence: what changes for whom, and why.>

**Cause:** <bugs only: what goes wrong, with `file:line`>
**Your guess:** <when they gave one: what was right, what differs>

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
- Assumption: <what you decided without asking>
- Follows: <the existing code whose pattern you will copy, `file:line`>
- Risk: <what can still go wrong>
- Out of scope: <what you will not do>

**Done when:** <what the human can observe>

**↩️ If it goes wrong** (Small and high risk only)
- <how to stop the damage, and what can be restored and how>
- **Cannot be undone:** <what stays lost, or "nothing">

**Tasks** (Small only)
1. <task, one line>. Verify: <command or observable check>

**Checked:** <what you ran and what it showed>. **Not checked:** <what you did not run or look at>

Say ok and I will build it.
````

The flow, which Stop 3 compares with the built code by step number:

- Write one numbered step per line as "who does what", at most seven per side. Name people by role ("the customer"), and use a concrete value where it helps ("an order of 500,000 đ"). Write what happens, not what was decided against.
- When three or more first steps do not change, write them in AFTER as one line that keeps the numbers: `1-3. As before`.
- A job done once (a backup, a script) is not a step. Put it in a line above the flow: "Once, before this works: ...".
- Mark what differs in AFTER with `[NEW]` or `[CHANGED]`. For a feature with nothing before it, BEFORE is one line: what the user does today.
- Write failures as "If ..., ..." under their step. AFTER shows at least one, with what is left half done.
- End each side with RESULT: what the user sees.
- Keep technical words, file names, and metaphors out of the steps. Technical terms go in the `Technical names` line, by step number.
- Before you send it, check that someone who does not read code could retell it. When they could not, rewrite it.
- When nothing changes for a user or for the data (documentation, wording, a refactor, one config value), write `Flow: none (<reason>)` instead.
- When a Large change spans several systems and the text gets hard to follow, offer an HTML page of the flow as well.

The rest:

- Under "Please check", at most six lines of one sentence each, the ones the human is most likely to disagree with first. Keep the rest for the plan.
- Leave out a line that has nothing to say, except Assumption: write "none" there.
- "If it goes wrong" names only a way back that the tasks really provide: when it needs a backup or a switch, a task creates it. Say plainly when reverting the code would not bring the data back.
- A task that adds a test names its seam: the public interface the test goes through (the `tdd` skill). For a bug, task 1 adds a test that reproduces it and fails before the fix (the `tdd` skill), and a later task makes it pass. When a Small change alters behavior that `openspec/specs/` describes, one task updates that spec.
- Small has no Stop 2. For Large, leave out the tasks and end with: "Say ok and I will plan it."
