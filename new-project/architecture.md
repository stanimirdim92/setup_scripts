# Architecture

A modular monolith: one application, one database, one deployment, and domain modules with enforced boundaries. It
gives most of the isolation of separate services without their operating cost. A module can be split out later.

## Modules

```text
Modules/
  Core/        shared kernel: base contracts, exceptions, users, HTTP client, shared enums and DTOs
  <DomainA>/   one business domain
  <DomainB>/   another business domain
app/           framework code: the User model, base providers, authentication
resources/js/  one React application; a page folder has the name of the module that owns its data
tests/         one test tree for all modules
```

- Every module may use Core. Core uses no module. Put a class in Core only when several modules share it.
- Domain modules never import each other and never query each other's tables.
- A domain module reacts to another one through an event or a notification. The reacting module copies the data it
  needs into its own tables.
- Name an event as a past business fact, and give it primitives or Core types only.
- Record each exception in an ADR, with the owner who approved it.

A small project keeps the layers below and skips the modules.

## Layers

```text
Route -> Controller -> FormRequest -> Data DTO -> Service -> Contract -> Repository -> Builder -> Model
```

| Layer | Does | Does not |
| --- | --- | --- |
| Controller | Calls one service method and returns JSON or an Inertia page | Validate, query, or hold logic |
| FormRequest | Validates, and builds the DTO in `toDto()` | Call a service |
| Data DTO | Carries typed, validated input | Hold logic |
| Service | Orchestrates, paginates and owns transactions | Know Eloquent details, or use the container |
| Contract | Names what the repository offers | Promise a method that no caller needs |
| Repository | Reads and writes its models, and returns a builder | Paginate, or call a service |
| Builder | Holds query conditions as named methods | Run business rules |
| Model | Holds casts, relations and the fillable list | Hold workflows |

This chain costs several files for each endpoint. It pays off with many endpoints and several developers. For a small
application, drop the contract and the repository, and let the service use the builder.

## Allowed dependencies inside a module

Deptrac enforces this table. Dependencies point inward.

| Ring | Folders | May use in its own module |
| --- | --- | --- |
| Domain | Enums, Data, Exceptions, Helpers | nothing |
| Published | Events, Notifications | Domain |
| Model | Models, Builders, Casts, Concerns | Domain |
| Ports | Contracts | Domain, Model |
| Application | Services | Domain, Published, Model, Ports, Queue |
| Adapters | Repositories, Clients, Mail, Exports, Imports | Domain, Model, Ports |
| Queue | Jobs, Listeners | Domain, Published, Model, Application |
| Console | Console commands | Domain, Queue |
| Http | Controllers, Requests, Resources, Policies, Rules | Domain, Model, Application |
| Wiring | Providers | everything |

- A listener or job may also use the Published ring of another domain module.
- Only Adapters and Providers use third-party SDKs and the HTTP client.
- A command dispatches a job, and the job calls the service.
- Interfaces are bound in the module's service provider, with one scoped binding each.

## Data stores

| Store | Use |
| --- | --- |
| MySQL | The source of truth |
| Redis, separate indexes | One for queues, one for the cache, one for any staging data |
| File storage | Imports, exports and media, through the Laravel filesystem |

Clearing the cache must never delete a queued job. Separate indexes prevent that.

## Large feeds

A feed that joins and filters millions of rows stays fast when each step reads a bounded number of rows:

1. Select the ids of the page first, with a cursor and one extra row that tells whether a next page exists.
2. Load the related rows with one query for the whole page.
3. When a permission or filter check drops rows after that, read on from the last row until the page is full.
4. Pick between query plans in a separate class that runs no SQL, from counts with an upper limit. It is then testable
   without a database.

## External services

- Send all provider calls through one client in Core. It sets the base URL, token, timeout and logging.
- Set a timeout on every call. Retry only calls that are safe to repeat.
- Receive a webhook, store it, answer, and process it in a queued job.
- Make import, webhook and sync writes idempotent.

## Queues

- Split the Horizon supervisors by workload, so that a slow import does not block mail.
- Set tries, backoff and timeout on each job. Keep the job timeout below the queue's `retry_after`.
- Dispatch after the transaction commits.
- Restart Horizon on each deploy.

## Security defaults

- Authentication and an active-account check on every internal route group.
- Named gates for each role. Admin-only Horizon, Log Viewer and health page.
- One tenant scope on the owning model. A guest gets a value that matches nothing.
- Data about the outside world, such as a public profile, belongs to no tenant. Store it once, and scope the tenant's link
  to it.
- Webhooks require a shared token. An empty token refuses every call.
- Signed URLs for downloads outside a session.
- Rate limits: one named API limiter, plus stricter limits on login, invitations and expensive routes.
- Store only the hash of an invitation token.
- `DB::prohibitDestructiveCommands()` everywhere except the guarded test runner.
- Encrypted sessions, and strong password rules in production.
- Compress only responses without secrets. Compressed pages that hold a token are open to the BREACH attack.

## Deployment

1. Put the application in a new release folder, install and build there, then switch a link.
2. Run migrations before the new code serves requests.
3. Cache config, routes, views and events.
4. Restart PHP-FPM and Horizon.
5. Check the health page.

Keep the database off the application server when the availability target needs it. The server settings are in the
other folders of this repository.
