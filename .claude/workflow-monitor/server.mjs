#!/usr/bin/env node
// Local dashboard for /dev-workflow: tasks, stages, subagents and their handoffs, live.
//   node .claude/workflow-monitor/server.mjs [--open] [--detach] [--port N] [--demo] [--stop] [--status]
// Read-only. Listens on 127.0.0.1 only. No dependencies (Node >= 18).
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const KIT_CLAUDE = path.resolve(HERE, '..');
const args = parseArgs(process.argv.slice(2));
const DEMO = Boolean(args.demo);
const ROOT = DEMO ? path.join(HERE, 'demo') : path.resolve(args.project || path.resolve(KIT_CLAUDE, '..'));
const RUNTIME = path.join(DEMO ? path.join(HERE, 'demo') : ROOT, '.dev-workflow');
const EVENTS_FILE = path.join(RUNTIME, DEMO ? 'events.demo.jsonl' : 'events.jsonl');
const PID_FILE = path.join(RUNTIME, DEMO ? 'monitor-demo.json' : 'monitor.json');
const STAGES = ['setup', 'analysis', 'architecture', 'implementation', 'tests', 'final-check', 'emulator', 'review', 'pr', 'rework'];
const PIPELINE = ['task-analyst', 'architect', 'api-developer', 'logic-developer', 'ui-developer', 'test-engineer', 'code-reviewer', 'pr-creator'];
const TAG_OWNER = { ARCH: 'architect', API: 'api-developer', LOGIC: 'logic-developer', UI: 'ui-developer', TEST: 'test-engineer' };
const TASK_RE = /\bTask\s+`?([A-Za-z][A-Za-z0-9]*-[A-Za-z0-9][\w.-]*)`?/;
const STALE_MS = 2 * 60 * 60 * 1000;
const MAX_EVENTS = 20000;

function parseArgs(list) {
  const out = {};
  for (let i = 0; i < list.length; i++) {
    const a = list[i];
    if (!a.startsWith('--')) continue;
    const key = a.slice(2);
    const next = list[i + 1];
    if (next && !next.startsWith('--')) {
      out[key] = next;
      i++;
    } else out[key] = true;
  }
  return out;
}

function readJson(file, fallback) {
  try {
    return JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch {
    return fallback;
  }
}

function readText(file) {
  try {
    return fs.readFileSync(file, 'utf8');
  } catch {
    return null;
  }
}

const cfg = readJson(path.join(KIT_CLAUDE, 'dev-workflow.json'), {});
const BASE_PORT = Number(args.port || process.env.WORKFLOW_MONITOR_PORT || cfg.monitor?.port || 4317) + (DEMO && !args.port ? 1 : 0);

// ---------- control commands ----------
if (args.stop || args.status) {
  const info = readJson(PID_FILE, null);
  if (!info) {
    console.log('workflow-monitor: not running');
    process.exit(0);
  }
  const alive = isAlive(info.pid);
  if (args.status) {
    console.log(alive ? `workflow-monitor: running at ${info.url} (pid ${info.pid})` : 'workflow-monitor: not running (stale pid file)');
    process.exit(0);
  }
  if (alive) process.kill(info.pid, 'SIGTERM');
  fs.rmSync(PID_FILE, { force: true });
  console.log(alive ? `workflow-monitor: stopped (pid ${info.pid})` : 'workflow-monitor: was not running');
  process.exit(0);
}

function isAlive(pid) {
  if (!Number.isInteger(pid) || pid <= 0) return false;
  try {
    process.kill(pid, 0);
    return true;
  } catch {
    return false;
  }
}

async function findRunning() {
  for (let p = BASE_PORT; p <= BASE_PORT + 10; p++) {
    const other = await ping(p);
    if (other && other.project === ROOT && other.demo === DEMO) return `http://127.0.0.1:${p}/`;
  }
  return null;
}

function announce(url) {
  console.log(`workflow-monitor: ${url}${DEMO ? ' (demo data)' : ''}`);
  if (args.open) openBrowser(url);
  process.exit(0);
}

if (args.detach) {
  const existing = await findRunning();
  if (existing) announce(existing);
  const childArgs = process.argv.slice(2).filter((a) => a !== '--detach' && a !== '--open');
  const child = spawn(process.execPath, [fileURLToPath(import.meta.url), ...childArgs], { detached: true, stdio: 'ignore' });
  child.unref();
  const started = Date.now();
  const wait = async () => {
    const info = readJson(PID_FILE, null);
    if (info && info.pid === child.pid && isAlive(info.pid)) announce(info.url);
    if (!isAlive(child.pid) || Date.now() - started > 8000) {
      const url = await findRunning();
      if (url) announce(url);
      console.error('workflow-monitor: did not start; run it without --detach to see the error');
      process.exit(1);
    }
    setTimeout(wait, 150);
  };
  setTimeout(wait, 150);
} else {
  start();
}

function openBrowser(url) {
  const cmd = process.platform === 'darwin' ? 'open' : process.platform === 'win32' ? 'cmd' : 'xdg-open';
  const a = process.platform === 'win32' ? ['/c', 'start', '', url] : [url];
  spawn(cmd, a, { detached: true, stdio: 'ignore' }).unref();
}

// ---------- markdown parsers ----------
function cells(line) {
  return line.trim().replace(/^\|/, '').replace(/\|$/, '').split('|').map((c) => c.trim().replace(/`/g, ''));
}

function parsePlan(md) {
  if (!md) return null;
  const lines = md.split('\n');
  const items = [];
  for (let i = 0; i < lines.length; i++) {
    if (!/^\s*\|/.test(lines[i])) continue;
    const head = cells(lines[i]).map((h) => h.toLowerCase());
    if (!head.includes('status') || !(head.includes('#') || head.includes('tag'))) continue;
    const col = (re) => head.findIndex((h) => re.test(h));
    const c = { n: col(/^#$/), tag: col(/^tag|layer/), item: col(/^item|task|work/), owner: col(/owner/), dep: col(/depend/), par: col(/parallel/), ac: col(/ac\b|covers/), status: col(/status/) };
    for (let j = i + 2; j < lines.length && /^\s*\|/.test(lines[j]); j++) {
      const r = cells(lines[j]);
      const get = (k) => (c[k] >= 0 ? r[c[k]] || '' : '');
      const tag = get('tag').toUpperCase();
      items.push({ n: get('n'), tag, item: get('item'), owner: get('owner') || TAG_OWNER[tag] || '', depends: get('dep'), parallel: get('par'), ac: get('ac'), status: normStatus(get('status')) });
    }
    break;
  }
  const iface = md.match(/##\s*Interfaces agreed[^\n]*\n+```[^\n]*\n([\s\S]*?)```/);
  return { items, interfaces: iface ? iface[1].trim() : '' };
}

function normStatus(s) {
  const u = String(s || '').toUpperCase();
  if (u.includes('BLOCK')) return 'BLOCKED';
  if (u.includes('PROGRESS')) return 'IN PROGRESS';
  if (u.includes('PARTIAL')) return 'PARTIAL';
  if (u.includes('DONE')) return 'DONE';
  return 'TODO';
}

function parseHandoff(md) {
  if (!md) return [];
  const parts = md.split(/^##\s+(?=\d+\.)/m).slice(1);
  return parts.map((p) => {
    const [first, ...rest] = p.split('\n');
    const m = first.match(/^(\d+)\.\s*(.+?)\s+[—–]\s+(.*)$/) || first.match(/^(\d+)\.\s*(\S+)\s+-\s+(.*)$/) || first.match(/^(\d+)\.\s*(\S+)/) || [];
    const body = rest.join('\n');
    const field = (label) => {
      const re = new RegExp(`\\*\\*${label}[^*]*:\\*\\*([\\s\\S]*?)(?=\\n\\*\\*[^*\\n]+:\\*\\*|$)`, 'i');
      const f = body.match(re);
      return f ? f[1].trim() : '';
    };
    const contracts = field('Contracts');
    const code = contracts.match(/```[^\n]*\n([\s\S]*?)```/);
    const notesLabel = body.match(/\*\*Notes for ([^:*]+):\*\*/i);
    return {
      n: Number(m[1]) || 0,
      agent: (m[2] || first).trim(),
      time: (m[3] || '').trim(),
      status: normStatus(field('Status')),
      planItems: field('Plan items'),
      files: field('Files changed').split('\n').map((l) => l.replace(/^\s*[-*]\s*/, '').replace(/`/g, '').trim()).filter(Boolean),
      contracts: code ? code[1].trim() : contracts,
      checks: field('Checks'),
      notesFor: notesLabel ? notesLabel[1].trim() : '',
      notes: field('Notes'),
      blockers: field('Blockers'),
    };
  });
}

function parseReview(md) {
  if (!md) return null;
  const round = md.match(/Round:\s*\**\s*(\d+)/i);
  const verdict = md.match(/Verdict:\s*\**\s*(APPROVE WITH COMMENTS|APPROVE|REQUEST CHANGES)/i);
  const checks = md.match(/\*\*Checks:\*\*\s*(.*)/);
  const ac = md.match(/\*\*Acceptance criteria:\*\*\s*(.*)/);
  const findings = [...md.matchAll(/^###\s*\[([^\]]+)\]\s*(.+)$/gm)].map((f) => ({
    severity: (f[1].match(/BLOCKER|MAJOR|MINOR|NIT/i) || ['NIT'])[0].toUpperCase(),
    title: f[2].trim(),
  }));
  return { round: round ? Number(round[1]) : 1, verdict: verdict ? verdict[1].toUpperCase() : null, checks: checks ? checks[1].trim() : '', acceptance: ac ? ac[1].trim() : '', findings };
}

function parseAgents() {
  const dir = path.join(KIT_CLAUDE, 'agents');
  let files = [];
  try {
    files = fs.readdirSync(dir).filter((f) => f.endsWith('.md'));
  } catch {}
  const agents = files.map((f) => {
    const text = readText(path.join(dir, f)) || '';
    const fm = (text.match(/^---\n([\s\S]*?)\n---/) || [])[1] || '';
    const get = (k) => ((fm.match(new RegExp(`^${k}:\\s*(.+)$`, 'm')) || [])[1] || '').trim();
    return { name: get('name') || f.replace(/\.md$/, ''), model: get('model') || 'inherit', color: get('color'), description: get('description') };
  });
  agents.sort((a, b) => rank(a.name) - rank(b.name));
  return agents;
}

const rank = (name) => {
  const i = PIPELINE.indexOf(name);
  return i < 0 ? 99 : i;
};

// ---------- events ----------
let events = [];
let eventsOffset = 0;
let eventsSig = '';

function loadEvents() {
  let st;
  try {
    st = fs.statSync(EVENTS_FILE);
  } catch {
    events = [];
    eventsOffset = 0;
    return;
  }
  if (st.size < eventsOffset) {
    events = [];
    eventsOffset = 0;
  }
  if (st.size === eventsOffset) return;
  const fd = fs.openSync(EVENTS_FILE, 'r');
  const buf = Buffer.alloc(st.size - eventsOffset);
  fs.readSync(fd, buf, 0, buf.length, eventsOffset);
  fs.closeSync(fd);
  const text = buf.toString('utf8');
  const lastNl = text.lastIndexOf('\n');
  if (lastNl < 0) return;
  eventsOffset += Buffer.byteLength(text.slice(0, lastNl + 1));
  for (const line of text.slice(0, lastNl).split('\n')) {
    if (!line.trim()) continue;
    try {
      events.push(JSON.parse(line));
    } catch {}
  }
  if (events.length > MAX_EVENTS) events = events.slice(-MAX_EVENTS);
}

function toolSummary(e) {
  const i = e.in || {};
  if (i.file) return `${e.tool} ${shortPath(i.file)}`;
  if (i.cmd) return `$ ${i.cmd}`;
  if (i.pattern) return `${e.tool} ${i.pattern}`;
  if (i.skill) return `Skill ${i.skill}`;
  if (i.agent) return `→ ${i.agent}: ${i.desc || ''}`;
  if (i.url) return `${e.tool} ${i.url}`;
  return e.tool || e.ev;
}

function shortPath(p) {
  if (!p) return '';
  const rel = p.startsWith(ROOT) ? p.slice(ROOT.length + 1) : p;
  return rel.length > 80 ? `…${rel.slice(-79)}` : rel;
}

// Rebuilds subagent runs from the raw hook stream.
function deriveRuns() {
  const runs = [];
  const byTuid = new Map();
  const byAid = new Map();
  const sessionTask = new Map();
  let lastTask;
  const taskOf = (sid) => sessionTask.get(sid) || lastTask;
  const orchestrator = { lastTool: null, tools: 0, stage: null };
  const log = [];
  const gates = [];
  const stageEvents = [];
  const checks = [];
  const checkpoints = [];
  const emus = [];
  const now = Date.now();

  const running = () => runs.filter((r) => r.status === 'running');
  const runFor = (e) => {
    if (e.aid && byAid.has(e.aid)) return byAid.get(e.aid);
    if (e.aid && e.atype) {
      const r = newRun({ agent: e.atype, start: e.ts, sid: e.sid, task: taskOf(e.sid) });
      r.aid = e.aid;
      byAid.set(e.aid, r);
      return r;
    }
    return null;
  };
  const newRun = (o) => {
    const r = { id: `r${runs.length + 1}`, status: 'running', tools: 0, lastTool: null, gate: 0, ...o };
    runs.push(r);
    return r;
  };

  for (const e of events) {
    let who = 'orchestrator';
    let task = e.task;
    switch (e.ev) {
      case 'SessionStart':
        for (const r of running()) if (r.sid !== e.sid) r.status = 'interrupted';
        break;
      case 'UserPromptSubmit':
        if (e.task) {
          sessionTask.set(e.sid, e.task);
          lastTask = e.task;
        }
        break;
      case 'Stage':
        stageEvents.push(e);
        if (e.task) lastTask = e.task;
        orchestrator.stage = { task: e.task, stage: e.stage, status: e.status, ts: e.ts };
        break;
      case 'FinalCheck':
        checks.push(e);
        break;
      case 'Checkpoint':
        checkpoints.push(e);
        break;
      case 'Emulator':
        emus.push(e);
        break;
      case 'QualityGate': {
        const r = runFor(e);
        if (r) {
          if (e.result === 'bounced') r.gate = e.attempt;
          r.gateResult = e.result;
          who = r.agent;
          task = r.task;
        }
        gates.push(e);
        break;
      }
      case 'SubagentStart': {
        let r = runs.find((x) => x.status === 'running' && !x.aid && x.agent === e.atype && x.viaTool);
        if (r) r.aid = e.aid;
        else r = newRun({ agent: e.atype, start: e.ts, sid: e.sid, task: taskOf(e.sid), aid: e.aid });
        byAid.set(e.aid, r);
        who = r.agent;
        task = r.task;
        break;
      }
      case 'SubagentStop': {
        const r = runFor(e);
        if (r) {
          r.status = 'done';
          r.end = e.ts;
          r.msg = e.msg || r.msg;
          who = r.agent;
          task = r.task;
        }
        break;
      }
      case 'PreToolUse':
      case 'PostToolUse':
      case 'PostToolUseFailure': {
        let r = e.aid ? runFor(e) : null;
        if (!r && !e.aid && e.ev === 'PreToolUse' && (e.tool === 'Agent' || e.tool === 'Task')) {
          // Orchestrator delegates: a new run starts.
          const nr = newRun({ agent: e.in?.agent || 'general-purpose', start: e.ts, sid: e.sid, task: e.task || taskOf(e.sid), desc: e.in?.desc, prompt: e.in?.prompt, bg: e.in?.bg, viaTool: true });
          byTuid.set(e.tuid, nr);
          if (nr.task) {
            sessionTask.set(e.sid, nr.task);
            lastTask = nr.task;
          }
          orchestrator.lastTool = { text: toolSummary(e), ts: e.ts };
          orchestrator.tools++;
          task = nr.task;
          break;
        }
        if (!r && !e.aid && (e.tool === 'Agent' || e.tool === 'Task') && byTuid.has(e.tuid)) {
          // Orchestrator receives the subagent result.
          const dr = byTuid.get(e.tuid);
          if (!dr.bg) {
            dr.status = e.ev === 'PostToolUseFailure' ? 'failed' : 'done';
            dr.end = dr.end || e.ts;
          }
          if (e.out) Object.assign(dr, { result: e.out.text, tokens: e.out.totalTokens, durationMs: e.out.totalDurationMs, toolCount: e.out.totalToolUseCount });
          if (e.err) dr.error = e.err;
          task = dr.task;
          break;
        }
        if (!r && !e.aid) {
          const live = running().filter((x) => x.sid === e.sid);
          if (live.length === 1 && !live[0].bg) r = live[0];
        }
        if (r) {
          if (r.status !== 'running' && e.ev === 'PreToolUse') {
            r.status = 'running'; // quality gate kept the agent working
            r.end = undefined;
          }
          who = r.agent;
          task = r.task;
          if (e.ev === 'PreToolUse') {
            r.tools++;
            r.lastTool = { text: toolSummary(e), ts: e.ts };
          }
          if (e.ev === 'PostToolUseFailure') r.lastError = e.err;
        } else if (e.ev === 'PreToolUse') {
          orchestrator.lastTool = { text: toolSummary(e), ts: e.ts };
          orchestrator.tools++;
        }
        break;
      }
      default:
        break;
    }
    if (['PreToolUse', 'PostToolUseFailure', 'SubagentStart', 'SubagentStop', 'Stage', 'FinalCheck', 'Checkpoint', 'Emulator', 'QualityGate', 'UserPromptSubmit'].includes(e.ev)) {
      log.push({ ts: e.ts, ev: e.ev, who, task, text: describe(e) });
    }
  }
  for (const r of runs) {
    if (r.status === 'running') {
      const last = r.lastTool?.ts || r.start;
      if (now - last > STALE_MS) r.status = 'stale';
    }
    delete r.viaTool;
  }
  return { runs, orchestrator, log: log.slice(-400), gates, stageEvents, checks, checkpoints, emus };
}

function describe(e) {
  switch (e.ev) {
    case 'PreToolUse':
      return toolSummary(e);
    case 'PostToolUseFailure':
      return `✖ ${e.tool} failed: ${e.err || ''}`;
    case 'SubagentStart':
      return `${e.atype} started`;
    case 'SubagentStop':
      return `${e.atype || 'subagent'} finished`;
    case 'Stage':
      return `stage ${e.stage} → ${e.status}${e.note ? ` (${e.note})` : ''}`;
    case 'FinalCheck':
      return e.ok ? `final check passed (${(e.steps || []).map((s) => s.name).join(', ')})` : `final check failed at ${e.failed}`;
    case 'Checkpoint':
      return e.skipped ? `checkpoint ${e.stage}: nothing to commit` : `commit ${e.sha} — ${e.subject}`;
    case 'Emulator':
      return e.skipped ? `emulator ${e.platform}: skipped (${e.skipped})` : e.ok ? `app launched on ${e.device} (${e.platform})` : `emulator ${e.platform} failed${e.device ? ` on ${e.device}` : ''}`;
    case 'QualityGate':
      return e.result === 'bounced' ? `quality gate bounced ${e.atype} (attempt ${e.attempt})` : `quality gate ${e.result} for ${e.atype}`;
    case 'UserPromptSubmit':
      return `user: ${e.prompt || ''}`;
    default:
      return e.ev;
  }
}

// ---------- tasks ----------
function listTasks() {
  const dir = path.join(ROOT, 'docs', 'tasks');
  let names = [];
  try {
    names = fs.readdirSync(dir, { withFileTypes: true }).filter((d) => d.isDirectory()).map((d) => d.name);
  } catch {}
  return names.map((id) => {
    const tdir = path.join(dir, id);
    const spec = readText(path.join(tdir, 'spec.md'));
    const title = spec ? ((spec.match(/^#\s+(.+)$/m) || [])[1] || '').replace(new RegExp(`^${id}:?\\s*`), '') : '';
    let mtime = 0;
    try {
      for (const f of fs.readdirSync(tdir)) mtime = Math.max(mtime, fs.statSync(path.join(tdir, f)).mtimeMs);
    } catch {}
    return {
      id,
      title,
      mtime,
      hasSpec: Boolean(spec),
      plan: parsePlan(readText(path.join(tdir, 'plan.md'))),
      handoff: parseHandoff(readText(path.join(tdir, 'handoff.md'))),
      review: parseReview(readText(path.join(tdir, 'review.md'))),
    };
  });
}

function inferStages(task, d) {
  const st = Object.fromEntries(STAGES.map((s) => [s, { status: 'pending' }]));
  const items = task.plan?.items || [];
  const runsFor = (agents) => d.runs.filter((r) => r.task === task.id && agents.includes(r.agent));
  const isRunning = (agents) => runsFor(agents).some((r) => r.status === 'running');
  const didRun = (agents) => runsFor(agents).some((r) => r.status === 'done') || task.handoff.some((h) => agents.includes(h.agent));
  const group = (tags) => items.filter((i) => tags.includes(i.tag));
  const fromItems = (list, agents) => {
    if (isRunning(agents)) return 'running';
    if (list.some((i) => i.status === 'BLOCKED')) return 'blocked';
    if (list.length && list.every((i) => i.status === 'DONE')) return 'done';
    if (list.some((i) => i.status !== 'TODO')) return 'running';
    return list.length || !didRun(agents) ? 'pending' : 'done';
  };

  const explicit = d.stageEvents.filter((x) => x.task === task.id);
  const devs = ['api-developer', 'logic-developer', 'ui-developer'];
  // Once review has started, developer runs are review fixes, not implementation.
  const inReview = Boolean(task.review) || explicit.some((e) => e.stage === 'review');

  st.setup.status = 'done';
  st.analysis.status = isRunning(['task-analyst']) ? 'running' : task.plan ? 'done' : 'pending';
  const arch = group(['ARCH']);
  st.architecture.status = arch.length ? fromItems(arch, inReview ? [] : ['architect']) : task.plan ? 'skipped' : 'pending';
  st.implementation.status = fromItems(group(['API', 'LOGIC', 'UI']), inReview ? [] : devs);
  st.tests.status = fromItems(group(['TEST']), inReview ? [] : ['test-engineer']);
  if (st.tests.status === 'pending' && didRun(['test-engineer'])) st.tests.status = 'done';
  if (inReview) {
    const busy = isRunning([...devs, 'test-engineer', 'code-reviewer']);
    st.review.status = !busy && task.review?.verdict?.startsWith('APPROVE') ? 'done' : 'running';
  }
  st.pr.status = isRunning(['pr-creator']) ? 'running' : didRun(['pr-creator']) ? 'done' : 'pending';

  const map = { start: 'running', done: 'done', skipped: 'skipped', gate: 'gate', blocked: 'blocked' };
  for (const e of explicit) {
    const status = map[e.status] || e.status;
    // Trust the files when the orchestrator forgot to report "done".
    if (status === 'running' && st[e.stage].status === 'done') continue;
    st[e.stage] = { status, note: e.note, ts: e.ts };
  }
  return STAGES.map((name) => ({ name, ...st[name] }));
}

let gitCache = { at: 0, branch: '' };
function gitBranch() {
  if (DEMO) return 'feature/DEMO-42-stamp-card';
  if (Date.now() - gitCache.at < 5000) return gitCache.branch;
  const r = spawnSync('git', ['branch', '--show-current'], { cwd: ROOT, encoding: 'utf8' });
  gitCache = { at: Date.now(), branch: r.status === 0 ? r.stdout.trim() : '' };
  return gitCache.branch;
}

function snapshot() {
  loadEvents();
  const d = deriveRuns();
  const tasks = listTasks();
  const known = new Set(tasks.map((t) => t.id));
  const referenced = [...d.runs.map((r) => [r.task, r.start]), ...[...d.stageEvents, ...d.checks, ...d.checkpoints, ...d.emus].map((e) => [e.task, e.ts])];
  for (const [id, ts] of referenced) {
    if (!id || known.has(id)) continue;
    known.add(id);
    tasks.push({ id, title: '', mtime: ts, plan: null, handoff: [], review: null });
  }
  for (const t of tasks) {
    t.stages = inferStages(t, d);
    const tRuns = d.runs.filter((r) => r.task === t.id);
    t.lastActivity = Math.max(t.mtime || 0, ...tRuns.map((r) => r.lastTool?.ts || r.end || r.start || 0), ...d.stageEvents.filter((e) => e.task === t.id).map((e) => e.ts));
    t.finalCheck = d.checks.filter((c) => c.task === t.id).pop() || null;
    t.checkpoints = d.checkpoints.filter((c) => c.task === t.id && !c.skipped);
    const lastByPlatform = {};
    for (const e of d.emus.filter((x) => x.task === t.id)) lastByPlatform[e.platform] = e;
    t.emulator = Object.values(lastByPlatform);
  }
  tasks.sort((a, b) => b.lastActivity - a.lastActivity);
  const pubspec = readText(path.join(ROOT, 'pubspec.yaml')) || '';
  const fvmrc = readJson(path.join(ROOT, '.fvmrc'), null);
  return {
    app: 'workflow-monitor',
    demo: DEMO,
    now: Date.now(),
    project: { name: (pubspec.match(/^name:\s*(\S+)/m) || [])[1] || path.basename(ROOT), dir: ROOT, branch: gitBranch(), flutter: fvmrc?.flutter || null },
    agents: parseAgents(),
    tasks,
    runs: d.runs,
    orchestrator: d.orchestrator,
    log: d.log,
  };
}

// ---------- demo replay ----------
function seedDemo() {
  const seed = readJson(path.join(HERE, 'demo', 'events.seed.json'), []);
  const lastOffset = seed.length ? seed[seed.length - 1].t : 0;
  const base = Date.now() - lastOffset * 1000 - 4000;
  fs.mkdirSync(RUNTIME, { recursive: true });
  fs.writeFileSync(EVENTS_FILE, seed.map(({ t, ...e }) => JSON.stringify({ ts: base + t * 1000, sid: 'demo', ...e })).join('\n') + '\n');
  const live = [
    { tool: 'Read', in: { file: 'lib/features/stamps/presentation/cubit/stamp_card_state.dart' } },
    { tool: 'Edit', in: { file: 'lib/features/stamps/presentation/view/stamp_card_view.dart' } },
    { tool: 'Bash', in: { cmd: 'flutter gen-l10n' } },
    { tool: 'Write', in: { file: 'lib/features/stamps/presentation/widgets/stamp_grid.dart' } },
    { tool: 'Edit', in: { file: 'lib/l10n/arb/app_en.arb' } },
    { tool: 'Bash', in: { cmd: 'flutter test test/features/stamps/presentation/view/stamp_card_view_test.dart' } },
  ];
  let i = 0;
  setInterval(() => {
    const step = live[i++ % live.length];
    fs.appendFileSync(EVENTS_FILE, `${JSON.stringify({ ts: Date.now(), ev: 'PreToolUse', sid: 'demo', aid: 'demo-ui', atype: 'ui-developer', tuid: `live${i}`, ...step })}\n`);
  }, 2500).unref();
}

// ---------- http ----------
function start() {
  if (DEMO) seedDemo();
  const html = path.join(HERE, 'index.html');
  const clients = new Set();
  let lastSig = '';
  let cached = null;

  const signature = () => {
    const parts = [];
    try {
      const s = fs.statSync(EVENTS_FILE);
      parts.push(s.size, s.mtimeMs);
    } catch {}
    const dir = path.join(ROOT, 'docs', 'tasks');
    try {
      for (const t of fs.readdirSync(dir)) {
        try {
          for (const f of fs.readdirSync(path.join(dir, t))) {
            const s = fs.statSync(path.join(dir, t, f));
            parts.push(t, f, s.size, s.mtimeMs);
          }
        } catch {}
      }
    } catch {}
    return parts.join('|');
  };

  const state = () => {
    const sig = signature();
    if (!cached || sig !== lastSig) {
      cached = snapshot();
      lastSig = sig;
    }
    return { ...cached, now: Date.now() };
  };

  setInterval(() => {
    if (!clients.size) return;
    const before = lastSig;
    const s = state();
    if (lastSig !== before) for (const res of clients) res.write(`event: state\ndata: ${JSON.stringify(s)}\n\n`);
  }, 700).unref();
  setInterval(() => {
    for (const res of clients) res.write(': ping\n\n');
  }, 15000).unref();

  const server = http.createServer((req, res) => {
    const port = server.address().port;
    const host = String(req.headers.host || '');
    if (host !== `127.0.0.1:${port}` && host !== `localhost:${port}`) {
      res.writeHead(403).end('forbidden');
      return;
    }
    const url = new URL(req.url, `http://${host}`);
    if (req.method !== 'GET') {
      res.writeHead(405).end();
      return;
    }
    if (url.pathname === '/') {
      res.writeHead(200, { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store' });
      fs.createReadStream(html).pipe(res);
    } else if (url.pathname === '/api/ping') {
      json(res, { app: 'workflow-monitor', project: ROOT, demo: DEMO });
    } else if (/^\/api\/screen\/[\w.-]+\.png$/.test(url.pathname)) {
      const file = path.join(RUNTIME, 'screens', path.basename(url.pathname));
      if (!fs.existsSync(file)) {
        res.writeHead(404).end('not found');
        return;
      }
      res.writeHead(200, { 'content-type': 'image/png', 'cache-control': 'max-age=3600' });
      fs.createReadStream(file).pipe(res);
    } else if (url.pathname === '/api/state') {
      json(res, state());
    } else if (url.pathname === '/api/stream') {
      res.writeHead(200, { 'content-type': 'text/event-stream', 'cache-control': 'no-store', connection: 'keep-alive' });
      res.write(`event: state\ndata: ${JSON.stringify(state())}\n\n`);
      clients.add(res);
      req.on('close', () => clients.delete(res));
    } else {
      res.writeHead(404).end('not found');
    }
  });

  let port = BASE_PORT;
  server.on('error', async (err) => {
    if (err.code !== 'EADDRINUSE') throw err;
    const other = await ping(port);
    if (other && other.project === ROOT && other.demo === DEMO) {
      const url = `http://127.0.0.1:${port}/`;
      console.log(`workflow-monitor: already running at ${url}`);
      if (args.open) openBrowser(url);
      process.exit(0);
    }
    if (port - BASE_PORT >= 10) throw err;
    port++;
    server.listen(port, '127.0.0.1');
  });
  server.listen(port, '127.0.0.1', () => {
    const url = `http://127.0.0.1:${server.address().port}/`;
    writePid({ pid: process.pid, port: server.address().port, url });
    console.log(`workflow-monitor: ${url}  (project: ${ROOT})`);
    if (args.open) openBrowser(url);
  });
  const cleanup = () => {
    const info = readJson(PID_FILE, null);
    if (info && info.pid === process.pid) fs.rmSync(PID_FILE, { force: true });
    process.exit(0);
  };
  process.on('SIGTERM', cleanup);
  process.on('SIGINT', cleanup);
}

function writePid(info) {
  try {
    fs.mkdirSync(RUNTIME, { recursive: true });
    fs.writeFileSync(PID_FILE, JSON.stringify(info));
  } catch {}
}

function ping(port) {
  return new Promise((resolve) => {
    const req = http.get({ host: '127.0.0.1', port, path: '/api/ping', headers: { host: `127.0.0.1:${port}` }, timeout: 800 }, (res) => {
      let body = '';
      res.on('data', (c) => (body += c));
      res.on('end', () => {
        try {
          resolve(JSON.parse(body));
        } catch {
          resolve(null);
        }
      });
    });
    req.on('error', () => resolve(null));
    req.on('timeout', () => {
      req.destroy();
      resolve(null);
    });
  });
}

function json(res, data) {
  res.writeHead(200, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' });
  res.end(JSON.stringify(data));
}
