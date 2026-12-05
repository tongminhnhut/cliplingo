---
name: workflow-monitor
description: Start, stop or check the local web dashboard (http://127.0.0.1:4317) that shows /dev-workflow tasks, stages, subagents, handoffs and live activity. Add "demo" to open it with sample data.
argument-hint: "[stop | status | demo | demo stop]"
disable-model-invocation: true
allowed-tools: Bash(node .claude/workflow-monitor/server.mjs *)
---

# Workflow monitor

Arguments: $ARGUMENTS

Run exactly one command from the project root, based on the arguments, then reply with one or two lines: the URL (or the stop/status result) and, for a start, that the page updates by itself while `/dev-workflow` runs in any Claude Code session of this project.

| Arguments | Command |
|---|---|
| (none) | `node .claude/workflow-monitor/server.mjs --detach --open` |
| `status` | `node .claude/workflow-monitor/server.mjs --status` |
| `stop` | `node .claude/workflow-monitor/server.mjs --stop` |
| `demo` | `node .claude/workflow-monitor/server.mjs --demo --detach --open` |
| `demo stop` | `node .claude/workflow-monitor/server.mjs --demo --stop` |

If the command fails because `node` is missing, tell the user the monitor needs Node.js 18+ and stop.

How it works, if the user asks: hooks in `.claude/settings.json` append every session, prompt, tool call and subagent start/stop to `.dev-workflow/events.jsonl`; `/dev-workflow` adds stage, checkpoint and final-check events through `.claude/scripts/wf.mjs`; the server joins those events with `docs/tasks/<TASK-ID>/{spec,plan,handoff,review}.md` and pushes updates to the page. It only listens on 127.0.0.1 and only reads files.
