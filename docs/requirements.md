# Requerimientos — Sistema de Administración de Canchas Deportivas

## Contexto del Negocio

El sistema administra **recintos deportivos** (sport places) que contienen múltiples **canchas** (courts).

---

## Entidades Principales

### Canchas (Courts)
- Pueden ser de uno o más deportes.
- Tienen un valor fijo de arriendo (precio por 60 minutos).

### Reservas (Bookings)
- Se crean desde un **panel interno** por personal del recinto (staff).
- Una **aplicación externa** (autenticada con usuario/contraseña) puede:
  - Leer disponibilidad.
  - Crear y editar reservas.
- Duración: **siempre 60 minutos**.
- Hora de inicio: solo `:00` o `:30` (ej: 19:30–20:30). Ningún otro minuto es válido.
- **Estados de reserva** (deben ser visibles en disponibilidad):
  - `pending` → bloquea disponibilidad
  - `confirmed` → bloquea disponibilidad
  - `cancelled` → NO bloquea (libera el slot)
  - `no_show` → NO bloquea (libera el slot)

### Horarios
- Cada recinto tiene horario de funcionamiento por **día de semana** (fin de semana puede diferir).
- Existen **recesos/bloqueos puntuales** (mantenimiento) por fecha/hora que impiden reservar en ese rango.

---

## Roles (RBAC)

| Rol | Descripción |
|-----|-------------|
| `system_admin` | Acceso total global |
| `sport_place_admin` | Admin de su(s) recinto(s) |
| `sport_place_worker` | Operador de un recinto |
| `sport_place_integration` | Usuario técnico para app externa (mínimo privilegio) |

---

## Clientes (Customers)

- **SIN login** — entidades de negocio, no usuarios de Supabase Auth.
- Al crear reserva: si el cliente ya existe → seleccionar; si no → crear con datos mínimos.
- Datos obligatorios: `nombre`, `apellido`, `rut`, `telefono`, `email`.
- **RUT único GLOBAL** en todo el sistema (no solo por recinto).
- Guardar `rut_normalized` (sin puntos/guión, DV en mayúscula).
- (Recomendado) Validar DV matemáticamente vía función SQL.
- Se requiere **historial de observaciones/notas** por cliente (audit trail: autor + timestamp).
- **Solo** `system_admin` y `sport_place_admin` pueden crear/editar/eliminar observaciones.
- `sport_place_worker` puede crear clientes con campos mínimos durante "crear reserva"; NO puede administrar `customer_notes`.

---

## Pagos

- Registrar pagos asociados a reservas (monto, método, estado, referencia, timestamps, usuario que registró).
- No es requisito procesar pagos online; sí **registrar y auditar**.
- Un booking puede tener múltiples pagos parciales (anticipo + saldo).

---

## Restricciones Críticas

### Prevención de Solapes
- Una cancha **NO puede tener reservas solapadas** (considerando solo estados bloqueantes).
- Una cancha **NO puede tener recesos solapados**.
- Las reservas **NO pueden caer en recesos**.

### Validaciones de Negocio
- Duración exacta 60 minutos: `end_at = start_at + 60m`.
- `start_at` minutos ∈ {0, 30}.
- Reserva dentro del horario del recinto según `day_of_week` (en zona horaria del recinto).
- Reserva no puede estar fuera de apertura/cierre.
- Reserva no puede caer dentro de recesos.

### Zona Horaria
- Guardar timestamps en **UTC** (`timestamptz`).
- Guardar `sport_places.timezone` (IANA, ej: `America/Santiago`).
- Horarios (`open/close`) en tipo `TIME` local; evaluación por conversión.

---

## Entregables Requeridos

1. Modelo de datos (ERD textual)
2. Prevención de solapes (estrategia DB-first)
3. Validaciones de negocio en base de datos
4. RLS (Row Level Security) completo
5. Disponibilidad para app externa (sin PII)
6. API/Contratos y Edge Functions
7. SQL de migraciones completo
8. Matriz de permisos por rol
9. 10 consultas SQL útiles
