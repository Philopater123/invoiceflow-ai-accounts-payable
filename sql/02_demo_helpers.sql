-- InvoiceFlow: handy queries for testing and demos

-- See everything
select invoice_number, vendor_name, total_amount, due_date, status, paid_at, paid_by, last_reminder_sent
from ap_invoices
order by due_date;

-- Processing history (what happened to each email)
select created_at, outcome, email_from, details
from ap_processing_log
order by created_at desc;

-- Reset one invoice back to unpaid (to re-test /paid)
update ap_invoices
set status = 'unpaid', paid_at = null, paid_by = null
where invoice_number = 'NT-2045';

-- Allow reminders to be sent again (to re-test Payment Reminders)
update ap_invoices set last_reminder_sent = null;

-- Full reset (deletes all demo data)
-- truncate ap_invoices, ap_processing_log restart identity;
