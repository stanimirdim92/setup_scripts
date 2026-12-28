# AI rules

Copy the groups that fit the project into `.ai/rules/`, one file for each group, and list the files in
`.ai/rules/index.md` as "path pattern, rule file". An agent reads a rule file only when it changes a matching path. Put
the first group in `AGENTS.md`, because it applies to every task.

A check is better than a rule. When a type, a lint rule, Deptrac or a test can catch a mistake, add that and delete the
rule here.

## Every task (`AGENTS.md`)

- Read the matching rule files before you plan or edit.
- Follow the pattern of the neighbouring files. When two patterns conflict, pick one and say why.
- Write the smallest change that solves the task. Mention unrelated problems, and leave them alone.
- Use the API of the installed version. Check it in the lockfile or the documentation.
- Ask before you add a dependency, change a contract or delete data.
- Run the formatter, the static analysis and the affected tests before you call the work finished. Report what you did not run.
- Treat staging and live databases as read-only.
- Never print or commit secrets.

## PHP (`**/*.php`)

- Declare strict types. Type every parameter, return value and property.
- Use constructor promotion, and curly braces for every control structure.
- Use TitleCase enum cases. Keep existing case names and values.
- Mark overrides with `#[Override]`.
- Describe array shapes in PHPDoc. Comment only what the code cannot say.
- Use native string functions, and `Str::` only for what PHP lacks.
- Use `CarbonImmutable` for dates that an object holds or passes on.

## Application code (`Modules/*/app/**`, `app/**`)

- Inject dependencies through the constructor, or through `handle()` in a job. Use the container only for a class chosen
  at run time.
- Wrap several writes in `DB::transaction(fn () => ...)`.
- Keep raw queries in repositories and builders.
- Use an event only when another module reacts. Otherwise dispatch the job directly.
- Throw the shared typed exceptions.

## Controllers and routes (`**/Http/Controllers/**`, `**/routes/*.php`)

- Point each route at `[Controller::class, 'method']`, and name it.
- Set middleware on the route group.
- Return Eloquent data through a Resource class.
- Type route parameters as `int` or `string`, and find the record in the service. The tenant scope then applies in one place.
- Generate URLs with `route()`.

## Requests (`**/Http/Requests/**`)

- Keep all validation here, and end with `toDto()`.
- Read a value in a controller only after validation, with a typed getter such as `integer()`.
- Translate custom messages in every supported language.
- Check a column name from the client against an allow-list before it reaches a query.

## Models (`**/Models/*.php`)

- Declare `$fillable`. Never use `$guarded`.
- Write accessors with `Attribute::make()`.
- Connect the builder with `#[UseEloquentBuilder]`.
- Load relations with `with()` at the query, not with `$with` on the model.
- Keep observers to simple work on their own model.

## Repositories and services (`**/{Repositories,Services}/*.php`)

- Return a builder from the repository, and paginate in the service.
- Keep a shared base service inside its module, not in Core.
- Use `paginate()` for lists that show a total, and `cursorPaginate()` for an endless feed.

## Jobs and commands (`**/{Jobs,Console/Commands}/*.php`)

- End job names with `Job`.
- Write with `upsert()`, `updateOrCreate()` or `firstOrCreate()`, so that a second run is safe.
- Use `insertOrIgnore()` where an existing row must stay unchanged. Do not "upgrade" it to an upsert.
- Cast command arguments and options to the type you need.
- Escape stored values before a command prints them.

## Migrations (`**/migrations/*.php`)

- Write a real `down()`.
- Store an enum as a string or integer with a PHP enum cast.
- Decide once between foreign keys and plain indexed columns, and write the choice here.
- Before you change existing rows, record the row count, a timed sample and the projected run time.
- Refresh the schema snapshot in the same commit.

## Tests (`tests/**`)

- When a test and the code disagree, find out which one is right before you change either.
- Test every decision: each side of a limit, each role, missing input, each failure of an external call.
- Assert the effect: the row, the JSON value, the redirect target, the recipient. A status code alone proves little.
- Give a negative assertion a positive control.
- Choose inputs that tell the branches apart: ids that differ, and a value that passes only one limit.
- Replace an external program such as ffmpeg with a small fake on `PATH`. Its real output changes with its version.
- Mock only external services. Run the real repositories and services.
- Freeze the time when the code uses the current date.
- Make each test pass alone and in any order.
- Break the code once and see the new test fail.
- Never write a known defect as the expected result.

## Frontend (`resources/js/**`)

- Trust the types of the API. Add no wrappers that guess the shape of a response.
- Take lists from backend data. Do not copy a backend enum.
- Send JSON requests with `useHttp`.
- Put every visible text, including `aria-label` and `alt`, through the translation function.
- Reuse the components in `components/ui` before you write a new one.
- Test loading, empty, error, disabled and permission states, not only the filled page.
- Assert what the user sees, not class names.

## Styles (`resources/css/**`, `resources/js/components/ui/**`)

- Define colours, sizes, radii and shadows as tokens in one `@theme` block. Use no hard-coded values.
- Register custom text sizes with `tailwind-merge`, or it removes them beside a text colour.
- Give every interactive element a visible keyboard focus.
