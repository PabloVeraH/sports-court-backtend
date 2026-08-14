-- ============================================================
-- MIGRACIÓN 003: Índices y Constraints
-- Sistema de Administración de Canchas Deportivas
-- Versión: 1.0.0
-- Dependencias: 002_tables.sql
-- ============================================================

-- ============================================================
-- EXCLUSION CONSTRAINT (Anti-solape — núcleo del sistema)
-- ============================================================
-- Requiere extensión btree_gist (migración 001).
-- Previene CUALQUIER solape entre eventos activos en la misma cancha:
--   - booking vs booking
--   - block vs block
--   - booking vs block
-- La cláusula WHERE filtra eventos no-bloqueantes (cancelled, no_show, blocks cancelados).
ALTER TABLE public.court_events
  ADD CONSTRAINT excl_court_no_overlap
  EXCLUDE USING gist (
    court_id WITH =,
    tstzrange(start_at, end_at, '[)') WITH &&
  )
  WHERE (blocks_availability = TRUE);

COMMENT ON CONSTRAINT excl_court_no_overlap ON public.court_events IS
  'Garantiza que no existan dos eventos activos solapados en la misma cancha. '
  'Cubre booking vs booking, block vs block, y booking vs block en una sola regla atómica. '
  'Los estados cancelled y no_show quedan excluidos por blocks_availability = FALSE.';

-- ============================================================
-- ÍNDICE ÚNICO GLOBAL PARA RUT
-- ============================================================
-- Unicidad del RUT normalizado en MAYÚSCULAS en todo el sistema.
-- El trigger trg_customers_normalize_rut garantiza que rut_normalized
-- siempre esté en mayúsculas antes de que este índice se evalúe.
CREATE UNIQUE INDEX uix_customers_rut
  ON public.customers (UPPER(rut_normalized));

-- ============================================================
-- ÍNDICES — SPORT_PLACES
-- ============================================================
CREATE INDEX idx_sport_places_is_active
  ON public.sport_places (is_active)
  WHERE is_active = TRUE;

-- ============================================================
-- ÍNDICES — SPORT_PLACE_HOURS
-- ============================================================
CREATE INDEX idx_sph_sport_place_day
  ON public.sport_place_hours (sport_place_id, day_of_week);

-- ============================================================
-- ÍNDICES — COURTS
-- ============================================================
CREATE INDEX idx_courts_sport_place_id
  ON public.courts (sport_place_id);
CREATE INDEX idx_courts_active
  ON public.courts (sport_place_id, is_active)
  WHERE is_active = TRUE;

-- ============================================================
-- ÍNDICES — COURT_SPORTS
-- ============================================================
CREATE INDEX idx_court_sports_sport_id
  ON public.court_sports (sport_id);

-- ============================================================
-- ÍNDICES — CUSTOMERS
-- ============================================================
CREATE INDEX idx_customers_email
  ON public.customers (email)
  WHERE email IS NOT NULL;
CREATE INDEX idx_customers_is_active
  ON public.customers (is_active)
  WHERE is_active = TRUE;

-- ============================================================
-- ÍNDICES — CUSTOMER_NOTES
-- ============================================================
CREATE INDEX idx_customer_notes_customer_id
  ON public.customer_notes (customer_id);
CREATE INDEX idx_customer_notes_author_id
  ON public.customer_notes (author_id);
CREATE INDEX idx_customer_notes_created_at
  ON public.customer_notes (created_at DESC);

-- ============================================================
-- ÍNDICES — COURT_EVENTS
-- ============================================================
-- Consultas frecuentes por cancha y rango de tiempo
CREATE INDEX idx_ce_court_id
  ON public.court_events (court_id);
CREATE INDEX idx_ce_sport_place_id
  ON public.court_events (sport_place_id);
CREATE INDEX idx_ce_start_at
  ON public.court_events (start_at);
CREATE INDEX idx_ce_customer_id
  ON public.court_events (customer_id)
  WHERE customer_id IS NOT NULL;
CREATE INDEX idx_ce_booking_status
  ON public.court_events (booking_status)
  WHERE booking_status IS NOT NULL;
CREATE INDEX idx_ce_event_type
  ON public.court_events (event_type);
CREATE INDEX idx_ce_blocks_availability
  ON public.court_events (blocks_availability);

-- Índice GiST para queries de disponibilidad por rango de tiempo
-- Complementa el EXCLUDE constraint (ambos usan el mismo índice GiST)
CREATE INDEX idx_ce_range_gist
  ON public.court_events
  USING gist (court_id, tstzrange(start_at, end_at, '[)'));

-- Índice compuesto para consultas de agenda por recinto
CREATE INDEX idx_ce_sport_place_start
  ON public.court_events (sport_place_id, start_at);

-- ============================================================
-- ÍNDICES — PAYMENTS
-- ============================================================
CREATE INDEX idx_payments_booking_id
  ON public.payments (booking_id);
CREATE INDEX idx_payments_status
  ON public.payments (status);
CREATE INDEX idx_payments_recorded_by
  ON public.payments (recorded_by);
CREATE INDEX idx_payments_created_at
  ON public.payments (created_at DESC);

-- ============================================================
-- ÍNDICES — MEMBERSHIPS
-- ============================================================
CREATE INDEX idx_memberships_user_id
  ON public.memberships (user_id);
CREATE INDEX idx_memberships_sport_place_id
  ON public.memberships (sport_place_id);
CREATE INDEX idx_memberships_active
  ON public.memberships (user_id, sport_place_id, is_active)
  WHERE is_active = TRUE;

-- ============================================================
-- ÍNDICES — AUDIT_LOG
-- ============================================================
CREATE INDEX idx_audit_table_record
  ON public.audit_log (table_name, record_id);
CREATE INDEX idx_audit_changed_at
  ON public.audit_log (changed_at DESC);
CREATE INDEX idx_audit_changed_by
  ON public.audit_log (changed_by);
