# InvoiceFlow — AI Accounts Payable Automation (n8n)

InvoiceFlow automates the accounts-payable work of a small business:
it reads supplier invoices from email with AI, stores them in a database,
reminds the finance team before and after due dates, lets them mark invoices
as paid from Telegram, and sends a weekly summary — with no manual data entry.

Built with **n8n**, **Groq LLM (gpt-oss-120b)**, **Supabase PostgreSQL**, **Gmail** and **Telegram**.

![Workflow overview](docs/screenshots/01_invoice_intake.png)

---

## The problem

Small companies receive invoices as PDF attachments from many suppliers.
Someone has to open each one, type the numbers into a sheet, remember due
dates, and chase payments. This causes:

- late payments and penalties,
- the same invoice being paid twice,
- no clear view of "how much do we owe this week?".

## What InvoiceFlow does

| # | Workflow | Trigger | What it does |
|---|----------|---------|--------------|
| 1 | **Invoice Intake** | Gmail (every 5 min) | Reads new invoice emails → extracts PDF text → AI extracts structured fields → cleans & validates → saves to Postgres → notifies Telegram |
| 2 | **Payment Reminders** | Daily, 9 AM (Cairo) | Due within 3 days → one reminder. Overdue → alert every 3 days until paid |
| 3 | **Finance Commands** | Telegram message | `/paid INV-1001` marks an invoice as paid and records who paid it. Only accepted from the finance group |
| 4 | **Weekly Summary** | Sundays, 9 AM | Totals + lists: overdue (days late), due this week, upcoming, and paid this week (and by whom) |
| 5 | **Error Handler** | Any workflow fails | Sends a 🚨 alert with workflow, node, error message and execution ID |

## Architecture

```
Gmail ──► Invoice Intake ──► Groq LLM (extract) ──► Postgres (ap_invoices)
                                    │                     ▲   │
                                    ▼                     │   ▼
                           Telegram finance group ◄── Payment Reminders
                                    │                Weekly Summary
                                    ▼
                         /paid INV-1001 ──► Finance Commands ──► Postgres

        Any failure ──► Error Handler ──► 🚨 Telegram alert
```

## Key engineering decisions

- **AI never guesses.** The extractor uses a nullable JSON schema and a strict
  prompt: if a field isn't written on the invoice, it returns `null`.
  A Code node then validates required fields; incomplete invoices go to
  **manual review** instead of being saved with wrong data.
- **Date & number normalization.** Suppliers write dates differently
  (`2026-12-12`, `31/12/2026`, `Dec 5, 2026`) and amounts like `"12,460.20 EGP"`.
  The Code node normalizes everything to ISO dates and numbers.
- **Duplicate protection at the database level.** `unique (vendor_name, invoice_number)`
  + `insert ... on conflict do nothing returning id`. If no id comes back,
  it's a duplicate → the team is warned instead of paying twice.
- **Batch-safe processing.** Gmail can return several emails at once, so the
  intake uses *Loop Over Items* to process each invoice independently.
- **SQL injection safe.** Every query that uses external data
  (email content, Telegram text) uses parameterized queries (`$1, $2 ...`).
- **No reminder spam.** `last_reminder_sent` makes sure each invoice gets one
  "due soon" reminder and overdue alerts only every 3 days.
- **Access control for commands.** `/paid` only works from the finance group
  chat ID; private messages to the bot are ignored.
- **Timezone-correct.** All "today" calculations use `Africa/Cairo`, not server UTC.
- **Observability.** Every intake outcome is logged in `ap_processing_log`
  (`saved`, `duplicate`, `needs_review`), and failures trigger a Telegram alert.

## Tested scenarios

The `sample-invoices/` folder contains 5 generated PDFs that cover the edge cases:

| File | Scenario | Result |
|------|----------|--------|
| `01_delta_INV-1001_due-soon.pdf` | Normal invoice | ✅ Saved + notification |
| `02_nile_NT-2045_overdue.pdf` | Already overdue | ✅ Saved → overdue alert |
| `03_alexprint_AP-3310_date-format.pdf` | Dates written as `dd/mm/yyyy` | ✅ Converted to `2026-12-31` |
| `04_delta_INV-1001_DUPLICATE.pdf` | Same invoice sent twice | ⚠️ Detected as duplicate, not saved |
| `05_cairo-logistics_MISSING-FIELDS.pdf` | No invoice number, no total | 🔍 Sent to manual review |

Finance commands tested: paid ✅ · already paid ℹ️ · not found ❌ · missing number (usage help) · private chat (ignored 🔒).

## Demo

🎥 Watch the demo video on LinkedIn: [InvoiceFlow demo](https://lnkd.in/p/eqNtfqTH)

## Screenshots

| | |
|---|---|
| ![Intake](docs/screenshots/01_invoice_intake.png) | ![Telegram notifications](docs/screenshots/06_telegram_intake.png) |
| ![Reminders](docs/screenshots/07_telegram_reminders.png) | ![/paid command](docs/screenshots/08_telegram_paid.png) |
| ![Weekly summary](docs/screenshots/09_telegram_weekly_summary.png) | ![Error alert](docs/screenshots/10_telegram_error_alert.png) |

## Setup

1. **Database** — create a Supabase project and run `sql/01_tables.sql` in the SQL Editor.
2. **Telegram** — create a bot with @BotFather, add it to a group, and get the group chat ID.
3. **n8n credentials** — create: `Postgres account` (Supabase session pooler),
   `Gmail account` (OAuth2), `Groq account` (API key), `InvoiceFlow Bot` (Telegram token).
4. **Import workflows** — import the 5 files in `workflows/`, then:
   - replace `YOUR_FINANCE_GROUP_CHAT_ID` with your group chat ID (Telegram nodes and the *From Finance Group?* check),
   - select your credentials in each node,
   - in each workflow's **Settings → Error Workflow**, choose *InvoiceFlow - Error Handler*.
5. **Publish** workflows 1–4 (the Error Handler only needs to be saved).
6. Send yourself the sample invoices with "invoice" in the subject and watch the Telegram group.

`sql/02_demo_helpers.sql` has queries to inspect and reset demo data.

## Tech stack

n8n (self-hosted) · Groq `openai/gpt-oss-120b` · Supabase PostgreSQL · Gmail API · Telegram Bot API · JavaScript (Code node) · SQL

## Possible next steps

- OCR for scanned (image) invoices
- Multi-currency totals with exchange rates
- Approval step for large invoices before payment
- Dashboard for spend per supplier

---

Built by **Philopater Ayman Fawzy** — [LinkedIn](https://www.linkedin.com/in/philopater-ayman-ai/) · [GitHub](https://github.com/Philopater123)
