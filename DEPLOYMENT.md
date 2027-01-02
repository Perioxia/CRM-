# Deployment

Production is one Ubuntu 26.04 server behind crm.perioxia.com: nginx → Next.js website (`crm-frontend`, port 3000) → FastAPI backend (`crm-backend`, port 8000). The database is Neon PostgreSQL; Redis runs on the server.

## How a change goes live

1. Merge a pull request into `main`. The **Tests** workflow runs.
2. If Tests pass, the **Deploy** workflow starts and waits for approval: Actions → Deploy → *Review deployments* → *Approve*. Pick a quiet time; a backend restart drops chat and calls for a few seconds. Nothing goes live until you approve. If several merges are waiting, handle the run marked *Waiting* first (approve or reject it); the newest one queued behind it asks next, and runs in between are skipped.
3. GitHub connects to the server with a key that can only run `deploy/gate.sh`, which runs `deploy/deploy.sh` from the commit being deployed.
4. `deploy.sh` checks the server, builds and test-runs the website in a separate folder (port 3001), switches the live site, checks again, and rolls back by itself if any check fails.

Only what changed restarts:

| Change | What happens | Downtime |
|---|---|---|
| `frontend/` | website rebuilt (about 5 minutes before the switch) | about 5 s |
| `backend/` code | backend restarted | about 8 s (chat and calls reconnect) |
| docs, tests, CI only | the server's checkout moves forward | none |

## What it never does

It never changes the database or installs Python packages. If an update needs either, the deploy stops before touching anything and says what is missing. Do that step by hand, then open the failed Deploy run and choose *Re-run jobs*.

It also never edits `backend/.env`. If new code needs a new setting, add it on the server before approving the deploy.

`deploy/deploy.sh` is taken from the commit being deployed, so review changes to `deploy/` as carefully as app code before approving.

**Database migration.** Migrations must work with the old code still running (add columns or tables; drop or rename only in a later release). Make a Neon backup branch first, then on the server:

```bash
cd /home/ubuntu/deploy && rm -rf migrate && mkdir migrate
git -C /home/ubuntu/CRM- fetch origin main && git -C /home/ubuntu/CRM- archive origin/main | tar -x -C migrate
cd migrate/backend && ln -s /home/ubuntu/CRM-/backend/.env .env
/home/ubuntu/CRM-/backend/venv/bin/alembic upgrade head
```

**Python packages.** Install exactly the versions the deploy listed:

```bash
/home/ubuntu/CRM-/backend/venv/bin/pip install 'name==version'
```

## Release with migration 048 (WhatsApp files, billing, guest bookings)

Before approving the deploy, run the database migration (`048_whatsapp_media_read`) as above. The deploy stops until it has run.

Straight after the deploy:

- **WhatsApp:** inbound messages are refused until each company pastes its new webhook address (Settings → WhatsApp) into Gupshup. Tell companies that use WhatsApp before you deploy. The address is derived from `SECRET_KEY`, so changing that key changes it.
- **Billing:** put each plan's Razorpay plan id in the platform console (Plans). In Razorpay, point `subscription.charged`, `subscription.activated`, `subscription.cancelled`, `subscription.halted` and `payment_link.paid` at `/api/billing/webhook`. A company that has paid before and lapses loses access 7 days after its paid period ends; its admin can still sign in and pay.
- **Uploads:** WhatsApp files are stored in `backend/uploads/whatsapp/`, so include it in backups. nginx must accept request bodies of at least 16 MB.

## Scheduled jobs (one-time server step)

The backend has no scheduler. Reminders, daily digests, Google Sheet pulls, scheduled report emails, webhook retries, score refreshes and prediction training run only when `backend/scripts/run_scheduled_jobs.py` is started, which two systemd timers in `deploy/systemd/` do:

| Timer | Runs | When |
|---|---|---|
| `crm-jobs.timer` | `reminders reports webhooks` | every 15 minutes |
| `crm-jobs-daily.timer` | `scoring predictions` | 20:30 UTC (02:00 IST) |

The units assume the same user, checkout and venv as the deploy scripts, and read `backend/.env`. First check `systemctl cat crm-backend`: if it has `Environment=` or `EnvironmentFile=` lines, add the same lines to both `.service` files. Then, on the server, once this code is live:

```bash
sudo cp /home/ubuntu/CRM-/deploy/systemd/crm-jobs* /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl start crm-jobs.service   # first run now; it sends whatever is already due
journalctl -u crm-jobs -n 50            # ends with "jobs=reminders,reports,webhooks companies=N failures=0"
sudo systemctl enable --now crm-jobs.timer crm-jobs-daily.timer
```

The first run sends everything overdue and not yet sent, in one batch: task and follow-up emails, and WhatsApp cadence messages to leads for companies that set a cadence template. Before starting it, count what is waiting (`tasks` and `follow_ups` rows with `reminded_at IS NULL` and a past date) and clear or mark anything too old to send.

A failed job leaves the unit in `failed` state (`systemctl --failed`) and the reason in the journal; the next timer run tries again. A scheduled report that cannot be emailed counts as a failure. Only active and in-trial companies are processed, not sandboxes. Deploys do not install or change these units: after editing one, copy it again and run `daemon-reload`.

## Check-only run

Actions → Deploy → *Run workflow* on `main`, then approve. It builds and test-runs the latest `main`; nothing live changes.

## Rolling back

- A failed check after the switch rolls back automatically.
- Later: revert the commit in GitHub and deploy that, or follow `/home/ubuntu/deploy/cd-<time>-deploy/ROLLBACK.txt` (the previous website build is kept for the last two deploys).

## Logs

GitHub shows the run. The server keeps it in `/home/ubuntu/deploy/cd-<time>-<check|deploy>/run.log`, with the build logs beside it. The repository is public, so its Actions logs are public too; the scripts print only status lines.

## Turning it off

- Pause: Actions → Deploy → ⋯ → *Disable workflow*.
- Remove: delete the `crm-deploy-gate` line from `/home/ubuntu/.ssh/authorized_keys`.

## One-time setup (new server or new owner)

The scripts expect: the checkout at `/home/ubuntu/CRM-` on `main`, the `crm-frontend` and `crm-backend` services, the backend venv at `backend/venv`, Node at `/usr/bin/node`, and the `ubuntu` user with passwordless sudo.

1. On the server, install the gate: `install -D -m 755 deploy/gate.sh /home/ubuntu/bin/crm-deploy-gate`. Changes to `gate.sh` must be installed again by hand; `deploy.sh` is always taken from the commit being deployed.
2. Make a key pair on your computer: `ssh-keygen -t ed25519 -N '' -C github-deploy -f deploy_key`. Add `deploy_key.pub` to `/home/ubuntu/.ssh/authorized_keys` as one line:
   `restrict,command="/home/ubuntu/bin/crm-deploy-gate" ssh-ed25519 AAAA... github-deploy`
3. GitHub → Settings → Environments → new environment `production-server`: required reviewer (you), deployment branches limited to `main`. Add three environment secrets:
   - `DEPLOY_HOST`: the server's IP address
   - `DEPLOY_SSH_KEY`: the contents of `deploy_key` (the private key)
   - `DEPLOY_KNOWN_HOSTS`: the output of `ssh-keyscan -t ed25519 <ip>`, after checking its fingerprint matches `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub` on the server
4. Delete `deploy_key` from your computer and do a check-only run.
