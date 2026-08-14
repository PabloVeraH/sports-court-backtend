-- ─────────────────────────────────────────────────────────────────────────────
-- 008: Normalización y unicidad de nombres de canchas
--
-- Reglas:
--   1. El nombre se normaliza automáticamente: primera letra mayúscula,
--      resto minúsculas. Ej: "CanCha 1" → "Cancha 1"
--   2. El nombre debe ser único dentro de un recinto (sport_place_id),
--      ignorando mayúsculas/minúsculas.
-- ─────────────────────────────────────────────────────────────────────────────


-- ── 1. Función de normalización ───────────────────────────────────────────────

CREATE OR REPLACE FUNCTION normalize_court_name()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  trimmed text;
BEGIN
  trimmed := trim(NEW.name);

  IF trimmed = '' THEN
    RAISE EXCEPTION 'El nombre de la cancha no puede estar vacío';
  END IF;

  -- Primera letra mayúscula, resto minúsculas
  NEW.name := upper(left(trimmed, 1)) || lower(substring(trimmed, 2));

  RETURN NEW;
END;
$$;


-- ── 2. Trigger: normalizar antes de INSERT o UPDATE ───────────────────────────

DROP TRIGGER IF EXISTS trg_courts_normalize_name ON courts;

CREATE TRIGGER trg_courts_normalize_name
  BEFORE INSERT OR UPDATE OF name ON courts
  FOR EACH ROW
  EXECUTE FUNCTION normalize_court_name();


-- ── 3. Índice único: nombre único por recinto (case-insensitive) ──────────────
-- Usamos lower(name) en el índice para garantizar unicidad aunque el trigger
-- ya normaliza; así una inserción directa vía SQL también queda protegida.

CREATE UNIQUE INDEX IF NOT EXISTS uq_courts_sport_place_name
  ON courts (sport_place_id, lower(name));
