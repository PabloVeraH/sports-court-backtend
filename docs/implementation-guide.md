# Guía de Implementación en Supabase
# Sistema de Administración de Canchas Deportivas

## Índice

1. [Prerequisitos](#1-prerequisitos)
2. [Crear proyecto Supabase](#2-crear-proyecto-supabase)
3. [Ejecutar migraciones SQL](#3-ejecutar-migraciones-sql)
4. [Configurar autenticación](#4-configurar-autenticación)
5. [Configurar usuarios y roles](#5-configurar-usuarios-y-roles)
6. [Desplegar Edge Functions](#6-desplegar-edge-functions)
7. [Verificar RLS y permisos](#7-verificar-rls-y-permisos)
8. [Configurar variables de entorno](#8-configurar-variables-de-entorno)
9. [Pruebas de integración](#9-pruebas-de-integración)
10. [Checklist de producción](#10-checklist-de-producción)

---

## 1. Prerequisitos

### Herramientas requeridas

```bash
# Supabase CLI (versión mínima 1.150.0)
npm install -g supabase

# Verificar instalación
supabase --version

# Deno (para Edge Functions localmente)
curl -fsSL https://deno.land/x/install/install.sh | sh

# Docker Desktop (para desarrollo local con Supabase)
# Descargar desde https://www.docker.com/products/docker-desktop
```

### Verificar acceso a Supabase Cloud

```bash
supabase login
# Ingresa el token de acceso desde https://app.supabase.com/account/tokens
```

---

## 2. Crear Proyecto Supabase

### Opción A: Supabase Cloud (recomendado para producción)

1. Ir a https://app.supabase.com
2. Clic en **New Project**
3. Completar:
   - **Name**: `sports-court-management`
   - **Database Password**: guardar en gestor de contraseñas
   - **Region**: elegir la más cercana a tus usuarios (ej: South America)
4. Esperar ~2 minutos hasta que el proyecto esté listo

### Opción B: Local con Supabase CLI

```bash
# Inicializar proyecto local
supabase init

# Iniciar servicios locales (requiere Docker)
supabase start

# Los servicios locales quedan disponibles en:
# API URL:     http://127.0.0.1:54321
# Studio URL:  http://127.0.0.1:54323
# DB URL:      postgresql://postgres:postgres@127.0.0.1:54322/postgres
```

---

## 3. Ejecutar Migraciones SQL

Las migraciones deben ejecutarse **en orden**. Cada archivo es idempotente.

### Método 1: Supabase CLI (recomendado)

```bash
# Crear carpeta de migraciones en tu proyecto local
mkdir -p supabase/migrations

# Copiar los archivos de migración al directorio:
# supabase/migrations/20250101000001_extensions_and_enums.sql
# supabase/migrations/20250101000002_tables.sql
# supabase/migrations/20250101000003_indexes_and_constraints.sql
# supabase/migrations/20250101000004_functions_and_triggers.sql
# supabase/migrations/20250101000005_rls_policies.sql
# supabase/migrations/20250101000006_availability_rpc.sql

# Aplicar migraciones (entorno local)
supabase db push

# Aplicar migraciones (Supabase Cloud)
supabase db push --linked
# o
supabase db push --db-url "postgresql://postgres:[PASSWORD]@[HOST]:5432/postgres"
```

### Método 2: Supabase Studio (interfaz web)

1. Ir a tu proyecto → **SQL Editor**
2. Abrir cada archivo `.sql` en orden y ejecutar con `Ctrl+Enter`
3. Verificar que cada migración complete sin errores

### Orden de ejecución obligatorio

```
001_extensions_and_enums.sql   → Primero siempre
002_tables.sql                 → Depende de 001
003_indexes_and_constraints.sql → Depende de 002
004_functions_and_triggers.sql  → Depende de 002, 003
005_rls_policies.sql            → Depende de 002, 004
006_availability_rpc.sql        → Depende de 002, 005
007_seed_data.sql               → Solo desarrollo/staging
```

### Verificar migraciones exitosas

```sql
-- Verificar que las extensiones estén activas
SELECT name, default_version, installed_version
FROM pg_available_extensions
WHERE name IN ('uuid-ossp', 'btree_gist');

-- Verificar tablas creadas
SELECT tablename FROM pg_tables
WHERE schemaname = 'public'
ORDER BY tablename;

-- Verificar enums creados
SELECT typname FROM pg_type
WHERE typtype = 'e' AND typnamespace = 'public'::regnamespace;

-- Verificar el EXCLUDE constraint (crítico)
SELECT conname, contype
FROM pg_constraint
WHERE conrelid = 'public.court_events'::regclass
  AND contype = 'x';  -- 'x' = exclusion
```

---

## 4. Configurar Autenticación

### 4.1 Email/Password (para staff del recinto)

En Supabase Dashboard → **Authentication** → **Providers**:
- Habilitar **Email** provider
- Configurar **SMTP** personalizado (evitar el de Supabase en producción)

Recomendación de SMTP: Resend, SendGrid, AWS SES.

```bash
# En supabase/config.toml (desarrollo local)
[auth.email]
enable_signup = true
double_confirm_changes = true
enable_confirmations = true
```

### 4.2 Deshabilitar signup público

Para un sistema interno, el registro debe ser solo por invitación:

En Dashboard → **Authentication** → **Settings**:
- Desactivar **Enable Email Signups** (solo admins crean usuarios via API)

O via SQL:

```sql
-- Los nuevos usuarios solo pueden crearse via Admin API
-- No a través del endpoint público de signup
```

### 4.3 Crear usuario con Supabase Admin API

```bash
# Crear usuario staff
curl -X POST 'https://[PROJECT_REF].supabase.co/auth/v1/admin/users' \
  -H 'apikey: [SERVICE_ROLE_KEY]' \
  -H 'Authorization: Bearer [SERVICE_ROLE_KEY]' \
  -H 'Content-Type: application/json' \
  -d '{
    "email": "admin@recinto.cl",
    "password": "contraseña-segura-aqui",
    "email_confirm": true,
    "user_metadata": {
      "full_name": "Admin Recinto"
    }
  }'
```

---

## 5. Configurar Usuarios y Roles

### 5.1 Crear system_admin

```bash
# Paso 1: Crear el usuario (retorna el user_id)
curl -X POST 'https://[PROJECT_REF].supabase.co/auth/v1/admin/users' \
  -H 'apikey: [SERVICE_ROLE_KEY]' \
  -H 'Authorization: Bearer [SERVICE_ROLE_KEY]' \
  -H 'Content-Type: application/json' \
  -d '{
    "email": "sysadmin@empresa.cl",
    "password": "[CONTRASEÑA_SEGURA]",
    "email_confirm": true
  }'

# Paso 2: Asignar rol system_admin en app_metadata (reemplazar [USER_ID])
curl -X PUT 'https://[PROJECT_REF].supabase.co/auth/v1/admin/users/[USER_ID]' \
  -H 'apikey: [SERVICE_ROLE_KEY]' \
  -H 'Authorization: Bearer [SERVICE_ROLE_KEY]' \
  -H 'Content-Type: application/json' \
  -d '{"app_metadata": {"role": "system_admin"}}'
```

> **Importante**: El rol `system_admin` vive en `app_metadata` del JWT, NO en la tabla `memberships`. Esto lo hace inmutable por el propio usuario y más seguro.

### 5.2 Crear sport_place_admin

```sql
-- 1. Crear el recinto primero (si no existe)
INSERT INTO public.sport_places (name, city, timezone)
VALUES ('Mi Recinto Deportivo', 'Santiago', 'America/Santiago')
RETURNING id;  -- guarda este UUID

-- 2. El usuario ya debe existir en auth.users
-- 3. Crear la membresía
INSERT INTO public.memberships (user_id, sport_place_id, role)
VALUES (
  '[USER_UUID]',           -- UUID del usuario en auth.users
  '[SPORT_PLACE_UUID]',    -- UUID del recinto
  'sport_place_admin'
);
```

### 5.3 Crear sport_place_worker

```sql
-- Solo un sport_place_admin (o system_admin) puede hacer esto
INSERT INTO public.memberships (user_id, sport_place_id, role)
VALUES (
  '[USER_UUID]',
  '[SPORT_PLACE_UUID]',
  'sport_place_worker'
);
```

### 5.4 Crear usuario de integración (app externa)

```bash
# Crear usuario técnico para la app externa
curl -X POST 'https://[PROJECT_REF].supabase.co/auth/v1/admin/users' \
  -H 'apikey: [SERVICE_ROLE_KEY]' \
  -H 'Authorization: Bearer [SERVICE_ROLE_KEY]' \
  -H 'Content-Type: application/json' \
  -d '{
    "email": "integration@recinto.cl",
    "password": "[CONTRASEÑA_ALEATORIA_LARGA]",
    "email_confirm": true,
    "user_metadata": {"full_name": "App Externa Integration"}
  }'
```

```sql
-- Asignar rol de integración
INSERT INTO public.memberships (user_id, sport_place_id, role)
VALUES (
  '[INTEGRATION_USER_UUID]',
  '[SPORT_PLACE_UUID]',
  'sport_place_integration'
);
```

### 5.5 Insertar perfil automáticamente (trigger opcional)

```sql
-- Trigger para crear perfil automáticamente al registrar usuario
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data ->> 'full_name', '')
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();
```

---

## 6. Desplegar Edge Functions

### 6.1 Estructura de carpetas

```
supabase/
  functions/
    availability/
      index.ts
    bookings/
      index.ts
```

### 6.2 Desplegar en Supabase Cloud

```bash
# Linkar proyecto local con Cloud
supabase link --project-ref [PROJECT_REF]

# Desplegar función de disponibilidad
supabase functions deploy availability

# Desplegar función de bookings
supabase functions deploy bookings

# Verificar funciones desplegadas
supabase functions list
```

### 6.3 Variables de entorno para Edge Functions

```bash
# Las Edge Functions en Supabase tienen acceso automático a:
# SUPABASE_URL             → URL del proyecto
# SUPABASE_SERVICE_ROLE_KEY → service_role key
# SUPABASE_ANON_KEY        → anon key

# Para variables personalizadas:
supabase secrets set MY_VARIABLE=valor
supabase secrets list
```

### 6.4 Probar Edge Functions localmente

```bash
# Iniciar servidor local de Edge Functions
supabase functions serve

# En otra terminal, probar disponibilidad
curl -i --location --request GET \
  'http://127.0.0.1:54321/functions/v1/availability?sport_place_id=[UUID]&date_from=2025-03-10&date_to=2025-03-16' \
  --header 'Authorization: Bearer [JWT_TOKEN]'

# Probar crear booking
curl -i --location --request POST \
  'http://127.0.0.1:54321/functions/v1/bookings' \
  --header 'Authorization: Bearer [JWT_TOKEN]' \
  --header 'Content-Type: application/json' \
  --data '{
    "court_id": "[COURT_UUID]",
    "start_at": "2025-03-10T19:00:00Z",
    "customer": {
      "first_name": "Juan",
      "last_name": "Pérez",
      "rut_normalized": "12345678K",
      "phone": "+56911111111",
      "email": "juan@email.cl"
    }
  }'
```

---

## 7. Verificar RLS y Permisos

### 7.1 Probar con Supabase Studio

1. Ir a **Authentication** → **Policies** → verificar que todas las tablas tienen RLS habilitado
2. Ir a **Table Editor** → seleccionar tabla → verificar el candado verde (RLS activo)

### 7.2 Pruebas SQL de RLS

```sql
-- Simular acceso como un usuario específico
-- (ejecutar en el SQL Editor de Supabase con rol de service_role)

-- Test: sport_place_worker no puede leer customer_notes
SET LOCAL role = authenticated;
SET LOCAL request.jwt.claims = '{"sub":"[WORKER_USER_ID]","role":"authenticated"}';
SELECT * FROM public.customer_notes;
-- Debe retornar 0 filas (RLS bloquea el acceso)

-- Test: integration no puede ver pagos
SET LOCAL role = authenticated;
SET LOCAL request.jwt.claims = '{"sub":"[INTEGRATION_USER_ID]","role":"authenticated"}';
SELECT * FROM public.payments;
-- Debe retornar 0 filas
```

### 7.3 Verificar constraint de exclusión

```sql
-- Insertar primera reserva (debe ser exitosa)
INSERT INTO public.court_events (
  court_id, sport_place_id, event_type,
  start_at, end_at, booking_status,
  blocks_availability, customer_id, price_snapshot
) VALUES (
  '[COURT_UUID]', '[SP_UUID]', 'booking',
  '2025-06-01 19:00:00+00', '2025-06-01 20:00:00+00',
  'confirmed', TRUE, '[CUSTOMER_UUID]', 15000
);

-- Insertar segunda reserva solapada (DEBE FALLAR con código 23P01)
INSERT INTO public.court_events (
  court_id, sport_place_id, event_type,
  start_at, end_at, booking_status,
  blocks_availability, customer_id, price_snapshot
) VALUES (
  '[COURT_UUID]', '[SP_UUID]', 'booking',
  '2025-06-01 19:30:00+00', '2025-06-01 20:30:00+00',
  'confirmed', TRUE, '[CUSTOMER_UUID]', 15000
);
-- ERROR esperado: ERROR:  conflicting key value violates exclusion constraint "excl_court_no_overlap"
```

---

## 8. Configurar Variables de Entorno

### 8.1 Frontend / Panel interno

```env
SUPABASE_URL=https://[PROJECT_REF].supabase.co
SUPABASE_ANON_KEY=[ANON_KEY]
```

### 8.2 App externa (integración)

```env
# La app externa usa el endpoint de la Edge Function como fachada
# NUNCA exponer service_role_key al cliente externo
BOOKING_API_URL=https://[PROJECT_REF].supabase.co/functions/v1
BOOKING_API_USER=integration@recinto.cl
BOOKING_API_PASSWORD=[CONTRASEÑA_INTEGRATION]
```

```typescript
// La app externa se autentica con usuario/contraseña:
import { createClient } from '@supabase/supabase-js'

const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY)

const { data, error } = await supabase.auth.signInWithPassword({
  email: BOOKING_API_USER,
  password: BOOKING_API_PASSWORD,
})

// Usar data.session.access_token para llamar a las Edge Functions
```

### 8.3 Rotación de credenciales

- Rotar las contraseñas de usuarios de integración cada 90 días
- Usar `supabase secrets` para variables sensibles en Edge Functions
- Nunca commitear `.env` al repositorio

---

## 9. Pruebas de Integración

### 9.1 Flujo completo de reserva

```bash
# 1. Login como worker
curl -X POST 'https://[PROJECT_REF].supabase.co/auth/v1/token?grant_type=password' \
  -H 'apikey: [ANON_KEY]' \
  -H 'Content-Type: application/json' \
  -d '{"email":"worker@recinto.cl","password":"[PASS]"}'
# Guardar access_token

# 2. Ver disponibilidad
curl 'https://[PROJECT_REF].supabase.co/functions/v1/availability?sport_place_id=[UUID]&date_from=2025-03-10&date_to=2025-03-10' \
  -H 'Authorization: Bearer [ACCESS_TOKEN]'

# 3. Crear reserva
curl -X POST 'https://[PROJECT_REF].supabase.co/functions/v1/bookings' \
  -H 'Authorization: Bearer [ACCESS_TOKEN]' \
  -H 'Content-Type: application/json' \
  -d '{
    "court_id": "[UUID]",
    "start_at": "2025-03-10T14:00:00Z",
    "customer_rut": "12345678K",
    "notes": "Cliente habitual"
  }'
# Guardar booking_id

# 4. Confirmar reserva
curl -X PUT 'https://[PROJECT_REF].supabase.co/functions/v1/bookings/[BOOKING_ID]' \
  -H 'Authorization: Bearer [ACCESS_TOKEN]' \
  -H 'Content-Type: application/json' \
  -d '{"booking_status": "confirmed"}'

# 5. Registrar pago
curl -X POST 'https://[PROJECT_REF].supabase.co/functions/v1/bookings/[BOOKING_ID]/pay' \
  -H 'Authorization: Bearer [ACCESS_TOKEN]' \
  -H 'Content-Type: application/json' \
  -d '{"amount": 15000, "method": "cash"}'
```

### 9.2 Verificar que solapes son rechazados

```bash
# Intentar reservar el mismo slot → debe retornar HTTP 409
curl -X POST 'https://[PROJECT_REF].supabase.co/functions/v1/bookings' \
  -H 'Authorization: Bearer [ACCESS_TOKEN]' \
  -H 'Content-Type: application/json' \
  -d '{
    "court_id": "[UUID]",
    "start_at": "2025-03-10T14:00:00Z",
    "customer_rut": "12345678K"
  }'
# Respuesta esperada: {"error":{"code":"SLOT_UNAVAILABLE","message":"..."}}
```

---

## 10. Checklist de Producción

### Seguridad

- [ ] RLS habilitado en todas las tablas (verificar en Dashboard → Policies)
- [ ] `service_role_key` nunca expuesta al cliente
- [ ] Signup público deshabilitado
- [ ] Contraseñas de usuarios de integración con alta entropía (min 32 chars)
- [ ] SMTP configurado con dominio propio
- [ ] Edge Functions usan variables de entorno, no hardcode
- [ ] Validación de DV del RUT habilitada (descomentar constraint en 004)

### Rendimiento

- [ ] Todos los índices creados (verificar con migración 003)
- [ ] EXCLUDE constraint activo en `court_events`
- [ ] Índice GiST en `court_events` para queries de rango
- [ ] `pg_stat_statements` habilitado para monitorear queries lentas

### Operaciones

- [ ] Backups automáticos habilitados (Supabase Pro o superior)
- [ ] Alertas de uso de DB configuradas
- [ ] Seed data de producción ejecutado (deportes del catálogo)
- [ ] Primer `system_admin` creado con `app_metadata.role = 'system_admin'`
- [ ] Al menos un recinto y su horario configurado
- [ ] Edge Functions desplegadas y probadas

### Datos Iniciales Mínimos para Producción

```sql
-- 1. Verificar que el catálogo de deportes está cargado
SELECT COUNT(*) FROM public.sports;  -- debe ser > 0

-- 2. Crear primer recinto
INSERT INTO public.sport_places (name, address, city, timezone)
VALUES ('Nombre del Recinto', 'Dirección', 'Ciudad', 'America/Santiago')
RETURNING id;

-- 3. Configurar horarios del recinto (todos los días)
-- Ver archivo 007_seed_data.sql como referencia

-- 4. Crear primeras canchas
-- Ver archivo 007_seed_data.sql como referencia
```

---

## Apéndice: URLs del Proyecto

| Recurso | URL |
|---------|-----|
| Dashboard | `https://app.supabase.com/project/[REF]` |
| SQL Editor | `https://app.supabase.com/project/[REF]/sql` |
| Auth Users | `https://app.supabase.com/project/[REF]/auth/users` |
| RLS Policies | `https://app.supabase.com/project/[REF]/auth/policies` |
| Edge Functions | `https://app.supabase.com/project/[REF]/functions` |
| API Docs | `https://app.supabase.com/project/[REF]/api` |
| Logs | `https://app.supabase.com/project/[REF]/logs` |
