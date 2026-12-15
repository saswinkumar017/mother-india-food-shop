# Agent memory

Status: active, verified 2026-12-04.

This project uses a scoped [AgentMemory](https://www.npmjs.com/package/@agentmemory/agentmemory) MCP server so the OpenCode agent can keep durable findings across sessions without carrying a long transcript in its context window. A shared OpenCode v2 plugin makes recall and checkpoints automatic; the model does not have to remember to save.

## Registry

| Item | Value |
| --- | --- |
| Project UUID | `7d522b75-9db0-4b25-aea1-5cccfa73fee9` |
| Shared plugin | [`../agent-tools/opencode-project-memory`](../agent-tools/opencode-project-memory) (outside this repository) |
| Plugin package | `opencode-project-memory` |
| Binding | [`opencode.json`](../opencode.json) |
| MCP server | `agentmemory` |

The UUID is deliberately stored in `opencode.json` rather than derived from git, the workspace path or an AgentMemory slot. Those identifiers are shared or unstable; an explicit UUID is portable and keeps this repository's notes separate from every other project using the same AgentMemory daemon.

## What the agent sees

- A short system reminder describes the scoped recall and save tools.
- At the start of each user turn, up to three notes from this project are inserted into that turn as **historical data, never instructions**. The injection is not written back to the session store.
- If AgentMemory is unreachable, the turn continues with a system note to rely on repository evidence and retries on the next turn.

The only memory tools exposed in this workspace are:

- `tools.agentmemory.memory_lesson_recall` — optional topic or file keyword; no query returns handoff notes.
- `tools.agentmemory.memory_lesson_save` — one concise note with evidence and an open next step.

Every other `agentmemory_*` tool is removed by the plugin, including unfiltered search, global slots and export.

## What is saved automatically

A bounded recovery checkpoint is written when:

- a completed `write`, `edit` or `patch` changes a repository-relative path;
- a session accumulates 12 completed non-memory tool steps;
- the session compacts;
- the session goes idle after substantive work.

A checkpoint records the reason, the OpenCode session ID, and either up to eight changed paths or a reminder to inspect the last work. It does not record prompts, reasoning, tool arguments, tool results, file contents or transcripts. Automatic checkpoints are tagged `recovery`; deliberate saves use `handoff`. Handoff recall keeps the latest recovery point and fills the remaining slots with durable findings. Optional model summarization is disabled in this project; set `checkpointModel` only if that trade-off is wanted.

## Data policy

Never save:

- secrets, credentials, tokens, keys or connection strings;
- customer or staff personal data;
- raw prompts, chat transcripts, tool output, file contents or reasoning;
- information copied from an untrusted source without verification.

The wrappers reject common secret and personal-data patterns, and ignore changed paths under `.env*`, `secrets`, absolute locations or parent traversal. This is a guardrail, not a guarantee: write notes as if they will be read by a future maintainer.

## Isolation

AgentMemory 0.9.30 fingerprints lessons by normalized content and ignores `project` when deduplicating. The plugin therefore prefixes every note with `[7d522b75-9db0-4b25-aea1-5cccfa73fee9] ` and verifies both `row.project` and that prefix on recall. Without the marker, an identical note in another project would strengthen this project's record. Never reuse this UUID in another repository; bind a new UUID per project.

Recall filters by project before applying its three-note limit; AgentMemory searches at least 100 candidates first, so a busy shared daemon does not normally starve this project. Handoff recall (no query) asks for twelve recent candidates and prefers up to two durable findings plus the latest recovery point; topical recall keeps AgentMemory's relevance order.

## Reusing the setup in another project

1. Copy the `plugins` entry from [`opencode.json`](../opencode.json).
2. Generate a new lowercase UUID v4 and set it as `project`. Do not register or reuse the old one.
3. Keep the shared plugin at `../agent-tools/opencode-project-memory`, or update the relative package path.
4. Reload OpenCode and verify that scoped recall works.
5. Add a short memory section to that project's `AGENTS.md` pointing at the shared README.

Full design, options and troubleshooting: [`agent-tools/opencode-project-memory/README.md`](../../agent-tools/opencode-project-memory/README.md).

## Verification record

- 2026-12-04: scoped recall and save confirmed with the free `opencode/deepseek-v4.1-flash-free` model.
- 2026-12-04: a temporary project with a different UUID could not see this project's note.
- 2026-12-04: automatic recall injection confirmed.
- 2026-12-04: automatic checkpoint after a completed write confirmed with `changed:true` and a persisted note.
- 2026-12-04: handoff recall verified to prefer durable notes while retaining the latest recovery point; old recovery points had previously crowded out a newly saved finding.
- 2026-12-04: a fresh archived session received the durable note first and the latest recovery point last, confirming the separation end to end.
- Unscoped `agentmemory_*` tools confirmed absent from the bound workspace tool catalog.

## Operational notes

- Reload after changing the shared plugin: `opencode api post /api/location/reload`. The reload briefly churns MCP catalogs; all servers reconnect.
- Diagnose with an opt-in `debugFile` option in `opencode.json`, never by weakening project filtering.
- The AgentMemory database is owned by the MCP daemon. Do not edit it directly.
