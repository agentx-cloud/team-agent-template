# Team Agent Standard

One standard way for the whole team to use AI coding agents — planner, dev,
QA, security, reviewer, devops, docs — across **OpenCode, Claude Code, Codex,
Antigravity CLI (`agy`), and DSH**, on desktop, CLI, and VS Code.

You do **not** need to build your own agent app. This repo *is* the standard:
copy it (or its folders below) into your project, sign in to your tools once,
and every teammate gets the same agents, permissions, skills, and workflow.

## How it works (the one idea)

Tools don't share chat history. They share **files in git**:

| Shared file | What it is |
|---|---|
| `AGENTS.md` | The rulebook every tool reads (workflow, hard rules) |
| `.agents/skills/*/SKILL.md` | Reusable skills — read natively by OpenCode, Codex, Antigravity, DSH; Claude via generated stubs |
| `.opencode/agents/*.md` | Canonical agent prompts + permissions (this is the source to edit) |
| `.claude/agents/`, `.codex/agents/`, `.agents/agents/` | **Generated** adapters of the same prompts for Claude / Codex / Antigravity |
| `docs/plans/` + `docs/handoffs/` | The shared memory between agents and tools mid-task |

Edit the canonical files, run `python3 scripts/sync-adapters.py`, commit.
Done — every tool picks it up.

## Roles

| Agent | Mode | Can edit code | Shell | Job |
|---|---|---|---|---|
| `lead` | primary (default) | yes | push = ask | orchestrates, delegates, PR summary |
| `orchestrator` | primary/subagent | docs/handoffs only | git read-only | runs the full pipeline via native subagents |
| `planner` | primary/subagent | no (plans only) | git read-only | plan + acceptance criteria |
| `dev` | primary | yes | tests yes, push/deploy = ask | implements the plan |
| `qa` | subagent | no | test commands only | verifies criteria, QA report |
| `security` | subagent | no | scanners only | secrets/deps/injection/auth audit |
| `reviewer` | subagent | no | git read-only | diff vs plan review |
| `devops` | primary/subagent | infra/CI files | deploy/apply = ask | pipelines, releases |
| `docs` | subagent | Markdown only | no | README/docs/changelog |

Built-in OpenCode agents `build`, `plan`, `general`, `explore` still exist;
`/qa`, `/security`, `/review` commands run the read-only subagents above.

Workflow: `planner → dev → qa → security → reviewer → lead approves PR → devops`.
Slash commands mirror it: `/plan`, `/dev`, `/qa`, `/security`, `/review`, `/ship`.

### One parent, native subagents

A normal multi-step task starts in `lead`/`orchestrator` and spawns each role
as a **native subagent in the same session** (see the
`in-session-orchestration` skill). It does not shell out to a wrapper command:

| Tool | Parent spawns roles with | Role files |
|---|---|---|
| OpenCode | `subagent`/task delegation tool | `.opencode/agents/*.md` |
| Claude Code | `Agent` tool / `@<role>` | `.claude/agents/*.md` |
| Codex CLI | native subagent spawn; inspect with `/subagents` | `.codex/agents/*.toml` |
| Antigravity (`agy`) | `invoke_subagent` | `.agents/agents/*.md` |
| DSH | profile subagents when available | DSH profile |

Headless `scripts/orchestrate.py` / `orchestra run` is the separate CI mode.

## Setup per surface

### OpenCode — CLI / Desktop / VS Code (team standard)

```bash
# once: install OpenCode, then in this repo (or your project copy)
opencode auth login            # sign in to your provider(s)
opencode models                # see ids you can pin per role (docs/models.md)
opencode                       # TUI; default agent = lead
```

- **Desktop app:** install from opencode.ai/desktop — same config/sessions.
- **VS Code:** install the recommended extension (`sst-dev.opencode`, prompted
  via `.vscode/extensions.json`) or use the integrated terminal. Test on one
  machine first.
- **Web/mobile/scripts:** same background service; `opencode serve`, `opencode run`,
  or the SDK/`@opencode/client` if you later build your own UI.

### Claude Code

```bash
claude auth login
claude            # loads CLAUDE.md -> @AGENTS.md, .claude/agents/*, .claude/skills/*
```

Adapters in `.claude/` are generated from `.opencode/agents/` +
`.agents/skills/` — never hand-edit them.

### Codex CLI

```bash
codex login
codex             # loads AGENTS.md, .agents/skills/, .codex/agents/*.toml
```

Just type the task: `AGENTS.md` routes multi-step work to the
lead/orchestrator and the `in-session-orchestration` skill, which delegates
planner -> dev -> qa -> security -> reviewer to Codex subagents (project
agents from `.codex/agents/*.toml`). Verify with `/skills` (look for
`in-session-orchestration`) and `/subagents`; no external wrapper command is
needed. For a single role, ask for that role directly.

### Antigravity CLI (`agy`)

Install/sign in per <https://antigravity.google/docs/install>, then run `agy`
in the repo. It reads `AGENTS.md`, workspace `.agents/skills/`, and the
generated `.agents/agents/*.md` custom agents. Verify with `/agents` and
`/agy-customizations`. Details: `docs/integrations.md`.

### DSH — DeepSeek Harness (optional, developer preview)

```bash
npx @deepseek-ai/dsh web      # http://127.0.0.1:3080
```

Reads `AGENTS.md` + `.agents/skills/` as-is; add/check model providers in
Settings → Models. Treat as a trial/optional surface, not the standard's
single point of failure. Details: `docs/integrations.md`.

### T3 Code (optional control plane)

Install the desktop app or `t3` CLI (<https://t3.codes>), sign in to at
least one agent CLI on that machine, and T3 can drive Claude/Codex/OpenCode/
Antigravity/ACP agents with worktrees and phone approvals. Pilot on the
lead machine first — the template itself never depends on T3.

## Models

No model is hard-coded (team uses Claude + OpenAI/Codex + OpenCode/BYOK;
see `docs/models.md` for sign-in steps and the recommended per-role tier
mapping: strong model for lead/planner/security/dev, fast model for
qa/docs/explore). Provider examples from OpenCode docs:
`anthropic/claude-sonnet-5-5#high`, `openai/gpt-6.1-sol#high` — always copy
exact ids from your own `opencode models` output.

## Orchestrator — agents inside one agent (default)

Type a normal task and the **lead/orchestrator** runs the whole pipeline
inside the current CLI: it delegates each role to its own subagent
(planner -> dev -> qa -> security -> reviewer), enforces the gates from the
handoff, and stops before push for a human. Load the
`in-session-orchestration` skill for the protocol. This is the default in
OpenCode, Claude Code, Codex, and Antigravity — Codex discovers the role
agents in `.codex/agents/*.toml` and the skills in `.agents/skills/`, so no
separate wrapper command is needed. In OpenCode the same path is available
as `/orchestrate <task>`.

Headless/CI mode (optional, explicit): `scripts/orchestrate.py` drives
external OpenCode CLI processes with the same gates:

```bash
python3 scripts/orchestrate.py "Add rate limiting to login" --dry-run   # preview commands, run nothing
python3 scripts/orchestrate.py "Add rate limiting to login"             # plan>dev>qa>security>review>summary
python3 scripts/orchestrate.py "Add rate limiting to login" --from-step qa   # resume
```

Flags, exit codes, and other runners (Claude/Codex/`agy` experimental, DSH
guidance): `docs/orchestrator.md`.

## Custom endpoints — OpenAI-compatible & Anthropic (native)

Each tool has native endpoint config; keys stay in env vars / tool login,
never in git (`cp .env.example .env.local` per machine — the orchestrator
loads `.env.local` into its child CLIs automatically):

| Tool | Native config |
|---|---|
| OpenCode | `providers` in `opencode.jsonc`: package `@opencode/ai/providers/openai-compatible` (or `.../responses`) / `@opencode/ai/providers/anthropic-compatible`, `env: ["TEAM_API_KEY"]`, `settings.baseURL`; or built-in override `providers.anthropic.settings.baseURL` — copy from `providers.example.jsonc` |
| Claude Code | `ANTHROPIC_BASE_URL` + `ANTHROPIC_AUTH_TOKEN` (Bearer) or `ANTHROPIC_API_KEY` (x-api-key), shell / `~/.claude/settings.json` `env` block (`.claude/settings.example.json`) |
| Codex | User-level `~/.codex/config.toml`: `[model_providers.<id>] base_url/env_key/wire_api="responses"` (`.codex/config.example.toml`) — gateway must speak Responses API |
| DSH | Settings → Custom model API: protocol `openai-completions`/`openai-responses`/`anthropic-messages`, base URL, `apiKeyEnv` |
| Antigravity (`agy`) | Google model tiers only — no custom-endpoint setting; use the OpenCode/Codex/DSH orchestrator runners for gateway tasks |

Full guide + troubleshooting: `docs/providers-endpoints.md`.

## Install like a normal skill — `npx skills`

The five skills in `.agents/skills/` are standard Agent Skills, so any
agent can install them the normal way (verified against this repo):

```bash
# all 5 skills, all detected agents (project-level; writes skills-lock.json)
npx skills add agentx-cloud/team-agent-template --all

# one skill, one agent
npx skills add agentx-cloud/team-agent-template --skill qa-testing --agent opencode

# global (user-level: available in every project)
npx skills add agentx-cloud/team-agent-template --all -g

# preview discovery without installing anything
npx skills add agentx-cloud/team-agent-template --list
npx skills list && npx skills update && npx skills remove qa-testing
```

This installs into `.agents/skills/<name>/SKILL.md` (universal: OpenCode,
Codex, Antigravity/`agy`, Cursor, Copilot…) and symlinks/copies into
agent-specific dirs (e.g. `.claude/skills/` for Claude Code). Current
`skills` CLI needs Node ≥ 22.20. Listing: https://skills.sh/agentx-cloud/team-agent-template

> Scope note: `npx skills` installs **skills only**. The full team
> standard (role agents + permissions, slash commands, `AGENTS.md`, endpoint
> configs) is still the copy-into-project method below — the skills are the
> portable part that every tool reads natively.

## Bringing skills from Claude / an existing codebase

Already have skills in `~/.claude/skills`, a project's `.claude/skills`, or
any `<skill>/SKILL.md` folder tree? Import them into the canonical folder:

```bash
bash scripts/import-claude-skills.sh                    # auto-detect Claude skills
bash scripts/import-claude-skills.sh ~/old-project/.claude
bash scripts/import-claude-skills.sh ~/shared-skills --force
python3 scripts/sync-adapters.py && bash scripts/check-template.sh
```

> Note: "qais" in the original request was unclear. This template treats it
> as **skills from Claude/your codebase** (above). If Qais is a teammate or a
> specific tool/repo, hand its exported skills folder to the command above —
> or share the link and the template can grow a dedicated adapter. Nothing in
> the standard depends on that answer.

## Using it in a real project

```bash
# option A: start the project from this template (keep the folders, replace docs)
# option B: copy into an existing repo, then merge AGENTS.md with its rules
cp -R team-agent-template/.opencode team-agent-template/.agents \
      team-agent-template/.claude team-agent-template/.codex \
      team-agent-template/scripts team-agent-template/docs/process \
      team-agent-template/docs/handoffs team-agent-template/AGENTS.md \
      team-agent-template/CLAUDE.md team-agent-template/GEMINI.md \
      team-agent-template/opencode.jsonc team-agent-template/.vscode \
      team-agent-template/.mcp.json your-project/
```

Then adjust: (1) test commands named in the `qa` agent/`qa-testing` skill to
match the repo, (2) add your MCP servers (`.mcp.example.json`,
`.agents/mcp_config.example.json`, `opencode mcp add`), (3) fill
`docs/process/workflow.md` repo specifics if needed. Run
`bash scripts/check-template.sh` before committing template changes.

## Safety defaults baked in

- In **OpenCode**, planner / QA / security / reviewer are read-only **by
  permission design** (deny `edit` except the checker's own
  `docs/handoffs/**` report section, deny or allow-list `shell`, deny reading
  `.env*`/`*.key` except `.env.example`), not just by prompt. Reviewer can
  only append its verdict to the handoff, never edit source. Generated Claude
  adapters carry no write tool for those roles and Codex adapters set
  `sandbox_mode = "read-only"`; Antigravity adapters use sandboxed command
  execution. Other CLIs rely on their own permission config — where a CLI
  cannot enforce a role restriction, treat its checker roles as prompt-guided
  only.
- **Allowlisted shell runs one pattern per call**: chaining with `&&`, `;`,
  or `|` is denied by OpenCode. Agents are instructed to retry allowed
  commands as separate calls instead of treating shell as unavailable.
- When a checker CLI cannot write the handoff (Claude/Codex/Antigravity
  read-only sandboxes), the orchestrators (`scripts/orchestrate.py` and the
  `orchestra` app) capture the checker's own report tail + verdict from its
  output and append it to the handoff, keeping the role read-only.
- `git push`, deploys, `terraform apply`, force/destructive commands: **ask**
  (broadened patterns like `git*push*` in the OpenCode agents). Note shell
  allowlists are prefix patterns: running a repo's tests *executes that
  repo's code* — only run QA on code you trust, or in a sandbox.
- `.env*` / `*.key` edits denied globally; no secrets in git, ever
  (keys live in each tool's login/settings or env vars).
- Hard enterprise blocks (deny a provider/MCP/skill for everyone) belong in
  OpenCode managed/policies config — see opencode.ai/docs/policies.

## Verify / maintain

```bash
python3 scripts/sync-adapters.py                 # regenerate adapters
python3 scripts/sync-adapters.py --check         # drift check (in CI too)
bash scripts/check-template.sh                   # files, JSON, frontmatter, secrets scan
```

Docs: [OpenCode agents](https://opencode.ai/docs/agents/) ·
[skills](https://opencode.ai/docs/skills/) ·
[config](https://opencode.ai/docs/config/) ·
[commands](https://opencode.ai/docs/commands/) ·
[ACP](https://opencode.ai/docs/cli/acp/) ·
[AGENTS.md](https://agents.md/) · [T3 Code](https://github.com/pingdotgg/t3code) ·
[Antigravity docs](https://antigravity.google/docs/subagents/) ·
[DSH](https://github.com/deepseek-ai/deepseek-harness)
