---
name: explain-back
description: After Build and review, explain the change to the human in plain terms so they understand its flow before they decide what is left (Stop 3 of the workflow in AGENTS.md).
argument-hint: "<change-name> or plans/<name>.md"
---

Help the human understand what was built, then let them decide what is left. Follow these steps in order. Write to the human in their language, in plain words: say what happens to the user of the system first. Translate the labels of the layout too.

1. **Resolve the plan.** The argument names `openspec/changes/<name>/` or `plans/<name>.md`. When it is missing or ambiguous, list the candidates and ask.
2. **Read the change.** Read the plan, its planned flow (`## Flow` in `plans/<name>.md` or `design.md`), and the diff of the change: `git diff` against the branch base plus the new files the tasks name. Without git, read the files the tasks name. Gather the review findings kept for the human and the notes from trying the change.
3. **Stop 3.** Send one message in the layout under "Stop 3" below, at most 45 lines without counting empty ones. Then wait.
4. **Answer.**
   - The quiz: say what really happens in at most two sentences, with the `file:line` to read. Do not grade the human.
   - `<number>?`: explain that question again in simpler words with an example, then ask it again.
   - `details` (or the same word in the human's language): send what "Details" below lists.
   - Any other question: answer it, then repeat the closing line. When an explanation did not land, re-pitch it with the `wait-what` skill before going on.
   - `done`: skip the quiz if it is unanswered, and take the recommended option of every open question.
5. **Go on.** When a chosen option changes the code, write it under `## Review fixes` in the plan and go back to Build, as `AGENTS.md` describes, even when the human said `done`. Then send Stop 3 again, only for what changed. When nothing is left to change and the human said `done`, go on as step 5 of the workflow in `AGENTS.md` says. When every question is answered but they have not said `done`, ask for it and wait: an answer alone never pushes. Edit no other file in this skill.

## Stop 3

````
## ✅ <name> · built

<One or two sentences: what the system does now, and what the user notices.>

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

**Flow**

- NOW is what the diff does, not what the plan says. Write it by the flow rules of the `brief` skill, with the step numbers of AFTER in the planned flow, and leave an empty line between steps.
- BEFORE is the one the human approved at Stop 1. When the plan does not hold it, write it from the code at the branch base.
- Give an unplanned step its own number after the step it follows (`3a`).
- Put each difference from the plan right under its step, on a line that starts with `⚠ Differs from the plan:`. For a planned step that was not built, keep its number and say so there. When the plan has no planned flow, say so in one line above the flow and leave these lines out.
- When the flow is `none`, leave out the flow and the quiz.

**Tried**

- One line per thing you did in Review, with what you saw, then one line for the automated tests.
- **Not tried** says what you did not run and why; when the human can try it, give the steps.

**Quiz**

- Ask one question, about the riskiest thing that can go wrong in the built flow: a failure halfway, the same thing twice, unusual input. Describe a situation and ask what happens, never for a term or a file name.
- Two or three options, each one plausible. The message must not give the answer away, and the quiz has no recommendation.

**Decisions**

- One question for each `⚠` line and each review finding kept for the human, in the form of the `brief` skill's questions: the heading asks about the outcome, each option says what it leads to, and one is recommended. Mark the option that matches the code `as built`, and every option that needs work `changes the code`.
- At most three questions, the most important first. When there are more, make the last one a numbered list of the smaller findings, answered together: fix them, or leave them.
- When there are none, leave this part out.

**Closing line**

- Name only what this message holds: without a quiz, the numbers start at the first decision; without either, it is "Type `done` to push, or ask me anything."
- When a recommended option changes the code, say instead of "and push": "I will fix that first and show you the result before I push."

## Details

Send this only when the human asks for it:

- a table with one row per step: the step, its `file:line`, and one mark: `✓` matches the plan, `⚠` differs, `+` added without being planned, `−` planned but missing;
- at most five key decisions made while building, one line each with its reason;
- the technical names, by step number.

End by repeating the closing line.
