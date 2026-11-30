# Handoff — SolTec OCR accountant app

Date: 2026-11-25 (first written 2026-11-13; the sections after the current state are the historical progress log)
Workspace: `/home/ezeluduena/odoo/beca-2026/soltec-localdev19-ocr`
Supermodule branch: `19.0-dev`
Submodule: `submodules/odoo-ocr` (branch `19.0-dev`)

## Read first

- Design/UX spec: `submodules/odoo-ocr/docs/accountant-app-v1.md`
- Roadmap/status: `PLAN.md` (supermodule root; updated to v3)
- Submodule agent notes: `submodules/odoo-ocr/AGENTS.md`
- Module manifest: `submodules/odoo-ocr/account_invoice_ai_platform/__manifest__.py`

Do not duplicate those documents; they contain the agreed design, phases,
decisions and caveats.

## Current state (2026-11-25)

### Architecture

- `account_invoice_ai_platform` (19.0.2.0.0) is the **base** and installs
  standalone. It owns organizations, documents, batches, extraction
  runs/lines, annotations, predictions, validations, exports, the model
  registry, extraction services, base security/views, chart kits, guided
  client setup and the accountant app.
- `account_invoice_ai_evaluation` (19.0.2.0.0) **depends on the platform**. It
  keeps the evaluation console, wizards, metrics, dataset exports and
  researcher rules, in the separate **AI Evaluation** app. The platform must
  not depend on it again.
- Two apps: **Invoice Platform** (accountants) and **AI Evaluation**
  (managers/researchers).
- **Clients:** traditional **Clients** menu with Clients tree/form and New
  Client submenu; Account Packages and Organization Types stay under
  **Configuration**. The home Administration block was removed.
- **Shell/roles:** validators get the minimal shell; organization
  administrators keep the app menu sections (Batches, Clients, Configuration);
  Platform Managers/system administrators keep the full backend.
- AI record rules filter by the **active companies** (`company_ids` in the
  rule context), not all of `user.company_ids`.

### Repo / database

- Main `19.0-dev` at `200f37a`; `submodules/odoo-ocr` 19.0-dev at `a3099b7`;
  `submodules/odoo-union` at `3567ccc`; all pushed to origin.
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
- To use the evaluation console in the demo, install
  `account_invoice_ai_evaluation` on top of the platform.
- New tickets: `SUBMODULE_BASE_REF=origin/19.0-dev make ticket-new SLUG=<slug>`.
  The default `origin/19.0` is the generic base and does not include the
  invoice AI work.

## Historical state

The rest of this file is the historical progress log (2026-11-13 and later).
Use the current state above for the repository, database and architecture.

## Historical state — 2026-11-13

Implemented and tested (not committed):

- Phases 1–3 of the accountant app, in
  `account_invoice_ai_platform` (v19.0.1.6.0):
  batch upload/processing, accountant home, full-page “Nuevo lote”, two-pane
  review workspace, confirmation to a draft vendor bill, reviewer exception
  queue, return/exclude, second review, correction logging and Odoo activities.
- es_AR translations for both the evaluation core and the platform module.
- Domain backend remains in `account_invoice_ai_evaluation`; the app layer is
  separate.

State of the repo:

- Supermodule: `PLAN.md` and `Makefile` modified; the submodule gitlink is dirty.
- Submodule: `AGENTS.md` modified; `account_invoice_ai_platform/`,
  `account_invoice_ai_evaluation/i18n/` and `docs/accountant-app-v1.md` are
  untracked. Nothing committed.
- No commits were made in either repository.

Docker/DB:

- Services are running; Odoo is at http://localhost:8069.
- Demo database: `demo_ar` (Postgres container `db`), created with Argentina
  as country, ARS currency and `es_AR` as the active language. The old
  `ai_eval` database was backed up under `/tmp/opencode/backups/` and deleted.
- Organizations: `Estudio Contable Norte` (companies `Demo Norte SA`,
  `Demo Servicios SRL`) and `Estudio Contable Sur` (`Demo Sur SA`), all with
  the `ar_ri` chart and ARCA responsibility RI.
- Users: `admin`, `platform_manager`, `org_admin_a`, `org_admin_b`,
  `accountant_a1`, `accountant_a2`, `accountant_b1`, `reviewer_a1`,
  `reviewer_a2`, `reviewer_b1`, `researcher_a`, `researcher_b`. The admin
  keeps the full backend; the other demo users use the local demo password
  (reset locally if it is not recorded in the session).
- Demo data: 7 company-scoped suppliers (RI/Monotributo/Exento), AR products
  with IVA 21%, 3 batches with sample invoices (standard, A, multi-page,
  credit note) and one unbatched image document. The credit note is already
  waiting for a reviewer.

## Entry points / implementation notes

- Home client action: XML ID `account_invoice_ai_platform.action_ai_platform_home`,
  tag `account_invoice_ai_platform.home`.
- New batch: tag `account_invoice_ai_platform.new_batch`.
- Workspace: tag `account_invoice_ai_platform.workspace`; context accepts
  `batch_id`, `no_batch: true`, `document_id` and `reviewer_queue: true`.
- Login landing for shell users is set in
  `account_invoice_ai_platform/models/ir_http.py`.
- The app shell hides the Odoo app switcher, brand and menu sections; the
  evaluation console remains for managers/researchers.
- Backend RPC helpers used by the UI are in
  `account_invoice_ai_platform/models/ai_document.py` and
  `ai_annotation.py` (`get_review_data`, `action_confirm_review`,
  `action_send_to_review`, reviewer actions, upload helpers).
- The document form has an **Open in app** button
  (`action_open_platform_workspace`) so activities link into the workspace.

## Testing / verification

Run sequentially (do not run two Odoo upgrades/tests against the same DB in
parallel; this caused a transient cron/data parse error):

```bash
make test DB=demo_ar MODULE=account_invoice_ai_platform   # 29 tests
make test DB=demo_ar MODULE=account_invoice_ai_evaluation # combined run reported 81
```

- Pre-commit passes in the submodule for the changed files.
- UI was verified with Playwright (scripts under `/tmp/opencode/pwtest/`):
  home, new batch, multi-file upload, workspace, line/product editing,
  reviewer queue, return and reviewer confirmation; no console errors.
- After changing JS/XML/SCSS, run a module upgrade before restarting web:
  `docker compose exec -T web odoo ... -d demo_ar -u account_invoice_ai_platform --stop-after-init`,
  otherwise the old asset bundle attachment is served. A restart alone does not
  regenerate assets.

## Known gaps / pending work

- High-value review threshold is deferred.
- Explicit batch/document assignment, email notifications, line-to-PDF
  highlighting, app dashboard and mobile layout are deferred.
- Accountants can still reach evaluation-console actions by direct URL; the
  shell only hides the menus. If strict separation is required, restrict those
  actions/menus by group and re-test access rules.
- Document type names are now translated to Spanish for the types offered by the
  app (invoices, debit/credit notes, receipts and tickets A/B/C/M). Other l10n_ar
  types are not offered and may still display in English.
- Activities open the document form; the “Open in app” button bridges to the
  workspace.
- Next milestone is the pilot (Etapa 4): manual QA with real invoices,
  multi-organization checks, backups/credential rotation verification, and
  dataset validation.

## Suggested skills (call the Skill tool)

- `odoo-development` — Python/ORM/XML changes.
- `odoo-web-guidelines` — JS/Owl/SCSS under `static/src/`.
- `odoo-automated-tests` — tests for new behavior.
- `odoo-security` — menu/action restrictions, attachment access, multi-tenancy.
- `odoo-review` — review of the uncommitted module changes.
- `odoo-git` — commit/branch conventions when the user asks to commit.

## Suggested first actions

1. `make up` and run the two test commands above.
2. Review the uncommitted diffs; commit only when explicitly asked.
3. Pick the next item from “Known gaps / pending work” or start pilot hardening.

## Progress — pilot QA preparation (2026-11-13, later session)

- Environment started and modules synced; tests pass (29 platform, 83
  combined).
- Added `scripts/pilot-check.sh` and `make pilot-check`: services/database,
  installed modules, record rules, private attachments, a live multi-org probe
  (rolled back) and a backup/restore drill with automatic cleanup.
- Added `docs/pilot/qa-checklist.md` (Etapa 4 gates, single-org smoke,
  multi-org isolation, backup/restore, dataset validation, sign-off).
- Re-ran the secret scan: `../facturas-backend-UNC-PSI` still has the same two
  findings, so the pilot gate remains blocked. Recorded in
  `docs/security/secret-scan-2026-11-13.md`.
- Document type selector now includes receipts (4/9/15) and tickets
  (81/82/83/110-120), with Spanish es_AR labels for all 26 types. `_get_move_type`
  uses the l10n_ar `internal_type`, so ticket credit notes create `in_refund`.
- l10n_ar integration (v19.0.1.6.0): QR recipient/CAE/exchange-rate
  traceability and validation, document-type availability by ARCA
  responsibility, supplier fiscal profile, AFIP tax/UoM/currency mapping,
  purchase aliquot warnings, fiscal position mapping and document-number
  validation. Optional padrón button when `l10n_ar_fiscal_ws` is installed.
  Tests: 29 platform / 83 combined.
- Created the `demo_ar` demo database (Argentina, ARS, es_AR) with two
  organizations, three `ar_ri` companies, twelve users across all roles,
  company-scoped suppliers and sample batches/documents. The old `ai_eval`
  database and filestore were backed up and deleted.
- Viewer: PDFs keep the inline iframe viewer; images are converted to a derived
  PDF preview for the same iframe, while the original image remains untouched.
  Previews are generated on upload and by the 19.0.1.6.0 migration, dropped
  on confirmation and regenerated when the document is reopened.
- Still uncommitted in both repositories; no commits were made.

## Progress — single-role flow (2026-11-19, reviewer removal)

- Removed the **Reviewer role** entirely (platform v19.0.1.7.0, evaluation
  v19.0.1.6.0): group, reviewer queue, send/return actions, second review,
  activities. Notifications are chatter-only.
- Confirm gates are now **self-override**: any validator confirms duplicates /
  QR supplier / recipient / doc-type exceptions with a mandatory reason
  (audited in chatter + review notes). Posted bills remain manager-reopen
  only. `action_exclude` is validator-gated.
- Console annotation approve/reject is Platform-Manager-only
  (`_check_manager`); the app confirm path bypasses it as before.
- Batch closes when every document is confirmed/excluded (no flagged count).
- Migrations: evaluation pre-migrate copies former reviewers into the
  validator group; platform post-migrate resets stuck `waiting_reviewer` /
  `returned` documents to `pending`/`in_progress`, deletes stale activities
  and drops the orphan columns.
- Tests updated (duplicate/CIUT override now validator-level; second-review
  and return tests removed). Docs updated: `docs/accountant-app-v1.md`,
  `PLAN.md`, both AGENTS.md, evaluation README, both es_AR.po purged.
- Demo credentials normalized (2026-11-19): every demo user's password now
  equals its login name; verified end-to-end via the Playwright smoke login.

## Progress — guided client setup access fix (2026-11-24)

- Fixed the `AccessError` on `res.company` after creating a client from the
  account packages wizard (platform v19.0.1.8.1). The wizard used to return the
  new company form, but the web client overwrites the action
  `allowed_company_ids` with the session's active companies, so the core
  `res.company` record rule blocked the read. The wizard now returns a sticky
  summary notification (company, chart, accounts created/skipped) and closes;
  the company is still linked to the organization and granted to its users.
  The user reloads and switches to the new company in the company switcher.
- Tests: `account_invoice_ai_platform` full suite 38/38 green (run with
  `--workers=0`); the UI flow was rechecked with Playwright as `org_admin_a`.

## Progress — Batches list New button (2026-11-24)

- The Batches list (`action_ai_batch`) now sets `create="false"` and exposes a
  primary **New batch** header button (`display="always"`) that runs
  `action_ai_platform_new_batch`. The default New button created a bare batch
  record; both the home and the list now reach the full-page Nuevo lote screen.
- XML view change only: `-u account_invoice_ai_platform` + restart. Platform
  suite 38/38 green and the flow verified with Playwright.

## Progress — simplified shell for organization admins (2026-11-24)

- Platform v19.0.1.9.0: `_is_ai_platform_shell` now returns true for every
  platform user except the Platform Manager, so **Organization Administrators**
  also get the focused shell (no app switcher, brand or menu sections).
- The app home shows an **Administration** block to users with
  `group_chart_kit_manager` (org admins and platform managers): New Client,
  Account Packages, Organization Types and Organization. Validators do not see
  it.
- Platform Managers keep the full backend. Direct URLs to the hidden
  evaluation-console menus remain reachable (known gap unchanged).
- Tests: platform suite 39/39 green (`--workers=0`); roles checked with
  Playwright on `demo_ar` (org_admin shell + admin buttons, validator no admin
  block, manager full backend).

## Progress — platform / evaluation app separation (2026-11-24)

- The accountant app now has its own top-level **Invoice Platform** root menu
  (`account_invoice_ai_platform.menu_ai_platform_root`, platform icon). Its
  menus are only Batches, New Client and a Configuration menu with Account
  Packages / Organization Types.
- `account_invoice_ai_evaluation` owns the separate top-level **AI Evaluation**
  app (`menu_ai_evaluation_root`, landing on Annotations, evaluation icon) with
  the evaluation-console menus (Documents, Import invoice, Runs, Annotations,
  Validations, Predictions, Metrics, Exports and its Configuration).
- The platform no longer re-parents or renames the evaluation root menu; the
  evaluation module's data was updated to set it as a top-level app with its own
  action/icon. Versions: platform 19.0.1.10.0, evaluation 19.0.1.6.1.
- Roles: validators and org admins stay in the platform shell; only Platform
  Managers see both apps. Researchers see only AI Evaluation.
- Tests: combined evaluation + platform suite 94/94 green (`--workers=0`); the
  two apps and their menu sections were verified with Playwright on `demo_ar`.

## Progress — active-company filtering (2026-11-24)

- Fixed batches from other allowed companies appearing while a company was
  selected (platform 19.0.1.10.1, evaluation 19.0.1.6.2). The AI record rules
  for batches, corrections, documents, runs, lines, predictions, validations,
  annotations/annotation lines and exports now filter by the **active companies**
  (`company_ids` in the rule context) instead of all of `user.company_ids`.
  Platform Managers keep their global manager rule.
- Added regression tests for batches and documents under
  `allowed_company_ids`; combined evaluation + platform suite 96/96 green
  (`--workers=0`).
- UI verified on `demo_ar` as `org_admin_a` with the `cids` cookie: Demo Norte
  only shows Norte batches, Demo Servicios only Servicios, and Demo Sur never
  appears; with both active, both sets appear.

## Progress — dependency inversion, clients menu and new demo (2026-11-25)

- Inverted the module dependency: `account_invoice_ai_platform` is now the
  base (shared models, extraction services, security, base views and the
  accountant app) and `account_invoice_ai_evaluation` depends on it (console,
  wizards, metrics, dataset exports, researcher rules). Both 19.0.2.0.0.
- Added the traditional **Clients** menu (Clients tree/form + New Client),
  removed the home Administration block, and gave organization administrators
  a shell that keeps the app menu sections. Packages/types remain in
  Configuration.
- AI record rules now filter by active companies (the earlier multi-company
  fix) and the clients scope uses the dedicated `ai_platform_clients` context.
- Replaced `demo_ar` with a **platform-only** demo (evaluation uninstalled) and
  seeded 2 organizations, 3 client companies with `ar_ri`, 6 users, suppliers,
  products, 4 batches and 11 sample invoices. Services left running on 8069.
- Combined tests 112/112 green (`--workers=0`); platform-only install verified.
  Worktrees and ticket DBs (`chart-kits`, `clients-menu`, `dep-inversion`) were
  removed; only the main checkout and `demo_ar`/`ticket_template` remain.
