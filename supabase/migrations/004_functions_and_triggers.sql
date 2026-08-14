-- ============================================================
-- MIGRACIÓN 004: Funciones y Triggers
-- Sistema de Administración de Canchas Deportivas
-- Versión: 1.0.0
-- Dependencias: 002_tables.sql, 003_indexes_and_constraints.sql
-- ============================================================

-- ============================================================
-- F1. normalize_rut — Normalizar RUT chileno
-- ============================================================
-- Elimina puntos, guiones y espacios; convierte DV a mayúscula.
-- Entrada:  "12.345.678-k" → Salida: "12345678K"
-- Función IMMUTABLE: puede usarse en índices.
CREATE OR REPLACE FUNCTION public.normalize_rut(rut TEXT)
RETURNS TEXT
LANGUAGE plpgsql IMMUTABLE STRICT
AS $$
BEGIN
  RETURN UPPER(REGEXP_REPLACE(rut, '[.\-\s]', '', 'g'));
END;
$$;

-- ============================================================
-- F2. validate_rut_dv — Validar dígito verificador (módulo 11)
-- ============================================================
-- Retorna TRUE si el DV del RUT normalizado es correcto.
-- Función IMMUTABLE: puede usarse en CHECK constraints.
CREATE OR REPLACE FUNCTION public.validate_rut_dv(rut_normalized TEXT)
RETURNS BOOLEAN
LANGUAGE plpgsql IMMUTABLE STRICT
AS $$
DECLARE
  digits   TEXT;
  dv       CHAR(1);
  total    INTEGER := 0;
  mult     INTEGER := 2;
  calc_dv  TEXT;
  i        INTEGER;
BEGIN
  IF rut_normalized !~ '^\d{7,8}[0-9K]$' THEN
    RETURN FALSE;
  END IF;

  digits := LEFT(rut_normalized, LENGTH(rut_normalized) - 1);
  dv     := RIGHT(rut_normalized, 1);

  FOR i IN REVERSE LENGTH(digits)..1 LOOP
    total := total + SUBSTRING(digits, i, 1)::INTEGER * mult;
    mult  := CASE WHEN mult = 7 THEN 2 ELSE mult + 1 END;
  END LOOP;

  calc_dv := CASE (11 - (total % 11))
    WHEN 11 THEN '0'
    WHEN 10 THEN 'K'
    ELSE      (11 - (total % 11))::TEXT
  END;

  RETURN dv = calc_dv;
END;
$$;

-- Para activar validación de DV en la tabla customers, ejecutar:
-- ALTER TABLE public.customers
--   ADD CONSTRAINT chk_rut_dv CHECK (public.validate_rut_dv(rut_normalized));

-- ============================================================
-- F3. trg_normalize_customer_rut — Normalizar RUT automáticamente
-- ============================================================
CREATE OR REPLACE FUNCTION public.trg_normalize_customer_rut()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.rut_normalized := public.normalize_rut(NEW.rut_normalized);
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_customers_normalize_rut
  BEFORE INSERT OR UPDATE OF rut_normalized ON public.customers
  FOR EACH ROW EXECUTE FUNCTION public.trg_normalize_customer_rut();

-- ============================================================
-- F4. trg_sync_blocks_availability — Sincronizar disponibilidad
-- ============================================================
-- Corre BEFORE INSERT/UPDATE para que el EXCLUDE constraint
-- evalúe el valor ya sincronizado de blocks_availability.
CREATE OR REPLACE FUNCTION public.trg_sync_blocks_availability()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW.event_type = 'booking' THEN
    -- pending y confirmed bloquean; cancelled y no_show liberan
    NEW.blocks_availability := (NEW.booking_status IN ('pending', 'confirmed'));
  END IF;
  -- Para blocks, blocks_availability se gestiona explícitamente
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_court_events_sync_availability
  BEFORE INSERT OR UPDATE OF booking_status ON public.court_events
  FOR EACH ROW EXECUTE FUNCTION public.trg_sync_blocks_availability();

-- ============================================================
-- F5. trg_set_ce_sport_place — Desnormalizar sport_place_id
-- ============================================================
-- Garantiza que court_events.sport_place_id sea consistente
-- con courts.sport_place_id para la cancha dada.
CREATE OR REPLACE FUNCTION public.trg_set_ce_sport_place()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  SELECT sport_place_id INTO NEW.sport_place_id
  FROM public.courts
  WHERE id = NEW.court_id;

  IF NEW.sport_place_id IS NULL THEN
    RAISE EXCEPTION 'COURT_NOT_FOUND: No se encontró la cancha %', NEW.court_id
      USING ERRCODE = 'P0004';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_court_events_set_sport_place
  BEFORE INSERT ON public.court_events
  FOR EACH ROW EXECUTE FUNCTION public.trg_set_ce_sport_place();

-- ============================================================
-- F6. trg_validate_booking_within_hours — Validar horario del recinto
-- ============================================================
-- Verifica que el booking:
--   1. El recinto esté abierto ese día de la semana.
--   2. La reserva (inicio Y fin) esté dentro del horario de apertura/cierre.
-- La validación se hace en hora LOCAL del recinto.
CREATE OR REPLACE FUNCTION public.trg_validate_booking_within_hours()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_tz          TEXT;
  v_dow         SMALLINT;
  v_start_local TIMESTAMPTZ;
  v_start_time  TIME;
  v_end_time    TIME;
  v_open        TIME;
  v_close       TIME;
  v_is_open     BOOLEAN;
BEGIN
  -- Solo validar bookings activos
  IF NEW.event_type <> 'booking' THEN RETURN NEW; END IF;
  IF NEW.booking_status NOT IN ('pending', 'confirmed') THEN RETURN NEW; END IF;

  -- Obtener timezone del recinto
  SELECT timezone INTO v_tz
  FROM public.sport_places WHERE id = NEW.sport_place_id;

  -- Convertir a hora local del recinto
  v_start_local := NEW.start_at AT TIME ZONE v_tz;
  v_dow         := EXTRACT(ISODOW FROM v_start_local)::SMALLINT; -- 1=Lun, 7=Dom
  v_start_time  := v_start_local::TIME;
  v_end_time    := (NEW.end_at AT TIME ZONE v_tz)::TIME;

  -- Buscar horario para ese día
  SELECT is_open, open_time, close_time
    INTO v_is_open, v_open, v_close
  FROM public.sport_place_hours
  WHERE sport_place_id = NEW.sport_place_id
    AND day_of_week = v_dow;

  -- Sin registro para ese día = cerrado
  IF NOT FOUND OR NOT v_is_open THEN
    RAISE EXCEPTION 'CLOSED_DAY: El recinto está cerrado el día de semana %', v_dow
      USING ERRCODE = 'P0001';
  END IF;

  -- Verificar que inicio y fin estén dentro del horario
  IF v_start_time < v_open OR v_end_time > v_close THEN
    RAISE EXCEPTION 'OUTSIDE_HOURS: Reserva (%–%) fuera del horario (%–%)',
      v_start_time, v_end_time, v_open, v_close
      USING ERRCODE = 'P0002';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_court_events_validate_hours
  BEFORE INSERT OR UPDATE ON public.court_events
  FOR EACH ROW EXECUTE FUNCTION public.trg_validate_booking_within_hours();

-- ============================================================
-- F7. trg_validate_payment_is_booking — Solo pagos en bookings
-- ============================================================
CREATE OR REPLACE FUNCTION public.trg_validate_payment_is_booking()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_type TEXT;
BEGIN
  SELECT event_type INTO v_type
  FROM public.court_events WHERE id = NEW.booking_id;

  IF v_type IS DISTINCT FROM 'booking' THEN
    RAISE EXCEPTION 'PAYMENT_ON_BLOCK: Los pagos solo pueden asociarse a bookings, no a bloqueos'
      USING ERRCODE = 'P0003';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_payments_validate_booking
  BEFORE INSERT ON public.payments
  FOR EACH ROW EXECUTE FUNCTION public.trg_validate_payment_is_booking();

-- ============================================================
-- F8. trg_set_updated_at — Actualizar timestamp automáticamente
-- ============================================================
CREATE OR REPLACE FUNCTION public.trg_set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at := NOW();
  RETURN NEW;
END;
$$;

-- Aplicar a todas las tablas con updated_at
CREATE TRIGGER trg_updated_at BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.trg_set_updated_at();
CREATE TRIGGER trg_updated_at BEFORE UPDATE ON public.sport_places
  FOR EACH ROW EXECUTE FUNCTION public.trg_set_updated_at();
CREATE TRIGGER trg_updated_at BEFORE UPDATE ON public.sport_place_hours
  FOR EACH ROW EXECUTE FUNCTION public.trg_set_updated_at();
CREATE TRIGGER trg_updated_at BEFORE UPDATE ON public.courts
  FOR EACH ROW EXECUTE FUNCTION public.trg_set_updated_at();
CREATE TRIGGER trg_updated_at BEFORE UPDATE ON public.customers
  FOR EACH ROW EXECUTE FUNCTION public.trg_set_updated_at();
CREATE TRIGGER trg_updated_at BEFORE UPDATE ON public.customer_notes
  FOR EACH ROW EXECUTE FUNCTION public.trg_set_updated_at();
CREATE TRIGGER trg_updated_at BEFORE UPDATE ON public.court_events
  FOR EACH ROW EXECUTE FUNCTION public.trg_set_updated_at();
CREATE TRIGGER trg_updated_at BEFORE UPDATE ON public.payments
  FOR EACH ROW EXECUTE FUNCTION public.trg_set_updated_at();
CREATE TRIGGER trg_updated_at BEFORE UPDATE ON public.memberships
  FOR EACH ROW EXECUTE FUNCTION public.trg_set_updated_at();

-- ============================================================
-- F9. trg_audit_log — Registro automático de cambios
-- ============================================================
-- SECURITY DEFINER: corre como owner para poder escribir en audit_log
-- aunque el usuario no tenga permisos directos sobre esa tabla.
CREATE OR REPLACE FUNCTION public.trg_audit_log()
RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER
AS $$
BEGIN
  INSERT INTO public.audit_log (
    table_name, record_id, action, old_data, new_data, changed_by
  )
  VALUES (
    TG_TABLE_NAME,
    COALESCE(NEW.id::UUID, OLD.id::UUID),
    TG_OP,
    CASE WHEN TG_OP = 'DELETE'             THEN to_jsonb(OLD) END,
    CASE WHEN TG_OP IN ('INSERT','UPDATE') THEN to_jsonb(NEW) END,
    auth.uid()
  );
  RETURN COALESCE(NEW, OLD);
END;
$$;

-- Aplicar audit log a tablas críticas
CREATE TRIGGER trg_audit
  AFTER INSERT OR UPDATE OR DELETE ON public.court_events
  FOR EACH ROW EXECUTE FUNCTION public.trg_audit_log();

CREATE TRIGGER trg_audit
  AFTER INSERT OR UPDATE OR DELETE ON public.payments
  FOR EACH ROW EXECUTE FUNCTION public.trg_audit_log();

CREATE TRIGGER trg_audit
  AFTER INSERT OR UPDATE OR DELETE ON public.customers
  FOR EACH ROW EXECUTE FUNCTION public.trg_audit_log();

CREATE TRIGGER trg_audit
  AFTER INSERT OR UPDATE OR DELETE ON public.customer_notes
  FOR EACH ROW EXECUTE FUNCTION public.trg_audit_log();
