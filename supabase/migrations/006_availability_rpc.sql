-- ============================================================
-- MIGRACIÓN 006: RPC de Disponibilidad + Vista
-- Sistema de Administración de Canchas Deportivas
-- Versión: 1.0.0
-- Dependencias: 002_tables.sql, 005_rls_policies.sql
-- ============================================================

-- ============================================================
-- VIEW: court_availability
-- ============================================================
-- Vista de disponibilidad que NO expone PII (rut, email, phone, nombre).
-- Hereda RLS de court_events (security_invoker = TRUE).
-- La app externa solo verá eventos de su recinto gracias a RLS.
CREATE OR REPLACE VIEW public.court_availability
WITH (security_invoker = TRUE)
AS
SELECT
  ce.id               AS event_id,
  ce.court_id,
  co.name             AS court_name,
  co.sport_place_id,
  ce.event_type,
  ce.start_at,
  ce.end_at,
  ce.booking_status,
  ce.blocks_availability AS is_blocking,
  -- Razón del bloqueo (no es PII)
  ce.block_reason
FROM public.court_events ce
JOIN public.courts co ON co.id = ce.court_id;

COMMENT ON VIEW public.court_availability IS
  'Vista de disponibilidad sin PII. '
  'No expone customer_id, rut, email, teléfono ni nombre. '
  'Hereda RLS de court_events: cada usuario solo ve su recinto.';

-- ============================================================
-- RPC: get_availability
-- ============================================================
-- Función principal para consultar disponibilidad.
-- SECURITY DEFINER: corre como owner, sin exposición de PII.
-- Parámetros:
--   p_sport_place_id  UUID    (requerido)
--   p_date_from       DATE    (requerido) formato YYYY-MM-DD
--   p_date_to         DATE    (requerido) formato YYYY-MM-DD
--   p_court_id        UUID    (opcional) filtrar por cancha específica
--
-- Retorna: eventos que bloquean Y no bloquean (para mostrar estados)
CREATE OR REPLACE FUNCTION public.get_availability(
  p_sport_place_id  UUID,
  p_date_from       DATE,
  p_date_to         DATE,
  p_court_id        UUID DEFAULT NULL
)
RETURNS TABLE (
  event_id        UUID,
  court_id        UUID,
  court_name      TEXT,
  event_type      public.event_type,
  start_at        TIMESTAMPTZ,
  end_at          TIMESTAMPTZ,
  booking_status  public.booking_status,
  is_blocking     BOOLEAN
)
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    ce.id              AS event_id,
    ce.court_id,
    co.name            AS court_name,
    ce.event_type,
    ce.start_at,
    ce.end_at,
    ce.booking_status,
    ce.blocks_availability AS is_blocking
  FROM public.court_events ce
  JOIN public.courts co ON co.id = ce.court_id
  WHERE
    ce.sport_place_id = p_sport_place_id
    AND ce.start_at >= p_date_from::TIMESTAMPTZ
    AND ce.start_at <  (p_date_to + 1)::TIMESTAMPTZ
    AND (p_court_id IS NULL OR ce.court_id = p_court_id)
  ORDER BY ce.start_at, ce.court_id;
$$;

COMMENT ON FUNCTION public.get_availability IS
  'RPC de disponibilidad sin PII. '
  'Retorna eventos (bookings + blocks) en el rango de fechas dado. '
  'Incluye tanto bloqueantes como no-bloqueantes para mostrar estados. '
  'Usar is_blocking = TRUE para filtrar slots ocupados.';

-- Grant de ejecución para usuarios autenticados
GRANT EXECUTE ON FUNCTION public.get_availability TO authenticated;

-- ============================================================
-- RPC: get_available_slots
-- ============================================================
-- Retorna los slots LIBRES (no ocupados) de una cancha en un día.
-- Útil para mostrar al cliente qué horarios puede reservar.
CREATE OR REPLACE FUNCTION public.get_available_slots(
  p_court_id    UUID,
  p_date        DATE
)
RETURNS TABLE (
  slot_start  TIMESTAMPTZ,
  slot_end    TIMESTAMPTZ
)
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_sport_place_id  UUID;
  v_tz              TEXT;
  v_dow             SMALLINT;
  v_open_time       TIME;
  v_close_time      TIME;
  v_is_open         BOOLEAN;
BEGIN
  -- Obtener recinto y timezone de la cancha
  SELECT c.sport_place_id, sp.timezone
    INTO v_sport_place_id, v_tz
  FROM public.courts c
  JOIN public.sport_places sp ON sp.id = c.sport_place_id
  WHERE c.id = p_court_id;

  IF NOT FOUND THEN RETURN; END IF;

  -- Día de semana ISO del día solicitado
  v_dow := EXTRACT(ISODOW FROM p_date)::SMALLINT;

  -- Horario del recinto para ese día
  SELECT is_open, open_time, close_time
    INTO v_is_open, v_open_time, v_close_time
  FROM public.sport_place_hours
  WHERE sport_place_id = v_sport_place_id AND day_of_week = v_dow;

  -- Si cerrado o sin horario configurado, no retornar nada
  IF NOT FOUND OR NOT v_is_open THEN RETURN; END IF;

  -- Generar todos los slots posibles del día y filtrar los ocupados
  RETURN QUERY
  WITH all_slots AS (
    SELECT
      (p_date + v_open_time + (n * INTERVAL '30 min')) AT TIME ZONE v_tz AS s_start,
      (p_date + v_open_time + (n * INTERVAL '30 min') + INTERVAL '60 min') AT TIME ZONE v_tz AS s_end
    FROM generate_series(
      0,
      GREATEST(0, EXTRACT(EPOCH FROM (v_close_time - v_open_time))::INT / 1800 - 2)
    ) AS n
  )
  SELECT s.s_start, s.s_end
  FROM all_slots s
  WHERE NOT EXISTS (
    SELECT 1 FROM public.court_events ce
    WHERE ce.court_id = p_court_id
      AND ce.blocks_availability = TRUE
      AND tstzrange(ce.start_at, ce.end_at, '[)') &&
          tstzrange(s.s_start, s.s_end, '[)')
  )
  ORDER BY s.s_start;
END;
$$;

COMMENT ON FUNCTION public.get_available_slots IS
  'Retorna los slots disponibles (libres) de una cancha en una fecha específica. '
  'Considera el horario del recinto y descarta slots ocupados por bookings activos o blocks.';

GRANT EXECUTE ON FUNCTION public.get_available_slots TO authenticated;
