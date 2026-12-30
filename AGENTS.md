# Odoo LocalDev Environment Guide — soltec-localdev-odoo19 (19.0)

> Reference for AI agents (and humans) working in this repository.
> Living document — update it when the environment changes.
> All paths/commands below were verified against the working tree at
> `/home/ezeluduena/odoo/odoo-environment/soltec-localdev`
> on branch `19.0-dev`.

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
- Current branch: `19.0-dev` (per-Odoo-version branches are the norm; `19.0`
  is the generic base branch).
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
- **`19.0-dev` (this branch)** carries the project's actual submodules — see
  [Tracked submodules](#tracked-submodules) below.
- **Project/development branches** (e.g. `19.0-<project>`) are _utility_
  branches used to track a development effort until it is finished. They are
  not necessarily merged back into the base, and they are **not** the source of
  truth for module code. When the effort ends, the persistent result already
  lives in the submodules (and their own remotes), not in the branch.

### Tracked submodules

| Submodule                          | Upstream                                                  | Branch   | Purpose                                                                                                                              |
| ---------------------------------- | --------------------------------------------------------- | -------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| `submodules/odoo-argentina`        | `git@github.com:Mueve-TEC/odoo-argentina.git`             | 19.0     | Argentine localization: AR tax, ARCA/AFIP web services (`l10n_ar_fiscal_ws*`), payment bundle, `eh_*` mueve-modules, POS FE, reports |
| `submodules/odoo-argentina-envios` | `git@github.com:Mueve-TEC/odoo-argentina-delivery.git`      | 19.0     | Delivery / Correo Argentino shipping modules                                                                                         |
| `submodules/odoo-ocr`              | `git@github.com:Mueve-TEC/odoo-argentina-invoice-ocr.git` | 19.0-dev | `l10n_ar_factura_qr` + the invoice AI platform/evaluation modules                                                                    |
| `submodules/odoo-union`            | `git@github.com:Mueve-TEC/odoo-union.git`                 | 19.0     | Union / "sindicato" modules (affiliation, contributions, benefits, school positions)                                                 |
| `submodules/payment-sipago`        | `git@github.com:Mueve-TEC/payment_sipago.git`             | 19.0     | Sipago card-payment provider (web checkout), migrated to Odoo 19                                                                     |

Removed from this branch (were vendored before): `odooapps`, OCA
`bank-statement-import`, OCA `account-reconcile`. Recoverable from git history
if ever needed again.

## Project state (2026-11-25)

### Architecture — invoice AI platform

- **`account_invoice_ai_platform` (19.0.2.0.0) is the base** and installs
  standalone. It owns organizations, documents, batches, extraction
  runs/lines, annotations, predictions, validations, exports, the model
  registry, extraction services, base groups/ACLs/rules/views, chart kits,
  guided client setup and the accountant app.
- **`account_invoice_ai_evaluation` (19.0.2.0.0) depends on the platform.** It
  keeps the evaluation console, wizards, metrics, dataset exports and the
  researcher rules. The platform must **not** depend on it again.
- Two separate apps: **Invoice Platform** (accountants) and **AI Evaluation**
  (managers/researchers). The platform app has its own root menu and does not
  re-parent the evaluation menu.
- **Clients:** the platform has a traditional **Clients** app menu with a
  Clients tree/form and New Client submenu; Account Packages and Organization
  Types stay under **Configuration**. The old home Administration block was
  removed.
- **Shell/roles:** validators get the minimal shell; organization
  administrators get a shell that keeps the app menu sections (Batches,
  Clients, Configuration); Platform Managers/system administrators keep the
  full backend.
- AI record rules filter by the **active companies** (`company_ids` in the
  rule context), not by all of `user.company_ids`.

### Current checkout / demo

- Main branch `19.0-dev` at `200f37a`; `submodules/odoo-ocr` at `19.0-dev`
  `a3099b7`; `submodules/odoo-union` at `3567ccc`; all pushed to origin.
- No ticket worktrees remain. Ticket DBs were cleaned; `ticket_template` is
  the golden DB. Old stopped `tkt-aws-*` resources are unrelated.
- **`demo_ar` is platform-only** (evaluation is **uninstalled**): 2
  organizations, 3 client companies with `ar_ri` charts, 6 demo users,
  suppliers, products, 4 batches and 11 sample documents; `es_AR` active.
  Odoo is at http://localhost:8069 (pgAdmin 5050).
- Demo users (password = login): `platform_manager`, `org_admin_a`,
  `org_admin_b`, `accountant_a1`, `accountant_a2`, `accountant_b1`.
- Tests: combined platform+evaluation **112/112** green with `--workers=0`;
  platform-only install was also verified. The Makefile does not add
  `--workers=0`; use the raw command for the full suite.
- The inversion was validated on **fresh databases**. The previous `demo_ar`
  was deleted (backup: `/tmp/opencode/backups/demo_ar-20261125-173409.dump`
  plus the matching filestore copy). Existing DBs need migrations.
- To use the evaluation console, install `account_invoice_ai_evaluation` on
  top of the platform (it will activate the AI Evaluation app).
- **Tickets in this project:** create them from the integration branch, e.g.
  `SUBMODULE_BASE_REF=origin/19.0-dev make ticket-new SLUG=<slug>`. The
  default `origin/19.0` is the generic submodule-less/base branch and does not
  contain the invoice AI work.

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

These skills are installed globally in `~/.agents/skills/`. The third-party
`odoo-code-review`, `odoo-oca-developer` and `odoo-test` are **not** installed —
use `odoo-review` / `odoo-guidelines` for review and `odoo-automated-tests` for
tests, or add them with `find-skills`.

Other skills installed globally (general purpose): `customize-opencode`
(editing opencode's own config), `grill-me` / `grill-with-docs` (design
interviews). `caveman` (compressed output) is not installed; use `find-skills`
to add it or discover others.

#### Official Odoo skill library

The **official** Odoo skills from [`odoo/odoo` → `skills/`](https://github.com/odoo/odoo/tree/master/skills)
(`master` branch) are installed globally in `~/.agents/skills/`. They are
**interdependent** — install/load them together:

- `odoo-guidelines` — house rules for addon code (module structure, manifest,
  Python/ORM, fields, controllers, XML/data, QWeb reports, access rights,
  performance, tests). Points to `guidelines/*.md` sub-files.
- `odoo-web-guidelines` — house rules for web assets (`static/src/` JavaScript,
  Owl templates, SCSS), with `guidelines/*.md` sub-files.
- `odoo-review` — review workflow that dispatches each changed file to the
  matching `odoo-guidelines` / `odoo-web-guidelines` / `odoo-security` material.
- `odoo-security` — official security audit (access control, injection, sudo,
  controller auth/CSRF, file access, deserialization, XSS/Markup).
- `odoo-git` — Odoo git conventions: commit message format (`[TAG] scope:`),
  branch choice/naming, and pull-request hygiene.

Notes:

- The official `odoo-security` **replaced** the previous third-party
  `odoo-security` skill (backed up at `~/.agents/skills/odoo-security.bak-*`).
  Prefer the official one; it is what `odoo-review` links to.
- The official library **overlaps** the pre-existing third-party Odoo skills
  above (`odoo-development`, `odoo-code-review`, `odoo-security`). When they
  disagree, treat the official `odoo-*` house rules as authoritative; the
  `odoo-upgrade` / `odoo-automated-tests` / `odoo-oca-developer` / `odoo-test`
  skills remain the go-to for version migration, tests, and OCA scaffolding.
- Sourced from `master`, not the `19.0` branch (the `skills/` dir does not exist
  on `19.0`); copied manually, so `.skill-lock.json` does not track them. To
  refresh, re-clone `odoo/odoo` with sparse checkout of `skills/` (all five
  dirs: `odoo-git`, `odoo-guidelines`, `odoo-review`, `odoo-security`,
  `odoo-web-guidelines`) and re-copy.
- `grill-with-docs` was installed through `npx skills add
mattpocock/skills@grill-with-docs -g -y`, so it **is** tracked in
  `~/.agents/.skill-lock.json`; refresh it with `npx skills update`.

```python
# Pseudocode the agent should follow at task start
if task involves <one of the rows above>:
    invoke skill("<name>")  # via the skill tool
```

## Repository Layout

```
soltec-localdev-odoo19/
├── Dockerfile              # FROM muevetec/soltec-odoo:19.0.12-dev (SOL3, Odoo 19)
├── docker-compose.yml      # web (Odoo) + db (postgres:14) + pgadmin (+ optional embedding sidecar)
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
   from `submodules/` by `copy_addons.sh`**. Holds the `mock_module` placeholder
   plus every module with a manifest under `submodules/` (all four tracked
   submodules sync into it).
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
  - Host port **8070** (`WEB_PORT` override) → http://localhost:8070
  - Runs with `--workers=0` so the threaded server accepts the websocket
    upgrade on the published port (Odoo 19 otherwise only serves websockets on
    the evented port 8072, which the stack does not publish).
  - Addons path (see above); bind mount `./custom-addons:/mnt/custom-addons`;
    named volume `odoo-web-data:/var/lib/odoo`.
  - DB env: `HOST=db`, `USER=odoo`, `PASSWORD=odoo`.
- **db** — `postgres:14`, user/db/pass `odoo`/`odoo` (init DB `postgres`),
  host `db:5432` on the `odoo-network`; volume `postgres-data`.
- **pgadmin** — `dpage/pgadmin4`, host port **5051** (`PGADMIN_PORT`
  override) → http://localhost:5051, login `admin@hola.com` / `admin`;
  connect to host `db`, port `5432`, user `odoo`, password `odoo`.
- **embedding** (optional, Compose profile `embedding`) — CPU embedding
  sidecar for `l10n_ar_invoice_match` T3 (FastAPI + fastembed/ONNX, default
  `intfloat/multilingual-e5-small`). Source:
  `submodules/odoo-ocr/sidecar/embedding/`; image
  `soltec-localdev-embedding:1.0`; host port **8081**
  (`127.0.0.1:${EMBEDDING_PORT:-8081}`) and `http://embedding:8000` from
  Odoo. Start with
  `docker compose --profile embedding build embedding && docker compose --profile embedding up -d embedding`.
  It is disabled in the Odoo settings by default and is not part of the
  addons path. The model is downloaded at image build time; swapping it
  requires the `EMBEDDING_MODEL`/`EMBEDDING_MODEL_FILE`/`EMBEDDING_DIM` build
  args. See the sidecar README and ADR 0006.

Parallel checkouts: put `WEB_PORT`/`PGADMIN_PORT` in a `.env` file (Compose
reads it automatically) instead of editing `docker-compose.yml`.

Notes:

- No `.env` in the main checkout (the sibling OCR checkout uses one for its
  ports), no db-filter, no `--test-enable` in the compose `command`. Create DBs
  via the web "Manage Databases" page (master password screen) and pass
  `-d <db>` on every CLI invocation.
- `docker compose exec web odoo` bypasses the entrypoint env vars, so **always**
  pass `--db_host=db --db_user=odoo --db_password=odoo` on CLI runs.
- If the container is not running, use `docker compose run --rm web` instead of
  `docker compose exec web`.

### Sibling OCR pilot checkout

`~/odoo/beca-2026/soltec-localdev19-ocr` is a second checkout of this
supermodule on the same `19.0-dev` branch. It keeps its own `.env`
(`WEB_PORT=8069`, `PGADMIN_PORT=5050`), Docker project/volumes and the new
platform-only `demo_ar` database; the supermodule history and submodule
revisions are shared. Update it with `git fetch local-main && git merge
local-main/19.0-dev` and re-run `make sync`. The submodule/worktree state is
the integrated invoice AI revision (`submodules/odoo-ocr` 19.0-dev); see
[Project state](#project-state-2026-11-25).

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
> module with a manifest it contains. This branch already ships the four
> submodules listed in [Tracked submodules](#tracked-submodules); the generic
> `19.0` base ships none — add further repos the same way as needed.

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
- `submodules/odoo-argentina` carries its own adhoc pre-commit stack; if the
  dir exists, run `make lint-odoo-ar` (or
  `cd submodules/odoo-argentina && pre-commit run --all-files`).
- `submodules/odoo-ocr` and `submodules/odoo-union` ship their own
  `.pre-commit-config.yaml`: `cd submodules/<repo> && pre-commit run --all-files`.
- `submodules/payment-sipago` has no lint config: `ruff check submodules/payment-sipago`.
- **No git hooks are installed** (`core.hooksPath` unset) — `git commit` runs
  the linter only if pre-commit is invoked manually. Lint changed files with
  `pre-commit run ruff --files <path> && pre-commit run ruff-format --files <path>`
  before committing.
- **No type checker** is configured (`mypy`/`pyright` absent).

## Security scanning & pilot QA

Ported from the OCR environment (`~/odoo/beca-2026/soltec-localdev19-ocr`,
branch `19.0-ocr`) on 2026-11-24 so both environments share the same gates.

- **Secret scanning**: `make secret-scan SECRET_SCAN_PATHS="<paths>"` (default
  path `.`) uses `gitleaks`/`trufflehog`, with a Docker fallback. Findings are
  redacted and the command exits non-zero when something is found. Config:
  `.gitleaks.toml`; script: `scripts/secret-scan.sh`.
- **Pilot readiness**: `make pilot-check DB=<db>` checks services, database,
  installed modules, record rules for every AI model, private document
  attachments, a live (rolled-back) multi-organization probe and a
  dump/restore drill. Add `PILOT_SECRET_SCAN=1` to include the secret gate.
- **Docs**: `docs/pilot/qa-checklist.md`, `docs/pilot/readiness-2026-11-13.md`,
  `docs/security/*`, `PLAN.md`, `PLAN_DE_CUENTAS.md` and
  `handoff-soltec-ocr-accountant-app.md`.
- **Known blockers**: the QA checklist was updated on 2026-11-24 for the
  single-role flow, chart-of-accounts packages and item matching; re-run it
  after the Etapa 0 fixes. The security gate is **blocked** by two findings in
  `../facturas-backend-UNC-PSI` (OAuth client secret and service-account key);
  do not start the pilot until they are revoked/rotated and the scan is clean.
  Phase-4 hardening still lists the evaluation-console action restriction and
  server-side upload limits as open gaps (see the checklist).

## Documentation

- **`README.md`** (root, Spanish) — user-facing setup guide.
- **`AGENTS.md`** — this file (opencode project context, auto-loaded).
- **`PLAN.md`**, **`PLAN_DE_CUENTAS.md`**, **`handoff-soltec-ocr-accountant-app.md`**
  — project roadmap, chart-of-accounts design and OCR app handoff, restored on
  2026-11-24 from the OCR environment. Module-specific behavior still lives in
  the submodule docs.
- Module-level migration/ops docs live **inside the submodules** (the durable
  source of truth): `submodules/odoo-argentina/MIGRATION_19.md` (18→19
  backlog + ARCA A5 response-shape reference),
  `submodules/odoo-argentina/POS_CONTEXT.md` (POS/ARCA error dictionary +
  homologation setup + test commands),
  `submodules/odoo-union/MIGRATION_NOTES.md` (do-not-port list + validation
  checklist). These were salvaged from the supermodule `PLAN.md` /
  `migration.md` / `POS_context.md` deleted in the `19.0` cleanup — originals
  remain in git history (`git show ffe54b7:<file>`).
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
   connection to every database it discovers, so the fallback is the usual
   path while the main stack is up. The filestore is copied from
   `ticket_template` into the ticket's own volume.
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
   collide with the running web container's 8070.
5. **`Makefile` `ADDONS_PATH` includes `/mnt/extra-addons`** (same as the
   compose command), so image-baked modules are visible to
   `make install/upgrade/test` too.
6. **Translations**: plain `-u` doesn't overwrite; use `--i18n-overwrite`;
   empty `msgstr` terms are skipped (never clean existing DB values).
7. **Image versions**: `muevetec/soltec-odoo:19.0.12-dev` is Odoo 19
   (correct). Older `19.0.x-dev` tags are also Odoo 19; the `1.0.6-dev` tag is
   **Odoo 16** — do not switch the Dockerfile to it.
8. **`mock_repo` placeholder**: `submodules/mock_repo/mock_module/` is a
   tracked placeholder (added in `42ded27`). This branch now ships real
   submodules ([Tracked submodules](#tracked-submodules)), so the placeholder is
   redundant — safe to remove here (delete `submodules/mock_repo`, re-run
   `copy_addons.sh`); it is only needed on the submodule-less `19.0` base.
9. **Branch model**: `19.0` is the generic base/environment branch; `19.0-dev`
   (this branch) tracks the project submodules. Do project work on a utility
   branch (`19.0-<project>`) as a temporary tracker — the lasting code lives in
   the `submodules/` repos, not in the branch. Don't mix module commits between
   Odoo-version branches. Only commit/push when explicitly asked.
10. **Odoo-16 quick check**: a fresh image build silently downgrading to
    "Odoo version 16.0…" in the logs means the Dockerfile `FROM` was changed to
    a wrong tag — verify after `make build`.
11. **`arcaws.env.type`** changes apply live (no restart): switching
    homologation↔production takes effect immediately; an invalid value raises a
    `UserError` (no silent fallback).
12. **ARCA request templates are data, not code**: the WSFE request body lives
    in `l10n_ar_fiscal_ws{,_fe}/data/arcaws.xml` but is **stored in the DB** as
    `arcaws.method.definition_dict` and evaluated with `safe_eval`. Editing the
    XML without running `-u <module>` leaves the DB executing the **old**
    template. After any change to those files: `copy_addons.sh` + restart +
    `-u l10n_ar_fiscal_ws,l10n_ar_fiscal_ws_fe` on **every** DB using the stack
    (in this harness `test_pos`, `pos_fix`, `admin` — confirm the list with the
    human before a deploy). Full dictionary of ARCA error codes and homologation
    setup: `submodules/odoo-argentina/POS_CONTEXT.md`.
13. **pyOpenSSL is pinned at 26.4.0 on this image** and dropped the old
    `crypto.X509Req` / `crypto.dump_certificate_request` API (CSR generation must
    use the `cryptography` package, as in `arcaws_certificate_alias.py`), and its
    malformed-PEM message is `"no start line"` (not the legacy
    `"Expecting: CERTIFICATE"`). Do not assume the pyafipws-era `crypto.*` API
    exists.
14. **Don't commit loose planning notes** (e.g. `update_plan*.md`): durable
    outcome belongs in the submodule docs (`POS_CONTEXT.md`, `MIGRATION_19.md`)
    or in the PR/issue, not as tracked scratch files in this repo.
