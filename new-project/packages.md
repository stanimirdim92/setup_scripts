# Packages

Check each package before you install it: the latest version, its support for your framework version, and
`composer audit` or `yarn npm audit`.

## PHP: core

| Package | Major | Purpose |
| --- | --- | --- |
| `laravel/framework` | 13 | Framework, on PHP 8.5 |
| `inertiajs/inertia-laravel` | 3 | Server side of the React pages, without a separate API for them |
| `laravel/sanctum` | 4 | Session and token authentication |
| `spatie/laravel-data` | 4 | Typed DTOs between a request and a service |
| `tightenco/ziggy` | 2 | Laravel route names in JavaScript |
| `laravel/horizon` | 5 | Redis queue workers and their dashboard |
| `spatie/laravel-health` | 1 | Checks of the database, Redis, disk, queue and scheduler, with alerts by mail |

## PHP: add when needed

| Package | Major | Add it when |
| --- | --- | --- |
| `nwidart/laravel-modules` | 13 | The application has two or more domains |
| `maatwebsite/excel` | 4 | Users import or export spreadsheets |
| `opcodesio/log-viewer` | 3 | Developers need the logs in a browser. Restrict it to admins: it reads and deletes logs |
| `spatie/laravel-schedule-monitor` | 4 | You need the history of scheduled tasks. It has no page and no alerts, so report failures in a custom health check |
| `spatie/cpu-load-health-check` | 1 | The health page must report the CPU load |
| `spatie/laravel-collection-macros` | 8 | You use its collection methods |
| `barryvdh/laravel-translation-manager` | 0 | Non-developers edit translations. Check its open security advisories first |
| `tanmuhittin/laravel-google-translate` | 2 | You want machine translation of the language files |
| `amnuts/opcache-gui` | 3 | You tune OPcache on your own server |

## PHP: development

| Package | Major | Purpose |
| --- | --- | --- |
| `laravel/pint` | 1 | Code style |
| `larastan/larastan`, `phpstan/phpstan` | 3, 2 | Static analysis |
| `phpstan/phpstan-strict-rules`, `phpstan/phpstan-deprecation-rules` | 2 | Stricter types, and calls to deprecated code |
| `deptrac/deptrac` | 4 | Module and layer boundaries |
| `pestphp/pest` and its `laravel`, `browser`, `phpstan` and `type-coverage` plugins | 5 | Tests, browser tests and type coverage |
| `mockery/mockery`, `fakerphp/faker` | 1 | Test doubles and test data |
| `laravel/telescope` | 5 | Requests, queries and jobs in local development. Add it to `dont-discover` |
| `dedoc/scramble` | 0.13 | API documentation at `/docs/api`, generated from routes, form requests and resources |
| `laravel/boost` | 2 | MCP server and guidelines for coding agents |
| `barryvdh/laravel-ide-helper` | 3 | IDE completion for facades and models |
| `spatie/laravel-ignition`, `nunomaduro/collision` | 2, 8 | Readable errors in the browser and the terminal |
| `roave/security-advisories` | `dev-latest` | Blocks the installation of a package with a known vulnerability |

## JavaScript: core

| Package | Major | Purpose |
| --- | --- | --- |
| `react`, `react-dom` | 19 | User interface |
| `@inertiajs/react` | 3 | Pages, forms, and JSON requests with `useHttp` |
| `typescript` | 7 | Types |
| `vite`, `laravel-vite-plugin`, `@vitejs/plugin-react` | 8, 3, 6 | Build |
| `tailwindcss`, `@tailwindcss/vite` | 4 | Styles, with the tokens in a CSS `@theme` block |
| `@radix-ui/react-*` with shadcn-style components | 1-2 | Accessible primitives |
| `class-variance-authority`, `clsx`, `tailwind-merge` | 0.7, 2, 3 | Component variants and class merging |
| `react-hook-form`, `@hookform/resolvers`, `zod` | 7, 7, 4 | Forms with client-side validation |

## JavaScript: add when needed

| Package | Major | Add it when |
| --- | --- | --- |
| `@tanstack/react-query` | 5 | Data loads outside Inertia page visits and needs a cache |
| `@tanstack/react-table` | 9 | Tables need sorting, column control or selection |
| `nuqs` | 2 | Filters live in the URL |
| `sonner` | 2 | You show toasts |
| `cmdk` | 1 | You need a command menu or a searchable list |
| `@tiptap/*` | 3 | Users write rich text |
| `posthog-js`, `@posthog/react` | 1 | You need product analytics |
| `vite-plugin-svgr` | 5 | Icons are SVG files imported as components |
| `@fontsource/<font>` | 5 | You host the font yourself |

## JavaScript: development

| Package | Major | Purpose |
| --- | --- | --- |
| `eslint`, `typescript-eslint` | 10, 8 | Lint, with the React, hooks, accessibility, import-order and unused-import plugins |
| `prettier` with the `organize-imports` and `tailwindcss` plugins | 3 | Format |
| `vitest`, `@vitest/coverage-v8`, `jsdom` | 5, 5, 31 | Frontend tests |
| `@testing-library/react`, `user-event`, `jest-dom` | 16, 14, 8 | Tests that act like a user |
| `playwright` | pinned | The browser of the Pest browser tests |

## Leave out

- `axios`: Inertia's `useHttp` covers JSON requests. Keep `fetch` for binary downloads and `keepalive` beacons.
- A second select, date or modal library beside the Radix primitives.
- `tailwind.config.js`: Tailwind 4 reads tokens and plugins from CSS.
- A web dashboard for the schedule: `php artisan schedule:list` shows the same data.

## Known traps (check whether they still apply)

- Scramble documents `spatie/laravel-data` objects only in its paid version. Resources and form requests are free, so
  return a Resource class. Its page loads the viewer from a CDN.
- TypeScript 7 has no JavaScript API, and `typescript-eslint` 8 needs one. Install TypeScript 6 under an alias for ESLint
  only, and keep 7 for `tsc` and the build.
- Playwright 1.66 and later made the Pest browser tests hang. Version 1.65.2 works. Pin it exactly.
- `eslint-plugin-import` 2 calls methods that ESLint 10 removed. It needs a small shim, or another import plugin.
