#!/usr/bin/env node
// SessionStart: warn when the flutter-claude-kit on this machine is newer than the copy installed in this project.
// Reads ~/.flutter-claude-kit/projects.json (written by the installer) for the kit location. Silent on any problem.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

try {
  const root = process.env.CLAUDE_PROJECT_DIR || process.cwd();
  const installed = fs.readFileSync(path.join(root, '.claude', '.kit-version'), 'utf8').trim();
  const reg = JSON.parse(fs.readFileSync(path.join(os.homedir(), '.flutter-claude-kit', 'projects.json'), 'utf8'));
  const latest = fs.readFileSync(path.join(reg.kitDir, 'VERSION'), 'utf8').trim();
  const num = (v) => v.split('.').map((n) => Number.parseInt(n, 10) || 0);
  const [a, b] = [num(latest), num(installed)];
  const firstDiff = [0, 1, 2].find((i) => (a[i] ?? 0) !== (b[i] ?? 0));
  const newer = firstDiff !== undefined && (a[firstDiff] ?? 0) > (b[firstDiff] ?? 0);
  if (newer) {
    const msg = `flutter-claude-kit ${latest} is available (this project has ${installed}). Run /install-flutter-kit to update it (backups are kept in .claude/.kit-backup/).`;
    process.stdout.write(`${JSON.stringify({ systemMessage: msg, hookSpecificOutput: { hookEventName: 'SessionStart', additionalContext: msg } })}\n`);
  }
} catch {
  // never break a session because of the version check
}
