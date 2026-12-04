# Odoo LocalDev Environment Guide — soltec-localdev-odoo19 (19.0)

> Reference for AI agents (and humans) working in this repository.
> Living document — update it when the environment changes.
> All paths/commands below were verified against the working tree on branch
> `19.0` (the generic base branch).

> **When passing this file to an agent**, instruct it to:
>
> 1. Read this document in full before doing anything else.
> 2. This is a **local development environment**: module sources live in
>    `submodules/` as **tracked git submodules**. **Edit modules only in
>    `submodules/`**, then run `bash copy_addons.sh` (or `make sync`) to
>    populate the addons path, then launch/restart the container. `custom-addons/`
>    is generated — never edit it in place. Commit module changes inside the
>    submodule first, then bump the gitlink in this supermodule.
> 3. Use `-d <db>` explicitly on every Odoo CLI invocation (no db-filter).
> 4. Only commit when explicitly asked; commit in this repo's style
>    (`[CHORE]` / `[DOC]` / `[REFACT]` / `[FIX]`).
> 5. Run lint/tests when discoverable (see "Linting" and "Testing").
> 6. This file is the opencode project context (auto-loaded as `AGENTS.md`).
> 7. **Before starting any task**, scan the [Skills](#skills) section and load
>    the matching skill(s) with the `skill` tool.

## Overview

A **Docker-based local development harness** for **Odoo 19 Community**, used
to develop and test the SolTec / SOL3 Argentine localization modules
(`l10n_ar_*`, `eh_*`, payment, reports, etc.).

What it is / is not:

- It does **not** contain the Odoo server source — it rides on the SOL3 base
  image `muevetec/soltec-odoo:19.0.12-dev` (`FROM` in `Dockerfile`; Odoo Server
  19.0-20260908).
- The base image **bakes in ~123 modules** at `/mnt/extra-addons` (the
  read-only production baseline). The editable layer is **`custom-addons/`**
  (host `./custom-addons`, bind-mounted at `/mnt/custom-addons`), which is
  **generated from `submodules/`** before launching the container.
- The **edit flow** is: edit module sources in `submodules/`, run
  `copy_addons.sh` (or `make sync`) to copy them into `custom-addons/`, then
  launch/restart the container. `submodules/` holds **tracked git submodules**
  (each repo is pinned as a gitlink; initialise them with `make submodules-init`
  after a fresh clone). `custom-addons/` is a gitignored, generated addons path.
- It is **not** an OpenUpgrade project and has **no CI**. Tests/pre-commit
  only run on demand, locally.

Git identity:

- Remote: `git@github.com:Mueve-TEC/soltec-localdev.git`
- Current branch: `19.0` (per-Odoo-version branches are the norm).
- Commit style in this repo: bracketed prefixes
  (`[CHORE]`, `[DOC]`, `[REFACT]`, `[FIX]`, …).

Branch model & source of truth:

- **The durable work lives in the `submodules/` repos.** Module code is
  committed and pushed inside each submodule; this supermodule only bumps the
  gitlink pointer to record which revision is in use.
- **`19.0` is the generic base branch** — a reusable local-development
  environment template with no project-specific modules. Only reusable
  infrastructure (Dockerfile, compose files, Makefile, scripts, lint/security
  tooling, docs) lands here: anything needed by _every_ Odoo development task.
- **Every task gets its own branch** (`19.0-<task>`) off `19.0`; never commit
  task-specific development (modules, submodule pins, plans, domain docs)
  directly on `19.0`. Merge the branch back only if it produced reusable
  tooling; otherwise leave the durable result in the submodule repos.
- **Project/development branches** (e.g. `19.0-<project>`) are _utility_
  branches used to track a development effort until it is finished. They are
  not necessarily merged back into the base, and they are **not** the source of
  truth for module code. When the effort ends, the persistent result already
  lives in the submodules (and their own remotes), not in the branch.

## Skills

Skills provide specialized instructions/workflows for specific tasks. They are
**not** auto-loaded — the agent must invoke them explicitly with the `skill`
tool, and they are additive (load more than one if a task crosses domains).

### OpenCode orchestration (project-local)

This checkout defines an Odoo-specific orchestrator/worker team under
`.opencode/agents/odoo/`: `odoo/orchestrator`, `odoo/explore`,
`odoo/implementer`, `odoo/tester` and `odoo/reviewer`. New sessions default to
`odoo/orchestrator`; changing the default does not switch an existing session.
Use `/odoo <task>` to select the Odoo orchestrator and `/dev <task>` to return to
the global general-purpose `orchestrator`. `/dev` requires the user's global
`orchestrator` agent from the global OpenCode configuration, not this repo; if it
is missing or renamed, `/dev` fails while `/odoo` keeps working. The global
configuration remains unchanged and still applies outside this project.

Version `AGENTS.md` and the whole `.opencode/` directory together. Ticket
worktrees are created from the checkout's `HEAD`, so a worktree inherits the team
only when both are committed at the same revision; otherwise it gets the agent or
skill docs without the matching configuration (or vice versa).

The Odoo team loads the project skill `soltec-odoo`
(`.opencode/skills/soltec-odoo/SKILL.md`) for the role-based
`submodules/ -> make sync -> restart/upgrade -> tests -> review` workflow, then
loads the applicable domain skills below. Workers start with fresh context, so
the orchestrator must include the required skill IDs and explicit DB/module
context when delegating.

Validate the local setup (read-only: no Docker, no DB, no file writes) with:

```bash
scripts/check-opencode.sh
```

It reads `opencode debug agents` and `opencode debug config` with jq and checks
last-match-wins effective permissions (including `action`/`resource` `*` rules):
the local default agent, the five `odoo/*` agents and their modes, the
orchestrator's edit/shell deny and its four-worker subagent allowlist, the
workers' subagent deny, the skill and command files, and the global
`orchestrator` that `/dev` needs.

### Which skill to load when

| If the task is…                                                 | Load                                            |
| --------------------------------------------------------------- | ----------------------------------------------- |
| Write / review Python models, XML views, wizards, manifests     | `odoo-development`, `odoo-guidelines`           |
| Migrate module code between Odoo versions (16/17/18 → 19)       | `odoo-upgrade`                                  |
| Write or run `tests/` (TransactionCase, HttpCase, tours)        | `odoo-automated-tests`                          |
| Review a module, a Python file, an XML view or a diff           | `odoo-review`, `odoo-guidelines`                |
| Audit access rules, sudo, SQL injection, controllers            | `odoo-security`                                 |
| House rules for `static/src/` JS, Owl templates and SCSS        | `odoo-web-guidelines`                           |
| Commit message format / branch choice / PR hygiene (Odoo repos) | `odoo-git`                                      |
| OCA conventions, scaffold a new OCA-style module                | install `odoo-oca-developer` with `find-skills` |
| Discover / install an agent skill you don't have                | `find-skills`                                   |

The **official Odoo skills** from [`odoo/odoo` → `skills/`](https://github.com/odoo/odoo/tree/master/skills)
are installed globally in `~/.agents/skills/` and are interdependent:
`odoo-guidelines` (addon house rules), `odoo-web-guidelines` (JS/Owl/SCSS),
`odoo-review` (dispatches each changed file to the matching material),
`odoo-security` (official security audit) and `odoo-git` (commit/branch/PR
conventions). Prefer them over third-party equivalents when they disagree.

Other skills available in the environment (general purpose): `customize-opencode`
(editing opencode's own config), `grill-me` / `grill-with-docs` (design
interviews). Use `find-skills` to discover or install more.

```python
# Pseudocode the agent should follow at task start
if task involves <one of the rows above>:
    invoke skill("<name>")  # via the skill tool
```

## Repository Layout

```
soltec-localdev-odoo19/
├── Dockerfile              # FROM muevetec/soltec-odoo:19.0.12-dev (SOL3, Odoo 19)
├── docker-compose.yml      # web (Odoo) + db (postgres:14) + pgadmin
├── Makefile                # wrappers: build/up/down/install/upgrade/test/lint…
├── scripts/                # test-runner + selftest, ticket worktrees, secret scanner, OpenCode checks
├── .opencode/              # project-local OpenCode team: agents/odoo, commands, soltec-odoo skill, config
├── pyproject.toml          # [tool.ruff] — supermodule-level ruff config
├── .pre-commit-config.yaml # supermodule: ruff + prettier + check-xml
├── .gitleaks.toml          # secret-scan allowlist (make secret-scan)
├── README.md               # Spanish, user-facing setup guide
├── AGENTS.md               # this file (auto-loaded project context)
├── .gitignore              # custom-addons, .qodo, .ruff_cache (submodules are tracked)
├── .gitmodules             # git submodules (created when you add module repos)
├── docker/                 # host Docker installers (debian/ubuntu)
├── custom-addons/          # GITIGNORED — generated addons path (bind-mounted)
├── submodules/             # tracked git submodules — module sources (editable + versioned)
├── copy_addons.sh, exclude.txt   # sync submodules/* → custom-addons/ (before launching)
```

Key concepts:

- **`custom-addons/` is the only addons path Odoo loads from your repo.** It is
  gitignored (host-only), bind-mounted at `/mnt/custom-addons`, and takes
  precedence over the image-baked modules (see "Addons paths & shadowing").
  It is **generated**: don't edit it directly — edit `submodules/` and re-run
  `copy_addons.sh`.
- The files you can and should version-control are the infra:
  `Dockerfile`, `docker-compose.yml`, `Makefile`, `scripts/`, README/AGENTS,
  `.opencode/`, `.pre-commit-config.yaml`, `pyproject.toml`, `.gitignore`,
  `.gitmodules`.
  Module code lives in the `submodules/` submodules (tracked as gitlinks;
  commit there first, then update the pointer here).

## Addons paths & shadowing

The web service runs with:

```
--addons-path=/mnt/custom-addons,/mnt/extra-addons,/usr/lib/python3/dist-packages/odoo/addons
```

Order matters — **the first path containing a module name wins**:

1. `/mnt/custom-addons` — host `./custom-addons` (bind mount), **generated
   from `submodules/` by `copy_addons.sh`**. Starts with only the `mock_module`
   placeholder; every module with a manifest under `submodules/` is added by
   the sync.
2. `/mnt/extra-addons` — baked into the SOL3 image (read-only, ~123 modules).
   Baseline that a module in `custom-addons/` shadows on name collision.
3. core addons (`/usr/lib/python3/dist-packages/odoo/addons`).

> Because of this, if a module already exists in the image and you need to
> change it, first copy the source into `submodules/` (or copy the image copy
> into `custom-addons/` for a quick local-only override):
> `docker compose cp web:/mnt/extra-addons/<module> custom-addons/`
> then re-run `copy_addons.sh` — your copy now shadows the baked-in one.

## Environment Startup & Management

Everything runs through Docker Compose. The `Makefile` wraps the common flows;
raw `docker compose` equivalents are shown alongside.

| Action                                         | Make target       | Raw command                       |
| ---------------------------------------------- | ----------------- | --------------------------------- |
| Build the Odoo image (after Dockerfile change) | `make build`      | `docker compose build --no-cache` |
| Start all services (detached)                  | `make up`         | `docker compose up -d`            |
| Stop services (keeps volumes)                  | `make down`       | `docker compose down`             |
| Stop + delete volumes (wipe DB/files)          | `make down-clean` | `docker compose down -v`          |
| View Odoo logs (follow)                        | `make logs`       | `docker compose logs -f web`      |
| Service status                                 | `make ps`         | `docker compose ps`               |
| Bash inside the Odoo container                 | `make shell`      | `docker compose exec web bash`    |
| Restart the web service                        | `make restart`    | `docker compose restart web`      |

`make help` lists all targets. Overridable variables: `DB` (default `odoo`),
`MODULE` (default `base`), `TEST_TAGS`.

Services and ports:

- **web** — Odoo 19 (SOL3 image, local tag `soltec-localdev-odoo19:1.0`).
  - Host port **8069** (`WEB_PORT` override) → http://localhost:8069
  - Runs with `--workers=0` so the threaded server accepts the websocket
    upgrade on the published port (Odoo 19 otherwise only serves websockets on
    the evented port 8072, which the stack does not publish).
  - Addons path (see above); bind mount `./custom-addons:/mnt/custom-addons`;
    named volume `odoo-web-data:/var/lib/odoo`.
  - DB env: `HOST=db`, `USER=odoo`, `PASSWORD=odoo`.
- **db** — `postgres:14`, user/db/pass `odoo`/`odoo` (init DB `postgres`),
  host `db:5432` on the `odoo-network`; volume `postgres-data`.
- **pgadmin** — `dpage/pgadmin4`, host port **5050** (`PGADMIN_PORT` override)
  → http://localhost:5050, login `admin@hola.com` / `admin`; connect to host
  `db`, port `5432`, user `odoo`, password `odoo`.

Parallel checkouts: put `WEB_PORT`/`PGADMIN_PORT` in a `.env` file (Compose
reads it automatically) instead of editing `docker-compose.yml`.

Notes:

- No `.env` is tracked (it is optional and only used to override ports), no
  db-filter, no `--test-enable` in the compose `command`. Create DBs via the
  web "Manage Databases" page (master password screen) and pass `-d <db>` on
  every CLI invocation.
- `docker compose exec web odoo` bypasses the entrypoint env vars, so **always**
  pass `--db_host=db --db_user=odoo --db_password=odoo` on CLI runs.
- If the container is not running, use `docker compose run --rm web` instead of
  `docker compose exec web`.

## Editing modules (the daily workflow)

> **Getting sources into `submodules/`**: add each module repo as a **git
> submodule**: `git submodule add <url> submodules/<repo>`, then
> `git add .gitmodules submodules/<repo>` and commit. After a fresh clone,
> initialise them with `make submodules-init`
> (`git submodule update --init --recursive`); update each to its branch tip with
> `make submodules-update` (`git submodule update --remote --merge`). Editing
> files inside a submodule is allowed: commit there first, then bump the gitlink
> in this supermodule.
>
> The same pattern provisions upstream/OCA dependency modules: add the upstream
> repo as a submodule under `submodules/`; `copy_addons.sh` picks up every
> module with a manifest it contains. This base branch intentionally ships **no**
> project-specific submodules — add the ones the current project needs.

1. Edit the module source **only in `submodules/<repo>/.../<module>/`**.
2. Sync it into the addons path **before launching the container**:
   ```bash
   bash copy_addons.sh        # or: make sync
   ```
   `copy_addons.sh` finds every `__manifest__.py` under `./submodules/`
   (excluding `.git/`), rsyncs each module dir to `custom-addons/<basename>`
   with `--delete`, then prunes orphan dirs in `custom-addons/` that lack a
   manifest (handles upstream renames). `exclude.txt` strips README/docs/lint
   config from the copy.
3. Launch (or restart) the container so Odoo picks up the synced modules:
   ```bash
   make up         # first launch: docker compose up -d
   make restart    # if already running
   ```
   (`./custom-addons` is a bind mount, so no image rebuild is needed.)
4. Apply the change to the database:
   - **Python only** → `make restart` is enough (code is read at import time).
   - **Views / data / security / manifest / translations** → restart **and**
     upgrade the module:
     ```bash
     make upgrade DB=<db> MODULE=<module_name>
     ```
     or raw:
     ```bash
     docker compose exec web odoo \
       --addons-path=/mnt/custom-addons,/mnt/extra-addons,/usr/lib/python3/dist-packages/odoo/addons \
       --db_host=db --db_user=odoo --db_password=odoo \
       -d <db> -u <module_name> --stop-after-init --http-port 8099
     ```
5. Check the module actually shadows the image copy: if the module exists in
   `/mnt/extra-addons` too, your `custom-addons` copy must be the one loaded —
   the `addons paths:` order in the startup log and the `-u` output confirm it.

### Install / upgrade

```bash
# Install one or several modules
make install DB=<db> MODULE=l10n_ar,l10n_ar_tax,<...>
# Upgrade one module (re-runs views/security + migrations/<ver>/ scripts)
make upgrade DB=<db> MODULE=<module_name>
```

> Gotcha: the `Makefile` `ADDONS_PATH` now matches the compose command
> (`/mnt/custom-addons,/mnt/extra-addons,/usr/lib/python3/dist-packages/odoo/addons`),
> so `make install/upgrade/test` also see modules baked into the image.

### Running tests

The `Makefile` wraps Odoo's built-in runner with output filtering via
`scripts/test-runner.sh`:

```bash
make test DB=<db> MODULE=<module_name>            # -u + --test-enable, filtered output
make test DB=<db> MODULE=<module_name> TEST_TAGS=/soltec:<module>   # narrowed
make test-install DB=<db> MODULE=<module_name>    # fresh install (-i) + tests
make test-raw DB=<db> MODULE=<module_name>        # full Odoo output, same guards
```

`DB=<db>` is mandatory for `install`, `upgrade`, `test`, `test-install`,
`test-raw` and `test-install-raw`: each depends on the `require-db` guard and
fails instead of silently using the file default `odoo`. `DB=odoo` is accepted
when passed explicitly (command line or environment). Inside a ticket worktree
the DB comes from `.ticket/env.mk` (`TICKET_DB`), so it can be omitted there.

Both the filtered and raw runners, and `make ticket-test`, fail even when Odoo
exits with code 0 when the log contains `invalid module names, ignored:`,
`Failed to initialize database` or `Failed to load registry`. They also fail
when no tests actually ran:

- with an `odoo.tests.result:` line, the reported total must be greater than 0;
- otherwise, when a `post-tests` line exists, its count must be parsable and
  greater than 0, even if `odoo.tests.stats` reports tests;
- `odoo.tests.stats` is only a fallback when there is no `post-tests` line; a
  positive aggregate total then allows success.

Ticket worktrees created before the commit that introduced these guards do not
inherit them automatically: rebase the ticket branch or include that commit.
`make ticket-test` run from the main checkout uses the main checkout's
`scripts/test-runner.sh`.

`scripts/check-test-runner.sh` is a read-only selftest (no Docker, no DB, no
repo writes) that exercises the runner with simulated commands and the
`require-db` matrix.

Raw equivalent:

```bash
docker compose exec web odoo \
  --addons-path=/mnt/custom-addons,/mnt/extra-addons,/usr/lib/python3/dist-packages/odoo/addons \
  --db_host=db --db_user=odoo --db_password=odoo \
  -d <db> --test-enable --test-tags=<module_name> \
  -u <module_name> --stop-after-init --log-level=info
```

- `--test-tags` filters by module path (`module.Class.method`) and/or custom
  tags; the leading-`/` form matches tags. Tag tests with `@tagged(...)` and a
  custom tag (e.g. the module name) for clean filtering.
- Per-module data migrations (`<module>/migrations/<version>/pre-migrate.py`,
  `post-migrate.py`) run automatically on `-u <module>`.

### Database / shell

```bash
make dbshell DB=<db>     # psql in the postgres container
make odoo-shell DB=<db>  # Python prompt with env/registry inside the container
```

## Translations (Odoo 19)

- Translations are stored as **JSONB on the record** (e.g.
  `ir_model_fields_selection.name`, model field descriptions/helps, view
  terms) — there is no `ir.translation` table anymore.
- `.po` files are loaded from the module's `i18n/` on install/upgrade, keyed by
  the **active language code** (es_AR → `es_AR.po`). Only loaded for languages
  active in the DB.
- **Overwrite semantics (the classic foot-gun):** a plain `-u <module>` does
  **not** overwrite existing translations. Add `--i18n-overwrite`:
  ```bash
  docker compose exec web odoo --addons-path=/mnt/custom-addons,/mnt/extra-addons,/usr/lib/python3/dist-packages/odoo/addons \
    --db_host=db --db_user=odoo --db_password=odoo \
    -d <db> -u <module> --i18n-overwrite --stop-after-init --http-port 8099
  ```
- **Empty `msgstr` terms are skipped entirely** by the importer: they neither
  overwrite nor _remove_ an existing (bad) translation. If a DB already has a
  bogus value for a term you blanked out, delete the language key from the JSONB
  directly:
  ```sql
  UPDATE ir_model_fields_selection SET name = name - 'es_AR'
  WHERE name ? 'es_AR';
  ```
  (non-empty `msgstr` + `--i18n-overwrite` also works — it rewrites the key).
- Browser/JS caches translations: hard-refresh after changing them.

## Linting & Type Checking

Supermodule-level config (`.pre-commit-config.yaml` + `pyproject.toml`):

```bash
make lint      # pre-commit run --all-files (ruff + prettier + check-xml)
make format    # autofix (ruff + prettier), won't fail
```

- `pre-commit run --all-files` only scans files tracked by the top-level repo
  (infra files). Module code under `custom-addons/` is gitignored, so lint it
  with ruff directly: `ruff check custom-addons/<module>` (or `--fix`).
- Submodules with their own `.pre-commit-config.yaml`:
  `cd submodules/<repo> && pre-commit run --all-files`. Submodules without one:
  `ruff check submodules/<repo>`.
- **No git hooks are installed** (`core.hooksPath` unset) — `git commit` runs
  the linter only if pre-commit is invoked manually. Lint changed files with
  `pre-commit run ruff --files <path>` and
  `pre-commit run ruff-format --files <path>` before committing.
- **No type checker** is configured (`mypy`/`pyright` absent).

## Security scanning

`make secret-scan` runs `gitleaks` (or `trufflehog`) over `SECRET_SCAN_PATHS`
(default `.`) and falls back to the gitleaks Docker image when neither binary is
installed. Findings are redacted and the target exits non-zero when something
is found, so it can gate a release. Config: `.gitleaks.toml` (ignores
`custom-addons/`, `.git/`, caches, `.ticket/` and `.env`); script:
`scripts/secret-scan.sh`.

```bash
make secret-scan                                   # this checkout
make secret-scan SECRET_SCAN_PATHS=". ../repo-b"    # several paths
```

## Documentation

- **`README.md`** (root, Spanish) — user-facing setup guide.
- **`AGENTS.md`** — this file (opencode project context, auto-loaded).
- `.qodo/` — empty Qodo scaffold (safe to delete).

## Parallel ticket worktrees (multiple opencode sessions)

Run one ticket per **git worktree**, each with its own Odoo web container, host
port, database and filestore, while sharing the main checkout's **Postgres
server**, Docker network and image. This lets several opencode sessions (one
terminal each) work without touching each other's tree, DB or port.

| Resource                 | Ownership                                           |
| ------------------------ | --------------------------------------------------- |
| Git worktree / branches  | per ticket: `<main>/../soltec-tickets/<slug>`       |
| Odoo `web` container     | per ticket (`docker compose -p tkt-<slug>`)         |
| Database `t_<slug>`      | per ticket, hosted in the **main stack's** Postgres |
| Filestore volume         | per ticket, seeded from the golden DB's filestore   |
| Postgres, image, network | shared, owned by the main checkout                  |

One-time setup (in the main checkout):

```bash
make build                      # image soltec-localdev-odoo19:1.0
make golden-refresh SRC_DB=admin   # creates DB `ticket_template` + filestore
```

Daily flow:

```bash
make ticket-new SLUG=fix-arca-qr   # worktree + branches + DB + filestore + web
cd ../soltec-tickets/fix-arca-qr
opencode
```

Inside the ticket worktree the usual targets work and are pinned to the ticket
DB (`.ticket/env.mk`): `make sync`, `make upgrade MODULE=<m>`,
`make test MODULE=<m>` (filtered) and `make ticket-test MODULE=<m>` (full
output), both with the same zero-test and invalid-module guards, `make shell`,
`make ticket-dbshell`, `make ticket-logs`.
Lifecycle: `make ticket-up | ticket-down | ticket-list | ticket-done SLUG=...`
(`KEEP=1` keeps everything and only stops the web; `FORCE=1` bypasses the
unpushed-commits guard). `make golden-refresh` re-seeds the golden DB from
`SRC_DB` (default `admin`).

How it works / rules:

1. `ticket-new` creates the worktree from the main checkout's `HEAD`, then
   initialises the submodules and creates a branch `19.0-<slug>` in **each**
   submodule at `SUBMODULE_BASE_REF` (default `origin/19.0`, falling back to
   the recorded revision offline). Set it when task work must start from an
   integration branch, e.g.
   `SUBMODULE_BASE_REF=origin/19.0-<project> make ticket-new SLUG=<slug>`.
   It commits the resulting gitlink bump on the ticket branch.
2. The ticket DB is cloned from `ticket_template` with
   `CREATE DATABASE t_<slug> TEMPLATE ticket_template` when the golden DB has
   no open connections, and with a `pg_dump`/`pg_restore` pipeline otherwise.
   Postgres refuses to clone a DB that is in use, and the running Odoo keeps a
   connection to every database it discovers, so the fallback is the usual path
   while the main stack is up. The filestore is copied from `ticket_template`
   into the ticket's own volume.
3. The ticket `web` joins the main stack's external network, so `HOST=db`
   resolves; it does **not** start its own Postgres. The main `db` service must
   be up — `make ticket-up`/`ticket-new` start it if needed.
4. Each ticket has an untracked `.ticket/` directory (`env`, `env.mk`,
   `TICKET.md`) and a generated `.env` (compose project, port, network,
   image). Never commit them; the root `.gitignore` covers `.env` and
   `.ticket/`.
5. **In a ticket session, never edit the main checkout** (the sibling directory
   shown in `.ticket/TICKET.md`); edit `submodules/` in the worktree and run
   `make sync`.
6. The image is shared. A ticket that changes the `Dockerfile` must set
   `IMAGE_TAG=tkt-<slug>` in its `.env` and build it; otherwise a rebuild
   changes the image for every stack.
7. Finishing a ticket: push/merge the submodule branches, bump the gitlinks in
   the main checkout, then `make ticket-done SLUG=...`. It refuses to remove the
   worktree if any submodule has uncommitted or unpushed commits (those branches
   live in the worktree's per-worktree gitdir and disappear with it).
8. Same-module tickets still conflict on merge: rebase `19.0-<slug>` onto
   `origin/19.0`, merge PRs in order, then update the gitlink in the main
   checkout (`git submodule update --remote --merge`) and commit it.
9. Main `make down-clean` is interlocked: it refuses to wipe the shared Postgres
   while ticket worktrees or running `tkt-*` projects exist (`FORCE=1`
   overrides). Stopping the main stack (`make down`) also stops every ticket's
   DB; `make ticket-up` recovers.
10. Host ports are derived from the slug (`8100 + crc32 % 400`, probing for
    conflicts) and recorded in `.ticket/env`; 5050/5051/5432/8069/8070/8099 are
    reserved.

## Conventions & Gotchas

1. **Edit `custom-addons/` only through `submodules/` + `copy_addons.sh`.**
   `custom-addons/` is generated and gitignored; the source of truth for
   module code lives in the `submodules/` git submodules (tracked as gitlinks).
   Never hand-edit `custom-addons/` — re-run the sync and restart instead.
   Commit inside the submodule first, then bump the gitlink here.
2. **Addons-path shadowing**: `/mnt/custom-addons` > `/mnt/extra-addons` >
   core. First path containing the module name wins.
3. **`mock_module`** placeholder in `custom-addons/` keeps the addons path
   valid — Odoo refuses an addons path that contains no valid module ("not a
   valid addons directory"). Remove it only when real modules are present.
4. **Always pass `-d <db>`** and the DB connection args on CLI runs; use
   `--http-port 8099` (a free port) so `-i`/`-u`/`--test-enable` runs don't
   collide with the running web container's 8069.
5. **`Makefile` `ADDONS_PATH` includes `/mnt/extra-addons`** (same as the
   compose command), so image-baked modules are visible to
   `make install/upgrade/test` too.
6. **Translations**: plain `-u` doesn't overwrite; use `--i18n-overwrite`;
   empty `msgstr` terms are skipped (never clean existing DB values).
7. **Image versions**: `muevetec/soltec-odoo:19.0.12-dev` is Odoo 19
   (correct). Older `19.0.x-dev` tags are also Odoo 19; the `1.0.6-dev` tag is
   **Odoo 16** — do not switch the Dockerfile to it.
8. **`mock_repo` placeholder**: `submodules/mock_repo/mock_module/` is a
   tracked placeholder (added in `42ded27`) that keeps the addons path valid
   while `submodules/` has no real modules. Keep it until you add your first
   real submodule, then it can be removed.
9. **Branch model**: `19.0` is the generic base/environment branch. Do project
   work on a utility branch (`19.0-<project>`) as a temporary tracker — the
   lasting code lives in the `submodules/` repos, not in the branch. Don't mix
   module commits between Odoo-version branches. Only commit/push when
   explicitly asked.
10. **Odoo-16 quick check**: a fresh image build silently downgrading to
    "Odoo version 16.0…" in the logs means the Dockerfile `FROM` was changed to
    a wrong tag — verify after `make build`.
11. **`arcaws.env.type`** changes apply live (no restart): switching
    homologation↔production takes effect immediately; an invalid value raises a
    `UserError` (no silent fallback).
