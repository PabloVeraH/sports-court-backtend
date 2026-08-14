-- ============================================================
-- MIGRACIÓN 001: Extensiones y Enums
-- Sistema de Administración de Canchas Deportivas
-- Versión: 1.0.0
-- ============================================================

-- ── Extensiones ──────────────────────────────────────────────
-- uuid-ossp: generación de UUIDs
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- btree_gist: REQUERIDA para usar EXCLUDE USING gist
-- con columnas no-geométricas (UUID, tstzrange combinados)
CREATE EXTENSION IF NOT EXISTS "btree_gist";

-- ── Enums ────────────────────────────────────────────────────

-- Estados de reserva
-- pending/confirmed  → BLOQUEAN disponibilidad
-- cancelled/no_show  → NO bloquean (liberan el slot)
CREATE TYPE public.booking_status AS ENUM (
  'pending',
  'confirmed',
  'cancelled',
  'no_show'
);

-- Estados de pago
CREATE TYPE public.payment_status AS ENUM (
  'pending',
  'completed',
  'refunded',
  'failed'
);

-- Métodos de pago (registro manual, sin gateway)
CREATE TYPE public.payment_method AS ENUM (
  'cash',
  'transfer',
  'card',
  'other'
);

-- Tipo de evento en court_events (tabla unificada)
CREATE TYPE public.event_type AS ENUM (
  'booking',
  'block'
);

-- Roles de la aplicación
-- system_admin      → NO va en memberships (usa app_metadata del JWT)
-- Los otros tres sí van en memberships por recinto
CREATE TYPE public.app_role AS ENUM (
  'system_admin',
  'sport_place_admin',
  'sport_place_worker',
  'sport_place_integration'
);
