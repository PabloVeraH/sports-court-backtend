-- ============================================================
-- MIGRACIÓN 007: Datos Semilla (Seed)
-- Sistema de Administración de Canchas Deportivas
-- Versión: 1.0.0
-- Dependencias: 002_tables.sql
-- NOTA: Ejecutar SOLO en entornos de desarrollo/staging.
-- ============================================================

-- ── Deportes (catálogo global) ────────────────────────────────
INSERT INTO public.sports (id, name) VALUES
  ('a1000000-0000-0000-0000-000000000001', 'Fútbol'),
  ('a1000000-0000-0000-0000-000000000002', 'Tenis'),
  ('a1000000-0000-0000-0000-000000000003', 'Pádel'),
  ('a1000000-0000-0000-0000-000000000004', 'Básquetbol'),
  ('a1000000-0000-0000-0000-000000000005', 'Volleyball'),
  ('a1000000-0000-0000-0000-000000000006', 'Squash'),
  ('a1000000-0000-0000-0000-000000000007', 'Badminton'),
  ('a1000000-0000-0000-0000-000000000008', 'Hockey'),
  ('a1000000-0000-0000-0000-000000000009', 'Rugby'),
  ('a1000000-0000-0000-0000-000000000010', 'Natación')
ON CONFLICT (name) DO NOTHING;

-- ── Recinto de ejemplo ────────────────────────────────────────
INSERT INTO public.sport_places (id, name, address, city, timezone, phone, email) VALUES
  (
    'b1000000-0000-0000-0000-000000000001',
    'Club Deportivo Las Canchas',
    'Av. Providencia 1234',
    'Santiago',
    'America/Santiago',
    '+56912345678',
    'contacto@lascanchas.cl'
  );

-- ── Horarios del recinto (Lun–Vie 08:00–22:00 / Sáb–Dom 09:00–20:00) ──
INSERT INTO public.sport_place_hours (sport_place_id, day_of_week, is_open, open_time, close_time) VALUES
  ('b1000000-0000-0000-0000-000000000001', 1, TRUE, '08:00', '22:00'), -- Lunes
  ('b1000000-0000-0000-0000-000000000001', 2, TRUE, '08:00', '22:00'), -- Martes
  ('b1000000-0000-0000-0000-000000000001', 3, TRUE, '08:00', '22:00'), -- Miércoles
  ('b1000000-0000-0000-0000-000000000001', 4, TRUE, '08:00', '22:00'), -- Jueves
  ('b1000000-0000-0000-0000-000000000001', 5, TRUE, '08:00', '22:00'), -- Viernes
  ('b1000000-0000-0000-0000-000000000001', 6, TRUE, '09:00', '20:00'), -- Sábado
  ('b1000000-0000-0000-0000-000000000001', 7, TRUE, '09:00', '20:00'); -- Domingo

-- ── Canchas del recinto ───────────────────────────────────────
INSERT INTO public.courts (id, sport_place_id, name, description, price_per_hour) VALUES
  ('c1000000-0000-0000-0000-000000000001', 'b1000000-0000-0000-0000-000000000001', 'Cancha 1 - Pádel A', 'Cancha de pádel con iluminación LED', 15000),
  ('c1000000-0000-0000-0000-000000000002', 'b1000000-0000-0000-0000-000000000001', 'Cancha 2 - Pádel B', 'Cancha de pádel cubierta', 15000),
  ('c1000000-0000-0000-0000-000000000003', 'b1000000-0000-0000-0000-000000000001', 'Cancha 3 - Tenis', 'Cancha de tenis en arcilla', 20000),
  ('c1000000-0000-0000-0000-000000000004', 'b1000000-0000-0000-0000-000000000001', 'Cancha 4 - Fútbol 7', 'Cancha de fútbol 7 con pasto sintético', 35000);

-- ── Deportes por cancha ───────────────────────────────────────
INSERT INTO public.court_sports (court_id, sport_id) VALUES
  ('c1000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000003'), -- Pádel
  ('c1000000-0000-0000-0000-000000000002', 'a1000000-0000-0000-0000-000000000003'), -- Pádel
  ('c1000000-0000-0000-0000-000000000003', 'a1000000-0000-0000-0000-000000000002'), -- Tenis
  ('c1000000-0000-0000-0000-000000000004', 'a1000000-0000-0000-0000-000000000001'); -- Fútbol

-- ── Clientes de ejemplo ───────────────────────────────────────
-- NOTA: rut_normalized se normalizará automáticamente por el trigger
INSERT INTO public.customers (id, first_name, last_name, rut_normalized, phone, email) VALUES
  ('d1000000-0000-0000-0000-000000000001', 'Juan',    'Pérez González', '12345678K', '+56911111111', 'juan.perez@email.cl'),
  ('d1000000-0000-0000-0000-000000000002', 'María',   'López Soto',     '87654321K', '+56922222222', 'maria.lopez@email.cl'),
  ('d1000000-0000-0000-0000-000000000003', 'Carlos',  'Rojas Muñoz',    '11111111K', '+56933333333', NULL);
