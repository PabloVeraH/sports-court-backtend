# Sistema de Administración de Canchas Deportivas

Arquitectura completa en Supabase (PostgreSQL + Auth + RLS + Edge Functions)
para gestión multi-recinto de reservas de canchas deportivas.

## Estructura del Proyecto

```
sports-court-management/
│
├── docs/
│   ├── requirements.md          → Requerimientos completos del sistema
│   ├── implementation-guide.md  → Guía paso a paso de implementación en Supabase
│   └── architectural-report.md  → Informe arquitectónico completo
│
├── supabase/
│   ├── migrations/
│   │   ├── 001_extensions_and_enums.sql     → btree_gist + enums
│   │   ├── 002_tables.sql                   → 12 tablas con constraints
│   │   ├── 003_indexes_and_constraints.sql  → Índices + EXCLUDE constraint
│   │   ├── 004_functions_and_triggers.sql   → 9 triggers + 5 funciones
│   │   ├── 005_rls_policies.sql             → RLS completo (4 roles)
│   │   ├── 006_availability_rpc.sql         → View + RPC sin PII
│   │   └── 007_seed_data.sql                → Datos de prueba (dev/staging)
│   │
│   └── functions/
│       ├── availability/
│       │   └── index.ts    → GET disponibilidad (sin PII)
│       └── bookings/
│           └── index.ts    → POST/PUT/DELETE reservas + pagos
│
└── queries/
    └── useful_queries.sql  → 10 consultas SQL útiles
```

## Inicio Rápido

### 1. Ejecutar migraciones (en orden)

```bash
# Con Supabase CLI
supabase db push

# O manualmente en SQL Editor de Supabase Dashboard
# Ejecutar cada archivo en el orden numerado
```

### 2. Crear system_admin

```bash
# Crear usuario
curl -X POST 'https://[REF].supabase.co/auth/v1/admin/users' \
  -H 'apikey: [SERVICE_ROLE_KEY]' \
  -H 'Content-Type: application/json' \
  -d '{"email":"sysadmin@empresa.cl","password":"[PASS]","email_confirm":true}'

# Asignar rol global
curl -X PUT 'https://[REF].supabase.co/auth/v1/admin/users/[USER_ID]' \
  -H 'apikey: [SERVICE_ROLE_KEY]' \
  -H 'Content-Type: application/json' \
  -d '{"app_metadata": {"role": "system_admin"}}'
```

### 3. Desplegar Edge Functions

```bash
supabase functions deploy availability
supabase functions deploy bookings
```

## Decisiones Clave

| Decisión | Elección |
|----------|----------|
| Anti-solape | EXCLUDE USING gist en tabla unificada `court_events` |
| Identificación sysAdmin | `app_metadata.role` en JWT (sin query adicional) |
| Protección PII en integración | RPC SECURITY DEFINER que omite columnas sensibles |
| Precio histórico | Snapshot en `price_snapshot` al crear booking |
| RUT chileno | Trigger de normalización + UNIQUE INDEX global |
| Timestamps | Siempre UTC, horarios en TIME local del recinto |

## Roles

| Rol | Descripción |
|-----|-------------|
| `system_admin` | Acceso total (via `app_metadata` JWT) |
| `sport_place_admin` | CRUD completo en su recinto |
| `sport_place_worker` | Crear/editar reservas y bloqueos |
| `sport_place_integration` | Solo reservas y disponibilidad (sin PII) |

## Documentación Completa

- **Requerimientos**: `docs/requirements.md`
- **Implementación paso a paso**: `docs/implementation-guide.md`
- **Informe arquitectónico**: `docs/architectural-report.md`
- **Consultas SQL útiles**: `queries/useful_queries.sql`
