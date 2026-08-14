-- ============================================================
-- MIGRACIÓN 005: Row Level Security (RLS)
-- Sistema de Administración de Canchas Deportivas
-- Versión: 1.0.0
-- Dependencias: 002_tables.sql, 004_functions_and_triggers.sql
-- ============================================================

-- ============================================================
-- FUNCIONES HELPER (SECURITY DEFINER para evitar recursión)
-- ============================================================

-- Retorna TRUE si el usuario actual es system_admin
-- Lee desde app_metadata del JWT (no hace query a DB)
CREATE OR REPLACE FUNCTION public.is_system_admin()
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'system_admin';
$$;

-- Retorna el rol del usuario actual en un recinto dado
-- NULL si no tiene membership activo
CREATE OR REPLACE FUNCTION public.my_role_in(p_sport_place_id UUID)
RETURNS TEXT
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public
AS $$
  SELECT role::TEXT
  FROM public.memberships
  WHERE user_id          = auth.uid()
    AND sport_place_id   = p_sport_place_id
    AND is_active        = TRUE
  LIMIT 1;
$$;

-- Retorna TRUE si el usuario tiene cualquier membership activo en el recinto
CREATE OR REPLACE FUNCTION public.has_access_to(p_sport_place_id UUID)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.memberships
    WHERE user_id        = auth.uid()
      AND sport_place_id = p_sport_place_id
      AND is_active      = TRUE
  );
$$;

-- ============================================================
-- HABILITAR RLS EN TODAS LAS TABLAS
-- ============================================================
ALTER TABLE public.profiles          ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sport_places      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sport_place_hours ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sports            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.courts            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.court_sports      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customers         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customer_notes    ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.court_events      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments          ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.memberships       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_log         ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- RLS: PROFILES
-- ============================================================
-- system_admin: acceso total
CREATE POLICY "profiles_sysadmin_all" ON public.profiles
  FOR ALL TO authenticated
  USING (public.is_system_admin())
  WITH CHECK (public.is_system_admin());

-- Cualquier usuario: leer su propio perfil
CREATE POLICY "profiles_own_read" ON public.profiles
  FOR SELECT TO authenticated
  USING (id = auth.uid());

-- Cualquier usuario: editar su propio perfil
CREATE POLICY "profiles_own_edit" ON public.profiles
  FOR UPDATE TO authenticated
  USING (id = auth.uid())
  WITH CHECK (id = auth.uid());

-- ============================================================
-- RLS: SPORT_PLACES
-- ============================================================
CREATE POLICY "sp_sysadmin_all" ON public.sport_places
  FOR ALL TO authenticated
  USING (public.is_system_admin())
  WITH CHECK (public.is_system_admin());

-- Cualquier miembro del recinto puede leerlo
CREATE POLICY "sp_member_read" ON public.sport_places
  FOR SELECT TO authenticated
  USING (public.has_access_to(id));

-- Solo el admin del recinto puede actualizar
CREATE POLICY "sp_admin_update" ON public.sport_places
  FOR UPDATE TO authenticated
  USING    (public.my_role_in(id) = 'sport_place_admin')
  WITH CHECK (public.my_role_in(id) = 'sport_place_admin');

-- ============================================================
-- RLS: SPORT_PLACE_HOURS
-- ============================================================
CREATE POLICY "sph_sysadmin_all" ON public.sport_place_hours
  FOR ALL TO authenticated
  USING (public.is_system_admin())
  WITH CHECK (public.is_system_admin());

CREATE POLICY "sph_member_read" ON public.sport_place_hours
  FOR SELECT TO authenticated
  USING (public.has_access_to(sport_place_id));

CREATE POLICY "sph_admin_insert" ON public.sport_place_hours
  FOR INSERT TO authenticated
  WITH CHECK (public.my_role_in(sport_place_id) = 'sport_place_admin');

CREATE POLICY "sph_admin_update" ON public.sport_place_hours
  FOR UPDATE TO authenticated
  USING    (public.my_role_in(sport_place_id) = 'sport_place_admin')
  WITH CHECK (public.my_role_in(sport_place_id) = 'sport_place_admin');

CREATE POLICY "sph_admin_delete" ON public.sport_place_hours
  FOR DELETE TO authenticated
  USING (public.my_role_in(sport_place_id) = 'sport_place_admin');

-- ============================================================
-- RLS: SPORTS (catálogo global — todos leen, solo sysadmin escribe)
-- ============================================================
CREATE POLICY "sports_read_all" ON public.sports
  FOR SELECT TO authenticated
  USING (TRUE);

CREATE POLICY "sports_sysadmin_insert" ON public.sports
  FOR INSERT TO authenticated
  WITH CHECK (public.is_system_admin());

CREATE POLICY "sports_sysadmin_update" ON public.sports
  FOR UPDATE TO authenticated
  USING    (public.is_system_admin())
  WITH CHECK (public.is_system_admin());

-- ============================================================
-- RLS: COURTS
-- ============================================================
CREATE POLICY "courts_sysadmin_all" ON public.courts
  FOR ALL TO authenticated
  USING (public.is_system_admin())
  WITH CHECK (public.is_system_admin());

CREATE POLICY "courts_member_read" ON public.courts
  FOR SELECT TO authenticated
  USING (public.has_access_to(sport_place_id));

CREATE POLICY "courts_admin_insert" ON public.courts
  FOR INSERT TO authenticated
  WITH CHECK (public.my_role_in(sport_place_id) = 'sport_place_admin');

CREATE POLICY "courts_admin_update" ON public.courts
  FOR UPDATE TO authenticated
  USING    (public.my_role_in(sport_place_id) = 'sport_place_admin')
  WITH CHECK (public.my_role_in(sport_place_id) = 'sport_place_admin');

CREATE POLICY "courts_admin_delete" ON public.courts
  FOR DELETE TO authenticated
  USING (public.my_role_in(sport_place_id) = 'sport_place_admin');

-- ============================================================
-- RLS: COURT_SPORTS
-- ============================================================
CREATE POLICY "cs_sysadmin_all" ON public.court_sports
  FOR ALL TO authenticated
  USING (public.is_system_admin())
  WITH CHECK (public.is_system_admin());

CREATE POLICY "cs_member_read" ON public.court_sports
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.courts c
      WHERE c.id = court_id AND public.has_access_to(c.sport_place_id)
    )
  );

CREATE POLICY "cs_admin_insert" ON public.court_sports
  FOR INSERT TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.courts c
      WHERE c.id = court_id
        AND public.my_role_in(c.sport_place_id) = 'sport_place_admin'
    )
  );

CREATE POLICY "cs_admin_delete" ON public.court_sports
  FOR DELETE TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.courts c
      WHERE c.id = court_id
        AND public.my_role_in(c.sport_place_id) = 'sport_place_admin'
    )
  );

-- ============================================================
-- RLS: CUSTOMERS (entidad global con acceso controlado)
-- ============================================================
-- Lógica:
--   - system_admin: todo
--   - sport_place_admin/worker/integration: pueden leer y crear
--   - solo system_admin y sport_place_admin pueden editar
--   - nadie puede borrar físicamente (soft-delete con is_active)

CREATE POLICY "cust_sysadmin_all" ON public.customers
  FOR ALL TO authenticated
  USING (public.is_system_admin())
  WITH CHECK (public.is_system_admin());

-- Cualquier usuario con membership activo puede leer clientes
CREATE POLICY "cust_staff_read" ON public.customers
  FOR SELECT TO authenticated
  USING (
    public.is_system_admin() OR
    EXISTS (
      SELECT 1 FROM public.memberships
      WHERE user_id = auth.uid() AND is_active = TRUE
    )
  );

-- worker e integration pueden crear clientes (datos mínimos durante reserva)
CREATE POLICY "cust_staff_insert" ON public.customers
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_system_admin() OR
    EXISTS (
      SELECT 1 FROM public.memberships
      WHERE user_id = auth.uid()
        AND is_active = TRUE
        AND role IN ('sport_place_admin', 'sport_place_worker', 'sport_place_integration')
    )
  );

-- Solo admin puede editar datos de clientes existentes
CREATE POLICY "cust_admin_update" ON public.customers
  FOR UPDATE TO authenticated
  USING (
    public.is_system_admin() OR
    EXISTS (
      SELECT 1 FROM public.memberships
      WHERE user_id = auth.uid()
        AND is_active = TRUE
        AND role = 'sport_place_admin'
    )
  )
  WITH CHECK (
    public.is_system_admin() OR
    EXISTS (
      SELECT 1 FROM public.memberships
      WHERE user_id = auth.uid()
        AND is_active = TRUE
        AND role = 'sport_place_admin'
    )
  );

-- ============================================================
-- RLS: CUSTOMER_NOTES (SOLO system_admin y sport_place_admin)
-- ============================================================
CREATE POLICY "cn_sysadmin_all" ON public.customer_notes
  FOR ALL TO authenticated
  USING (public.is_system_admin())
  WITH CHECK (public.is_system_admin());

-- Solo sport_place_admin puede leer notas
CREATE POLICY "cn_admin_read" ON public.customer_notes
  FOR SELECT TO authenticated
  USING (
    public.is_system_admin() OR
    EXISTS (
      SELECT 1 FROM public.memberships
      WHERE user_id = auth.uid()
        AND is_active = TRUE
        AND role = 'sport_place_admin'
    )
  );

-- Solo sport_place_admin puede crear notas
CREATE POLICY "cn_admin_insert" ON public.customer_notes
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_system_admin() OR
    EXISTS (
      SELECT 1 FROM public.memberships
      WHERE user_id = auth.uid()
        AND is_active = TRUE
        AND role = 'sport_place_admin'
    )
  );

-- Solo el autor (admin) puede editar su propia nota
CREATE POLICY "cn_admin_update" ON public.customer_notes
  FOR UPDATE TO authenticated
  USING (
    public.is_system_admin() OR
    (
      author_id = auth.uid() AND
      EXISTS (
        SELECT 1 FROM public.memberships
        WHERE user_id = auth.uid()
          AND is_active = TRUE
          AND role = 'sport_place_admin'
      )
    )
  )
  WITH CHECK (
    public.is_system_admin() OR
    EXISTS (
      SELECT 1 FROM public.memberships
      WHERE user_id = auth.uid()
        AND is_active = TRUE
        AND role = 'sport_place_admin'
    )
  );

-- Solo admin puede borrar notas
CREATE POLICY "cn_admin_delete" ON public.customer_notes
  FOR DELETE TO authenticated
  USING (
    public.is_system_admin() OR
    EXISTS (
      SELECT 1 FROM public.memberships
      WHERE user_id = auth.uid()
        AND is_active = TRUE
        AND role = 'sport_place_admin'
    )
  );

-- ============================================================
-- RLS: COURT_EVENTS
-- ============================================================
CREATE POLICY "ce_sysadmin_all" ON public.court_events
  FOR ALL TO authenticated
  USING (public.is_system_admin())
  WITH CHECK (public.is_system_admin());

-- Todos los miembros del recinto pueden leer eventos
CREATE POLICY "ce_member_read" ON public.court_events
  FOR SELECT TO authenticated
  USING (public.has_access_to(sport_place_id));

-- admin, worker e integration pueden crear bookings y blocks
CREATE POLICY "ce_staff_insert" ON public.court_events
  FOR INSERT TO authenticated
  WITH CHECK (
    public.my_role_in(sport_place_id) IN (
      'sport_place_admin', 'sport_place_worker', 'sport_place_integration'
    )
  );

-- admin, worker e integration pueden editar (cancelar, cambiar estado)
CREATE POLICY "ce_staff_update" ON public.court_events
  FOR UPDATE TO authenticated
  USING (
    public.my_role_in(sport_place_id) IN (
      'sport_place_admin', 'sport_place_worker', 'sport_place_integration'
    )
  )
  WITH CHECK (
    public.my_role_in(sport_place_id) IN (
      'sport_place_admin', 'sport_place_worker', 'sport_place_integration'
    )
  );

-- Solo admin puede borrar físicamente
CREATE POLICY "ce_admin_delete" ON public.court_events
  FOR DELETE TO authenticated
  USING (
    public.is_system_admin() OR
    public.my_role_in(sport_place_id) = 'sport_place_admin'
  );

-- ============================================================
-- RLS: PAYMENTS (solo admin y worker; integration NO accede)
-- ============================================================
CREATE POLICY "pay_sysadmin_all" ON public.payments
  FOR ALL TO authenticated
  USING (public.is_system_admin())
  WITH CHECK (public.is_system_admin());

CREATE POLICY "pay_staff_read" ON public.payments
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.court_events ce
      WHERE ce.id = booking_id
        AND public.my_role_in(ce.sport_place_id) IN ('sport_place_admin', 'sport_place_worker')
    )
  );

CREATE POLICY "pay_staff_insert" ON public.payments
  FOR INSERT TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.court_events ce
      WHERE ce.id = booking_id
        AND public.my_role_in(ce.sport_place_id) IN ('sport_place_admin', 'sport_place_worker')
    )
  );

CREATE POLICY "pay_staff_update" ON public.payments
  FOR UPDATE TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.court_events ce
      WHERE ce.id = booking_id
        AND public.my_role_in(ce.sport_place_id) IN ('sport_place_admin', 'sport_place_worker')
    )
  );

-- ============================================================
-- RLS: MEMBERSHIPS
-- ============================================================
CREATE POLICY "mem_sysadmin_all" ON public.memberships
  FOR ALL TO authenticated
  USING (public.is_system_admin())
  WITH CHECK (public.is_system_admin());

-- Cada usuario puede ver sus propias membresías
CREATE POLICY "mem_own_read" ON public.memberships
  FOR SELECT TO authenticated
  USING (user_id = auth.uid());

-- sport_place_admin puede gestionar workers e integration de su recinto
-- (NO puede crear otros admins)
CREATE POLICY "mem_admin_manage" ON public.memberships
  FOR ALL TO authenticated
  USING (
    public.my_role_in(sport_place_id) = 'sport_place_admin'
  )
  WITH CHECK (
    public.my_role_in(sport_place_id) = 'sport_place_admin'
    AND role IN ('sport_place_worker', 'sport_place_integration')
  );

-- ============================================================
-- RLS: AUDIT_LOG (solo lectura para system_admin)
-- ============================================================
CREATE POLICY "audit_sysadmin_read" ON public.audit_log
  FOR SELECT TO authenticated
  USING (public.is_system_admin());

-- Escritura SOLO vía trigger (SECURITY DEFINER), nunca directa
-- No se define política de INSERT/UPDATE/DELETE para usuarios normales
