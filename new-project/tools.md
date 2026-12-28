# Tools

## Code quality

| Tool | Setup |
| --- | --- |
| Pint | [pint.json](pint.json): PSR-12 plus strict types, ordered imports and class elements |
| PHPStan with Larastan | Level 8, strict rules, deprecation rules. It analyses `tests/` too |
| Deptrac | Rules from [architecture.md](architecture.md), with `--report-uncovered --fail-on-uncovered` |
| ESLint | Type-checked rules, import order, hooks, `jsx-a11y`, no unused imports |
| Prettier | Single quotes, organised imports, sorted Tailwind classes |
| TypeScript | `strict`, `noEmit`, `moduleResolution: bundler`, the `@/*` alias. `yarn build` runs `tsc` first |

PHPStan options worth turning on from the start:

- `checkMissingOverrideMethodAttribute`: every override carries `#[Override]`.
- `checkMissingCallableSignature` and `checkBenevolentUnionTypes`.
- `checkTooWideReturnTypesInProtectedAndPublicMethods`.
- `reportIgnoresWithoutComments`: each ignore names its identifier and gives a reason.
- `reportUnmatchedIgnoredErrors`: a stale ignore fails.

Never put `class.notFound` in a baseline. It is always a bug.

## Pre-commit hooks

Use the `pre-commit` framework and pin each remote hook to a commit hash. Check only the staged files:

1. Pint, ESLint and Prettier in check mode.
2. PHPStan on the staged PHP files. Run the full analysis before a merge, because a changed signature can break another file.
3. Gitleaks for secrets.
4. Actionlint and ShellCheck for workflows and scripts.
5. Merge-conflict markers.
6. A check that a migration of existing rows records its row count and measured run time.

## Tests

Pest for PHP, with its browser plugin on Playwright, and Vitest with Testing Library for React. The layers, the guarded
runner and the coverage checks are in [testing.md](testing.md).

## CI

One gate job requires all the others, and branch protection requires that gate:

1. The pre-commit hooks on the changed files.
2. Type check and frontend build. Upload the assets once for the browser jobs.
3. PHPStan, Deptrac and type coverage.
4. `composer audit` and the JavaScript audit.
5. Backend tests in shards, with coverage.
6. Frontend tests with coverage.
7. Browser smoke and E2E tests.
8. Gitleaks on the new commits.

Pin every action to a commit hash. Use Dependabot for Composer, npm and GitHub Actions.

## Monitoring

| Question | Tool |
| --- | --- |
| Are the queues and workers healthy? | Horizon, for admins only |
| Are the database, Redis, disk and scheduler healthy now? | `spatie/laravel-health` on an admin-only page, with alerts by mail |
| What did the code log? | Log Viewer, for admins only |
| What happens in one local request? | Telescope, in local development only |
| Is the site or the scheduler down? | An uptime service outside the server |

Three mistakes to avoid:

- The health checks run from the scheduler, so they cannot report that the scheduler stopped. An external service that
  expects a regular ping can.
- The heartbeat must run more often than its maximum age: every minute for a limit of 5 minutes.
- Health limits its mails to one per period, for all checks together. The setting is in minutes: 60 is one hour.

## AI tooling

| Part | Purpose |
| --- | --- |
| `AGENTS.md`, with `CLAUDE.md` as a link to it | Commands, gates and the rules that apply everywhere |
| `.ai/rules/` with an index of path patterns | Rules that an agent reads only for the files it changes. See [ai-rules.md](ai-rules.md) |
| `.ai/skills/`, linked into each agent's folder | One source for Claude Code and Codex |
| Laravel Boost MCP server | Database schema, logs and versioned Laravel documentation |
| IDE MCP server | Read-only database queries and inspections |
| Chrome DevTools MCP server | Browser checks of a changed page |
| `.worktreeinclude` | The ignored files that a new worktree needs |
| Permission rules | Deny reading `.env`, keys and credentials, and deny force pushes and hard resets |

Useful skills:

- Laravel: `laravel-best-practices`, `pest-testing`, `testing-best-practices`, `configuring-horizon`,
  `infer-conventions`, and `laravel-modules-development` for a modular project.
- Frontend: `inertia-react-development`, `tailwindcss-development`, `vercel-react-best-practices`,
  `vercel-composition-patterns`, `vite`, `vitest`, `web-design-guidelines`.
- Project-specific, written by you: the layer rules, and how to start and log in to the app.

## Documentation

`/project-docs` writes and refreshes these from the source: `ARCHITECTURE.md`, `DESIGN.md`, `CONVENTIONS.md`,
`COMMANDS.md`, `TESTING.md`, `SECURITY.md` and `.ai/repo-map.md`. Keep decisions in `docs/adr/`, one file each.

Scramble generates the API documentation from the code. Keep it in local development: the document lists every endpoint
and parameter. `php artisan scramble:export` writes the OpenAPI file, and `scramble:analyze` lists what it could not work
out. It reads column types from the database, so apply the migrations first.
