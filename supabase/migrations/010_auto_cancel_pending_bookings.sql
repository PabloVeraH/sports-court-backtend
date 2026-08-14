-- Migration 010: auto-cancel overdue pending bookings
-- Enables pg_cron, creates the cancel function, and schedules it hourly.

CREATE EXTENSION IF NOT EXISTS pg_cron;

-- Cancels all pending bookings whose start time has already passed.
CREATE OR REPLACE FUNCTION cancel_overdue_pending_bookings()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  UPDATE court_events
  SET
    booking_status = 'cancelled',
    booking_notes  = 'Cancelada por sistema'
  WHERE
    event_type     = 'booking'
    AND booking_status = 'pending'
    AND start_at   <= now();
END;
$$;

-- Run every hour at minute 0 (UTC).
SELECT cron.schedule(
  'cancel-overdue-pending-bookings',
  '0 * * * *',
  $$ SELECT cancel_overdue_pending_bookings(); $$
);
