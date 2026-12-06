#!/usr/bin/env node
// Pipeline helper for /dev-workflow. Run from the project root:
//   node .claude/scripts/wf.mjs stage <TASK-ID> <stage> <start|done|skipped|gate|blocked> ["note"]
//   node .claude/scripts/wf.mjs checkpoint <TASK-ID> <stage> ["<type>(<scope>): <summary>"]
//   node .claude/scripts/wf.mjs final-check <TASK-ID> [--full | --no-tests]   (default: tests of changed code only, no build)
//   node .claude/scripts/wf.mjs changed-tests [--run] [--since <ref>]   (lists, or runs, the tests that cover the changed code)
//   node .claude/scripts/wf.mjs emulator <TASK-ID> [android|ios]
// Every command appends an event to .dev-workflow/events.jsonl for /workflow-monitor.
import fs from 'node:fs';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const STAGES = ['setup', 'analysis', 'architecture', 'implementation', 'tests', 'final-check', 'emulator', 'review', 'pr', 'rework'];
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
  const noTests = args.includes('--no-tests');
  if (!task) fail('usage: final-check <TASK-ID> [--full | --no-tests]', 64);
  const scoped = changedTestFiles();
  const steps = (config().finalCheck?.steps || [])
    .filter(stepApplies)
    .filter((s) => full || !(s.fullOnly ?? s.name === 'build'))
    .filter((s) => !(noTests && s.name === 'test'))
    .map((s) => {
      if (full || (s.scope ?? (s.name === 'test' ? 'changed' : '')) !== 'changed') return s;
      return scoped.length ? { ...s, cmd: `flutter test ${scoped.join(' ')}`, name: `${s.name} (${scoped.length} changed)` } : null;
    })
    .filter(Boolean);
  emit({ ev: 'Stage', task, stage: 'final-check', status: 'start', note: `${full ? 'full' : noTests ? 'no tests' : 'changed only'}: ${steps.map((s) => s.name).join(' · ')}` });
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
  if (!full && !noTests && !scoped.length) console.log('(no tests map to the changed code — test step skipped)');
  emit({ ev: 'FinalCheck', task, ok: true, steps: results });
  emit({ ev: 'Stage', task, stage: 'final-check', status: 'done' });
  console.log(`final-check${full ? ' (full)' : ''}: all steps passed`);
}

// ---------- emulator: build, install and open the app on an emulator / simulator ----------
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

// The machine, not the code: missing AVD/simulator, broken system image, emulator that will not boot.
class EnvError extends Error {}

function processGone(pid) {
  const r = spawnSync('ps', ['-o', 'stat=', '-p', String(pid)], { encoding: 'utf8' });
  const stat = (r.stdout || '').trim();
  return !stat || stat.startsWith('Z');
}
const tailOf = (text, n = 60) => String(text || '').trim().split('\n').slice(-n).join('\n');

function sh(cmd, args, opts = {}) {
  const r = spawnSync(cmd, args, { encoding: 'utf8', env, maxBuffer: 64 * 1024 * 1024, ...opts });
  return { ok: r.status === 0, stdout: r.stdout || '', stderr: r.stderr || '', error: r.error };
}

function flutterDevices() {
  const r = sh('flutter', ['devices', '--machine']);
  const start = r.stdout.indexOf('[');
  try {
    return start < 0 ? [] : JSON.parse(r.stdout.slice(start));
  } catch {
    return [];
  }
}

const PLATFORMS = {
  android: {
    match: (d) => String(d.targetPlatform || '').startsWith('android') && d.emulator === true,
    pick: (list) => list[0],
    boot(cfg) {
      const r = sh('flutter', ['emulators']);
      const avds = r.stdout.split('\n').filter((l) => / • /.test(l) && /android\s*$/i.test(l)).map((l) => l.split(' • ')[0].trim());
      const avd = cfg.android?.avd || avds[0];
      if (!avd) throw new EnvError('no Android emulator (AVD) found: create one in Android Studio > Device Manager or with `flutter emulators --create`');
      const home = process.env.HOME || '';
      const sdk = [process.env.ANDROID_HOME, process.env.ANDROID_SDK_ROOT, path.join(home, 'Library', 'Android', 'sdk'), path.join(home, 'Android', 'Sdk')].find((d) => d && fs.existsSync(path.join(d, 'emulator', 'emulator')));
      if (!sdk) {
        const launch = sh('flutter', ['emulators', '--launch', avd], { timeout: 90000 });
        const out = `${launch.stdout}${launch.stderr}`;
        if (!launch.ok || /exited with code/i.test(out)) throw new EnvError(`AVD ${avd} did not start:\n${tailOf(out, 15)}`);
        return { label: `AVD ${avd}` };
      }
      const dir = path.join(ROOT, '.dev-workflow');
      fs.mkdirSync(dir, { recursive: true });
      const log = path.join(dir, 'emulator-android.log');
      const fd = fs.openSync(log, 'w');
      const child = spawn(path.join(sdk, 'emulator', 'emulator'), ['-avd', avd, '-no-snapshot-save'], { env, detached: true, stdio: ['ignore', fd, fd] });
      child.unref();
      fs.closeSync(fd);
      return { label: `AVD ${avd}`, pid: child.pid, log };
    },
    ready(id) {
      return sh('adb', ['-s', id, 'shell', 'getprop', 'sys.boot_completed']).stdout.trim() === '1';
    },
    screenshot(id, file) {
      const r = spawnSync('adb', ['-s', id, 'exec-out', 'screencap', '-p'], { env, maxBuffer: 64 * 1024 * 1024 });
      if (r.status !== 0 || !r.stdout?.length) return false;
      fs.writeFileSync(file, r.stdout);
      return true;
    },
  },
  ios: {
    match: (d) => d.targetPlatform === 'ios' && d.emulator === true,
    pick: (list, cfg) => (cfg.ios?.device ? list.find((d) => d.id === cfg.ios.device || d.name === cfg.ios.device) : list[0]),
    boot(cfg) {
      if (process.platform !== 'darwin') throw new EnvError('iOS Simulator needs macOS');
      const r = sh('xcrun', ['simctl', 'list', 'devices', 'available', '--json']);
      let all = [];
      try {
        const byRuntime = JSON.parse(r.stdout).devices || {};
        all = Object.keys(byRuntime).filter((k) => /iOS/i.test(k)).sort().reverse().flatMap((k) => byRuntime[k]);
      } catch {}
      const want = cfg.ios?.device;
      const dev = want ? all.find((d) => d.udid === want || d.name === want) : all.find((d) => /iPhone/.test(d.name)) || all[0];
      if (!dev) throw new EnvError(want ? `simulator "${want}" not found (xcrun simctl list devices available)` : 'no iOS simulator found: add one in Xcode > Window > Devices and Simulators');
      sh('xcrun', ['simctl', 'boot', dev.udid]);
      sh('open', ['-a', 'Simulator']);
      return { label: dev.name };
    },
    ready: () => true,
    screenshot(id, file) {
      return sh('xcrun', ['simctl', 'io', id, 'screenshot', file]).ok;
    },
  },
};

function runOnPlatform(task, platform, cfg) {
  const p = PLATFORMS[platform];
  const started = Date.now();
  const result = { ev: 'Emulator', task, platform };
  const done = (extra) => {
    Object.assign(result, { ms: Date.now() - started }, extra);
    emit(result);
    return result;
  };
  if (!fs.existsSync(path.join(ROOT, platform))) return done({ ok: true, skipped: `no ${platform}/ folder` });
  if (platform === 'ios' && process.platform !== 'darwin') return done({ ok: true, skipped: 'iOS needs macOS' });

  let dev = p.pick(flutterDevices().filter(p.match), cfg);
  try {
    if (!dev) {
      const boot = p.boot(cfg);
      const limit = (cfg.bootTimeoutSec || 240) * 1000;
      console.log(`… booting ${platform}: ${boot.label}`);
      let lastNote = Date.now();
      while (!dev && Date.now() - started < limit) {
        sleep(4000);
        if (boot.pid && processGone(boot.pid)) {
          const lines = (fs.readFileSync(boot.log, 'utf8').match(/^.*(ERROR|FATAL|PANIC).*$/gm) || []).slice(-6).join('\n');
          throw new EnvError(`${boot.label} exited during startup:\n${lines || tailOf(fs.readFileSync(boot.log, 'utf8'), 10)}\nFix the AVD in Android Studio > Device Manager (e.g. re-download its system image) or pick another one in emulator.android.avd of .claude/dev-workflow.json.`);
        }
        dev = p.pick(flutterDevices().filter(p.match), cfg);
        if (!dev && Date.now() - lastNote > 30000) {
          console.log(`  still booting ${platform} (${Math.round((Date.now() - started) / 1000)}s)…`);
          lastNote = Date.now();
        }
      }
      if (!dev) throw new EnvError(`${platform} emulator did not come up within ${cfg.bootTimeoutSec || 240}s`);
    }
    while (!p.ready(dev.id) && Date.now() - started < (cfg.bootTimeoutSec || 240) * 1000) sleep(3000);
  } catch (e) {
    console.log(`✖ ${platform}: ${e.message}`);
    return done({ ok: false, env: e instanceof EnvError, tail: String(e.message).slice(-1500) });
  }

  console.log(`▶ ${platform}: flutter run -d ${dev.id} --no-resident ${cfg.runArgs || ''} (${dev.name})`);
  const r = spawnSync(`flutter run -d "${dev.id}" --no-resident ${cfg.runArgs || ''}`, { shell: true, encoding: 'utf8', env, maxBuffer: 64 * 1024 * 1024 });
  if (r.status !== 0) {
    const tail = tailOf(`${r.stdout || ''}${r.stderr || ''}`);
    console.log(`✖ ${platform} build/launch failed\n${tail}`);
    return done({ ok: false, device: dev.name, deviceId: dev.id, tail: tail.slice(-1500) });
  }

  let screenshot;
  if (cfg.screenshot !== false) {
    sleep((cfg.screenshotDelaySec ?? 5) * 1000);
    const dir = path.join(ROOT, '.dev-workflow', 'screens');
    fs.mkdirSync(dir, { recursive: true });
    const name = `${task.replace(/[^\w.-]/g, '_')}-${platform}-${Date.now()}.png`;
    if (p.screenshot(dev.id, path.join(dir, name))) screenshot = name;
  }
  console.log(`✔ ${platform}: app launched on ${dev.name}${screenshot ? ` · screenshot .dev-workflow/screens/${screenshot}` : ''} (${((Date.now() - started) / 1000).toFixed(1)}s)`);
  return done({ ok: true, device: dev.name, deviceId: dev.id, screenshot });
}

function emulator([task, only]) {
  if (!task || (only && !PLATFORMS[only])) fail('usage: emulator <TASK-ID> [android|ios]', 64);
  const cfg = { platforms: ['android', 'ios'], runArgs: '--dart-define-from-file=config/dev.json', ...(config().emulator || {}) };
  if (cfg.runArgs.includes('config/dev.json') && !fs.existsSync(path.join(ROOT, 'config', 'dev.json'))) cfg.runArgs = cfg.runArgs.replace(/--dart-define-from-file=config\/dev\.json/, '').trim();
  const platforms = only ? [only] : cfg.platforms.filter((pl) => PLATFORMS[pl]);
  emit({ ev: 'Stage', task, stage: 'emulator', status: 'start', note: platforms.join(' · ') });
  const results = platforms.map((pl) => runOnPlatform(task, pl, cfg));
  const broken = results.filter((r) => !r.ok && !r.env);
  const unavailable = results.filter((r) => !r.ok && r.env);
  const ran = results.filter((r) => r.ok && !r.skipped);
  for (const r of results.filter((x) => x.skipped)) console.log(`- ${r.platform}: skipped (${r.skipped})`);
  if (broken.length) {
    emit({ ev: 'Stage', task, stage: 'emulator', status: 'blocked', note: `${broken.map((f) => f.platform).join(', ')} failed to build or launch` });
    process.exit(1);
  }
  if (unavailable.length && !ran.length) {
    emit({ ev: 'Stage', task, stage: 'emulator', status: 'blocked', note: `no usable emulator: ${unavailable.map((f) => f.platform).join(', ')}` });
    console.log('emulator: no emulator/simulator could be started (environment problem, not the code)');
    process.exit(2);
  }
  const warn = unavailable.length ? ` · ${unavailable.map((f) => f.platform).join(', ')} unavailable` : '';
  emit({ ev: 'Stage', task, stage: 'emulator', status: ran.length ? 'done' : 'skipped', note: `${ran.map((r) => `${r.platform}: ${r.device}`).join(' · ')}${warn}` });
  console.log(ran.length ? `emulator: app runs on ${ran.map((r) => r.platform).join(' and ')}${warn ? ` (warning:${warn.slice(2)} — see above)` : ''}` : 'emulator: nothing to run');
}

const [cmd, ...args] = process.argv.slice(2);
const commands = { stage, checkpoint, 'final-check': finalCheck, 'changed-tests': changedTests, emulator };
if (!commands[cmd]) fail('commands: stage | checkpoint | final-check | changed-tests | emulator', 64);
commands[cmd](args);
