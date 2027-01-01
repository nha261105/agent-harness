#!/usr/bin/env node
// Checks map.json, then writes one self-contained HTML page.
// Usage: node build.js <map.json> <out.html>
'use strict';
const fs = require('fs');
const path = require('path');

const [input, output] = process.argv.slice(2);
if (!input || !output) { console.error('Usage: node build.js <map.json> <out.html>'); process.exit(2); }

let MAP;
try { MAP = JSON.parse(fs.readFileSync(input, 'utf8')); }
catch (e) { console.error(`${input}: not valid JSON (${e.message})`); process.exit(1); }

const errors = [];
const err = m => errors.push(m);
const list = k => (Array.isArray(MAP[k]) ? MAP[k] : (MAP[k] == null ? [] : (err(`${k} must be an array`), [])));
const ids = (arr, what) => {
  const seen = new Set();
  arr.forEach((x, i) => {
    if (!x || typeof x.id !== 'string' || !x.id) err(`${what}[${i}]: missing id`);
    else if (seen.has(x.id)) err(`${what}: duplicate id "${x.id}"`);
    else seen.add(x.id);
  });
  return seen;
};
const isCell = v => Number.isInteger(v) && v >= 0;

['title', 'about', 'style'].forEach(k => { if (!MAP.meta || !MAP.meta[k]) err(`meta.${k} is required`); });

const KINDS = ['client', 'gateway', 'service', 'database', 'queue', 'worker', 'external'];
const groups = ids(list('groups'), 'groups');
const nodes = list('nodes'), nodeIds = ids(nodes, 'nodes');
const cells = new Map();
nodes.forEach(n => {
  if (!n || !n.id) return;
  if (!n.name) err(`node "${n.id}": missing name`);
  else if (n.name.length > 18) err(`node "${n.id}": name longer than 18 characters is cut off on the card`);
  if (n.sub && n.sub.length > 20) err(`node "${n.id}": sub longer than 20 characters is cut off on the card`);
  ['tech', 'src'].forEach(k => { if (n[k] != null && !Array.isArray(n[k])) err(`node "${n.id}": ${k} must be an array`); });
  if (!KINDS.includes(n.kind)) err(`node "${n.id}": kind must be one of ${KINDS.join(', ')}`);
  if (!isCell(n.col) || !isCell(n.row)) err(`node "${n.id}": col and row must be whole numbers >= 0`);
  else {
    const k = n.col + ',' + n.row;
    if (cells.has(k)) err(`nodes "${cells.get(k)}" and "${n.id}" share cell col ${n.col}, row ${n.row}`);
    cells.set(k, n.id);
  }
  if (n.group && !groups.has(n.group)) err(`node "${n.id}": unknown group "${n.group}"`);
});

const edges = list('edges');
ids(edges, 'edges');
const linked = new Set();
edges.forEach(e => {
  if (!e || !e.id) return;
  if (!nodeIds.has(e.from)) err(`edge "${e.id}": unknown from "${e.from}"`);
  if (!nodeIds.has(e.to)) err(`edge "${e.id}": unknown to "${e.to}"`);
  if (e.kind && !['call', 'async', 'data'].includes(e.kind)) err(`edge "${e.id}": kind must be call, async or data`);
  if (e.label && e.label.length > 24) err(`edge "${e.id}": label longer than 24 characters; move detail to desc`);
  const a = nodes.find(n => n.id === e.from), b = nodes.find(n => n.id === e.to);
  if (a && b && a.col !== b.col) {
    const between = col => nodes.find(n => n.col === col && (n.row - a.row) * (n.row - b.row) < 0);
    if (between(a.col) && between(b.col)) err(`edge "${e.id}": its wire runs behind "${between(a.col).id}" or "${between(b.col).id}"; move a card`);
  }
  linked.add(e.from + '>' + e.to); linked.add(e.to + '>' + e.from);
});

list('lines').forEach((l, i) => {
  if (!l || !l.id) { err(`lines[${i}]: missing id`); return; }
  if (!/^#[0-9a-f]{6}$/i.test(l.color || '')) err(`line "${l.id}": color must be #rrggbb`);
  if (!l.result) err(`line "${l.id}": missing result, what the user has at the end`);
  if (!Array.isArray(l.steps) || !l.steps.length) { err(`line "${l.id}": needs steps`); return; }
  if (l.steps.length > 7) err(`line "${l.id}": more than 7 steps; merge some or split the flow`);
  if (!l.steps.some(s => s.fail)) err(`line "${l.id}": no step says what happens on failure`);
  l.steps.forEach((s, j) => {
    const where = `line "${l.id}" step ${j + 1}`;
    if (!s.title) err(`${where}: missing title`);
    if (s.fail && !s.fail.includes(':')) err(`${where}: write fail as "If <condition>: <what happens>"`);
    if (!Array.isArray(s.path) || s.path.length < 2) { err(`${where}: path needs at least two node ids`); return; }
    s.path.forEach(id => { if (!nodeIds.has(id)) err(`${where}: unknown node "${id}"`); });
    for (let k = 1; k < s.path.length; k++) {
      if (!linked.has(s.path[k - 1] + '>' + s.path[k])) err(`${where}: no edge between "${s.path[k - 1]}" and "${s.path[k]}"`);
    }
  });
});

const SOURCES = ['spec', 'plan', 'design', 'commit', 'doc', 'code'];
const decisions = list('decisions');
ids(decisions, 'decisions');
decisions.forEach(d => {
  if (!d || !d.id) return;
  ['title', 'gain', 'cost'].forEach(k => { if (!d[k]) err(`decision "${d.id}": missing ${k}`); });
  if (!d.source || !SOURCES.includes(d.source.kind) || !d.source.ref) err(`decision "${d.id}": source needs a ref and a kind, one of ${SOURCES.join(', ')} (code = inferred, not recorded)`);
  else if (d.source.kind === 'code' && !/:\d+/.test(d.source.ref)) err(`decision "${d.id}": an inferred decision needs file:line in source.ref`);
  if (!Array.isArray(d.nodes) || !d.nodes.length) err(`decision "${d.id}": needs nodes`);
  else d.nodes.forEach(id => { if (!nodeIds.has(id)) err(`decision "${d.id}": unknown node "${id}"`); });
});
if (decisions.length > 5) err('more than 5 decisions; keep the ones that shaped the system');
list('start').forEach((s, i) => { if (!s || !s.at) err(`start[${i}]: missing at`); });

const dbs = list('databases'), dbIds = ids(dbs, 'databases');
dbs.forEach(d => { if (d && d.node && !nodeIds.has(d.node)) err(`database "${d.id}": unknown node "${d.node}"`); });
const tables = list('tables'), tableIds = ids(tables, 'tables');
const colsOf = {};
tables.forEach(t => { if (t && t.id) colsOf[t.id] = new Set((t.columns || []).map(c => c.name)); });
tables.forEach(t => {
  if (!t || !t.id) return;
  if (!dbIds.has(t.db)) err(`table "${t.id}": unknown database "${t.db}"`);
  if (!isCell(t.col)) err(`table "${t.id}": col must be a whole number >= 0`);
  if (!Array.isArray(t.columns) || !t.columns.length) err(`table "${t.id}": needs columns`);
  const seen = new Set();
  (t.columns || []).forEach(c => {
    if (!c.name || !c.type) err(`table "${t.id}": every column needs name and type`);
    if (seen.has(c.name)) err(`table "${t.id}": duplicate column "${c.name}"`);
    seen.add(c.name);
    if (c.key && !['pk', 'fk', 'uk'].includes(c.key)) err(`${t.id}.${c.name}: key must be pk, fk or uk`);
    if (c.ref) {
      const [rt, rc] = String(c.ref).split('.');
      if (!tableIds.has(rt) || !colsOf[rt].has(rc)) err(`${t.id}.${c.name}: ref "${c.ref}" does not exist`);
    }
  });
});

if (errors.length) {
  console.error(`${errors.length} problem(s) in ${input}:`);
  errors.forEach(m => console.error('  - ' + m));
  process.exit(1);
}

const tpl = fs.readFileSync(path.join(__dirname, '..', 'template.html'), 'utf8');
const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const data = JSON.stringify(MAP).replace(/</g, '\\u003c');
const page = tpl.replace('/*__TITLE__*/', () => esc(MAP.meta.title)).replace('/*__MAP__*/', () => data);
fs.mkdirSync(path.dirname(path.resolve(output)), { recursive: true });
fs.writeFileSync(output, page);
console.log(`${output}: ${nodes.length} components, ${edges.length} connections, ${list('lines').length} flows, ${decisions.length} decisions, ${tables.length} tables`);
