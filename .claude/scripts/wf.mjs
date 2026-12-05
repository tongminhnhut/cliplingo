#!/usr/bin/env node
// Pipeline helper for /dev-workflow. Run from the project root:
//   node .claude/scripts/wf.mjs stage <TASK-ID> <stage> <start|done|skipped|gate|blocked> ["note"]
//   node .claude/scripts/wf.mjs checkpoint <TASK-ID> <stage> ["<type>(<scope>): <summary>"]
//   node .claude/scripts/wf.mjs final-check <TASK-ID>
// Every command appends an event to .dev-workflow/events.jsonl for /workflow-monitor.
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const STAGES = ['setup', 'analysis', 'architecture', 'implementation', 'tests', 'review', 'final-check', 'pr'];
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

function finalCheck([task]) {
  if (!task) fail('usage: final-check <TASK-ID>', 64);
  const steps = (config().finalCheck?.steps || []).filter(stepApplies);
  emit({ ev: 'Stage', task, stage: 'final-check', status: 'start', note: steps.map((s) => s.name).join(' · ') });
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
  emit({ ev: 'FinalCheck', task, ok: true, steps: results });
  emit({ ev: 'Stage', task, stage: 'final-check', status: 'done' });
  console.log('final-check: all steps passed');
}

const [cmd, ...args] = process.argv.slice(2);
const commands = { stage, checkpoint, 'final-check': finalCheck };
if (!commands[cmd]) fail('commands: stage | checkpoint | final-check', 64);
commands[cmd](args);
