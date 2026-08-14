-- ============================================================
-- MIGRACIÓN 002: Tablas
-- Sistema de Administración de Canchas Deportivas
-- Versión: 1.0.0
-- Dependencias: 001_extensions_and_enums.sql
-- ============================================================

-- ============================================================
-- 1. PROFILES (extiende auth.users de Supabase)
-- ============================================================
-- NOTA: system_admin se identifica por app_metadata.role en el JWT,
-- NO por esta tabla. Esta tabla guarda datos adicionales del usuario.
CREATE TABLE public.profiles (
  id          UUID        PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name   TEXT,
  avatar_url  TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE public.profiles IS
  'Datos adicionales de usuarios Supabase Auth. '
  'El rol global system_admin vive en app_metadata del JWT '
  '(se setea vía Admin API, no en esta tabla).';

-- ============================================================
-- 2. SPORT_PLACES (Recintos deportivos)
-- ============================================================
CREATE TABLE public.sport_places (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  name        TEXT        NOT NULL,
  address     TEXT,
  city        TEXT,
  -- Timezone IANA, ej: 'America/Santiago', 'America/Bogota'
  timezone    TEXT        NOT NULL DEFAULT 'America/Santiago',
  phone       TEXT,
  email       TEXT,
  is_active   BOOLEAN     NOT NULL DEFAULT TRUE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON COLUMN public.sport_places.timezone
  IS 'Timezone IANA del recinto. Usado para validar horarios y mostrar fechas en hora local.';

-- ============================================================
-- 3. SPORT_PLACE_HOURS (Horario por día de semana)
-- ============================================================
-- Si un día no tiene fila o is_open = FALSE → el recinto está cerrado ese día.
-- Los horarios son en hora LOCAL del recinto (no UTC).
CREATE TABLE public.sport_place_hours (
  id               UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  sport_place_id   UUID        NOT NULL
                   REFERENCES public.sport_places(id) ON DELETE CASCADE,
  -- ISO 8601: 1 = Lunes, 7 = Domingo
  day_of_week      SMALLINT    NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
  is_open          BOOLEAN     NOT NULL DEFAULT TRUE,
  -- Hora LOCAL del recinto (NULL solo si is_open = FALSE)
  open_time        TIME,
  close_time       TIME,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  UNIQUE (sport_place_id, day_of_week),

  -- Si is_open=TRUE, open_time y close_time son obligatorios y close > open
  CONSTRAINT chk_hours_consistency CHECK (
    (is_open = FALSE)
    OR (
      is_open = TRUE
      AND open_time IS NOT NULL
      AND close_time IS NOT NULL
      AND close_time > open_time
    )
  )
);

COMMENT ON COLUMN public.sport_place_hours.day_of_week
  IS '1=Lunes … 7=Domingo (ISO 8601). Si no existe fila para un día → cerrado.';
COMMENT ON COLUMN public.sport_place_hours.open_time
  IS 'Hora de apertura en hora LOCAL del recinto (convertir a UTC usando sport_places.timezone).';
COMMENT ON COLUMN public.sport_place_hours.close_time
  IS 'Hora de cierre. El último booking debe TERMINAR antes de este valor.';

-- ============================================================
-- 4. SPORTS (Catálogo global de deportes)
-- ============================================================
CREATE TABLE public.sports (
  id         UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  name       TEXT        NOT NULL UNIQUE,
  icon_url   TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================
-- 5. COURTS (Canchas)
-- ============================================================
CREATE TABLE public.courts (
  id               UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
  sport_place_id   UUID          NOT NULL
                   REFERENCES public.sport_places(id) ON DELETE CASCADE,
  name             TEXT          NOT NULL,
  description      TEXT,
  -- Precio por 60 minutos (snapshot se copia al booking)
  price_per_hour   NUMERIC(10,2) NOT NULL CHECK (price_per_hour >= 0),
  is_active        BOOLEAN       NOT NULL DEFAULT TRUE,
  created_at       TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
  updated_at       TIMESTAMPTZ   NOT NULL DEFAULT NOW(),

  UNIQUE (sport_place_id, name)
);

-- ============================================================
-- 6. COURT_SPORTS (N:M Cancha ↔ Deporte)
-- ============================================================
CREATE TABLE public.court_sports (
  court_id   UUID NOT NULL REFERENCES public.courts(id) ON DELETE CASCADE,
  sport_id   UUID NOT NULL REFERENCES public.sports(id) ON DELETE CASCADE,
  PRIMARY KEY (court_id, sport_id)
);

-- ============================================================
-- 7. CUSTOMERS (Clientes — GLOBAL, rut único en TODO el sistema)
-- ============================================================
-- Los clientes NO tienen cuenta Supabase Auth.
-- Son entidades de negocio con RUT único global.
CREATE TABLE public.customers (
  id              UUID    PRIMARY KEY DEFAULT gen_random_uuid(),
  first_name      TEXT    NOT NULL,
  last_name       TEXT    NOT NULL,
  -- Formato: dígitos + DV en MAYÚSCULA, sin puntos ni guión.
  -- Ejemplo: "12345678K". El trigger normaliza automáticamente.
  rut_normalized  TEXT    NOT NULL,
  phone           TEXT    NOT NULL,
  email           TEXT,
  is_active       BOOLEAN NOT NULL DEFAULT TRUE,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  -- Validar formato básico del RUT normalizado
  CONSTRAINT chk_rut_format CHECK (rut_normalized ~ '^\d{7,8}[0-9K]$')

  -- Para activar validación matemática del DV, descomentar:
  -- ,CONSTRAINT chk_rut_dv CHECK (public.validate_rut_dv(rut_normalized))
);

COMMENT ON COLUMN public.customers.rut_normalized
  IS 'RUT sin puntos ni guión, DV en MAYÚSCULA. Ej: "12345678K". '
     'Único GLOBAL. El trigger trg_customers_normalize_rut normaliza automáticamente al insertar.';

-- ============================================================
-- 8. CUSTOMER_NOTES (Historial de notas — audit trail)
-- ============================================================
-- Solo system_admin y sport_place_admin pueden crear/editar/borrar.
-- sport_place_worker y sport_place_integration NO tienen acceso.
CREATE TABLE public.customer_notes (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id UUID        NOT NULL REFERENCES public.customers(id) ON DELETE CASCADE,
  author_id   UUID        NOT NULL REFERENCES auth.users(id),
  content     TEXT        NOT NULL,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE public.customer_notes
  IS 'Historial de observaciones por cliente. '
     'Solo accesible por system_admin y sport_place_admin (RLS).';

-- ============================================================
-- 9. COURT_EVENTS (Tabla unificada: bookings + blocks)
--    *** NÚCLEO DE PREVENCIÓN DE SOLAPES ***
-- ============================================================
-- Decisión arquitectónica: Opción A — tabla unificada.
-- La EXCLUDE constraint cubre en una sola regla:
--   - booking vs booking (activos)
--   - block vs block
--   - booking vs block
-- Ver migración 003 para el EXCLUDE constraint.
CREATE TABLE public.court_events (
  id                   UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
  court_id             UUID          NOT NULL REFERENCES public.courts(id) ON DELETE CASCADE,
  -- Desnormalizado desde courts para performance en RLS y queries
  sport_place_id       UUID          NOT NULL REFERENCES public.sport_places(id),
  event_type           public.event_type NOT NULL,
  start_at             TIMESTAMPTZ   NOT NULL,
  end_at               TIMESTAMPTZ   NOT NULL,

  -- TRUE = este evento ocupa el slot (afecta EXCLUDE constraint)
  -- booking pending/confirmed  → TRUE
  -- booking cancelled/no_show → FALSE (el trigger lo sincroniza)
  -- block activo               → TRUE
  -- block cancelado            → FALSE
  blocks_availability  BOOLEAN       NOT NULL DEFAULT TRUE,

  -- ── Campos de BOOKING (NULL si event_type = 'block') ────
  customer_id          UUID          REFERENCES public.customers(id),
  booked_by            UUID          REFERENCES auth.users(id),
  booking_status       public.booking_status,
  -- Snapshot del precio al momento de crear (histórico correcto)
  price_snapshot       NUMERIC(10,2),
  booking_notes        TEXT,

  -- ── Campos de BLOCK (NULL si event_type = 'booking') ────
  block_reason         TEXT,
  blocked_by           UUID          REFERENCES auth.users(id),

  created_at           TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
  updated_at           TIMESTAMPTZ   NOT NULL DEFAULT NOW(),

  -- ── Constraints de validación ────────────────────────────

  -- Duración positiva (todos los eventos)
  CONSTRAINT chk_event_duration
    CHECK (end_at > start_at),

  -- Duración exactamente 60 min para bookings
  CONSTRAINT chk_booking_duration
    CHECK (
      event_type <> 'booking'
      OR (end_at = start_at + INTERVAL '60 minutes')
    ),

  -- Minutos de inicio: solo :00 o :30 para bookings
  CONSTRAINT chk_booking_start_minutes
    CHECK (
      event_type <> 'booking'
      OR EXTRACT(MINUTE FROM start_at) IN (0, 30)
    ),

  -- Campos obligatorios para bookings
  CONSTRAINT chk_booking_required_fields
    CHECK (
      event_type <> 'booking'
      OR (
        customer_id    IS NOT NULL
        AND booking_status IS NOT NULL
        AND price_snapshot IS NOT NULL
      )
    ),

  -- Campos de booking deben ser NULL en blocks
  CONSTRAINT chk_block_no_booking_fields
    CHECK (
      event_type <> 'block'
      OR (
        customer_id    IS NULL
        AND booking_status IS NULL
        AND price_snapshot IS NULL
        AND booked_by  IS NULL
      )
    ),

  -- blocks_availability debe ser consistente con booking_status
  CONSTRAINT chk_blocks_availability_consistency
    CHECK (
      event_type <> 'booking'
      OR (
        (booking_status IN ('pending', 'confirmed') AND blocks_availability = TRUE)
        OR (booking_status IN ('cancelled', 'no_show') AND blocks_availability = FALSE)
      )
    )
);

COMMENT ON TABLE public.court_events IS
  'Tabla unificada para bookings y bloqueos de cancha (Opción A). '
  'La EXCLUDE constraint (migración 003) garantiza cero solapes entre cualquier '
  'evento activo. blocks_availability = FALSE libera el slot.';

COMMENT ON COLUMN public.court_events.blocks_availability IS
  'Controla si el evento bloquea disponibilidad. '
  'El trigger trg_court_events_sync_availability lo sincroniza automáticamente.';

-- ============================================================
-- 10. PAYMENTS (Pagos asociados a bookings)
-- ============================================================
-- Un booking puede tener múltiples pagos (anticipo + saldo).
-- No integra gateway de pago; es registro manual.
CREATE TABLE public.payments (
  id           UUID             PRIMARY KEY DEFAULT gen_random_uuid(),
  -- Solo bookings (event_type='booking'). Trigger valida esto.
  booking_id   UUID             NOT NULL REFERENCES public.court_events(id) ON DELETE RESTRICT,
  amount       NUMERIC(10,2)    NOT NULL CHECK (amount > 0),
  method       public.payment_method  NOT NULL,
  status       public.payment_status  NOT NULL DEFAULT 'pending',
  -- Número de transferencia, voucher, código de transacción, etc.
  reference    TEXT,
  recorded_by  UUID             NOT NULL REFERENCES auth.users(id),
  notes        TEXT,
  created_at   TIMESTAMPTZ      NOT NULL DEFAULT NOW(),
  updated_at   TIMESTAMPTZ      NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE public.payments
  IS 'Registro manual de pagos. Un booking puede tener múltiples pagos parciales.';

-- ============================================================
-- 11. MEMBERSHIPS (Mapeo usuario ↔ recinto ↔ rol)
-- ============================================================
-- system_admin NO tiene memberships (su rol está en app_metadata del JWT).
-- Los demás roles se gestionan aquí, uno por recinto.
CREATE TABLE public.memberships (
  id               UUID      PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id          UUID      NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  sport_place_id   UUID      NOT NULL REFERENCES public.sport_places(id) ON DELETE CASCADE,
  -- system_admin no debe estar en esta tabla
  role             public.app_role NOT NULL
    CHECK (role IN ('sport_place_admin', 'sport_place_worker', 'sport_place_integration')),
  is_active        BOOLEAN   NOT NULL DEFAULT TRUE,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  -- Un usuario solo puede tener un rol por recinto
  UNIQUE (user_id, sport_place_id)
);

COMMENT ON TABLE public.memberships
  IS 'Mapeo de usuarios a recintos con su rol. '
     'system_admin no aparece aquí; su rol está en auth.users.app_metadata.';

-- ============================================================
-- 12. AUDIT_LOG (Trazabilidad de cambios)
-- ============================================================
CREATE TABLE public.audit_log (
  id          BIGSERIAL   PRIMARY KEY,
  table_name  TEXT        NOT NULL,
  record_id   UUID        NOT NULL,
  action      TEXT        NOT NULL CHECK (action IN ('INSERT', 'UPDATE', 'DELETE')),
  old_data    JSONB,
  new_data    JSONB,
  changed_by  UUID        REFERENCES auth.users(id),
  changed_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE public.audit_log
  IS 'Registro automático de cambios en tablas críticas. '
     'Solo visible para system_admin (RLS).';
