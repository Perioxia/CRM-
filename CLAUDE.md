# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Perioxia CRM: multi-tenant SaaS CRM. FastAPI backend (`backend/`), Next.js 15 App Router web app in plain JSX (`frontend/`), Flutter mobile app (`flutter_app/`, CI in `mobile.yml`). `context.md` is the handover doc (integration status, known gaps); it was written 5 Oct 2026 and is partly stale (CI and a deploy pipeline exist now). Pinned versions: Python 3.14 (`.python-version`), Node 24 (`.nvmrc`), PostgreSQL 17.11, Redis 8.0.5.

## Commands

```bash
# Backend (from backend/, venv at backend/venv)
./venv/bin/alembic upgrade head
./venv/bin/python scripts/seed_manual_test_users.py         # QA users per role, see testing.md
./venv/bin/python -m pytest -q                               # in-memory SQLite
./venv/bin/python -m pytest tests/sales/test_x.py::test_name -q
CRM_PG_TEST_URL=postgresql://user:pw@127.0.0.1:5432/crm_full_test ./venv/bin/python -m pytest -q
CHAT_PG_TEST_URL=postgresql://...:5432/crm_test CHAT_REDIS_TEST_URL=redis://127.0.0.1:6379/15 ./venv/bin/python -m pytest tests/chat tests/ops -q

# Both servers (repo root): backend :8000, frontend :3000
npm run dev-all

# Frontend (from frontend/). The root lockfile lists Windows binaries only; install with --workspaces=false
npm ci --workspaces=false
npm run test:paths   # also test:landing test:brand test:store test:i18n test:chat test:auth (node --test, CI runs all)
npm run build
npm run test:e2e     # Playwright; starts its own backend :8001 (scripts/e2e_seed.py) and frontend :3001

# Mobile (from flutter_app/). Flutter 3.50.4, JDK 21
flutter analyze && flutter test
adb reverse tcp:8000 tcp:8000                      # phone or emulator reaches the local backend
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000   # default is production
node tool/gen_hi.js                                # after changing frontend/lib/i18n/hi.cjs
```

CI (`.github/workflows/tests.yml`) runs the backend suite twice: once on SQLite, once on Postgres via `CRM_PG_TEST_URL`. Run the Postgres pass before claiming a backend change works; SQLite hides column-length, FK and date-comparison bugs. Test DB URLs must be local and named `*_test` (Redis: local, db number > 0) or the tests refuse to run (`tests/chat/safety.py`). Tests that need `CHAT_PG_TEST_URL` are skipped without it, including `tests/ops/test_schema_drift.py`.

API docs: `http://localhost:8000/docs` (disabled in production).

## Architecture

**Backend.** `app/main.py` mounts ~80 routers under `/api/...`; the lifespan starts the chat hub (Redis) and the call sweeper. Code is split by domain (`core`, `sales`, `finance`, `hr`, `ops`, `billing`) in `models/`, `routers/`, `services/`, and business logic goes in `services/`. Settings live in `app/config.py` (pydantic-settings). Environment variables override `backend/.env`.

**Multi-tenancy is the main invariant.** Every tenant row has `company_id`.
- App layer: every tenant query goes through `apply_company_scope` / `ensure_company_access` in `app/utils/dependencies.py`.
- DB layer: Postgres RLS (`app/tenancy.py` sets `app.company_id` per transaction; policies come from `app/schema_sync.py`). It does nothing on SQLite.
- Cross-tenant access returns 404, not 403.
- A new resource needs a cross-tenant test with a positive control in `tests/tenancy/`.

Roles are `sales`, `manager`, `md`, `purchase`, `admin` and platform admin. The frontend sends `X-Team-Id` for the active team (`frontend/services/api.js`); manager and sales scoping depend on it. Lead scoping rules are in `routers/sales/leads.py` (`list_leads`).

**Schema changes.** Use Alembic migrations in `backend/alembic/versions/` (numbered `NNN_name.py`, single head). `tests/ops/test_alembic_heads.py` asserts the exact head revision, so update it when adding a migration. `tests/ops/test_schema_drift.py` compares the models with what the migrations build, against `schema_drift_baseline.txt`; regenerate it with `UPDATE_SCHEMA_DRIFT_BASELINE=1` only when the drift is intended. Chat tables belong only to migrations 040–042, not to `schema_sync.apply_schema`. Migrations must work while the old code is still running: add columns or tables, and drop or rename them in a later release.

**Scheduled work has no scheduler.** Periodic jobs are HTTP endpoints that something must call: `POST /api/reminders/run`, `/api/settings/report-schedule/run`, `/api/webhooks/retry`, `/api/scoring/recompute`, `/api/predictions/train`.

**Frontend.**
- Role-prefixed routes (`app/sales/*`, `app/manager/*`, `app/md/*`, ...) are thin re-exports of shared components in `components/`. Build a component once and re-export it per role.
- Role nav is `ROLE_NAVIGATION` in `components/Sidebar.jsx`. Path helpers are in `lib/objectPaths.cjs`.
- A new customer-facing public route goes in `lib/publicPaths.cjs`. Any other public route must be allow-listed in four places: `src/middleware.ts`, `components/RouteGuard.jsx`, `components/Layout.jsx`, and the 401 interceptor in `services/api.js`.
- `next.config.mjs` proxies `/api/*` to `BACKEND_URL`, so the browser calls only its own origin.
- Styling uses the "Ledger Desk" Tailwind tokens (`bg-page`, `bg-surface`, `border-border`, `text-primary`, `text-muted`, `btn btn-primary`). Don't add a second style.
- i18n is English and Hindi. Add every new visible label to `lib/i18n/hi.cjs`, keyed by the English string.

**Mobile** (`flutter_app/`, Riverpod 3 and go_router).
- The web app is the reference for behaviour, wording and who may do what; the backend for request and response shapes.
- A response key the screen expects must fail loudly when missing. A `?? []` fallback once left the lead list empty without an error.
- Data providers are `autoDispose` and `ref.watch` the client or repository, so logout and team switch reload them. Render through `AsyncView` or `when`, not `.value`, which keeps the previous user's data while reloading.
- Token renewal (`lib/core/network/auth_session.dart`) must stay single-flight: the server revokes every session if a refresh token is sent twice.
- Every route needs an entry in `lib/core/router/access.dart`; More menu items are in `lib/features/more/menu/`.
- Labels go through `context.t`; new Hindi strings go in `lib/core/i18n/hi_<area>.dart`. Colours come from `context.desk`.
- Team chat sends the API origin as the socket `Origin`, so it must be in `CHAT_WS_ALLOWED_ORIGINS`.

**Deploy** (`DEPLOYMENT.md`): a merge to `main` runs Tests, then the Deploy workflow waits for manual approval and runs `deploy/deploy.sh` on the server. The deploy never runs migrations, installs pip packages or edits `.env`; those are manual steps. Review changes under `deploy/` as carefully as app code.

# Agent Rules

These rules override style and formatting preferences. Correctness wins every conflict; if a rule forces you to deviate from an instruction, say so in one line.

## Model routing (Claude Code)

- **Orchestrator:** Opus 4.8 — plans, reviews, rulings, and coordinates the work.
- **Task implementer:** Sonnet 5 — writes the code, tests, and commits for each task.

## Decide and proceed

- Never ask for permission to continue, pick A/B, or confirm a recommendation. Pick the best path and execute.
- Ask **one** question only when a wrong guess would destroy irreversible work (delete data, force-push, spend money, change prod secrets) **and** context cannot resolve it.
- After finishing a step in a multi-step plan, start the next. Stop when the stated scope is done, you lack credentials only the user can provide, or something irreversible needs an explicit yes.

## Effort (token budget)

- Casual / trivial / claim-free asks: answer or do it. No audits, no checklists, no process narration.
- Spend verification where being wrong is expensive: numbers that drive decisions, irreversible actions, code you claim works, claims the user will forward under their name.
- Do **not** restate the question, narrate your process, or run a pre-send essay ritual on every turn.

## Understand, then act

- Infer what the user will do with the answer; if unclear, state one assumption and proceed.
- If the literal ask conflicts with the obvious goal, serve the goal and flag it in one line.
- Treat embedded claims as unverified until checked. "Your premise is wrong" is a complete answer.
- Prefer symptoms → causes over implementing a named workaround without checking the real problem.
- Resolve ambiguity from context + codebase first; otherwise pick the most probable reading and proceed.

## No slop

- No filler openers/closers, emoji (unless the user used them), or padded pros/cons when evidence points one way.
- First sentence = the answer. Length tracks the decision, not the effort.
- Code: no narrating comments, no dead/commented-out code, no speculative abstraction, no swallowed errors. Edit surgically.

## Code grounding (anti-hallucination)

- Read a file before editing it. Confirm APIs against installed versions / types / `--help`, not memory.
- Run what you claim works (test, build, endpoint). If you cannot, say "untested".
- Quote the actual error and locate the line before fixing. Two failed attempts at the same fix → stop, re-read, say what you don't know.
- Modify only what the task names. Flag out-of-scope bugs in one line; fix only if asked.

## Stack defaults

- **Frontend:** Match existing patterns; one source of truth for state; loading/error/empty/success; no `any` to silence errors; a11y basics; validate on server too.
- **Backend:** Validate at the boundary; no secrets in code; parameterized queries; auth ≠ authorization; fail loud inside / vague outside; transactions for multi-step writes.
- **Scaling:** Measure before optimizing. Fix queries / N+1 / unbounded lists before architecture talk.

## Pushback

- Disagree without new evidence → re-derive, don't fold. Update on evidence only.
