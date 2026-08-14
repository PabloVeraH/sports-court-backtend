-- ============================================================
-- CONSULTAS SQL ÚTILES
-- Sistema de Administración de Canchas Deportivas
-- ============================================================
-- Reemplazar los placeholders:
--   :sport_place_id  → UUID del recinto
--   :court_id        → UUID de la cancha
--   :customer_id     → UUID del cliente
--   :date_from       → fecha inicio (YYYY-MM-DD)
--   :date_to         → fecha fin   (YYYY-MM-DD)
-- ============================================================

-- ── Q1: Reservas por día para un recinto ───────────────────────
-- Útil para el dashboard diario del panel interno.
SELECT
  DATE(ce.start_at AT TIME ZONE sp.timezone) AS fecha,
  co.name                                     AS cancha,
  COUNT(*) FILTER (WHERE ce.booking_status = 'confirmed') AS confirmadas,
  COUNT(*) FILTER (WHERE ce.booking_status = 'pending')   AS pendientes,
  COUNT(*) FILTER (WHERE ce.booking_status = 'cancelled') AS canceladas,
  COUNT(*) FILTER (WHERE ce.booking_status = 'no_show')   AS no_show,
  SUM(ce.price_snapshot) FILTER (WHERE ce.booking_status IN ('confirmed','pending'))
    AS ingreso_proyectado
FROM public.court_events ce
JOIN public.courts co       ON co.id = ce.court_id
JOIN public.sport_places sp ON sp.id = ce.sport_place_id
WHERE
  ce.event_type = 'booking'
  AND ce.sport_place_id = :sport_place_id
  AND DATE(ce.start_at AT TIME ZONE sp.timezone) BETWEEN :date_from AND :date_to
GROUP BY
  DATE(ce.start_at AT TIME ZONE sp.timezone),
  co.name
ORDER BY 1, 2;


-- ── Q2: Ocupación % por cancha en un rango ─────────────────────
-- Porcentaje de slots ocupados respecto a la capacidad total posible.
WITH occupied AS (
  SELECT
    court_id,
    COUNT(*) AS slots_usados
  FROM public.court_events
  WHERE
    event_type = 'booking'
    AND blocks_availability = TRUE
    AND sport_place_id = :sport_place_id
    AND start_at >= :date_from::TIMESTAMPTZ
    AND start_at <  :date_to::TIMESTAMPTZ + INTERVAL '1 day'
  GROUP BY court_id
),
capacity AS (
  SELECT
    co.id AS court_id,
    SUM(
      CASE WHEN sph.is_open THEN
        GREATEST(0,
          (EXTRACT(EPOCH FROM (sph.close_time - sph.open_time))::INT / 1800) - 1
        ) * day_count.cnt
      ELSE 0 END
    ) AS total_slots
  FROM public.courts co
  JOIN public.sport_place_hours sph ON sph.sport_place_id = co.sport_place_id
  JOIN LATERAL (
    SELECT COUNT(*)::INT AS cnt
    FROM generate_series(:date_from::DATE, :date_to::DATE, '1 day') d
    WHERE EXTRACT(ISODOW FROM d) = sph.day_of_week
  ) day_count ON TRUE
  WHERE co.sport_place_id = :sport_place_id
  GROUP BY co.id
)
SELECT
  co.name                               AS cancha,
  COALESCE(o.slots_usados, 0)           AS ocupados,
  c.total_slots                         AS capacidad,
  ROUND(
    100.0 * COALESCE(o.slots_usados, 0) / NULLIF(c.total_slots, 0),
    1
  )                                     AS pct_ocupacion
FROM public.courts co
JOIN capacity c ON c.court_id = co.id
LEFT JOIN occupied o ON o.court_id = co.id
WHERE co.sport_place_id = :sport_place_id
ORDER BY pct_ocupacion DESC;


-- ── Q3: Ingresos por período agrupados por método de pago ──────
-- Para reportes contables y conciliación.
SELECT
  DATE_TRUNC('month', p.created_at)   AS mes,
  p.method                             AS metodo,
  p.status                             AS estado,
  COUNT(*)                             AS cantidad_pagos,
  SUM(p.amount)                        AS total_monto
FROM public.payments p
JOIN public.court_events ce ON ce.id = p.booking_id
WHERE
  ce.sport_place_id = :sport_place_id
  AND p.created_at BETWEEN :date_from::TIMESTAMPTZ
                       AND :date_to::TIMESTAMPTZ + INTERVAL '1 day'
GROUP BY 1, 2, 3
ORDER BY 1, 2;


-- ── Q4a: Top clientes — versión ADMIN (con PII) ────────────────
-- Solo para sport_place_admin y system_admin.
SELECT
  cu.id                                  AS customer_id,
  cu.first_name || ' ' || cu.last_name  AS nombre_completo,
  cu.rut_normalized,
  cu.phone,
  cu.email,
  COUNT(*)                               AS total_reservas,
  SUM(ce.price_snapshot)                 AS total_precio,
  COALESCE(SUM(p.amount) FILTER (WHERE p.status = 'completed'), 0)
                                         AS total_pagado,
  MAX(ce.start_at)                       AS ultima_reserva
FROM public.court_events ce
JOIN public.customers cu ON cu.id = ce.customer_id
LEFT JOIN public.payments p ON p.booking_id = ce.id
WHERE
  ce.event_type = 'booking'
  AND ce.sport_place_id = :sport_place_id
  AND ce.booking_status IN ('confirmed', 'no_show')
GROUP BY cu.id, cu.first_name, cu.last_name, cu.rut_normalized, cu.phone, cu.email
ORDER BY total_reservas DESC
LIMIT 20;


-- ── Q4b: Top clientes — versión INTEGRATION (sin PII) ─────────
-- La app externa solo ve customer_id y métricas, nunca datos personales.
SELECT
  ce.customer_id,
  COUNT(*)           AS total_reservas,
  SUM(ce.price_snapshot) AS total_precio,
  MAX(ce.start_at)   AS ultima_reserva
FROM public.court_events ce
WHERE
  ce.event_type = 'booking'
  AND ce.sport_place_id = :sport_place_id
  AND ce.booking_status IN ('confirmed', 'no_show')
GROUP BY ce.customer_id
ORDER BY total_reservas DESC
LIMIT 20;


-- ── Q5: Recesos (blocks) futuros por recinto ───────────────────
-- Útil para gestión de mantenimiento y comunicación a clientes.
SELECT
  ce.id                                  AS block_id,
  co.name                                AS cancha,
  ce.start_at,
  ce.end_at,
  ce.end_at - ce.start_at               AS duracion,
  ce.block_reason                        AS motivo,
  p.full_name                            AS creado_por,
  ce.created_at
FROM public.court_events ce
JOIN public.courts co       ON co.id = ce.court_id
LEFT JOIN public.profiles p ON p.id  = ce.blocked_by
WHERE
  ce.event_type = 'block'
  AND ce.blocks_availability = TRUE
  AND ce.sport_place_id = :sport_place_id
  AND ce.start_at > NOW()
ORDER BY ce.start_at, co.name;


-- ── Q6: Slots libres de una cancha en un día ───────────────────
-- Muestra qué horarios están disponibles para reservar.
-- Considera el horario del recinto y eventos bloqueantes.
WITH params AS (
  SELECT
    :court_id::UUID AS court_id,
    :date_from::DATE AS target_date
),
court_info AS (
  SELECT c.sport_place_id, sp.timezone
  FROM public.courts c
  JOIN public.sport_places sp ON sp.id = c.sport_place_id
  CROSS JOIN params WHERE c.id = params.court_id
),
hours AS (
  SELECT sph.open_time, sph.close_time
  FROM public.sport_place_hours sph
  CROSS JOIN params
  CROSS JOIN court_info ci
  WHERE sph.sport_place_id = ci.sport_place_id
    AND sph.day_of_week = EXTRACT(ISODOW FROM params.target_date)::SMALLINT
    AND sph.is_open = TRUE
),
all_slots AS (
  SELECT
    (p.target_date + h.open_time + (n * INTERVAL '30 min'))
      AT TIME ZONE ci.timezone AS slot_start,
    (p.target_date + h.open_time + (n * INTERVAL '30 min') + INTERVAL '60 min')
      AT TIME ZONE ci.timezone AS slot_end
  FROM hours h
  CROSS JOIN params p
  CROSS JOIN court_info ci
  CROSS JOIN generate_series(
    0,
    GREATEST(0, EXTRACT(EPOCH FROM (h.close_time - h.open_time))::INT / 1800 - 2)
  ) AS n
)
SELECT
  s.slot_start,
  s.slot_end
FROM all_slots s
CROSS JOIN params
WHERE NOT EXISTS (
  SELECT 1 FROM public.court_events ce
  WHERE ce.court_id = params.court_id
    AND ce.blocks_availability = TRUE
    AND tstzrange(ce.start_at, ce.end_at, '[)') &&
        tstzrange(s.slot_start, s.slot_end, '[)')
)
ORDER BY s.slot_start;


-- ── Q7: Historial completo de un cliente ──────────────────────
-- Todas las reservas con estado de pago incluido.
SELECT
  ce.id                                 AS booking_id,
  sp.name                               AS recinto,
  co.name                               AS cancha,
  ce.start_at,
  ce.end_at,
  ce.booking_status,
  ce.price_snapshot,
  COALESCE(
    SUM(p.amount) FILTER (WHERE p.status = 'completed'), 0
  )                                     AS total_pagado,
  ce.price_snapshot - COALESCE(
    SUM(p.amount) FILTER (WHERE p.status = 'completed'), 0
  )                                     AS saldo_pendiente,
  ce.booking_notes
FROM public.court_events ce
JOIN public.courts co       ON co.id = ce.court_id
JOIN public.sport_places sp ON sp.id = ce.sport_place_id
LEFT JOIN public.payments p ON p.booking_id = ce.id
WHERE
  ce.event_type = 'booking'
  AND ce.customer_id = :customer_id
GROUP BY ce.id, sp.name, co.name
ORDER BY ce.start_at DESC;


-- ── Q8: Agenda semanal hora a hora (panel interno) ─────────────
-- Vista completa de la semana actual: todos los eventos con cliente.
SELECT
  DATE(ce.start_at AT TIME ZONE sp.timezone)              AS fecha,
  LPAD(EXTRACT(HOUR   FROM ce.start_at AT TIME ZONE sp.timezone)::TEXT, 2, '0')
  || ':' ||
  LPAD(EXTRACT(MINUTE FROM ce.start_at AT TIME ZONE sp.timezone)::TEXT, 2, '0') AS hora,
  co.name                                                  AS cancha,
  ce.event_type,
  ce.booking_status,
  cu.first_name || ' ' || cu.last_name                    AS cliente,
  cu.phone,
  ce.price_snapshot
FROM public.court_events ce
JOIN public.courts co       ON co.id = ce.court_id
JOIN public.sport_places sp ON sp.id = ce.sport_place_id
LEFT JOIN public.customers cu ON cu.id = ce.customer_id
WHERE
  ce.sport_place_id = :sport_place_id
  AND ce.start_at >= DATE_TRUNC('week', NOW() AT TIME ZONE sp.timezone) AT TIME ZONE sp.timezone
  AND ce.start_at <  (DATE_TRUNC('week', NOW() AT TIME ZONE sp.timezone) + INTERVAL '7 days')
                      AT TIME ZONE sp.timezone
ORDER BY co.name, ce.start_at;


-- ── Q9: Bookings con pago pendiente (deuda por cobrar) ─────────
-- Identifica reservas confirmadas con saldo por pagar.
SELECT
  ce.id                                              AS booking_id,
  sp.name                                            AS recinto,
  co.name                                            AS cancha,
  ce.start_at,
  cu.first_name || ' ' || cu.last_name              AS cliente,
  cu.phone,
  ce.price_snapshot                                  AS precio,
  COALESCE(
    SUM(p.amount) FILTER (WHERE p.status = 'completed'), 0
  )                                                  AS pagado,
  ce.price_snapshot - COALESCE(
    SUM(p.amount) FILTER (WHERE p.status = 'completed'), 0
  )                                                  AS deuda
FROM public.court_events ce
JOIN public.courts co       ON co.id = ce.court_id
JOIN public.sport_places sp ON sp.id = ce.sport_place_id
JOIN public.customers cu    ON cu.id = ce.customer_id
LEFT JOIN public.payments p ON p.booking_id = ce.id
WHERE
  ce.event_type = 'booking'
  AND ce.booking_status IN ('confirmed', 'pending')
  AND ce.sport_place_id = :sport_place_id
GROUP BY ce.id, sp.name, co.name, cu.first_name, cu.last_name, cu.phone
HAVING
  ce.price_snapshot > COALESCE(
    SUM(p.amount) FILTER (WHERE p.status = 'completed'), 0
  )
ORDER BY ce.start_at;


-- ── Q10: Diagnóstico — detectar inconsistencias de RUT ─────────
-- Herramienta de diagnóstico para detectar duplicados o formato incorrecto.
-- En operación normal no debería retornar filas.
SELECT
  rut_normalized,
  COUNT(*)              AS cantidad,
  ARRAY_AGG(id::TEXT)  AS customer_ids,
  ARRAY_AGG(first_name || ' ' || last_name) AS nombres
FROM public.customers
GROUP BY rut_normalized
HAVING COUNT(*) > 1;

-- RUTs con formato inválido (diagnóstico post-migración):
SELECT id, rut_normalized, first_name, last_name
FROM public.customers
WHERE rut_normalized !~ '^\d{7,8}[0-9K]$';

-- RUTs con DV inválido (solo si la función validate_rut_dv está instalada):
-- SELECT id, rut_normalized, first_name, last_name
-- FROM public.customers
-- WHERE NOT public.validate_rut_dv(rut_normalized);
