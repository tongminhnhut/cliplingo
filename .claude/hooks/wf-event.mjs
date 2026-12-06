#!/usr/bin/env node
// Hook for every pipeline-relevant Claude Code event: appends one compact JSON line to
// .dev-workflow/events.jsonl so /workflow-monitor can show agents live.
// Must never block or fail the session: every error is swallowed and the exit code is always 0.
import fs from 'node:fs';
import path from 'node:path';

const MAX_BYTES = 20 * 1024 * 1024;
const TASK_RE = /\bTask\s+`?([A-Za-z][A-Za-z0-9]*-[A-Za-z0-9][\w.-]*)`?/;
const WORKFLOW_RE = /\/dev-workflow\s+(?:auto\s+)?`?([A-Za-z][A-Za-z0-9]*-[A-Za-z0-9][\w.-]*)`?/;

const clip = (s, n) => (typeof s === 'string' ? (s.length > n ? `${s.slice(0, n)}…` : s) : undefined);

function taskFrom(text) {
  if (typeof text !== 'string') return undefined;
  return (text.match(TASK_RE) || text.match(WORKFLOW_RE) || [])[1];
}

function summarizeInput(tool, input = {}) {
  switch (tool) {
    case 'Agent':
    case 'Task':
      return {
        agent: input.subagent_type || 'general-purpose',
        desc: clip(input.description, 160),
        prompt: clip(input.prompt, 800),
        bg: input.run_in_background === true || undefined,
      };
    case 'Bash':
      return { cmd: clip(input.command, 400), desc: clip(input.description, 160) };
    case 'Read':
    case 'Write':
    case 'Edit':
    case 'NotebookEdit':
      return { file: input.file_path || input.notebook_path };
    case 'Glob':
    case 'Grep':
      return { pattern: clip(input.pattern, 160), path: input.path };
    case 'Skill':
      return { skill: input.skill, args: clip(input.args, 200) };
    case 'WebFetch':
      return { url: clip(input.url, 200) };
    default:
      return { keys: Object.keys(input || {}).slice(0, 8) };
  }
}

function summarizeResponse(tool, r) {
  if (r == null) return undefined;
  if (typeof r === 'string') return { text: clip(r, 400) };
  const out = {};
  for (const [k, v] of Object.entries(r)) {
    if (typeof v === 'number' && /total|duration|tokens|count|code/i.test(k)) out[k] = v;
    if (typeof v === 'boolean' && /interrupted|error|success/i.test(k)) out[k] = v;
  }
  if (tool === 'Bash' && r.stderr) out.stderr = clip(String(r.stderr), 400);
  if (tool === 'Agent' || tool === 'Task') {
    const text = Array.isArray(r.content)
      ? r.content.map((c) => (c && typeof c.text === 'string' ? c.text : '')).join('\n')
      : r.result || r.text;
    out.text = clip(text, 1200);
  }
  return out;
}

function record(e) {
  const rec = {
    ts: Date.now(),
    ev: e.hook_event_name,
    sid: e.session_id,
    aid: e.agent_id || undefined,
    atype: e.agent_type || undefined,
  };
  switch (e.hook_event_name) {
    case 'SessionStart':
      rec.source = e.source;
      break;
    case 'UserPromptSubmit':
      rec.prompt = clip(e.prompt, 400);
      rec.task = taskFrom(e.prompt);
      break;
    case 'PreToolUse':
      rec.tool = e.tool_name;
      rec.tuid = e.tool_use_id;
      rec.in = summarizeInput(e.tool_name, e.tool_input);
      if (e.tool_name === 'Agent' || e.tool_name === 'Task') rec.task = taskFrom(e.tool_input && e.tool_input.prompt);
      break;
    case 'PostToolUse':
      rec.tool = e.tool_name;
      rec.tuid = e.tool_use_id;
      rec.out = summarizeResponse(e.tool_name, e.tool_response);
      break;
    case 'PostToolUseFailure':
      rec.tool = e.tool_name;
      rec.tuid = e.tool_use_id;
      rec.err = clip(typeof e.error === 'string' ? e.error : JSON.stringify(e.error), 400);
      break;
    case 'SubagentStop':
      rec.msg = clip(e.last_assistant_message, 1200);
      break;
    case 'Notification':
      rec.msg = clip(e.message, 300);
      break;
    default:
      break;
  }
  return rec;
}

try {
  const raw = fs.readFileSync(0, 'utf8');
  const e = JSON.parse(raw);
  const root = process.env.CLAUDE_PROJECT_DIR || e.cwd || process.cwd();
  const dir = path.join(root, '.dev-workflow');
  const file = path.join(dir, 'events.jsonl');
  fs.mkdirSync(dir, { recursive: true });
  try {
    if (fs.statSync(file).size > MAX_BYTES) fs.renameSync(file, path.join(dir, 'events.1.jsonl'));
  } catch {
    // no file yet
  }
  fs.appendFileSync(file, `${JSON.stringify(record(e))}\n`);
} catch {
  // never interfere with the session
}
process.exit(0);
