---
name: release
description: Take a finished change to production by the project's git rules - push, open the pull or merge request, watch the pipeline, clean up, check production, roll back. Use when the human says done at Stop 3, when they say a request is merged or a stage is promoted, when a waiting request needs a fix, or when production is broken after a deploy.
argument-hint: "<change-name>, merged, or promoted"
---

Take the change from "done" to production. Start at the step that fits: "done" is step 1, "merged" step 4, "promoted" step 5. The Git section of `AGENTS.md` holds the limits that always apply. When that file has a `Deploy:` line, read `main` below as its `<branch>`, and read "Stage before production" first.

1. **Push.** For a Large change, the archive is committed first. When `origin/main` has moved, merge it into your branch and check the change again. Then push; the human approves the prompt. Without a remote, stop here and report.
2. **Open the request:** a merge request (GitLab) or pull request (GitHub) into `main`.
   - Not high risk: turn auto-merge on, so it merges and deploys once the pipeline passes.
   - High risk, also when the risk only showed while building: no auto-merge.
   - The project has no pipeline: no auto-merge, and wait for the human to merge.
3. **Watch the pipeline** (`gh pr checks --watch` or `glab ci status --live`) and report the result. When it fails, fix it on the same branch. For a high-risk change, once it is green, tell the human in a few lines and wait until they say it is merged:
   - the link, and what will change on production;
   - how to go back if it goes wrong, from the plan's rollback; say so plainly when a revert would not bring the data back;
   - what stored data to back up before merging, or that there is none.
4. **Clean up after the merge.** Run `git switch main` and `git pull --ff-only`, and delete the local branch with `git branch -D` (a squash merge leaves it looking unmerged). When you are already on another change, delete only the merged local branch.
5. **Check production.** When the merge deploys, wait for the deploy on `main` to finish and check production before you report the change done: request the address, or open the page in Orca's or the app's own browser, and look for what the change should show.
   - Take the address from a `Production:` line in `AGENTS.md`, else from the deploy config, else ask the human.
   - Only look: never submit, save, or delete anything on production.
   - When the page needs a login, do not log in: give the human one or two steps to check it, or use Claude in Chrome when they allow it for this one check.
   - Report what you checked, what you saw, and what is left for the human to check. When something is broken, tell them at once and propose the rollback below.

## Stage before production

`Deploy: <branch> → <stage and its address> → production (<how the human promotes>)` means a merge into `<branch>` deploys to the stage only.

- In step 5, check the stage as you would production. Then report what you saw and how to promote, and call the change "on <stage>, waiting for promotion", not done.
- Never promote it yourself: no release request merged, no promote job run. When the human says it is promoted, check production.
- The high-risk rule holds for the merge into `<branch>` too, because a stage can share its database with production: say so when it does.
- For a fix that production cannot wait for, ask the human which branch to cut it from, unless the project's docs say.

## While a request waits

When a waiting request needs a fix, commit what you have, fix it on its own branch, push, and come back.

## Roll back

Undo a bad deploy with `git revert` of its merge commit (`-m 1`, unless it was a squash merge) on a `fix/` branch, through a merge request or pull request like any change.
