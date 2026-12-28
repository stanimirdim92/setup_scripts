# Testing

## Layers

| Layer | Tests | Runs against | Directory |
| --- | --- | --- | --- |
| Unit | One class or function | No framework, no database | `tests/Unit` |
| Feature | One HTTP request through the whole application | Real database and Redis | `tests/Feature` |
| Integration | A command, job or service with no HTTP entry point | Real database and Redis | `tests/Integration` |
| Frontend | Components, hooks and helpers with Vitest | jsdom | Beside the code, `*.test.tsx` |
| Smoke | Each page opens without console or request errors | Browser | `tests/Browser/Smoke` |
| E2E | One user flow for each role | Browser | `tests/Browser/E2E` |

Start with Feature and Frontend tests. Add Integration tests with the first job or command, and browser tests when the
first user flow works. The rules for writing a test are in [ai-rules.md](ai-rules.md).

## When to run what

| Moment | Run |
| --- | --- |
| After each change | The tests that the change affects: a file, `--filter`, or Pest's `--tia` |
| Before a push | The full backend and frontend suites, and the smoke tests |
| Before a release | The same, plus E2E |
| In CI | Everything, plus coverage |

A `--tia` run shows that the affected tests pass. It does not show that the suite passes.

## One guarded command

Put a script in front of Pest and call it from `composer test`. Make `tests/bootstrap.php` refuse a direct run. The
script:

1. Checks that the environment is `testing` and that no cached configuration exists.
2. Removes inherited `DB_*`, `REDIS_*` and `DATABASE_URL` variables, so that only `.env.testing` decides.
3. Uses a database name that belongs to this checkout, plus a suffix for each worker.
4. Gives each process its own block of Redis indexes. It empties them with `FLUSHDB`, never with `FLUSHALL`.
5. Limits the workers to half the CPU count, shared between the runs that are active.

A small project with one checkout needs only steps 1 to 3.

## Database

- Commit a schema snapshot with its checksum. Clone each worker database from it.
- After a migration, refresh the snapshot in the same commit. Its diff shows only that migration.
- Allow destructive database commands only inside the guarded run.
- MySQL commits the open transaction on `CREATE`, `ALTER` and `DROP`. A test that runs one of them must clean up.

## Outbound requests

- Bind a guarded HTTP client in the base test case. A request without a fake fails the test and never leaves the machine.
- Block browser requests to other hosts in the same way.
- Record each approved real request in a file, with the test, the URL and the person who approved it.

## Coverage and mutation

| Check | Command | Use |
| --- | --- | --- |
| Line coverage | `composer test -- --coverage-text` | Finds code that no test runs. It says nothing about the assertions |
| Type coverage | `composer test -- --type-coverage --min=90` | Reads the source only, and needs no database |
| Mutation | `composer test -- --mutate --path=<class file> <test file>` | Shows whether the tests notice a broken class |

- Use PCOV for line coverage and mutation tests.
- In CI, fail when coverage falls, or when a new file has no coverage. A fixed high target invites weak tests.
- Run mutation tests for one class at a time. Add a test for each surviving mutant that changes behaviour.

## Browser tests

- Build the frontend first. The tests load the real assets.
- Install only Chromium, and pin the Playwright version exactly.
- Start the diagnostics before the first navigation: console errors, uncaught errors and failed requests.
- Wait for a visible sign that the page is ready, not for a fixed time.
- Save a screenshot when a test fails.

## Speed

- Split the backend suite into shards by recorded run times, and refresh the times after large changes.
- Limit the Vitest workers, for example to 4, when several sessions run on one machine.
- Set a time limit for the CI run, and fail when it is over.

## Flaky tests

Keep retries off everywhere. When a test fails once, reproduce it and fix the cause, or record it with its name, error
and date. A green second run is not a fix.
