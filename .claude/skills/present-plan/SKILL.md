---
name: present-plan
description: After /opsx:propose has written the plan of a Large change, show it to the human in plain words so they can decide on it (Stop 2 of the workflow in AGENTS.md).
argument-hint: "<change-name>"
---

Help the human see what they are about to approve. Follow these steps in order. Write to the human in their language, in plain words: say what happens to the user of the system first. Translate the labels of the layout too.

1. **Read the plan.** Read every file in `openspec/changes/<name>/` and the flow the human approved at Stop 1. Check that `design.md` holds `## Flow` and `## Rollback` as `openspec/config.yaml` asks, and add what is missing. When the change has no `design.md`, use `proposal.md` for both.
2. **Stop 2.** Send one message in the layout under "Stop 2" below, at most 45 lines without counting empty ones, instead of the closing summary of `/opsx:propose`. Then wait. Edit no code before the human approves.
3. **Answer.**
   - `ok`: take the recommended option of every open question, and the worker shown.
   - `1B`: take that option, and the recommended one of every question they did not name. Answering the questions approves the plan, like `ok`.
   - A model and effort after either (`ok opus high`): build with that worker.
   - `<number>?`: explain that question again in simpler words with an example, then ask it again.
   - `details` (or the same word in the human's language): send what "Details" below lists.
   - Any other question: answer it, then repeat the closing line. When an explanation did not land, re-pitch it with the `wait-what` skill before going on.
   - A change to the plan: edit the plan, then send Stop 2 again, only for what changed.
4. **After the approval.** Write each chosen option with its reason into `design.md`, and make the specs, the flow, the rollback, and the tasks agree with it. When that changes the flow in a way the option did not say, send Stop 2 again for that part. Then write the worker line as the `orca-delegate` skill says, and go on to Build.

## Stop 2

````
## 📋 <name> · Plan · Large, <low or high> risk (<why, in a few words>)

<One or two sentences: what changes for whom, and the approach.>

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

**Planned flow**

- Write it by the flow rules of the `brief` skill, with an empty line between steps. Show only the AFTER side: the human has seen BEFORE at Stop 1.
- Keep the step numbers of Stop 1, and give an added step its own number after the step it follows (`3a`).
- Put each difference from Stop 1 right under its step, on a line that starts with `⚠ New since the brief:`. For a step that was dropped, keep its number and say so there.
- When the flow is `none`, write `Flow: none (<reason>)` instead.

**Questions**

- Ask only about a decision that is hard to undo later or had a real alternative, and that the human has not already made in the brief. Ask at most three, the most important first; the other decisions go under Details.
- Use the form of the `brief` skill's questions: the heading asks about the outcome, each option says what it gives and what it costs, and one is recommended. Add `⚠️ Hard to change later: <why>` when it is.
- When there are none, leave this part out.

**If it goes wrong**

- Always there when the change touches stored data: how to stop the damage, what can be restored and how, and what **cannot be undone**. When everything can be restored, say so.
- For any other change, one line is enough: what reverting the merge brings back, and what it does not.
- Name only a way back that the plan really provides. When it needs a backup or a switch, a task creates it.

**What will be built**

- The number of tasks, and the parts of the product they touch, by the names the human knows. No file names.
- The worker is the one the `orca-delegate` skill says to offer.

**Closing line**

- Name only what this message holds: without a question, leave out `1B` and `1?`.

## Details

Send this only when the human asks for it:

- the tasks from `tasks.md`, numbered, one line each with its check;
- the other decisions, one line each with its reason;
- the technical names, by step number, and the path of the plan folder.

End by repeating the closing line.
