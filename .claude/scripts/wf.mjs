#!/usr/bin/env node
// Pipeline helper for /dev-workflow. Run from the project root:
//   node .claude/scripts/wf.mjs stage <TASK-ID> <stage> <start|done|skipped|gate|blocked> ["note"]
//   node .claude/scripts/wf.mjs checkpoint <TASK-ID> <stage> ["<type>(<scope>): <summary>"]
//   node .claude/scripts/wf.mjs final-check <TASK-ID> [--full]   (default: only tests of changed code, no build)
//   node .claude/scripts/wf.mjs changed-tests [--run] [--since <ref>]   (lists, or runs, the tests that cover the changed code)
// Every command appends an event to .dev-workflow/events.jsonl for /workflow-monitor.
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const STAGES = ['setup', 'analysis', 'architecture', 'implementation', 'tests', 'review', 'final-check', 'pr', 'rework'];
const STATUSES = ['start', 'done', 'skipped', 'gate', 'blocked'];
const SECRET_RE =
  /(^|\/)(\.env(\..*)?|key\.properties|.*\.(jks|keystore|p12|pem|mobileprovision)|google-services\.json|GoogleService-Info\.plist|config\/(prod|staging)\.json)$/i;

process.chdir(ROOT);
const env = { ...process.env };
const fvmBin = pinnedFlutterBin();
if (fvmBin) env.PATH = `${fvmBin}${path.delimiter}${env.PATH}`;

// Same lookup as .claude/hooks/use-fvm.sh: .fvm/ first, then the FVM cache (fresh clones, worktrees).
function pinnedFlutterBin() {
  let version;
  try {
    version = JSON.parse(fs.readFileSync(path.join(ROOT, '.fvmrc'), 'utf8')).flutter;
  } catch {
    return null;
  }
  const home = process.env.HOME || process.env.USERPROFILE || '';
  const candidates = [path.join(ROOT, '.fvm', 'flutter_sdk', 'bin'), path.join(process.env.FVM_CACHE_PATH || path.join(home, 'fvm'), 'versions', String(version), 'bin')];
  return candidates.find((p) => fs.existsSync(p)) || null;
}

function config() {
  try {
    return JSON.parse(fs.readFileSync(path.join(ROOT, '.claude', 'dev-workflow.json'), 'utf8'));
  } catch {
    return {};
  }
}

function emit(event) {
  try {
    fs.mkdirSync(path.join(ROOT, '.dev-workflow'), { recursive: true });
    fs.appendFileSync(path.join(ROOT, '.dev-workflow', 'events.jsonl'), `${JSON.stringify({ ts: Date.now(), ...event })}\n`);
  } catch {
    // monitoring must never break the pipeline
  }
}

function git(args) {
  const r = spawnSync('git', args, { encoding: 'utf8', env });
  return { ok: r.status === 0, out: (r.stdout || '').trim(), err: (r.stderr || '').trim() };
}

function fail(msg, code = 1) {
  console.error(`wf: ${msg}`);
  process.exit(code);
}

function stage([task, name, status, note]) {
  if (!task || !STAGES.includes(name) || !STATUSES.includes(status)) {
    fail(`usage: stage <TASK-ID> <${STAGES.join('|')}> <${STATUSES.join('|')}> ["note"]`, 64);
  }
  emit({ ev: 'Stage', task, stage: name, status, note });
  console.log(`stage ${name}: ${status}`);
}

function checkpoint([task, name, message]) {
  if (!task || !name) fail('usage: checkpoint <TASK-ID> <stage> ["<type>(<scope>): <summary>"]', 64);
  const cfg = config();
  if (cfg.checkpointCommits === false) return console.log('checkpoint: disabled in .claude/dev-workflow.json');
  if (!git(['rev-parse', '--is-inside-work-tree']).ok) fail('not a git repository');

  const branch = git(['branch', '--show-current']).out;
  if (branch === (cfg.defaultBranch || 'main')) fail(`refusing to commit on the default branch "${branch}"`, 2);

  const changed = git(['status', '--porcelain', '--untracked-files=all']).out.split('\n').filter(Boolean)
    .map((l) => l.slice(3).replace(/^"|"$/g, '').split(' -> ').pop());
  if (changed.length === 0) {
    emit({ ev: 'Checkpoint', task, stage: name, skipped: true });
    return console.log('checkpoint: nothing to commit');
  }
  const secrets = changed.filter((f) => SECRET_RE.test(f));
  if (secrets.length) fail(`refusing to commit secret-like files (add them to .gitignore): ${secrets.join(', ')}`, 3);

  const subject = message || `chore(${task}): ${name} checkpoint`;
  const body = [subject, '', `Task: ${task} · stage: ${name}`];
  if (cfg.commitTrailer) body.push('', cfg.commitTrailer);

  const add = git(['add', '-A']);
  if (!add.ok) fail(`git add failed: ${add.err}`);
  const commit = git(['commit', '-m', body.join('\n')]);
  if (!commit.ok) fail(`git commit failed: ${commit.err || commit.out}`);
  const sha = git(['rev-parse', '--short', 'HEAD']).out;
  emit({ ev: 'Checkpoint', task, stage: name, sha, files: changed.length, subject });
  console.log(`checkpoint ${sha}: ${subject} (${changed.length} files)`);
}

function stepApplies(step) {
  if (step.ifFile && !step.ifFile.every((f) => fs.existsSync(path.join(ROOT, f)))) return false;
  if (step.ifPubspec) {
    try {
      if (!fs.readFileSync(path.join(ROOT, 'pubspec.yaml'), 'utf8').includes(step.ifPubspec)) return false;
    } catch {
      return false;
    }
  }
  return true;
}

// Tests that cover what this ticket changed: changed *_test.dart files plus the
// test/<same path>_test.dart of every changed lib/ file. `--since <ref>` narrows the base.
function changedTestFiles(since) {
  const base = since || config().defaultBranch || 'main';
  const names = new Set();
  const add = (r) => r.out.split('\n').filter(Boolean).forEach((f) => names.add(f));
  add(git(['diff', '--name-only', `${base}...HEAD`]));
  add(git(['diff', '--name-only', 'HEAD']));
  add(git(['ls-files', '--others', '--exclude-standard']));
  const tests = new Set();
  for (const f of names) {
    if (!f.endsWith('.dart') || f.endsWith('.g.dart')) continue;
    if (f.startsWith('test/') && f.endsWith('_test.dart')) tests.add(f);
    else if (f.startsWith('lib/')) tests.add(`test/${f.slice(4).replace(/\.dart$/, '_test.dart')}`);
  }
  return [...tests].filter((t) => fs.existsSync(path.join(ROOT, t))).sort();
}

function optValue(args, flag) {
  const i = args.indexOf(flag);
  return i >= 0 ? args[i + 1] : undefined;
}

function changedTests(args) {
  const files = changedTestFiles(optValue(args, '--since'));
  if (!args.includes('--run')) {
    console.log(files.join('\n'));
    return;
  }
  if (!files.length) {
    console.log('changed-tests: no tests map to the changed code, nothing to run');
    return;
  }
  console.log(`changed-tests: running ${files.length} test file(s)`);
  const r = spawnSync('flutter', ['test', ...files], { stdio: 'inherit', env });
  process.exit(r.status ?? 1);
}

function finalCheck(args) {
  const task = args.find((a) => !a.startsWith('--'));
  const full = args.includes('--full');
  if (!task) fail('usage: final-check <TASK-ID> [--full]', 64);
  const scoped = changedTestFiles();
  const steps = (config().finalCheck?.steps || [])
    .filter(stepApplies)
    .filter((s) => full || !s.fullOnly)
    .map((s) => {
      if (full || s.scope !== 'changed') return s;
      return scoped.length ? { ...s, cmd: `flutter test ${scoped.join(' ')}`, name: `${s.name} (${scoped.length} changed)` } : null;
    })
    .filter(Boolean);
  emit({ ev: 'Stage', task, stage: 'final-check', status: 'start', note: `${full ? 'full' : 'changed only'}: ${steps.map((s) => s.name).join(' · ')}` });
  const results = [];
  for (const step of steps) {
    const started = Date.now();
    process.stdout.write(`▶ ${step.name}: ${step.cmd}\n`);
    const r = spawnSync(step.cmd, { shell: true, encoding: 'utf8', env, maxBuffer: 64 * 1024 * 1024 });
    const ok = r.status === 0;
    results.push({ name: step.name, ok, ms: Date.now() - started });
    if (!ok) {
      const tail = `${r.stdout || ''}${r.stderr || ''}`.trim().split('\n').slice(-60).join('\n');
      console.log(`✖ ${step.name} failed\n${tail}`);
      emit({ ev: 'FinalCheck', task, ok: false, failed: step.name, steps: results, tail: tail.slice(-1500) });
      emit({ ev: 'Stage', task, stage: 'final-check', status: 'blocked', note: `${step.name} failed` });
      process.exit(1);
    }
    console.log(`✔ ${step.name} (${((Date.now() - started) / 1000).toFixed(1)}s)`);
  }
  if (!full && !scoped.length) console.log('(no tests map to the changed code — test step skipped)');
  emit({ ev: 'FinalCheck', task, ok: true, steps: results });
  emit({ ev: 'Stage', task, stage: 'final-check', status: 'done' });
  console.log(`final-check${full ? ' (full)' : ''}: all steps passed`);
}

const [cmd, ...args] = process.argv.slice(2);
const commands = { stage, checkpoint, 'final-check': finalCheck, 'changed-tests': changedTests };
if (!commands[cmd]) fail('commands: stage | checkpoint | final-check | changed-tests', 64);
commands[cmd](args);
