# Commands

Give every project the same command names, so that people, CI and agents never have to look them up. Copy the list into
the project's `COMMANDS.md`, and remove what the project does not have.

## Setup

```bash
composer install
corepack yarn install --immutable
cp .env.example .env && php artisan key:generate
php artisan migrate
pre-commit install
```

For several worktrees, put the installation into `bin/worktree-setup.sh`, and a readiness check that changes nothing
into `bin/worktree-doctor.sh`.

## Run

```bash
composer run dev               # server, queue listener, log tail and Vite together
php artisan horizon            # queue workers, instead of the listener
php artisan schedule:work      # the scheduler, in local development
```

## Format, lint and analyse

```bash
vendor/bin/pint --dirty        # format the changed PHP files
vendor/bin/phpstan analyse     # static analysis
composer deptrac               # module and layer boundaries
yarn lint                      # ESLint
yarn format                    # Prettier check; format:write fixes
yarn build                     # type check and frontend build
pre-commit run --files <path>  # the commit hooks on chosen files
```

## Test

```bash
composer test                          # Unit, Feature and Integration
composer test -- --filter=<name>       # by name
composer test -- <path>                # one file or directory
composer test -- --tia                 # only the tests that the change affects
composer test:smoke                    # each page opens
composer test:e2e                      # user flows
yarn test                              # Vitest
yarn test <path> -t '<name>'           # one frontend test
yarn test:coverage                     # Vitest with coverage
```

What each layer covers is in [testing.md](testing.md).

## Inspect

```bash
php artisan about                      # versions, drivers and cache state
php artisan route:list --except-vendor
php artisan config:show <key>
php artisan schedule:list
php artisan queue:failed
php artisan scramble:export --path=<file>   # the OpenAPI document
composer outdated --direct
composer audit --locked
yarn npm audit --all --recursive
```

## Deploy

```bash
composer install --no-dev --optimize-autoloader
yarn install --immutable && yarn build
php artisan migrate --force
php artisan optimize                   # config, routes, views and events
php artisan horizon:terminate          # the supervisor starts it again with the new code
```

## Composer scripts

```json
{
    "scripts": {
        "test": ["Composer\\Config::disableProcessTimeout", "bin/test.sh"],
        "test:smoke": ["Composer\\Config::disableProcessTimeout", "bin/test.sh tests/Browser/Smoke"],
        "test:e2e": ["Composer\\Config::disableProcessTimeout", "bin/test.sh tests/Browser/E2E"],
        "deptrac": "deptrac analyse --config-file=deptrac.php --no-progress --report-uncovered --fail-on-uncovered"
    }
}
```

## Package scripts

```json
{
    "scripts": {
        "dev": "vite",
        "build": "tsc && vite build",
        "lint": "eslint resources/js --quiet",
        "lint:fix": "eslint resources/js --fix --quiet",
        "format": "prettier . --check",
        "format:write": "prettier . --write",
        "test": "vitest run",
        "test:coverage": "vitest run --coverage"
    }
}
```

## Rules for project commands

- A command that changes data runs dry by default and writes only with `--apply`.
- It processes a limited batch, prints where to continue, and is safe to run twice.
- It returns a failure code when something failed, because the scheduler and CI read only that.
