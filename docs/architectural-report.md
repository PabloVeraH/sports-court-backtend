# Informe Arquitectónico
# Sistema de Administración de Canchas Deportivas

**Versión**: 1.0.0
**Fecha**: Marzo 2025
**Plataforma**: Supabase (PostgreSQL 15+)
**Arquitecto**: Claude Sonnet 4.6

---

## Índice

1. [Visión General](#1-visión-general)
2. [Supuestos Documentados](#2-supuestos-documentados)
3. [Arquitectura del Sistema](#3-arquitectura-del-sistema)
4. [Modelo de Datos](#4-modelo-de-datos)
5. [Decisiones Arquitectónicas Clave](#5-decisiones-arquitectónicas-clave)
6. [Seguridad y Control de Acceso](#6-seguridad-y-control-de-acceso)
7. [Estrategia de Prevención de Solapes](#7-estrategia-de-prevención-de-solapes)
8. [Validaciones de Negocio](#8-validaciones-de-negocio)
9. [Matriz de Permisos](#9-matriz-de-permisos)
10. [Resumen de Entregables](#10-resumen-de-entregables)
11. [Riesgos y Mitigaciones](#11-riesgos-y-mitigaciones)
12. [Evolución Futura](#12-evolución-futura)

---

## 1. Visión General

El sistema es una plataforma **multi-recinto** para la gestión de reservas de canchas deportivas. Administra la disponibilidad de canchas, reservas de clientes, pagos, horarios y bloqueos de mantenimiento, con un modelo RBAC robusto y prevención de conflictos de disponibilidad a nivel de base de datos.

### Componentes Principales

```
┌─────────────────────────────────────────────────────────────────┐
│                        SUPABASE PLATFORM                         │
│                                                                   │
│  ┌─────────────────┐  ┌──────────────────┐  ┌───────────────┐   │
│  │  PostgreSQL 15   │  │  Supabase Auth   │  │ Edge Functions │   │
│  │                  │  │  (JWT + RLS)     │  │  (Deno/TS)    │   │
│  │  - 12 tablas     │  │                  │  │               │   │
│  │  - 9 triggers    │  │  - Email/Pass    │  │  /availability│   │
│  │  - 5 funciones   │  │  - JWT claims    │  │  /bookings    │   │
│  │  - EXCLUDE       │  │  - app_metadata  │  │               │   │
│  │    constraint    │  │                  │  │               │   │
│  └─────────────────┘  └──────────────────┘  └───────────────┘   │
└─────────────────────────────────────────────────────────────────┘
         ▲                        ▲                    ▲
         │                        │                    │
┌────────┴────────┐    ┌──────────┴──────┐  ┌─────────┴────────┐
│  Panel Interno   │    │ App Supabase    │  │   App Externa    │
│  (Staff)         │    │ Auth (Login)    │  │   (Integration)  │
│                  │    │                 │  │                  │
│ - Supabase JS    │    │ - signIn        │  │ - REST API via   │
│ - Acceso directo │    │ - JWT refresh   │  │   Edge Functions │
│   a PostgREST   │    │                 │  │ - Sin acceso PII │
└─────────────────┘    └─────────────────┘  └──────────────────┘
```

### Flujo de Autenticación

```
Usuario → Supabase Auth (email+pass) → JWT con claims
JWT → RLS policies → acceso filtrado por rol y recinto
JWT → Edge Functions → validación + service_role para operaciones
```

---

## 2. Supuestos Documentados

Los siguientes supuestos fueron necesarios dado que el requerimiento original no especificaba estos aspectos. Cada uno tiene una alternativa documentada.

| # | Supuesto Adoptado | Justificación | Alternativa |
|---|------------------|---------------|-------------|
| 1 | Timezone por defecto: `America/Santiago` | Sistema originalmente chileno | Configurable por recinto vía `sport_places.timezone` |
| 2 | ISO 8601 para días de semana: 1=Lunes, 7=Domingo | Estándar internacional | Cambiar a 0=Domingo si el frontend lo requiere |
| 3 | Estados bloqueantes: `pending` y `confirmed` | Reservas no confirmadas aún ocupan el slot para evitar doble reserva | Solo `confirmed` bloquea (implica confirmar inmediatamente) |
| 4 | Bloques de mantenimiento sin restricción de duración | Un mantenimiento puede durar horas o días | Restringir a múltiplos de 30 min si se desea granularidad uniforme |
| 5 | `close_time` = hora en que termina el ÚLTIMO booking | El booking 21:00–22:00 es válido si close_time = 22:00 | Cambiar semántica a "último inicio" |
| 6 | `system_admin` identificado por `app_metadata.role` en JWT | Inmutable por el propio usuario, sin query adicional | Tabla `profiles.is_system_admin BOOLEAN` |
| 7 | Un usuario de integración por recinto | Modelo simple y auditable | Un usuario global con scope por múltiples recintos |
| 8 | Customers NO tienen cuenta Supabase Auth | Son entidades de negocio, no usuarios del sistema | Customers con login (requeriría schema adicional) |
| 9 | Pagos son registro manual sin gateway | No se pidió integración de pagos online | Agregar Stripe/Transbank via webhook en futuro |
| 10 | Un booking puede tener múltiples pagos parciales | Anticipo + saldo es práctica común | Forzar pago único por booking |
| 11 | Bloques no siguen restricción de :00/:30 | Mantenimiento puede iniciar en cualquier hora | Aplicar misma restricción para uniformidad |
| 12 | Precio como snapshot al crear booking | El historial debe ser inmutable ante cambios de precio | Precio calculado dinámicamente (no recomendado) |
| 13 | Soft-delete para customers (is_active) | Preservar integridad referencial con bookings históricos | Borrado físico con archivado previo |
| 14 | Audit log en tabla propia (no extensión externa) | Sin dependencias externas, funciona en Supabase Free | pg_audit, Debezium o similar para auditoria más avanzada |

---

## 3. Arquitectura del Sistema

### Patrón: Database-First con Edge Functions como Fachada

La arquitectura sigue un enfoque **"DB-first"**: las reglas de negocio críticas (prevención de solapes, validaciones de horario, normalización de RUT) viven en la base de datos mediante constraints, triggers y funciones. Las Edge Functions actúan como fachada HTTP para la app externa.

```
┌─────────────────────────────────────────────────────────────┐
│                    CAPAS DE LA ARQUITECTURA                  │
│                                                               │
│  ┌─────────────────────────────────────────────────────┐    │
│  │  CAPA DE PRESENTACIÓN                                │    │
│  │  Panel interno (Supabase JS SDK directo)             │    │
│  │  App externa   (Edge Functions como fachada REST)    │    │
│  └─────────────────────────────────────────────────────┘    │
│                           ▼                                   │
│  ┌─────────────────────────────────────────────────────┐    │
│  │  CAPA DE API                                          │    │
│  │  PostgREST (auto-generado por Supabase)              │    │
│  │  Edge Functions (Deno TypeScript)                    │    │
│  │  RLS → filtrado automático por rol y recinto         │    │
│  └─────────────────────────────────────────────────────┘    │
│                           ▼                                   │
│  ┌─────────────────────────────────────────────────────┐    │
│  │  CAPA DE LÓGICA DE NEGOCIO (DB-FIRST)                │    │
│  │  Triggers: normalización RUT, sync availability      │    │
│  │  Funciones: validación horario, resolución cliente   │    │
│  │  Constraints: duración, minutos, campos requeridos   │    │
│  └─────────────────────────────────────────────────────┘    │
│                           ▼                                   │
│  ┌─────────────────────────────────────────────────────┐    │
│  │  CAPA DE DATOS                                        │    │
│  │  PostgreSQL 15 con btree_gist                         │    │
│  │  EXCLUDE constraint (anti-solape atómico)            │    │
│  │  Índices GiST para queries de rango                  │    │
│  └─────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────┘
```

### Multi-tenancy

El sistema implementa **multi-tenancy por fila** (row-level multi-tenancy):
- Todas las tablas operacionales tienen `sport_place_id`
- RLS filtra automáticamente por recinto según el `user_id` del JWT
- Los customers son **globales** (compartidos entre recintos) con RUT único

---

## 4. Modelo de Datos

### ERD Simplificado

```
sport_places ──< sport_place_hours
     │
     └──< courts ──< court_sports >── sports
              │
              └──< court_events >── customers ──< customer_notes
                        │
                        └──< payments

auth.users ──< profiles
auth.users ──< memberships >── sport_places
auth.users → court_events (booked_by, blocked_by)
auth.users → payments (recorded_by)
auth.users → customer_notes (author_id)
```

### Tablas y Propósito

| Tabla | Filas estimadas | Propósito |
|-------|----------------|-----------|
| `sport_places` | Decenas | Recintos deportivos |
| `sport_place_hours` | ~7 × recintos | Horario por día de semana |
| `sports` | ~20 | Catálogo global de deportes |
| `courts` | Cientos | Canchas por recinto |
| `court_sports` | Cientos | N:M cancha-deporte |
| `customers` | Miles-decenas de miles | Clientes globales con RUT único |
| `customer_notes` | Miles | Historial de notas por cliente |
| `court_events` | Millones (largo plazo) | **Tabla central**: bookings + blocks |
| `payments` | Millones (largo plazo) | Pagos por booking |
| `memberships` | Decenas | Usuarios por recinto con rol |
| `profiles` | = usuarios auth | Datos extra de usuarios |
| `audit_log` | Millones (largo plazo) | Trazabilidad de cambios |

### Tabla Crítica: `court_events`

Esta tabla es el corazón del sistema. Unifica bookings y bloqueos bajo un esquema que permite la prevención de solapes mediante un único constraint de exclusión.

**Campos de control**:
- `event_type`: distingue booking de block
- `blocks_availability`: controla si el evento ocupa el slot (afecta EXCLUDE)
- `booking_status`: estado del booking (el trigger lo sincroniza con `blocks_availability`)

---

## 5. Decisiones Arquitectónicas Clave

### DA-01: Tabla Unificada `court_events` (Opción A)

**Decisión**: Usar una sola tabla `court_events` para bookings y bloqueos de mantenimiento.

**Alternativas consideradas**:

| Criterio | Opción A: Tabla unificada | Opción B: Tablas separadas + trigger |
|----------|--------------------------|--------------------------------------|
| Atomicidad anti-solape | ✅ Un constraint atómico | ❌ Race condition posible bajo carga |
| Cubre booking vs block | ✅ Automático, en una regla | ❌ Requiere trigger con SELECT FOR UPDATE |
| Consistencia bajo concurrencia | ✅ SERIALIZABLE por el EXCLUDE | ⚠️ Requiere transacciones explícitas |
| Claridad del schema | ⚠️ Columnas nullable por tipo | ✅ Tablas limpias y separadas |
| Queries de disponibilidad | ✅ Una tabla, menos JOINs | ⚠️ UNION ALL necesaria |
| API PostgREST | ⚠️ Un solo endpoint para ambos tipos | ✅ Endpoints separados por tipo |
| Complejidad de triggers | ✅ Mínima | ❌ 3+ triggers para mantener consistencia |

**Justificación final**: La atomicidad es **no negociable** en un sistema de reservas. El EXCLUDE constraint de PostgreSQL garantiza que nunca habrá dos eventos activos solapados en la misma cancha, incluso con miles de requests concurrentes. Esta garantía no puede lograrse de forma equivalente con triggers y tablas separadas sin sacrificar performance o aceptar race conditions.

---

### DA-02: Identificación de `system_admin` vía `app_metadata` JWT

**Decisión**: El rol `system_admin` vive en `app_metadata` del JWT (set vía Admin API), no en una tabla de la DB.

**Ventajas**:
- No requiere query adicional en cada evaluación de RLS
- Inmutable por el propio usuario (solo admin API puede modificarlo)
- La función `is_system_admin()` es O(1) (lee del JWT en memoria)

**Desventaja**: Requiere el Supabase Admin API para asignar el rol; no hay UI directa.

---

### DA-03: `sport_place_id` desnormalizado en `court_events`

**Decisión**: `court_events.sport_place_id` es un campo desnormalizado (redundante con `courts.sport_place_id`).

**Ventajas**:
- Las políticas RLS pueden evaluarse sin JOIN a `courts`
- Índice en `sport_place_id` acelera queries de agenda por recinto
- Reducción significativa de costo en operaciones de lectura masiva

**Consistencia**: El trigger `trg_set_ce_sport_place` lo setea automáticamente en INSERT, garantizando que siempre sea correcto.

---

### DA-04: RUT como entidad global con normalización en DB

**Decisión**: El RUT es único a nivel global del sistema, normalizado por trigger antes de persistir.

**Implementación**:
1. Trigger `trg_customers_normalize_rut`: elimina puntos/guiones, pone DV en mayúscula
2. `UNIQUE INDEX` sobre `UPPER(rut_normalized)`: garantía de unicidad en DB
3. Función `validate_rut_dv()`: validación matemática opcional (módulo 11)

**Por qué en DB y no en aplicación**: La normalización en DB es la única forma de garantizar consistencia ante múltiples clientes (panel interno, app externa, futuras integraciones).

---

### DA-05: SECURITY DEFINER para funciones de disponibilidad

**Decisión**: La función `get_availability()` usa `SECURITY DEFINER`.

**Razón**: La función debe retornar datos de `court_events` sin exponer columnas PII que la política RLS de `court_events` sí permite leer (ya que la policy concede SELECT completo a miembros del recinto). Al usar SECURITY DEFINER, controlamos **exactamente qué columnas** se retornan, independientemente de los privilegios del caller.

---

### DA-06: Edge Functions como fachada para app externa

**Decisión**: La app externa interactúa únicamente con Edge Functions, nunca directamente con PostgREST.

**Ventajas**:
1. El `service_role_key` nunca se expone al exterior
2. Validaciones adicionales de negocio en TypeScript antes de llegar a DB
3. Manejo centralizado de errores con códigos semánticos
4. Posibilidad de agregar rate limiting, logging, webhooks sin tocar el schema

**Desventaja**: Overhead adicional de la Edge Function (~20-50ms por request).

---

## 6. Seguridad y Control de Acceso

### Modelo de Seguridad: Defensa en Profundidad

```
┌──────────────────────────────────────────────────────────────┐
│  CAPA 1: Autenticación                                         │
│  JWT con Supabase Auth → usuario identificado                 │
├──────────────────────────────────────────────────────────────┤
│  CAPA 2: Autorización por Rol (RBAC)                          │
│  app_metadata.role = 'system_admin'  → acceso global         │
│  memberships(user_id, sport_place_id, role) → acceso local   │
├──────────────────────────────────────────────────────────────┤
│  CAPA 3: Row Level Security (RLS)                              │
│  Cada tabla tiene políticas que filtran por:                  │
│    - is_system_admin() → sin restricción                      │
│    - my_role_in(sport_place_id) → rol en ese recinto         │
│    - has_access_to(sport_place_id) → cualquier rol            │
├──────────────────────────────────────────────────────────────┤
│  CAPA 4: Constraints de DB                                     │
│  CHECK constraints, EXCLUDE constraint, UNIQUE index          │
│  → Validaciones que ningún código puede bypasear             │
├──────────────────────────────────────────────────────────────┤
│  CAPA 5: Triggers                                              │
│  Normalización, sincronización, validaciones cross-tabla     │
│  → Ejecutan como SECURITY DEFINER, imponibles desde DB        │
└──────────────────────────────────────────────────────────────┘
```

### Protección de PII

Los datos personales del cliente (RUT, teléfono, email, nombre) solo son accesibles por:
- `system_admin`
- `sport_place_admin`
- `sport_place_worker` (lectura)

La app externa (`sport_place_integration`) **nunca accede a PII**:
- La función `get_availability()` no retorna columnas de `customers`
- Las Edge Functions resuelven el `customer_id` internamente sin retornarlo con datos personales
- La view `court_availability` excluye `customer_id`

---

## 7. Estrategia de Prevención de Solapes

### El Problema

Una cancha deportiva no puede tener dos eventos (booking o bloqueo) activos al mismo tiempo. Garantizar esto bajo concurrencia alta es un problema clásico de base de datos.

### La Solución: EXCLUDE USING gist

```sql
ALTER TABLE public.court_events
  ADD CONSTRAINT excl_court_no_overlap
  EXCLUDE USING gist (
    court_id WITH =,                           -- misma cancha
    tstzrange(start_at, end_at, '[)') WITH &&  -- rangos solapados
  )
  WHERE (blocks_availability = TRUE);          -- solo eventos activos
```

### Cómo Funciona

1. Al intentar insertar/actualizar un `court_event` con `blocks_availability = TRUE`:
2. PostgreSQL evalúa el constraint EXCLUDE usando el índice GiST
3. Si ya existe otro evento que **comparte la misma cancha** Y **sus rangos de tiempo se solapan**:
4. La operación falla con `ERROR 23P01` (exclusion constraint violation)
5. El proceso es **atómico**: no hay window de tiempo en que dos transacciones concurrentes puedan ambas insertar eventos solapados

### Comportamiento por Estado de Booking

| Estado | `blocks_availability` | ¿Ocupa el slot? | ¿Afecta EXCLUDE? |
|--------|----------------------|-----------------|------------------|
| `pending` | TRUE | ✅ Sí | ✅ Sí |
| `confirmed` | TRUE | ✅ Sí | ✅ Sí |
| `cancelled` | FALSE | ❌ No | ❌ No |
| `no_show` | FALSE | ❌ No | ❌ No |
| block activo | TRUE | ✅ Sí | ✅ Sí |
| block cancelado | FALSE | ❌ No | ❌ No |

### Diagrama de Escenarios

```
Cancha A — Timeline 18:00 a 22:00

ESCENARIO 1 (✅ Válido):
  [confirmed: 18:00-19:00]  [pending: 19:30-20:30]  [confirmed: 21:00-22:00]

ESCENARIO 2 (❌ Rechazado — solape):
  [confirmed: 18:00-19:00]
                 [nuevo: 18:30-19:30]  ← FALLA: excl_court_no_overlap

ESCENARIO 3 (✅ Válido — cancelled libera):
  [cancelled: 18:00-19:00]  ← no bloquea (blocks_availability = FALSE)
  [nuevo: 18:00-19:00]      ← PASA: no hay eventos bloqueantes en ese rango

ESCENARIO 4 (❌ Rechazado — booking dentro de block):
  [block: 19:00-21:00]
  [booking: 19:30-20:30]  ← FALLA: solapa con el block
```

---

## 8. Validaciones de Negocio

### Validaciones en DB (irrompibles)

| Regla | Implementación | Error |
|-------|---------------|-------|
| Duración exacta 60 min (bookings) | `CHECK (end_at = start_at + INTERVAL '60 minutes')` | `23514` |
| Inicio en :00 o :30 (bookings) | `CHECK (EXTRACT(MINUTE FROM start_at) IN (0, 30))` | `23514` |
| `end_at > start_at` (todos) | `CHECK (end_at > start_at)` | `23514` |
| Campos obligatorios por tipo | `CHECK` con lógica condicional | `23514` |
| RUT único global | `UNIQUE INDEX uix_customers_rut` | `23505` |
| Formato RUT válido | `CHECK (rut_normalized ~ '^\d{7,8}[0-9K]$')` | `23514` |
| DV RUT válido (opcional) | `CHECK (validate_rut_dv(rut_normalized))` | `23514` |
| Sin solapes en cancha | `EXCLUDE USING gist` | `23P01` |
| Pago solo en bookings | Trigger `trg_validate_payment_is_booking` | `P0003` |

### Validaciones en Trigger (con lógica compleja)

| Regla | Trigger | Error custom |
|-------|---------|-------------|
| Booking dentro del horario del recinto | `trg_validate_booking_within_hours` | `P0001` (día cerrado) |
| Booking dentro de apertura-cierre | `trg_validate_booking_within_hours` | `P0002` (fuera de horario) |
| Normalizar RUT automáticamente | `trg_normalize_customer_rut` | N/A (silencioso) |
| Sincronizar `blocks_availability` | `trg_sync_blocks_availability` | N/A (silencioso) |
| Asignar `sport_place_id` | `trg_set_ce_sport_place` | `P0004` (cancha no encontrada) |

### Flujo de Validación al Crear un Booking

```
INSERT court_events
    │
    ▼
[Trigger BEFORE] trg_set_ce_sport_place
    → Setea sport_place_id desde court_id
    │
    ▼
[Trigger BEFORE] trg_sync_blocks_availability
    → Setea blocks_availability según booking_status
    │
    ▼
[Trigger BEFORE] trg_validate_booking_within_hours
    → Verifica que la reserva esté dentro del horario del recinto
    → Si falla → RAISE EXCEPTION P0001 o P0002
    │
    ▼
[CHECK constraints] de la tabla
    → Duración, minutos, campos requeridos
    → Si falla → ERROR 23514
    │
    ▼
[EXCLUDE constraint] excl_court_no_overlap
    → Verifica no-solape con eventos activos
    → Si falla → ERROR 23P01
    │
    ▼
[Trigger AFTER] trg_audit_log
    → Registra la operación en audit_log
    │
    ▼
INSERT exitoso ✅
```

---

## 9. Matriz de Permisos

### Leyenda
- ✅ Acceso completo
- 📖 Solo lectura
- ✏️ Crear y editar
- ⚠️ Acceso limitado (ver notas)
- ❌ Sin acceso

| Operación | system_Admin | sp_Admin | sp_Worker | sp_Integration |
|-----------|:------------:|:--------:|:---------:|:--------------:|
| **Recintos (sport_places)** | | | | |
| Crear recinto | ✅ | ❌ | ❌ | ❌ |
| Ver recinto propio | ✅ | 📖 | 📖 | 📖 |
| Editar recinto propio | ✅ | ✏️ | ❌ | ❌ |
| **Horarios (sport_place_hours)** | | | | |
| CRUD horarios | ✅ | ✅ | 📖 | 📖 |
| **Canchas (courts)** | | | | |
| CRUD canchas | ✅ | ✅ | 📖 | 📖 |
| CRUD court_sports | ✅ | ✅ | 📖 | 📖 |
| **Clientes (customers)** | | | | |
| Ver clientes (con PII) | ✅ | ✅ | ✅ | ❌ |
| Crear cliente | ✅ | ✅ | ⚠️ campos mín. | ⚠️ campos mín. |
| Editar cliente | ✅ | ✅ | ❌ | ❌ |
| Soft-delete cliente | ✅ | ❌ | ❌ | ❌ |
| **Notas de clientes** | | | | |
| Ver customer_notes | ✅ | ✅ | ❌ | ❌ |
| Crear customer_notes | ✅ | ✅ | ❌ | ❌ |
| Editar/borrar notas | ✅ | ✅ | ❌ | ❌ |
| **Reservas (court_events)** | | | | |
| Crear booking | ✅ | ✅ | ✅ | ✅ |
| Editar booking | ✅ | ✅ | ✅ | ⚠️ solo conf/cancel |
| Cancelar booking | ✅ | ✅ | ✅ | ✅ |
| Borrar booking (físico) | ✅ | ✅ | ❌ | ❌ |
| **Bloqueos (blocks)** | | | | |
| Crear block | ✅ | ✅ | ✅ | ❌ |
| Editar/cancelar block | ✅ | ✅ | ✅ | ❌ |
| **Pagos** | | | | |
| Ver pagos | ✅ | ✅ | ✅ | ❌ |
| Registrar pago | ✅ | ✅ | ✅ | ❌ |
| **Disponibilidad** | | | | |
| Ver disponibilidad (sin PII) | ✅ | ✅ | ✅ | ✅ |
| Ver disponibilidad (con PII) | ✅ | ✅ | ✅ | ❌ |
| **Memberships** | | | | |
| Gestionar memberships | ✅ | ⚠️ no admin | ❌ | ❌ |
| **Audit log** | | | | |
| Ver audit_log | ✅ | ❌ | ❌ | ❌ |

---

## 10. Resumen de Entregables

| # | Entregable | Archivo | Estado |
|---|-----------|---------|--------|
| 1 | Modelo de datos (ERD textual) | `docs/architectural-report.md` §4 | ✅ |
| 2 | Prevención de solapes (EXCLUDE constraint) | `migrations/003_indexes_and_constraints.sql` | ✅ |
| 3 | Validaciones de negocio (DB-first) | `migrations/002_tables.sql`, `004_functions_and_triggers.sql` | ✅ |
| 4 | RLS completo (políticas SQL) | `migrations/005_rls_policies.sql` | ✅ |
| 5 | Disponibilidad sin PII (view + RPC) | `migrations/006_availability_rpc.sql` | ✅ |
| 6 | Edge Functions TypeScript | `functions/availability/`, `functions/bookings/` | ✅ |
| 7a | SQL: extensiones y enums | `migrations/001_extensions_and_enums.sql` | ✅ |
| 7b | SQL: tablas completas | `migrations/002_tables.sql` | ✅ |
| 7c | SQL: índices y constraints | `migrations/003_indexes_and_constraints.sql` | ✅ |
| 7d | SQL: funciones y triggers | `migrations/004_functions_and_triggers.sql` | ✅ |
| 7e | SQL: seed data | `migrations/007_seed_data.sql` | ✅ |
| 8 | Matriz de permisos | `docs/architectural-report.md` §9 | ✅ |
| 9 | 10 consultas SQL útiles | `queries/useful_queries.sql` | ✅ |
| 10 | Guía paso a paso Supabase | `docs/implementation-guide.md` | ✅ |
| 11 | Requerimientos documentados | `docs/requirements.md` | ✅ |
| 12 | Informe arquitectónico | `docs/architectural-report.md` | ✅ |

---

## 11. Riesgos y Mitigaciones

| Riesgo | Probabilidad | Impacto | Mitigación |
|--------|-------------|---------|-----------|
| Race condition en reservas bajo alta carga | Bajo | Crítico | EXCLUDE constraint es atómico; PostgreSQL lo maneja a nivel de storage |
| RUT inválido en carga masiva de clientes | Medio | Medio | Trigger de normalización + constraint de formato; activar validación de DV |
| JWT expirado en app externa | Medio | Bajo | Implementar refresh token automático en el cliente |
| Abuso de endpoint de creación de clientes | Bajo | Medio | Rate limiting en Edge Function; validar RUT antes de crear |
| Crecimiento de `court_events` y `audit_log` | Alto (largo plazo) | Medio | Particionado por `start_at` (rango mensual) cuando supere 10M filas |
| Cambio de timezone del recinto con datos históricos | Bajo | Alto | No cambiar timezone de un recinto con datos; crear nuevo recinto si es necesario |
| Borrado accidental de cancha con bookings | Bajo | Alto | `ON DELETE RESTRICT` en `payments`; soft-delete para courts con `is_active = FALSE` |

---

## 12. Evolución Futura

### Fase 2: Mejoras sugeridas

| Mejora | Complejidad | Valor | Descripción |
|--------|-------------|-------|-------------|
| Particionado de `court_events` | Alta | Alto | Particionar por `created_at` mensual cuando supere 10M filas |
| Notificaciones | Media | Alto | Supabase Realtime para notificar cancelaciones en tiempo real |
| Integración de pagos | Alta | Alto | Webhook de Transbank/Stripe que actualiza `payments.status` |
| Reservas recurrentes | Alta | Medio | Tabla `recurring_bookings` que genera `court_events` periódicamente |
| App móvil para clientes | Alta | Alto | Requiere modificar RLS para acceso de customers con login |
| Reportes avanzados | Media | Medio | Vistas materializadas para reportes de ocupación histórica |
| Membresías de clientes | Alta | Medio | Sistema de pases/abonos: N horas prepagadas |
| API pública de disponibilidad | Media | Medio | Sin autenticación, con rate limiting, para integración en web del recinto |

### Consideraciones para escala

```
Actual (estimado):     < 100K court_events/año
Escala media:          100K - 1M court_events/año → sin cambios necesarios
Escala alta:           > 1M court_events/año → considerar particionado
Escala enterprise:     > 10M → Supabase Enterprise o Postgres gestionado propio
```

---

*Informe generado para el proyecto de administración de canchas deportivas.*
*Arquitectura validada para Supabase PostgreSQL 15+ con extensión btree_gist.*
