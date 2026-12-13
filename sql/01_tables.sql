-- InvoiceFlow: database schema (Supabase / PostgreSQL)
-- Run once in the Supabase SQL Editor.

create table if not exists ap_invoices (
  id                 serial primary key,
  invoice_number     text not null,
  vendor_name        text not null,
  vendor_email       text,
  invoice_date       date,
  due_date           date not null,
  currency           text not null default 'EGP',
  subtotal           numeric(12,2),
  tax_amount         numeric(12,2),
  total_amount       numeric(12,2) not null,
  items              jsonb default '[]',
  status             text not null default 'unpaid'
                     check (status in ('unpaid', 'paid', 'cancelled')),
  last_reminder_sent date,
  paid_at            timestamptz,
  paid_by            text,
  source_email_id    text,
  created_at         timestamptz default now(),
  -- the same vendor can't send the same invoice number twice
  unique (vendor_name, invoice_number)
);

create table if not exists ap_processing_log (
  id          bigserial primary key,
  email_id    text,
  email_from  text,
  outcome     text not null
              check (outcome in ('saved', 'duplicate', 'needs_review', 'error')),
  details     text,
  created_at  timestamptz default now()
);

-- Block public API access; n8n connects directly as the database owner.
alter table ap_invoices       enable row level security;
alter table ap_processing_log enable row level security;
