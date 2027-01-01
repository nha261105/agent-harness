---
name: system-map
description: "Show how this system works and why, on one interactive page: its parts, its flows step by step, the decisions with their trade-offs and sources, and where to start reading. Use when the human asks how the system or a part of it works, why it was built that way, or where to start reading, or when they are new to the repository or coming back to it; also /system-map with an optional part. Not for planning a change: that is the brief skill."
argument-hint: "optional: one part, or a question about it"
---

Explain the system to someone who has not read the code. Write everything the reader sees in their language, in plain words. `<skill>` is this folder and `<repo>` is the name of the repository folder; use absolute paths.

This skill only reads the repository. It writes no file there, not even a `CLAUDE.md` or a generated document: the map and the page go into `/tmp/system-map/<repo>/`.

## 1. Pick the scope

- **No argument:** the whole system, with its main flow first and at most two more.
- **A part or a question:** only the flow that answers it, the parts that flow passes through, and the decisions behind it.
- **A question that a few sentences answer:** answer in the chat, with the `file:line` to read and a source for every "why" (step 3), then offer the page. Skip the rest.

## 2. Read the records, then the code

In this order, skipping what does not exist:

1. the opening lines of `AGENTS.md`;
2. `openspec/specs/`: what the system does today;
3. `openspec/changes/archive/*/design.md` and `proposal.md`, and `plans/*.md`: why it was built that way;
4. `README.md`;
5. the entry points and the files they import most, then what shows how the parts talk: deployment files, routes, clients, queues, database schemas.

For one file or part, also run `git log --follow --format='%h %ad %s' --date=short -- <path> | head -20`, and open the commits that changed behavior with `git show <sha>`.

Skip a record that a later one replaces, such as an archived change with a `SUPERSEDED.md`. When a record and the code disagree, draw what the code does today and name the difference in the reply. Never invent a part, a flow, a failure, or a column: leave out what you cannot confirm, and say so.

## 3. Find the decisions

Pick the 3 to 5 decisions that shaped the system (fewer for one part): what was chosen, what it gains, what it costs, and where that is written.

- Recorded: the source is the spec, plan, design, document, or commit that states the choice. When it states the choice but not the cost, you may add the cost you see, ending with "(inferred)" in the reader's language.
- Not recorded: the source kind is `code`, with `file:line`. The page then says that it is inferred. Never present an inference as a recorded decision.

Open every source before you name it: the file or commit exists and says what you claim, and the symbol is in the file (`grep -n`).

## 4. Write `/tmp/system-map/<repo>/map.json`

Read `<skill>/example/map.json` for the shape, and replace all of its content:

- `meta`: `title`; `about`, one sentence on what the system does for its user; `style`, one sentence on how it is built; `note`, optional, what you could not confirm.
- `decisions`: `{ id, title, gain, cost, nodes[], source: { kind, ref } }`. `kind` is `spec`, `plan`, `design`, `doc`, `commit`, or `code`; `ref` is the path, the sha, or `file:line`. `nodes` are the parts that light up.
- `start`: 1 to 3 places to start reading, `{ at, why }`, with `at` as `path::symbol`.
- `groups`: `{ id, label }`, a zone such as "Access" or "Events".
- `nodes`: `{ id, group, name, kind, sub, col, row, desc, tech[], src[] }`.
  - `kind` is `client`, `gateway`, `service`, `database`, `queue`, `worker`, or `external`. When the repository is not a set of services, take the nearest: a person or a command line is a `client`, a module is a `service`, files that hold state are a `database`.
  - `col` and `row` place the card on a grid, one card per cell. Put callers left of or above what they call, keep each group in one block, and lay the main flow out so that it reads from left to right and top to bottom.
  - `name` has at most 18 characters, `sub` at most 20. `src` lists the files it lives in. A `database` with tables sets `db` to the id in `databases`.
- `edges`: `{ id, from, to, kind, label, desc, both }`. `kind` is `call`, `async`, or `data`. `label` is 1 to 3 words.
- `lines`, the flows: `{ id, name, color, desc, steps[], result }`, at most 7 steps. Colours: `#3f63b5`, `#c4602f`, `#1f8a70`.
  - A step is `{ title, path[], fail, text, src }`. `title` is one sentence, "who does what", clear without the map. `path` lists the node ids in order, and every pair needs an edge.
  - `fail` is "If <condition>: <what happens, and what is left half done>", for each step whose failure the code handles or visibly does not.
  - `text`, optional, is one more sentence. `src` is the `path::symbol` to read.
  - `result` is what the user has at the end.
- `databases` and `tables`, only when there is a database: `{ id, name, node, engine }` and `{ id, db, col, note, columns[] }`, each column `{ name, type, key, ref, note, nullable }`. `key` is `pk`, `fk`, or `uk`; `ref` is `"table.column"`, without `key: "fk"` when there is no real foreign key. A primary key that is also a foreign key has `key: "pk"` and `fk: true`. Tables with the same `col` stack; give each database its own columns.

## 5. Build and open

```
node <skill>/scripts/build.js /tmp/system-map/<repo>/map.json /tmp/system-map/<repo>/index.html
```

It lists every problem in the data. Fix them in `map.json` and build again until it prints the summary line. Then open the page for the human (`xdg-open`, or `open` on macOS). When `node` is missing, give the flow and the decisions in the chat instead, in the flow style of the `brief` skill.

## 6. Reply

In a few lines: the path of the page, what the system does and how its main flow goes, where to start reading, and what you left out, could not confirm, or found different from the records. Close by offering `/rederive` once, to lock in what they just read. Only the human can start it, by typing it.
