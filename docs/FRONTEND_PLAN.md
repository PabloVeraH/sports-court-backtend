# Plan de Implementación Frontend
# Sistema de Administración de Canchas Deportivas

**Versión**: 1.0
**Stack**: Next.js 14 + TypeScript + Supabase + shadcn/ui
**Proyecto Supabase**: `bllagjrfhctdvcwyeott` (sports-court, us-east-1)
**Sesiones estimadas**: 9 sesiones de trabajo independientes

---

## Índice

1. [Stack y versiones](#1-stack-y-versiones)
2. [Estructura de carpetas](#2-estructura-de-carpetas)
3. [Sesión 1 — Scaffolding y configuración base](#sesión-1--scaffolding-y-configuración-base)
4. [Sesión 2 — Supabase client, tipos TypeScript, middleware](#sesión-2--supabase-client-tipos-typescript-middleware)
5. [Sesión 3 — Layout base, componentes base, API layer](#sesión-3--layout-base-componentes-base-api-layer)
6. [Sesión 4 — Auth UI y Dashboard home](#sesión-4--auth-ui-y-dashboard-home)
7. [Sesión 5 — Agenda / Calendario](#sesión-5--agenda--calendario)
8. [Sesión 6 — Reservas y Bloqueos](#sesión-6--reservas-y-bloqueos)
9. [Sesión 7 — Clientes y Pagos](#sesión-7--clientes-y-pagos)
10. [Sesión 8 — Recintos, Canchas y Usuarios](#sesión-8--recintos-canchas-y-usuarios)
11. [Sesión 9 — Configuración, polish y pruebas](#sesión-9--configuración-polish-y-pruebas)
12. [Convenciones globales](#12-convenciones-globales)
13. [Variables de entorno](#13-variables-de-entorno)

---

## 1. Stack y versiones

### Dependencias principales

```bash
# Framework
next@14.2.x
react@18.x
react-dom@18.x
typescript@5.x

# Supabase
@supabase/supabase-js@2.x
@supabase/ssr@0.x

# UI
tailwindcss@3.x
@shadcn/ui  (instalado via CLI, no npm)
class-variance-authority@0.7.x
clsx@2.x
tailwind-merge@2.x
lucide-react@0.x
next-themes@0.x          # dark/light mode

# Formularios y validación
react-hook-form@7.x
@hookform/resolvers@3.x
zod@3.x

# Server state
@tanstack/react-query@5.x
@tanstack/react-query-devtools@5.x

# Fechas
date-fns@3.x
date-fns-tz@3.x          # manejo de zonas horarias

# Client state
zustand@4.x

# Calendario (agenda)
@fullcalendar/react@6.x
@fullcalendar/core@6.x
@fullcalendar/daygrid@6.x
@fullcalendar/timegrid@6.x
@fullcalendar/interaction@6.x

# Utilidades
sonner@1.x               # toasts
```

### Dependencias de desarrollo

```bash
@types/node@20.x
@types/react@18.x
@types/react-dom@18.x
eslint
eslint-config-next
prettier
prettier-plugin-tailwindcss
```

---

## 2. Estructura de carpetas

```
sports-court-frontend/
├── .env.local                          # Variables de entorno (NO commitear)
├── .env.example                        # Template de variables (sí commitear)
├── next.config.ts
├── tailwind.config.ts
├── tsconfig.json
├── components.json                     # Config shadcn/ui
│
├── src/
│   ├── app/                            # Next.js App Router
│   │   ├── layout.tsx                  # Root layout (providers)
│   │   ├── globals.css
│   │   │
│   │   ├── (auth)/                     # Grupo de rutas: sin sidebar
│   │   │   ├── login/
│   │   │   │   └── page.tsx
│   │   │   ├── forgot-password/
│   │   │   │   └── page.tsx
│   │   │   └── reset-password/
│   │   │       └── page.tsx
│   │   │
│   │   └── (dashboard)/                # Grupo de rutas: con sidebar
│   │       ├── layout.tsx              # Layout con sidebar + navbar
│   │       │
│   │       ├── page.tsx                # /  → redirect a /dashboard
│   │       ├── dashboard/
│   │       │   └── page.tsx            # Home según rol
│   │       │
│   │       ├── agenda/
│   │       │   └── page.tsx            # Calendario semanal/diario
│   │       │
│   │       ├── reservas/
│   │       │   ├── page.tsx            # Lista de reservas
│   │       │   ├── nueva/
│   │       │   │   └── page.tsx        # Crear reserva
│   │       │   └── [id]/
│   │       │       └── page.tsx        # Detalle reserva
│   │       │
│   │       ├── bloqueos/
│   │       │   ├── page.tsx
│   │       │   └── nuevo/
│   │       │       └── page.tsx
│   │       │
│   │       ├── clientes/
│   │       │   ├── page.tsx            # Lista clientes
│   │       │   └── [id]/
│   │       │       └── page.tsx        # Perfil cliente
│   │       │
│   │       ├── pagos/
│   │       │   └── page.tsx            # Lista de pagos del día/semana
│   │       │
│   │       ├── recintos/               # Solo system_admin
│   │       │   ├── page.tsx
│   │       │   ├── nuevo/
│   │       │   │   └── page.tsx
│   │       │   └── [id]/
│   │       │       ├── page.tsx        # Editar recinto
│   │       │       ├── horarios/
│   │       │       │   └── page.tsx
│   │       │       └── canchas/
│   │       │           └── page.tsx
│   │       │
│   │       ├── usuarios/               # system_admin y sp_admin limitado
│   │       │   ├── page.tsx
│   │       │   └── [id]/
│   │       │       └── page.tsx
│   │       │
│   │       └── configuracion/
│   │           └── page.tsx
│   │
│   ├── components/
│   │   ├── ui/                         # Generados por shadcn/ui CLI
│   │   │   ├── button.tsx
│   │   │   ├── input.tsx
│   │   │   ├── dialog.tsx
│   │   │   ├── form.tsx
│   │   │   ├── table.tsx
│   │   │   ├── badge.tsx
│   │   │   ├── calendar.tsx
│   │   │   ├── select.tsx
│   │   │   ├── textarea.tsx
│   │   │   ├── sheet.tsx
│   │   │   ├── card.tsx
│   │   │   ├── separator.tsx
│   │   │   ├── skeleton.tsx
│   │   │   ├── toast.tsx               # (usar sonner en su lugar)
│   │   │   ├── popover.tsx
│   │   │   ├── command.tsx
│   │   │   └── dropdown-menu.tsx
│   │   │
│   │   ├── layout/
│   │   │   ├── Sidebar.tsx
│   │   │   ├── Navbar.tsx
│   │   │   ├── PageHeader.tsx
│   │   │   └── MobileNav.tsx
│   │   │
│   │   ├── auth/
│   │   │   ├── LoginForm.tsx
│   │   │   ├── ForgotPasswordForm.tsx
│   │   │   └── RoleGuard.tsx           # Wrapper que oculta UI por rol
│   │   │
│   │   ├── agenda/
│   │   │   ├── AgendaCalendar.tsx      # FullCalendar wrapper
│   │   │   ├── EventCard.tsx           # Tooltip de evento en calendario
│   │   │   └── TimeSlotPicker.tsx      # Selector de hora :00/:30
│   │   │
│   │   ├── reservas/
│   │   │   ├── BookingForm.tsx
│   │   │   ├── BookingDetail.tsx
│   │   │   ├── BookingStatusBadge.tsx
│   │   │   ├── BookingStatusActions.tsx
│   │   │   └── BookingList.tsx
│   │   │
│   │   ├── bloqueos/
│   │   │   ├── BlockForm.tsx
│   │   │   └── BlockList.tsx
│   │   │
│   │   ├── clientes/
│   │   │   ├── CustomerSearch.tsx      # Buscar por RUT + crear inline
│   │   │   ├── CustomerForm.tsx
│   │   │   ├── CustomerCard.tsx
│   │   │   ├── CustomerNotes.tsx
│   │   │   └── CustomerBookingHistory.tsx
│   │   │
│   │   ├── pagos/
│   │   │   ├── PaymentForm.tsx
│   │   │   ├── PaymentList.tsx
│   │   │   └── PaymentStatusBadge.tsx
│   │   │
│   │   ├── recintos/
│   │   │   ├── SportPlaceForm.tsx
│   │   │   ├── HoursEditor.tsx
│   │   │   ├── CourtForm.tsx
│   │   │   └── CourtSportSelector.tsx
│   │   │
│   │   └── shared/
│   │       ├── ConfirmDialog.tsx       # Dialog de confirmación genérico
│   │       ├── ErrorBoundary.tsx
│   │       ├── LoadingSpinner.tsx
│   │       ├── EmptyState.tsx
│   │       └── RutInput.tsx            # Input con formateo RUT chileno
│   │
│   ├── lib/
│   │   ├── supabase/
│   │   │   ├── client.ts               # createBrowserClient (uso en Client Components)
│   │   │   ├── server.ts               # createServerClient (uso en Server Components)
│   │   │   └── middleware.ts           # createMiddlewareClient (uso en middleware)
│   │   │
│   │   ├── api/                        # Funciones de acceso a datos por módulo
│   │   │   ├── sport-places.ts
│   │   │   ├── courts.ts
│   │   │   ├── court-events.ts
│   │   │   ├── customers.ts
│   │   │   ├── payments.ts
│   │   │   ├── memberships.ts
│   │   │   ├── availability.ts
│   │   │   └── users.ts                # Admin API (via Route Handler)
│   │   │
│   │   ├── validations/                # Esquemas Zod
│   │   │   ├── booking.ts
│   │   │   ├── customer.ts
│   │   │   ├── payment.ts
│   │   │   ├── sport-place.ts
│   │   │   └── block.ts
│   │   │
│   │   ├── utils/
│   │   │   ├── rut.ts                  # normalize, format, validate DV
│   │   │   ├── dates.ts                # helpers timezone-aware
│   │   │   ├── errors.ts               # translateSupabaseError()
│   │   │   ├── currency.ts             # formatCLP()
│   │   │   └── cn.ts                   # clsx + tailwind-merge
│   │   │
│   │   └── query-keys.ts               # Todas las query keys centralizadas
│   │
│   ├── hooks/
│   │   ├── useAuth.ts                  # Estado de sesión y rol actual
│   │   ├── useCurrentSportPlace.ts     # Recinto activo del usuario
│   │   ├── useSportPlaces.ts
│   │   ├── useCourts.ts
│   │   ├── useCourtEvents.ts
│   │   ├── useCustomers.ts
│   │   ├── usePayments.ts
│   │   ├── useMemberships.ts
│   │   └── useAvailability.ts
│   │
│   ├── store/
│   │   └── app-store.ts                # Zustand: recinto activo, sidebar state
│   │
│   ├── types/
│   │   ├── database.ts                 # Tipos generados/manuales de Supabase
│   │   └── app.ts                      # Tipos de la aplicación (no de DB)
│   │
│   └── middleware.ts                   # Next.js middleware (auth + refresh)
│
└── public/
    └── logo.svg
```

---

## Sesión 1 — Scaffolding y configuración base

**Objetivo**: Proyecto corriendo con `npm run dev` sin errores, shadcn/ui configurado.
**Criterio de completado**: `http://localhost:3000` muestra la página de inicio de Next.js con Tailwind aplicado.

### Paso 1.1 — Crear proyecto Next.js

```bash
npx create-next-app@latest sports-court-frontend \
  --typescript \
  --tailwind \
  --eslint \
  --app \
  --src-dir \
  --import-alias "@/*" \
  --no-turbopack

cd sports-court-frontend
```

### Paso 1.2 — Instalar dependencias

```bash
# Supabase
npm install @supabase/supabase-js @supabase/ssr

# Formularios
npm install react-hook-form @hookform/resolvers zod

# Server state
npm install @tanstack/react-query @tanstack/react-query-devtools

# Fechas
npm install date-fns date-fns-tz

# State
npm install zustand

# Calendario
npm install @fullcalendar/react @fullcalendar/core @fullcalendar/daygrid @fullcalendar/timegrid @fullcalendar/interaction

# Toasts
npm install sonner

# Utilidades UI
npm install class-variance-authority clsx tailwind-merge lucide-react next-themes
```

### Paso 1.3 — Instalar shadcn/ui

```bash
npx shadcn@latest init
```

Responder las preguntas:
- Style: **Default**
- Base color: **Slate**
- CSS variables: **Yes**

Luego instalar todos los componentes necesarios:

```bash
npx shadcn@latest add button input label form card dialog sheet table badge select textarea separator skeleton popover command dropdown-menu calendar avatar tooltip
```

### Paso 1.4 — Configurar `next.config.ts`

```typescript
// next.config.ts
import type { NextConfig } from 'next'

const nextConfig: NextConfig = {
  images: {
    remotePatterns: [
      {
        protocol: 'https',
        hostname: '*.supabase.co',
      },
    ],
  },
}

export default nextConfig
```

### Paso 1.5 — Configurar `tailwind.config.ts`

El archivo generado por shadcn/ui es suficiente. Solo verificar que incluya la ruta de `src/**`:

```typescript
// Verificar que content incluya:
content: [
  './src/pages/**/*.{js,ts,jsx,tsx,mdx}',
  './src/components/**/*.{js,ts,jsx,tsx,mdx}',
  './src/app/**/*.{js,ts,jsx,tsx,mdx}',
],
```

### Paso 1.6 — Crear archivo `.env.example`

```env
# .env.example — copiar a .env.local y rellenar valores reales
NEXT_PUBLIC_SUPABASE_URL=https://TU_PROJECT_REF.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=tu_anon_key_aqui
SUPABASE_SERVICE_ROLE_KEY=tu_service_role_key_aqui
```

### Paso 1.7 — Crear `.env.local`

```env
NEXT_PUBLIC_SUPABASE_URL=https://bllagjrfhctdvcwyeott.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=<obtener desde Supabase Dashboard → Settings → API>
SUPABASE_SERVICE_ROLE_KEY=<obtener desde Supabase Dashboard → Settings → API>
```

> **Dónde obtener las keys**: Supabase Dashboard → proyecto `sports-court` → Settings → API

### Paso 1.8 — Crear utilidad `cn`

```typescript
// src/lib/utils/cn.ts
import { clsx, type ClassValue } from 'clsx'
import { twMerge } from 'tailwind-merge'

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs))
}
```

### Paso 1.9 — Configurar `components.json` (generado por shadcn)

Verificar que `aliases.utils` apunte a `@/lib/utils/cn`:

```json
{
  "style": "default",
  "rsc": true,
  "tsx": true,
  "tailwind": {
    "config": "tailwind.config.ts",
    "css": "src/app/globals.css",
    "baseColor": "slate",
    "cssVariables": true
  },
  "aliases": {
    "components": "@/components",
    "utils": "@/lib/utils/cn"
  }
}
```

---

## Sesión 2 — Supabase client, tipos TypeScript, middleware

**Objetivo**: Clientes de Supabase listos para server/client/middleware, todos los tipos TypeScript definidos, middleware protegiendo rutas.
**Criterio de completado**: Acceder a `/dashboard` sin login redirige a `/login`. TypeScript compila sin errores.

### Paso 2.1 — Cliente Supabase para Client Components

```typescript
// src/lib/supabase/client.ts
import { createBrowserClient } from '@supabase/ssr'
import type { Database } from '@/types/database'

export function createClient() {
  return createBrowserClient<Database>(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!
  )
}
```

### Paso 2.2 — Cliente Supabase para Server Components

```typescript
// src/lib/supabase/server.ts
import { createServerClient } from '@supabase/ssr'
import { cookies } from 'next/headers'
import type { Database } from '@/types/database'

export async function createClient() {
  const cookieStore = await cookies()

  return createServerClient<Database>(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    {
      cookies: {
        getAll() {
          return cookieStore.getAll()
        },
        setAll(cookiesToSet) {
          try {
            cookiesToSet.forEach(({ name, value, options }) =>
              cookieStore.set(name, value, options)
            )
          } catch {
            // ignorar en Server Components
          }
        },
      },
    }
  )
}
```

### Paso 2.3 — Proxy de autenticación (Next.js 16)

> **IMPORTANTE — Next.js 16**: El archivo se llama `src/proxy.ts` (no `middleware.ts`) y la función exportada es `proxy` (no `middleware`).

```typescript
// src/proxy.ts
import { createServerClient } from '@supabase/ssr'
import { NextResponse, type NextRequest } from 'next/server'

export async function proxy(request: NextRequest) {
  let supabaseResponse = NextResponse.next({ request })

  const supabase = createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    {
      cookies: {
        getAll() {
          return request.cookies.getAll()
        },
        setAll(cookiesToSet) {
          cookiesToSet.forEach(({ name, value, options }) =>
            request.cookies.set(name, value)
          )
          supabaseResponse = NextResponse.next({ request })
          cookiesToSet.forEach(({ name, value, options }) =>
            supabaseResponse.cookies.set(name, value, options)
          )
        },
      },
    }
  )

  // Refrescar sesión (crítico: nunca eliminar esto)
  const { data: { user } } = await supabase.auth.getUser()

  const isAuthRoute = request.nextUrl.pathname.startsWith('/login') ||
    request.nextUrl.pathname.startsWith('/forgot-password') ||
    request.nextUrl.pathname.startsWith('/reset-password')

  // Si no hay usuario y no es ruta de auth → redirigir a login
  if (!user && !isAuthRoute) {
    const url = request.nextUrl.clone()
    url.pathname = '/login'
    return NextResponse.redirect(url)
  }

  // Si hay usuario y está en ruta de auth → redirigir a dashboard
  if (user && isAuthRoute) {
    const url = request.nextUrl.clone()
    url.pathname = '/dashboard'
    return NextResponse.redirect(url)
  }

  return supabaseResponse
}

export const config = {
  matcher: [
    '/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|jpeg|gif|webp)$).*)',
  ],
}
```

### Paso 2.4 — Tipos TypeScript (database.ts)

```typescript
// src/types/database.ts
// Tipos derivados del schema Supabase (migraciones 001-006)

export type BookingStatus = 'pending' | 'confirmed' | 'cancelled' | 'no_show'
export type PaymentStatus = 'pending' | 'completed' | 'refunded' | 'failed'
export type PaymentMethod = 'cash' | 'transfer' | 'card' | 'other'
export type EventType = 'booking' | 'block'
export type AppRole = 'system_admin' | 'sport_place_admin' | 'sport_place_worker' | 'sport_place_integration'

export interface Database {
  public: {
    Tables: {
      profiles: {
        Row: {
          id: string
          full_name: string | null
          avatar_url: string | null
          created_at: string
          updated_at: string
        }
        Insert: {
          id: string
          full_name?: string | null
          avatar_url?: string | null
          created_at?: string
          updated_at?: string
        }
        Update: {
          full_name?: string | null
          avatar_url?: string | null
          updated_at?: string
        }
      }
      sport_places: {
        Row: {
          id: string
          name: string
          address: string | null
          city: string | null
          timezone: string
          phone: string | null
          email: string | null
          is_active: boolean
          created_at: string
          updated_at: string
        }
        Insert: {
          id?: string
          name: string
          address?: string | null
          city?: string | null
          timezone?: string
          phone?: string | null
          email?: string | null
          is_active?: boolean
        }
        Update: {
          name?: string
          address?: string | null
          city?: string | null
          timezone?: string
          phone?: string | null
          email?: string | null
          is_active?: boolean
        }
      }
      sport_place_hours: {
        Row: {
          id: string
          sport_place_id: string
          day_of_week: number   // 1=Lunes, 7=Domingo
          is_open: boolean
          open_time: string | null    // "HH:mm:ss"
          close_time: string | null   // "HH:mm:ss"
          created_at: string
          updated_at: string
        }
        Insert: {
          id?: string
          sport_place_id: string
          day_of_week: number
          is_open?: boolean
          open_time?: string | null
          close_time?: string | null
        }
        Update: {
          is_open?: boolean
          open_time?: string | null
          close_time?: string | null
        }
      }
      sports: {
        Row: {
          id: string
          name: string
          icon_url: string | null
          created_at: string
        }
        Insert: { id?: string; name: string; icon_url?: string | null }
        Update: { name?: string; icon_url?: string | null }
      }
      courts: {
        Row: {
          id: string
          sport_place_id: string
          name: string
          description: string | null
          price_per_hour: number
          is_active: boolean
          created_at: string
          updated_at: string
        }
        Insert: {
          id?: string
          sport_place_id: string
          name: string
          description?: string | null
          price_per_hour: number
          is_active?: boolean
        }
        Update: {
          name?: string
          description?: string | null
          price_per_hour?: number
          is_active?: boolean
        }
      }
      court_sports: {
        Row: { court_id: string; sport_id: string }
        Insert: { court_id: string; sport_id: string }
        Update: never
      }
      customers: {
        Row: {
          id: string
          first_name: string
          last_name: string
          rut_normalized: string
          phone: string
          email: string | null
          is_active: boolean
          created_at: string
          updated_at: string
        }
        Insert: {
          id?: string
          first_name: string
          last_name: string
          rut_normalized: string
          phone: string
          email?: string | null
          is_active?: boolean
        }
        Update: {
          first_name?: string
          last_name?: string
          phone?: string
          email?: string | null
          is_active?: boolean
        }
      }
      customer_notes: {
        Row: {
          id: string
          customer_id: string
          author_id: string
          content: string
          created_at: string
          updated_at: string
        }
        Insert: {
          id?: string
          customer_id: string
          author_id: string
          content: string
        }
        Update: { content?: string }
      }
      court_events: {
        Row: {
          id: string
          court_id: string
          sport_place_id: string
          event_type: EventType
          start_at: string
          end_at: string
          blocks_availability: boolean
          customer_id: string | null
          booked_by: string | null
          booking_status: BookingStatus | null
          price_snapshot: number | null
          booking_notes: string | null
          block_reason: string | null
          blocked_by: string | null
          created_at: string
          updated_at: string
        }
        Insert: {
          id?: string
          court_id: string
          sport_place_id?: string   // lo setea el trigger
          event_type: EventType
          start_at: string
          end_at: string
          blocks_availability?: boolean
          customer_id?: string | null
          booked_by?: string | null
          booking_status?: BookingStatus | null
          price_snapshot?: number | null
          booking_notes?: string | null
          block_reason?: string | null
          blocked_by?: string | null
        }
        Update: {
          booking_status?: BookingStatus | null
          booking_notes?: string | null
          block_reason?: string | null
          blocks_availability?: boolean
        }
      }
      payments: {
        Row: {
          id: string
          booking_id: string
          amount: number
          method: PaymentMethod
          status: PaymentStatus
          reference: string | null
          recorded_by: string
          notes: string | null
          created_at: string
          updated_at: string
        }
        Insert: {
          id?: string
          booking_id: string
          amount: number
          method: PaymentMethod
          status?: PaymentStatus
          reference?: string | null
          recorded_by: string
          notes?: string | null
        }
        Update: {
          status?: PaymentStatus
          reference?: string | null
          notes?: string | null
        }
      }
      memberships: {
        Row: {
          id: string
          user_id: string
          sport_place_id: string
          role: AppRole
          is_active: boolean
          created_at: string
          updated_at: string
        }
        Insert: {
          id?: string
          user_id: string
          sport_place_id: string
          role: AppRole
          is_active?: boolean
        }
        Update: { role?: AppRole; is_active?: boolean }
      }
      audit_log: {
        Row: {
          id: number
          table_name: string
          record_id: string
          action: 'INSERT' | 'UPDATE' | 'DELETE'
          old_data: Record<string, unknown> | null
          new_data: Record<string, unknown> | null
          changed_by: string | null
          changed_at: string
        }
        Insert: never
        Update: never
      }
    }
    Functions: {
      get_availability: {
        Args: {
          p_sport_place_id: string
          p_date_from: string
          p_date_to: string
          p_court_id?: string
        }
        Returns: {
          event_id: string
          court_id: string
          court_name: string
          event_type: EventType
          start_at: string
          end_at: string
          booking_status: BookingStatus | null
          is_blocking: boolean
        }[]
      }
      get_available_slots: {
        Args: { p_court_id: string; p_date: string }
        Returns: { slot_start: string; slot_end: string }[]
      }
    }
  }
}

// Tipos derivados de uso frecuente
export type SportPlace = Database['public']['Tables']['sport_places']['Row']
export type Court = Database['public']['Tables']['courts']['Row']
export type Customer = Database['public']['Tables']['customers']['Row']
export type CourtEvent = Database['public']['Tables']['court_events']['Row']
export type Payment = Database['public']['Tables']['payments']['Row']
export type Membership = Database['public']['Tables']['memberships']['Row']
export type Profile = Database['public']['Tables']['profiles']['Row']
export type CustomerNote = Database['public']['Tables']['customer_notes']['Row']
export type SportPlaceHours = Database['public']['Tables']['sport_place_hours']['Row']
```

### Paso 2.5 — Tipos de la aplicación (app.ts)

```typescript
// src/types/app.ts
import type { AppRole, CourtEvent, Court, Customer, Payment } from './database'

// Usuario autenticado con rol calculado
export interface AuthUser {
  id: string
  email: string
  role: AppRole | null        // null si no tiene membership activo
  isSystemAdmin: boolean      // desde app_metadata.role
  sportPlaceId: string | null // primer recinto activo (si aplica)
  profile: {
    full_name: string | null
    avatar_url: string | null
  }
}

// Booking con joins para mostrar en UI
export interface BookingWithRelations extends CourtEvent {
  court: Court
  customer: Customer | null
}

// Pago con booking para listas
export interface PaymentWithBooking extends Payment {
  booking: CourtEvent & { court: Court }
}

// Slot disponible
export interface AvailableSlot {
  slot_start: string
  slot_end: string
}

// Evento del calendario (formato FullCalendar)
export interface CalendarEvent {
  id: string
  title: string
  start: string
  end: string
  backgroundColor: string
  borderColor: string
  extendedProps: {
    eventType: 'booking' | 'block'
    bookingStatus: string | null
    courtId: string
    courtName: string
    customerName?: string
    isBlocking: boolean
  }
}
```

### Paso 2.6 — Query keys centralizadas

```typescript
// src/lib/query-keys.ts
export const queryKeys = {
  sportPlaces: {
    all: ['sportPlaces'] as const,
    detail: (id: string) => ['sportPlace', id] as const,
    hours: (id: string) => ['sportPlaceHours', id] as const,
  },
  courts: {
    all: (sportPlaceId: string) => ['courts', sportPlaceId] as const,
    detail: (id: string) => ['court', id] as const,
    sports: (courtId: string) => ['courtSports', courtId] as const,
  },
  courtEvents: {
    byRange: (sportPlaceId: string, from: string, to: string) =>
      ['courtEvents', sportPlaceId, from, to] as const,
    detail: (id: string) => ['courtEvent', id] as const,
  },
  availability: {
    slots: (courtId: string, date: string) =>
      ['availableSlots', courtId, date] as const,
  },
  customers: {
    all: (search: string) => ['customers', search] as const,
    byRut: (rut: string) => ['customerByRut', rut] as const,
    detail: (id: string) => ['customer', id] as const,
    notes: (id: string) => ['customerNotes', id] as const,
    bookings: (id: string) => ['customerBookings', id] as const,
  },
  payments: {
    byBooking: (bookingId: string) => ['payments', bookingId] as const,
  },
  memberships: {
    bySportPlace: (sportPlaceId: string) =>
      ['memberships', sportPlaceId] as const,
    myMemberships: ['myMemberships'] as const,
  },
  sports: {
    all: ['sports'] as const,
  },
}
```

---

## Sesión 3 — Layout base, componentes base, API layer

**Objetivo**: Shell de la aplicación (sidebar + navbar) funcionando, API layer completa con funciones de datos.
**Criterio de completado**: Al iniciar sesión, el sidebar muestra items según el rol del usuario.

### Paso 3.1 — Root layout con providers

```typescript
// src/app/layout.tsx
import type { Metadata } from 'next'
import { Inter } from 'next/font/google'
import './globals.css'
import { Toaster } from 'sonner'
import QueryProvider from '@/components/shared/QueryProvider'

const inter = Inter({ subsets: ['latin'] })

export const metadata: Metadata = {
  title: 'Sistema de Canchas Deportivas',
  description: 'Administración de reservas de canchas',
}

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="es" suppressHydrationWarning>
      <body className={inter.className}>
        <QueryProvider>
          {children}
          <Toaster richColors position="top-right" />
        </QueryProvider>
      </body>
    </html>
  )
}
```

```typescript
// src/components/shared/QueryProvider.tsx
'use client'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { ReactQueryDevtools } from '@tanstack/react-query-devtools'
import { useState } from 'react'

export default function QueryProvider({ children }: { children: React.ReactNode }) {
  const [queryClient] = useState(() => new QueryClient({
    defaultOptions: {
      queries: {
        staleTime: 60 * 1000,         // 1 minuto
        refetchOnWindowFocus: false,
      },
    },
  }))

  return (
    <QueryClientProvider client={queryClient}>
      {children}
      <ReactQueryDevtools initialIsOpen={false} />
    </QueryClientProvider>
  )
}
```

### Paso 3.2 — Dashboard layout con sidebar

```typescript
// src/app/(dashboard)/layout.tsx
import { createClient } from '@/lib/supabase/server'
import { redirect } from 'next/navigation'
import Sidebar from '@/components/layout/Sidebar'
import Navbar from '@/components/layout/Navbar'
import type { AuthUser } from '@/types/app'

export default async function DashboardLayout({ children }: { children: React.ReactNode }) {
  const supabase = await createClient()
  const { data: { user } } = await supabase.auth.getUser()

  if (!user) redirect('/login')

  // Obtener perfil y membresía activa
  const [{ data: profile }, { data: membership }] = await Promise.all([
    supabase.from('profiles').select('full_name, avatar_url').eq('id', user.id).single(),
    supabase.from('memberships')
      .select('role, sport_place_id')
      .eq('user_id', user.id)
      .eq('is_active', true)
      .limit(1)
      .maybeSingle(),
  ])

  const isSystemAdmin = user.app_metadata?.role === 'system_admin'

  const authUser: AuthUser = {
    id: user.id,
    email: user.email!,
    isSystemAdmin,
    role: isSystemAdmin ? 'system_admin' : (membership?.role ?? null),
    sportPlaceId: membership?.sport_place_id ?? null,
    profile: {
      full_name: profile?.full_name ?? null,
      avatar_url: profile?.avatar_url ?? null,
    },
  }

  return (
    <div className="flex h-screen bg-background">
      <Sidebar authUser={authUser} />
      <div className="flex flex-1 flex-col overflow-hidden">
        <Navbar authUser={authUser} />
        <main className="flex-1 overflow-y-auto p-6">
          {children}
        </main>
      </div>
    </div>
  )
}
```

### Paso 3.3 — Sidebar

```typescript
// src/components/layout/Sidebar.tsx
'use client'
import Link from 'next/link'
import { usePathname } from 'next/navigation'
import { cn } from '@/lib/utils/cn'
import type { AuthUser } from '@/types/app'
import {
  LayoutDashboard, CalendarDays, BookOpen, Users,
  CreditCard, Building2, UserCog, Settings, Lock
} from 'lucide-react'

interface NavItem {
  href: string
  label: string
  icon: React.ComponentType<{ className?: string }>
  roles: string[]  // vacío = todos los roles
}

const navItems: NavItem[] = [
  { href: '/dashboard', label: 'Dashboard', icon: LayoutDashboard, roles: [] },
  { href: '/agenda', label: 'Agenda', icon: CalendarDays, roles: [] },
  { href: '/reservas', label: 'Reservas', icon: BookOpen, roles: [] },
  { href: '/bloqueos', label: 'Bloqueos', icon: Lock, roles: ['system_admin', 'sport_place_admin', 'sport_place_worker'] },
  { href: '/clientes', label: 'Clientes', icon: Users, roles: ['system_admin', 'sport_place_admin', 'sport_place_worker'] },
  { href: '/pagos', label: 'Pagos', icon: CreditCard, roles: ['system_admin', 'sport_place_admin', 'sport_place_worker'] },
  { href: '/recintos', label: 'Recintos', icon: Building2, roles: ['system_admin'] },
  { href: '/usuarios', label: 'Usuarios', icon: UserCog, roles: ['system_admin', 'sport_place_admin'] },
  { href: '/configuracion', label: 'Configuración', icon: Settings, roles: [] },
]

export default function Sidebar({ authUser }: { authUser: AuthUser }) {
  const pathname = usePathname()
  const userRole = authUser.isSystemAdmin ? 'system_admin' : (authUser.role ?? '')

  const visibleItems = navItems.filter(item =>
    item.roles.length === 0 || item.roles.includes(userRole)
  )

  return (
    <aside className="w-64 border-r bg-card flex flex-col">
      <div className="p-6 border-b">
        <h1 className="text-lg font-bold text-primary">Canchas Deportivas</h1>
      </div>
      <nav className="flex-1 p-4 space-y-1">
        {visibleItems.map((item) => {
          const isActive = pathname === item.href || pathname.startsWith(item.href + '/')
          return (
            <Link
              key={item.href}
              href={item.href}
              className={cn(
                'flex items-center gap-3 rounded-md px-3 py-2 text-sm font-medium transition-colors',
                isActive
                  ? 'bg-primary text-primary-foreground'
                  : 'text-muted-foreground hover:bg-accent hover:text-accent-foreground'
              )}
            >
              <item.icon className="h-4 w-4" />
              {item.label}
            </Link>
          )
        })}
      </nav>
    </aside>
  )
}
```

### Paso 3.4 — API Layer (funciones de datos)

Patrón: todas las funciones reciben el cliente Supabase como primer argumento para ser usables en Server y Client Components.

```typescript
// src/lib/api/court-events.ts
import type { SupabaseClient } from '@supabase/supabase-js'
import type { Database, BookingStatus, CourtEvent } from '@/types/database'

type SupabaseDB = SupabaseClient<Database>

export async function getCourtEventsByRange(
  supabase: SupabaseDB,
  sportPlaceId: string,
  dateFrom: string,
  dateTo: string,
  courtId?: string
) {
  let query = supabase
    .from('court_events')
    .select(`
      *,
      court:courts(id, name, sport_place_id),
      customer:customers(id, first_name, last_name, rut_normalized)
    `)
    .eq('sport_place_id', sportPlaceId)
    .gte('start_at', dateFrom)
    .lt('start_at', dateTo)
    .order('start_at', { ascending: true })

  if (courtId) query = query.eq('court_id', courtId)

  const { data, error } = await query
  if (error) throw error
  return data
}

export async function getCourtEventById(supabase: SupabaseDB, id: string) {
  const { data, error } = await supabase
    .from('court_events')
    .select(`
      *,
      court:courts(id, name, price_per_hour),
      customer:customers(*),
      payments(*)
    `)
    .eq('id', id)
    .single()

  if (error) throw error
  return data
}

export async function createBooking(
  supabase: SupabaseDB,
  booking: {
    court_id: string
    start_at: string          // UTC ISO string
    end_at: string            // UTC ISO string (start_at + 60 min)
    customer_id: string
    price_snapshot: number
    booking_notes?: string
    booked_by: string         // auth.uid()
  }
) {
  const { data, error } = await supabase
    .from('court_events')
    .insert({
      ...booking,
      event_type: 'booking',
      booking_status: 'pending',
      blocks_availability: true,
    })
    .select()
    .single()

  if (error) throw error
  return data
}

export async function updateBookingStatus(
  supabase: SupabaseDB,
  id: string,
  status: BookingStatus
) {
  const { data, error } = await supabase
    .from('court_events')
    .update({ booking_status: status })
    .eq('id', id)
    .select()
    .single()

  if (error) throw error
  return data
}

export async function createBlock(
  supabase: SupabaseDB,
  block: {
    court_id: string
    start_at: string
    end_at: string
    block_reason?: string
    blocked_by: string
  }
) {
  const { data, error } = await supabase
    .from('court_events')
    .insert({
      ...block,
      event_type: 'block',
      blocks_availability: true,
    })
    .select()
    .single()

  if (error) throw error
  return data
}
```

```typescript
// src/lib/api/customers.ts
import type { SupabaseClient } from '@supabase/supabase-js'
import type { Database } from '@/types/database'
import { normalizeRut } from '@/lib/utils/rut'

type SupabaseDB = SupabaseClient<Database>

export async function findCustomerByRut(supabase: SupabaseDB, rut: string) {
  const normalized = normalizeRut(rut)
  const { data, error } = await supabase
    .from('customers')
    .select('*')
    .eq('rut_normalized', normalized)
    .eq('is_active', true)
    .maybeSingle()

  if (error) throw error
  return data  // null si no existe
}

export async function searchCustomers(supabase: SupabaseDB, query: string) {
  const { data, error } = await supabase
    .from('customers')
    .select('*')
    .eq('is_active', true)
    .or(`first_name.ilike.%${query}%,last_name.ilike.%${query}%,rut_normalized.ilike.%${query}%`)
    .limit(50)
    .order('last_name')

  if (error) throw error
  return data ?? []
}

export async function createCustomer(
  supabase: SupabaseDB,
  customer: {
    first_name: string
    last_name: string
    rut_normalized: string
    phone: string
    email?: string
  }
) {
  const { data, error } = await supabase
    .from('customers')
    .insert(customer)
    .select()
    .single()

  if (error) throw error
  return data
}

export async function getCustomerWithHistory(supabase: SupabaseDB, id: string) {
  const [{ data: customer, error: ce }, { data: bookings, error: be }] = await Promise.all([
    supabase.from('customers').select('*').eq('id', id).single(),
    supabase.from('court_events')
      .select('*, court:courts(name)')
      .eq('customer_id', id)
      .eq('event_type', 'booking')
      .order('start_at', { ascending: false })
      .limit(50),
  ])

  if (ce) throw ce
  if (be) throw be
  return { customer, bookings: bookings ?? [] }
}
```

```typescript
// src/lib/api/availability.ts
import type { SupabaseClient } from '@supabase/supabase-js'
import type { Database } from '@/types/database'

type SupabaseDB = SupabaseClient<Database>

export async function getAvailableSlots(
  supabase: SupabaseDB,
  courtId: string,
  date: string   // 'YYYY-MM-DD'
) {
  const { data, error } = await supabase
    .rpc('get_available_slots', {
      p_court_id: courtId,
      p_date: date,
    })

  if (error) throw error
  return data ?? []
}

export async function getAvailability(
  supabase: SupabaseDB,
  sportPlaceId: string,
  dateFrom: string,
  dateTo: string,
  courtId?: string
) {
  const { data, error } = await supabase
    .rpc('get_availability', {
      p_sport_place_id: sportPlaceId,
      p_date_from: dateFrom,
      p_date_to: dateTo,
      ...(courtId ? { p_court_id: courtId } : {}),
    })

  if (error) throw error
  return data ?? []
}
```

```typescript
// src/lib/api/payments.ts
import type { SupabaseClient } from '@supabase/supabase-js'
import type { Database, PaymentMethod, PaymentStatus } from '@/types/database'

type SupabaseDB = SupabaseClient<Database>

export async function getPaymentsByBooking(supabase: SupabaseDB, bookingId: string) {
  const { data, error } = await supabase
    .from('payments')
    .select('*')
    .eq('booking_id', bookingId)
    .order('created_at', { ascending: false })

  if (error) throw error
  return data ?? []
}

export async function createPayment(
  supabase: SupabaseDB,
  payment: {
    booking_id: string
    amount: number
    method: PaymentMethod
    status?: PaymentStatus
    reference?: string
    notes?: string
    recorded_by: string
  }
) {
  const { data, error } = await supabase
    .from('payments')
    .insert({ status: 'pending', ...payment })
    .select()
    .single()

  if (error) throw error
  return data
}
```

### Paso 3.5 — Utilidades RUT

```typescript
// src/lib/utils/rut.ts

/** Elimina puntos, guiones, espacios y convierte DV a mayúscula */
export function normalizeRut(rut: string): string {
  return rut.replace(/[.\-\s]/g, '').toUpperCase()
}

/** Formatea RUT para mostrar: "12.345.678-K" */
export function formatRut(rut: string): string {
  const normalized = normalizeRut(rut)
  if (!normalized || normalized.length < 2) return rut
  const dv = normalized.slice(-1)
  const body = normalized.slice(0, -1)
  const formatted = body.replace(/\B(?=(\d{3})+(?!\d))/g, '.')
  return `${formatted}-${dv}`
}

/** Valida formato básico del RUT normalizado */
export function isValidRutFormat(rut: string): boolean {
  return /^\d{7,8}[0-9K]$/.test(normalizeRut(rut))
}

/** Valida dígito verificador (módulo 11) */
export function validateRutDv(rut: string): boolean {
  const normalized = normalizeRut(rut)
  if (!isValidRutFormat(normalized)) return false

  const digits = normalized.slice(0, -1)
  const dv = normalized.slice(-1)

  let total = 0
  let mult = 2
  for (let i = digits.length - 1; i >= 0; i--) {
    total += parseInt(digits[i]) * mult
    mult = mult === 7 ? 2 : mult + 1
  }

  const remainder = 11 - (total % 11)
  const calculatedDv = remainder === 11 ? '0' : remainder === 10 ? 'K' : String(remainder)
  return dv === calculatedDv
}
```

### Paso 3.6 — Utilidades de fechas

```typescript
// src/lib/utils/dates.ts
import { format, parseISO, addMinutes } from 'date-fns'
import { toZonedTime, fromZonedTime } from 'date-fns-tz'
import { es } from 'date-fns/locale'

/** Convierte timestamp UTC a zona horaria del recinto y formatea */
export function formatInRecintoTz(utcTimestamp: string, timezone: string, fmt = 'HH:mm'): string {
  const zoned = toZonedTime(parseISO(utcTimestamp), timezone)
  return format(zoned, fmt, { locale: es })
}

/** Fecha local del recinto en formato legible */
export function formatDateInRecintoTz(utcTimestamp: string, timezone: string): string {
  return formatInRecintoTz(utcTimestamp, timezone, "EEEE d 'de' MMMM yyyy")
}

/** Convierte fecha local del recinto a UTC ISO string para guardar en DB */
export function toUtcFromRecintoTz(localDate: Date, timezone: string): string {
  return fromZonedTime(localDate, timezone).toISOString()
}

/** Genera el end_at (start + 60 min) como string ISO UTC */
export function getBookingEndAt(startAtUtc: string): string {
  return addMinutes(parseISO(startAtUtc), 60).toISOString()
}

/** Obtiene la fecha YYYY-MM-DD en la zona horaria del recinto */
export function getTodayInRecintoTz(timezone: string): string {
  return format(toZonedTime(new Date(), timezone), 'yyyy-MM-dd')
}
```

### Paso 3.7 — Utilidad de errores

```typescript
// src/lib/utils/errors.ts

const ERROR_MESSAGES: Record<string, string> = {
  'P0001': 'El recinto está cerrado ese día',
  'P0002': 'La reserva está fuera del horario del recinto',
  'P0003': 'Los pagos solo pueden asociarse a reservas',
  'P0004': 'Cancha no encontrada',
  '23P01': 'Ya existe una reserva o bloqueo en ese horario',
  '23505': 'Ya existe un cliente con ese RUT',
  '23514': 'Datos inválidos en la reserva',
  'PGRST116': 'Registro no encontrado',
}

export function translateSupabaseError(message: string): string {
  for (const [code, translation] of Object.entries(ERROR_MESSAGES)) {
    if (message.includes(code)) return translation
  }
  // Fallback legible
  if (message.includes('excl_court_no_overlap')) {
    return 'Ya existe una reserva o bloqueo en ese horario'
  }
  return 'Error inesperado. Intenta nuevamente.'
}
```

### Paso 3.8 — Componente RoleGuard

```typescript
// src/components/auth/RoleGuard.tsx
'use client'
import type { AppRole } from '@/types/database'

interface Props {
  allowedRoles: AppRole[]
  userRole: AppRole | null
  isSystemAdmin?: boolean
  children: React.ReactNode
  fallback?: React.ReactNode
}

export default function RoleGuard({
  allowedRoles,
  userRole,
  isSystemAdmin = false,
  children,
  fallback = null
}: Props) {
  if (isSystemAdmin) return <>{children}</>
  if (userRole && allowedRoles.includes(userRole)) return <>{children}</>
  return <>{fallback}</>
}
```

---

## Sesión 4 — Auth UI y Dashboard home

**Objetivo**: Login funcional con redirección por rol. Dashboard muestra datos reales del día.
**Criterio de completado**: Login funciona, dashboard muestra bookings y estadísticas del día.

### Paso 4.1 — Página de Login

```typescript
// src/app/(auth)/login/page.tsx
import LoginForm from '@/components/auth/LoginForm'

export default function LoginPage() {
  return (
    <div className="min-h-screen flex items-center justify-center bg-muted/50">
      <div className="w-full max-w-md">
        <div className="text-center mb-8">
          <h1 className="text-2xl font-bold">Sistema de Canchas</h1>
          <p className="text-muted-foreground mt-2">Inicia sesión para continuar</p>
        </div>
        <LoginForm />
      </div>
    </div>
  )
}
```

```typescript
// src/components/auth/LoginForm.tsx
'use client'
import { useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { z } from 'zod'
import { useRouter } from 'next/navigation'
import { useState } from 'react'
import { toast } from 'sonner'
import { createClient } from '@/lib/supabase/client'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Form, FormControl, FormField, FormItem, FormLabel, FormMessage } from '@/components/ui/form'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'

const schema = z.object({
  email: z.string().email('Email inválido'),
  password: z.string().min(6, 'Mínimo 6 caracteres'),
})

type FormData = z.infer<typeof schema>

export default function LoginForm() {
  const router = useRouter()
  const [isLoading, setIsLoading] = useState(false)
  const supabase = createClient()

  const form = useForm<FormData>({
    resolver: zodResolver(schema),
    defaultValues: { email: '', password: '' },
  })

  const onSubmit = async (data: FormData) => {
    setIsLoading(true)
    const { error } = await supabase.auth.signInWithPassword(data)

    if (error) {
      toast.error('Credenciales incorrectas')
      setIsLoading(false)
      return
    }

    router.push('/dashboard')
    router.refresh()
  }

  return (
    <Card>
      <CardHeader>
        <CardTitle>Iniciar sesión</CardTitle>
      </CardHeader>
      <CardContent>
        <Form {...form}>
          <form onSubmit={form.handleSubmit(onSubmit)} className="space-y-4">
            <FormField
              control={form.control}
              name="email"
              render={({ field }) => (
                <FormItem>
                  <FormLabel>Email</FormLabel>
                  <FormControl>
                    <Input type="email" placeholder="admin@recinto.cl" {...field} />
                  </FormControl>
                  <FormMessage />
                </FormItem>
              )}
            />
            <FormField
              control={form.control}
              name="password"
              render={({ field }) => (
                <FormItem>
                  <FormLabel>Contraseña</FormLabel>
                  <FormControl>
                    <Input type="password" {...field} />
                  </FormControl>
                  <FormMessage />
                </FormItem>
              )}
            />
            <Button type="submit" className="w-full" disabled={isLoading}>
              {isLoading ? 'Iniciando sesión...' : 'Iniciar sesión'}
            </Button>
          </form>
        </Form>
      </CardContent>
    </Card>
  )
}
```

### Paso 4.2 — Action de logout

```typescript
// src/app/(dashboard)/layout.tsx — agregar al Navbar
// En Navbar.tsx:

'use client'
import { createClient } from '@/lib/supabase/client'
import { useRouter } from 'next/navigation'
import { Button } from '@/components/ui/button'

export function LogoutButton() {
  const router = useRouter()
  const supabase = createClient()

  const handleLogout = async () => {
    await supabase.auth.signOut()
    router.push('/login')
  }

  return <Button variant="ghost" onClick={handleLogout}>Cerrar sesión</Button>
}
```

### Paso 4.3 — Dashboard home (Server Component)

```typescript
// src/app/(dashboard)/dashboard/page.tsx
import { createClient } from '@/lib/supabase/server'
import { getTodayInRecintoTz, formatInRecintoTz } from '@/lib/utils/dates'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { BookingStatusBadge } from '@/components/reservas/BookingStatusBadge'

export default async function DashboardPage() {
  const supabase = await createClient()
  const { data: { user } } = await supabase.auth.getUser()

  const isSystemAdmin = user?.app_metadata?.role === 'system_admin'

  // Obtener recinto activo
  const { data: membership } = await supabase
    .from('memberships')
    .select('sport_place_id, sport_places(name, timezone)')
    .eq('user_id', user!.id)
    .eq('is_active', true)
    .limit(1)
    .maybeSingle()

  // system_admin puede ver todos los recintos; usar el primero si no tiene membership
  const sportPlaceId = membership?.sport_place_id
  const timezone = (membership?.sport_places as any)?.timezone ?? 'America/Santiago'
  const today = getTodayInRecintoTz(timezone)
  const tomorrow = new Date(today)
  tomorrow.setDate(tomorrow.getDate() + 1)

  if (!sportPlaceId && !isSystemAdmin) {
    return (
      <div className="text-center py-20 text-muted-foreground">
        No tienes un recinto asignado. Contacta al administrador.
      </div>
    )
  }

  // Bookings del día (si hay sportPlaceId)
  const bookingsToday = sportPlaceId ? await supabase
    .from('court_events')
    .select('*, court:courts(name), customer:customers(first_name, last_name)')
    .eq('sport_place_id', sportPlaceId)
    .eq('event_type', 'booking')
    .gte('start_at', `${today}T00:00:00Z`)
    .lt('start_at', `${tomorrow.toISOString().slice(0, 10)}T00:00:00Z`)
    .order('start_at') : { data: [] }

  const bookings = bookingsToday.data ?? []
  const confirmed = bookings.filter(b => b.booking_status === 'confirmed').length
  const pending = bookings.filter(b => b.booking_status === 'pending').length
  const cancelled = bookings.filter(b => ['cancelled', 'no_show'].includes(b.booking_status!)).length

  return (
    <div className="space-y-6">
      <h1 className="text-2xl font-bold">Dashboard — {today}</h1>

      {/* Stats cards */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
        <Card>
          <CardHeader className="pb-2"><CardTitle className="text-sm font-medium text-muted-foreground">Total del día</CardTitle></CardHeader>
          <CardContent><p className="text-3xl font-bold">{bookings.length}</p></CardContent>
        </Card>
        <Card>
          <CardHeader className="pb-2"><CardTitle className="text-sm font-medium text-green-600">Confirmadas</CardTitle></CardHeader>
          <CardContent><p className="text-3xl font-bold text-green-600">{confirmed}</p></CardContent>
        </Card>
        <Card>
          <CardHeader className="pb-2"><CardTitle className="text-sm font-medium text-yellow-600">Pendientes</CardTitle></CardHeader>
          <CardContent><p className="text-3xl font-bold text-yellow-600">{pending}</p></CardContent>
        </Card>
        <Card>
          <CardHeader className="pb-2"><CardTitle className="text-sm font-medium text-muted-foreground">Canceladas</CardTitle></CardHeader>
          <CardContent><p className="text-3xl font-bold">{cancelled}</p></CardContent>
        </Card>
      </div>

      {/* Lista de bookings del día */}
      <Card>
        <CardHeader><CardTitle>Reservas del día</CardTitle></CardHeader>
        <CardContent>
          {bookings.length === 0 ? (
            <p className="text-muted-foreground text-sm">No hay reservas para hoy.</p>
          ) : (
            <div className="space-y-2">
              {bookings.map((b) => (
                <div key={b.id} className="flex items-center justify-between py-2 border-b last:border-0">
                  <div>
                    <p className="font-medium">{formatInRecintoTz(b.start_at, timezone)} — {(b.court as any)?.name}</p>
                    <p className="text-sm text-muted-foreground">
                      {(b.customer as any)?.first_name} {(b.customer as any)?.last_name}
                    </p>
                  </div>
                  <BookingStatusBadge status={b.booking_status!} />
                </div>
              ))}
            </div>
          )}
        </CardContent>
      </Card>
    </div>
  )
}
```

---

## Sesión 5 — Agenda / Calendario

**Objetivo**: Vista semanal y diaria de canchas. Click en slot libre → inicia flujo de crear reserva.
**Criterio de completado**: El calendario muestra todos los eventos del recinto con el color correcto por estado.

### Paso 5.1 — Configuración de colores por estado

```typescript
// src/lib/utils/event-colors.ts
import type { BookingStatus, EventType } from '@/types/database'

export function getEventColor(
  eventType: EventType,
  bookingStatus: BookingStatus | null
): { backgroundColor: string; borderColor: string; textColor: string } {
  if (eventType === 'block') {
    return { backgroundColor: '#ef4444', borderColor: '#dc2626', textColor: '#fff' }
  }

  switch (bookingStatus) {
    case 'confirmed':
      return { backgroundColor: '#22c55e', borderColor: '#16a34a', textColor: '#fff' }
    case 'pending':
      return { backgroundColor: '#eab308', borderColor: '#ca8a04', textColor: '#000' }
    case 'cancelled':
    case 'no_show':
      return { backgroundColor: '#94a3b8', borderColor: '#64748b', textColor: '#fff' }
    default:
      return { backgroundColor: '#6366f1', borderColor: '#4f46e5', textColor: '#fff' }
  }
}
```

### Paso 5.2 — Página de Agenda

```typescript
// src/app/(dashboard)/agenda/page.tsx
import { createClient } from '@/lib/supabase/server'
import AgendaCalendar from '@/components/agenda/AgendaCalendar'

export default async function AgendaPage() {
  const supabase = await createClient()
  const { data: { user } } = await supabase.auth.getUser()

  const { data: membership } = await supabase
    .from('memberships')
    .select('sport_place_id, sport_places(name, timezone)')
    .eq('user_id', user!.id)
    .eq('is_active', true)
    .limit(1)
    .maybeSingle()

  const sportPlaceId = membership?.sport_place_id
  const timezone = (membership?.sport_places as any)?.timezone ?? 'America/Santiago'

  const { data: courts } = await supabase
    .from('courts')
    .select('id, name')
    .eq('sport_place_id', sportPlaceId ?? '')
    .eq('is_active', true)
    .order('name')

  return (
    <div className="space-y-4">
      <h1 className="text-2xl font-bold">Agenda</h1>
      <AgendaCalendar
        sportPlaceId={sportPlaceId ?? ''}
        timezone={timezone}
        courts={courts ?? []}
      />
    </div>
  )
}
```

### Paso 5.3 — Componente AgendaCalendar

```typescript
// src/components/agenda/AgendaCalendar.tsx
'use client'
import FullCalendar from '@fullcalendar/react'
import timeGridPlugin from '@fullcalendar/timegrid'
import dayGridPlugin from '@fullcalendar/daygrid'
import interactionPlugin from '@fullcalendar/interaction'
import { useQuery } from '@tanstack/react-query'
import { createClient } from '@/lib/supabase/client'
import { getCourtEventsByRange } from '@/lib/api/court-events'
import { getEventColor } from '@/lib/utils/event-colors'
import { queryKeys } from '@/lib/query-keys'
import { useState } from 'react'
import { format, startOfWeek, endOfWeek } from 'date-fns'
import BookingDetailSheet from '@/components/reservas/BookingDetailSheet'

interface Props {
  sportPlaceId: string
  timezone: string
  courts: { id: string; name: string }[]
}

export default function AgendaCalendar({ sportPlaceId, timezone, courts }: Props) {
  const supabase = createClient()
  const [dateRange, setDateRange] = useState({
    from: format(startOfWeek(new Date(), { weekStartsOn: 1 }), 'yyyy-MM-dd'),
    to: format(endOfWeek(new Date(), { weekStartsOn: 1 }), 'yyyy-MM-dd'),
  })
  const [selectedEventId, setSelectedEventId] = useState<string | null>(null)

  const { data: events = [] } = useQuery({
    queryKey: queryKeys.courtEvents.byRange(sportPlaceId, dateRange.from, dateRange.to),
    queryFn: () => getCourtEventsByRange(supabase, sportPlaceId, dateRange.from, dateRange.to),
    enabled: !!sportPlaceId,
  })

  // Convertir eventos de DB al formato de FullCalendar
  const calendarEvents = events.map((e) => {
    const colors = getEventColor(e.event_type, e.booking_status)
    const courtName = (e as any).court?.name ?? ''
    const customerName = e.event_type === 'booking'
      ? `${(e as any).customer?.first_name ?? ''} ${(e as any).customer?.last_name ?? ''}`.trim()
      : ''

    return {
      id: e.id,
      title: e.event_type === 'booking'
        ? `${courtName} — ${customerName}`
        : `BLOQUEO: ${e.block_reason ?? courtName}`,
      start: e.start_at,
      end: e.end_at,
      ...colors,
      extendedProps: {
        eventType: e.event_type,
        bookingStatus: e.booking_status,
        courtId: e.court_id,
        courtName,
        customerName,
        isBlocking: e.blocks_availability,
      },
    }
  })

  return (
    <>
      <div className="bg-card rounded-lg border p-4">
        <FullCalendar
          plugins={[timeGridPlugin, dayGridPlugin, interactionPlugin]}
          initialView="timeGridWeek"
          locale="es"
          firstDay={1}        // Semana empieza en Lunes
          slotMinTime="07:00:00"
          slotMaxTime="23:00:00"
          slotDuration="00:30:00"
          timeZone={timezone}
          events={calendarEvents}
          headerToolbar={{
            left: 'prev,next today',
            center: 'title',
            right: 'timeGridDay,timeGridWeek',
          }}
          eventClick={(info) => setSelectedEventId(info.event.id)}
          datesSet={(dateInfo) => {
            setDateRange({
              from: format(dateInfo.start, 'yyyy-MM-dd'),
              to: format(dateInfo.end, 'yyyy-MM-dd'),
            })
          }}
          height="auto"
          eventDisplay="block"
        />
      </div>

      {selectedEventId && (
        <BookingDetailSheet
          eventId={selectedEventId}
          open={!!selectedEventId}
          onOpenChange={(open) => !open && setSelectedEventId(null)}
        />
      )}
    </>
  )
}
```

---

## Sesión 6 — Reservas y Bloqueos

**Objetivo**: CRUD completo de reservas y bloqueos. Búsqueda de cliente por RUT con creación inline.
**Criterio de completado**: Crear reserva completa (buscar cliente, seleccionar slot, guardar) y ver su detalle.

### Paso 6.1 — Esquemas de validación (Zod)

```typescript
// src/lib/validations/booking.ts
import { z } from 'zod'
import { normalizeRut, isValidRutFormat, validateRutDv } from '@/lib/utils/rut'

export const bookingSchema = z.object({
  court_id: z.string().uuid('Selecciona una cancha'),
  date: z.string().min(1, 'Selecciona una fecha'),
  start_at: z.string().min(1, 'Selecciona un horario'),
  customer_rut: z.string()
    .transform(normalizeRut)
    .refine(isValidRutFormat, 'Formato de RUT inválido')
    .refine(validateRutDv, 'Dígito verificador incorrecto'),
  booking_notes: z.string().optional(),
})

export const newCustomerSchema = z.object({
  first_name: z.string().min(1, 'Nombre requerido'),
  last_name: z.string().min(1, 'Apellido requerido'),
  rut_normalized: z.string()
    .transform(normalizeRut)
    .refine(isValidRutFormat, 'RUT inválido')
    .refine(validateRutDv, 'DV incorrecto'),
  phone: z.string().min(8, 'Teléfono inválido'),
  email: z.string().email('Email inválido').optional().or(z.literal('')),
})

export type BookingFormData = z.infer<typeof bookingSchema>
export type NewCustomerFormData = z.infer<typeof newCustomerSchema>
```

```typescript
// src/lib/validations/payment.ts
import { z } from 'zod'

export const paymentSchema = z.object({
  amount: z.number().positive('El monto debe ser mayor a 0'),
  method: z.enum(['cash', 'transfer', 'card', 'other']),
  status: z.enum(['pending', 'completed', 'refunded', 'failed']).default('completed'),
  reference: z.string().optional(),
  notes: z.string().optional(),
})

export type PaymentFormData = z.infer<typeof paymentSchema>
```

### Paso 6.2 — Componente CustomerSearch

```typescript
// src/components/clientes/CustomerSearch.tsx
'use client'
import { useState } from 'react'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { createClient } from '@/lib/supabase/client'
import { findCustomerByRut, createCustomer } from '@/lib/api/customers'
import { normalizeRut, formatRut } from '@/lib/utils/rut'
import { queryKeys } from '@/lib/query-keys'
import type { Customer } from '@/types/database'
import { Input } from '@/components/ui/input'
import { Button } from '@/components/ui/button'
import { toast } from 'sonner'
// Incluir formulario inline NewCustomerForm (ver paso 6.3)

interface Props {
  onCustomerSelected: (customer: Customer) => void
}

export default function CustomerSearch({ onCustomerSelected }: Props) {
  const [rutInput, setRutInput] = useState('')
  const [showCreateForm, setShowCreateForm] = useState(false)
  const supabase = createClient()

  const normalizedRut = normalizeRut(rutInput)

  const { data: foundCustomer, isLoading, refetch } = useQuery({
    queryKey: queryKeys.customers.byRut(normalizedRut),
    queryFn: () => findCustomerByRut(supabase, normalizedRut),
    enabled: false,  // solo buscar cuando el usuario presiona buscar
  })

  const handleSearch = async () => {
    if (normalizedRut.length < 8) {
      toast.error('Ingresa un RUT válido')
      return
    }
    const result = await refetch()
    if (result.data) {
      onCustomerSelected(result.data)
    } else {
      setShowCreateForm(true)
    }
  }

  return (
    <div className="space-y-3">
      <div className="flex gap-2">
        <Input
          placeholder="RUT del cliente (ej: 12345678-K)"
          value={rutInput}
          onChange={(e) => setRutInput(e.target.value)}
          onKeyDown={(e) => e.key === 'Enter' && handleSearch()}
        />
        <Button type="button" onClick={handleSearch} disabled={isLoading}>
          {isLoading ? 'Buscando...' : 'Buscar'}
        </Button>
      </div>

      {foundCustomer && (
        <div className="p-3 bg-green-50 border border-green-200 rounded-md">
          <p className="font-medium">{foundCustomer.first_name} {foundCustomer.last_name}</p>
          <p className="text-sm text-muted-foreground">
            {formatRut(foundCustomer.rut_normalized)} · {foundCustomer.phone}
          </p>
          <Button size="sm" className="mt-2" onClick={() => onCustomerSelected(foundCustomer)}>
            Seleccionar
          </Button>
        </div>
      )}

      {showCreateForm && (
        <div className="p-3 bg-yellow-50 border border-yellow-200 rounded-md">
          <p className="text-sm font-medium mb-3">
            No se encontró cliente con RUT {formatRut(normalizedRut)}. Crear nuevo:
          </p>
          {/* NewCustomerInlineForm aquí */}
        </div>
      )}
    </div>
  )
}
```

### Paso 6.3 — BookingForm completo

```typescript
// src/components/reservas/BookingForm.tsx
// El formulario sigue este flujo:
// 1. Seleccionar cancha (Select)
// 2. Seleccionar fecha (DatePicker)
// 3. Cargar slots disponibles via get_available_slots RPC
// 4. Seleccionar slot (Select con :00/:30)
// 5. Buscar/crear cliente (CustomerSearch)
// 6. Mostrar precio (pre-llenado desde court.price_per_hour)
// 7. Notas opcionales
// 8. Confirmar → createBooking()
//
// IMPORTANTE: el componente usa useForm + zodResolver(bookingSchema)
// y useMutation para llamar a createBooking()
// Ver esqueleto en sesión 3 (paso 3.4) — seguir mismo patrón
```

### Paso 6.4 — BookingStatusBadge

```typescript
// src/components/reservas/BookingStatusBadge.tsx
import { Badge } from '@/components/ui/badge'
import type { BookingStatus } from '@/types/database'

const STATUS_CONFIG: Record<BookingStatus, { label: string; variant: 'default' | 'secondary' | 'destructive' | 'outline' }> = {
  pending:   { label: 'Pendiente',  variant: 'outline' },
  confirmed: { label: 'Confirmada', variant: 'default' },
  cancelled: { label: 'Cancelada',  variant: 'destructive' },
  no_show:   { label: 'No se presentó', variant: 'secondary' },
}

export function BookingStatusBadge({ status }: { status: BookingStatus }) {
  const config = STATUS_CONFIG[status]
  return <Badge variant={config.variant}>{config.label}</Badge>
}
```

### Paso 6.5 — BookingDetail (Sheet lateral)

```typescript
// src/components/reservas/BookingDetailSheet.tsx
// Sheet (panel lateral) que muestra:
// - Datos de la cancha y horario
// - Nombre del cliente (con link a perfil)
// - Estado actual con badge
// - Botones de acción según estado:
//   pending   → [Confirmar] [Cancelar]
//   confirmed → [No se presentó] [Cancelar]
//   cancelled/no_show → solo vista
// - Lista de pagos registrados
// - Botón "Registrar pago" (abre PaymentForm)
//
// Usar Sheet de shadcn/ui con:
// <Sheet open={open} onOpenChange={onOpenChange}>
//   <SheetContent>...</SheetContent>
// </Sheet>
```

### Paso 6.6 — BlockForm

```typescript
// src/components/bloqueos/BlockForm.tsx
// Formulario para crear bloqueo:
// - Seleccionar cancha(s) (puede ser múltiple)
// - DateRangePicker para rango de fechas
// - TimeRangePicker para rango de horas
// - Motivo del bloqueo (textarea)
//
// Validar con Zod:
// const blockSchema = z.object({
//   court_ids: z.array(z.string().uuid()).min(1, 'Selecciona al menos una cancha'),
//   start_at: z.string().min(1),
//   end_at: z.string().min(1),
//   block_reason: z.string().optional(),
// }).refine(data => new Date(data.end_at) > new Date(data.start_at), {
//   message: 'La hora de fin debe ser posterior al inicio',
//   path: ['end_at'],
// })
//
// Para múltiples canchas: crear un court_event por cada court_id
// (múltiples inserts, no hay bulk insert en Supabase)
```

---

## Sesión 7 — Clientes y Pagos

**Objetivo**: Lista de clientes con búsqueda, perfil completo con historial y notas, registro de pagos.
**Criterio de completado**: Ver perfil de un cliente con su historial de reservas y notas (según rol).

### Paso 7.1 — Lista de clientes

```typescript
// src/app/(dashboard)/clientes/page.tsx
// Server Component que carga la lista inicial
// Incluir SearchInput (client component) para filtrar en tiempo real
// La búsqueda llama a searchCustomers() con debounce de 300ms
// Mostrar tabla con columnas: Nombre, RUT, Teléfono, Email, Activo, Acciones
```

### Paso 7.2 — Perfil de cliente

```typescript
// src/app/(dashboard)/clientes/[id]/page.tsx
// Tabs:
// - Tab 1: "Datos" — editar nombre, teléfono, email (solo admin)
// - Tab 2: "Reservas" — historial de court_events del cliente
// - Tab 3: "Notas" — customer_notes (solo system_admin y sport_place_admin)
//
// La tab de Notas muestra:
// - Lista de notas con autor y fecha
// - Formulario inline para agregar nota
// - Botón eliminar nota (solo el autor o system_admin)
```

### Paso 7.3 — PaymentForm

```typescript
// src/components/pagos/PaymentForm.tsx
// Formulario registrar pago con:
// - Monto (number input, formato CLP)
// - Método: cash | transfer | card | other (Select)
// - Estado: pending | completed (Select, default: completed)
// - Referencia (input texto opcional — número voucher, transferencia)
// - Notas opcionales
//
// Al guardar: createPayment() + invalidar queryKeys.payments.byBooking(bookingId)
// Mostrar total pagado vs precio_snapshot del booking
```

---

## Sesión 8 — Recintos, Canchas y Usuarios

**Objetivo**: CRUD de recintos y canchas (system_admin). Gestión de membresías (sp_admin limitado).
**Criterio de completado**: system_admin puede crear recinto, configurar horarios, agregar canchas y asignar usuarios.

### Paso 8.1 — Lista de recintos (system_admin)

```typescript
// src/app/(dashboard)/recintos/page.tsx
// Solo accesible por system_admin (verificar en Server Component)
// Tabla con: Nombre, Ciudad, Timezone, Estado, Acciones
// Botón "Nuevo recinto" → /recintos/nuevo
```

### Paso 8.2 — SportPlaceForm

```typescript
// src/components/recintos/SportPlaceForm.tsx
// Campos:
// - name (required)
// - address (optional)
// - city (optional)
// - timezone (Select con opciones: America/Santiago, America/Bogota, America/Lima, etc.)
// - phone (optional)
// - email (optional)
// - is_active (Switch)
//
// Validación Zod:
// const sportPlaceSchema = z.object({
//   name: z.string().min(1, 'Nombre requerido'),
//   timezone: z.string().min(1, 'Timezone requerido'),
//   address: z.string().optional(),
//   city: z.string().optional(),
//   phone: z.string().optional(),
//   email: z.string().email().optional().or(z.literal('')),
//   is_active: z.boolean().default(true),
// })
```

### Paso 8.3 — HoursEditor

```typescript
// src/components/recintos/HoursEditor.tsx
// Editar horario por día de semana
// Tabla con 7 filas (Lunes a Domingo)
// Cada fila tiene:
// - Checkbox "Abierto"
// - TimeInput "Apertura" (solo si is_open = true)
// - TimeInput "Cierre" (solo si is_open = true)
//
// Guardar todos los días en una sola operación:
// upsert({ sport_place_id, day_of_week, is_open, open_time, close_time })
// onConflict: 'sport_place_id, day_of_week'
```

### Paso 8.4 — CourtForm con deportes

```typescript
// src/components/recintos/CourtForm.tsx
// Campos:
// - name (required)
// - description (optional, textarea)
// - price_per_hour (number, required, mínimo 0)
// - is_active (Switch)
// - sports: multiselect de la tabla sports (usar Command + Popover de shadcn)
//
// Al guardar:
// 1. Insert/update en courts
// 2. Delete + insert en court_sports para los deportes seleccionados
```

### Paso 8.5 — Gestión de usuarios

```typescript
// src/app/(dashboard)/usuarios/page.tsx
// Para system_admin: lista completa de membresías de todos los recintos
// Para sport_place_admin: solo membresías de su recinto (workers e integration)
//
// Acciones:
// - Activar/desactivar membership (is_active toggle)
// - system_admin: cambiar rol en app_metadata via Route Handler
//
// Crear usuario (solo system_admin):
// Route Handler POST /api/admin/create-user que usa service_role_key
// para llamar a supabase.auth.admin.createUser()
```

### Paso 8.6 — Route Handler para Admin API

```typescript
// src/app/api/admin/create-user/route.ts
import { createRouteHandlerClient } from '@supabase/auth-helpers-nextjs'
import { createClient as createAdminClient } from '@supabase/supabase-js'
import { cookies } from 'next/headers'
import { NextResponse } from 'next/server'

// Este endpoint solo funciona si el usuario autenticado es system_admin
export async function POST(request: Request) {
  const cookieStore = cookies()
  const supabase = createRouteHandlerClient({ cookies: () => cookieStore })

  const { data: { user } } = await supabase.auth.getUser()

  if (user?.app_metadata?.role !== 'system_admin') {
    return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
  }

  const adminClient = createAdminClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.SUPABASE_SERVICE_ROLE_KEY!,
    { auth: { autoRefreshToken: false, persistSession: false } }
  )

  const body = await request.json()
  const { email, password, full_name, role, sport_place_id } = body

  // Crear usuario
  const { data: newUser, error } = await adminClient.auth.admin.createUser({
    email,
    password,
    email_confirm: true,
    user_metadata: { full_name },
    ...(role === 'system_admin' ? { app_metadata: { role: 'system_admin' } } : {}),
  })

  if (error) return NextResponse.json({ error: error.message }, { status: 400 })

  // Si no es system_admin, crear membership
  if (role !== 'system_admin' && sport_place_id && newUser.user) {
    await adminClient.from('memberships').insert({
      user_id: newUser.user.id,
      sport_place_id,
      role,
    })
  }

  return NextResponse.json({ user: newUser.user })
}
```

---

## Sesión 9 — Configuración, polish y pruebas

**Objetivo**: App completa, manejada de errores coherente, responsive en mobile, lista para testing.
**Criterio de completado**: Flujo completo login → crear reserva → registrar pago funciona sin errores.

### Paso 9.1 — Página de configuración

```typescript
// src/app/(dashboard)/configuracion/page.tsx
// - Formulario editar perfil (full_name, avatar_url)
// - Formulario cambiar contraseña via supabase.auth.updateUser()
```

### Paso 9.2 — ErrorBoundary global

```typescript
// src/components/shared/ErrorBoundary.tsx
// React ErrorBoundary para capturar errores de renderizado
// Mostrar pantalla de error con botón "Recargar"
```

### Paso 9.3 — LoadingSpinner y Skeletons

```typescript
// Agregar <Skeleton /> en todos los componentes mientras cargan datos
// Usar Suspense en Server Components donde corresponda
```

### Paso 9.4 — Mobile responsive

```typescript
// Sidebar colapsable en mobile (Sheet lateral)
// MobileNav.tsx — hamburger menu
// Verificar que todas las tablas son scrollables horizontalmente en mobile
// FullCalendar en mobile usa vista timeGridDay (solo un día)
```

### Paso 9.5 — Checklist final de pruebas

```
Auth:
[ ] Login con email/password correcto → dashboard
[ ] Login con credenciales incorrectas → mensaje de error
[ ] Acceso a /dashboard sin login → redirige a /login
[ ] Logout → redirige a /login y no puede volver con botón Atrás

Roles:
[ ] sport_place_worker NO ve el menú "Recintos"
[ ] sport_place_worker NO ve la tab "Notas" en perfil de cliente
[ ] sport_place_integration NO ve el menú "Bloqueos", "Clientes", "Pagos"

Reservas:
[ ] Crear reserva → aparece en calendario con estado "pending" (amarillo)
[ ] Confirmar reserva → cambia a verde
[ ] Cancelar reserva → cambia a gris y libera el slot
[ ] Intentar reservar slot ocupado → error "Ya existe reserva en ese horario"
[ ] Reserva fuera del horario del recinto → error "Fuera del horario"

Clientes:
[ ] Buscar por RUT existente → muestra datos del cliente
[ ] Buscar por RUT inexistente → muestra formulario de creación
[ ] RUT con DV incorrecto → error de validación en frontend

Pagos:
[ ] Registrar pago → aparece en detalle de la reserva
[ ] Total de pagos visible vs precio_snapshot
```

---

## 12. Convenciones globales

### Nomenclatura

| Elemento | Convención | Ejemplo |
|----------|-----------|---------|
| Componentes | PascalCase | `BookingForm.tsx` |
| Funciones/hooks | camelCase | `useCourtEvents.ts` |
| Archivos de utilidad | kebab-case | `court-events.ts` |
| Constantes | UPPER_SNAKE | `BOOKING_STATUS_LABELS` |
| Tipos TypeScript | PascalCase | `BookingFormData` |

### Patrón de manejo de errores

```typescript
// SIEMPRE lanzar el error, nunca retornar null en la API layer
if (error) throw error
return data

// En componentes: capturar en onError de useMutation
onError: (error: Error) => {
  toast.error(translateSupabaseError(error.message))
}
```

### Patrón de datos UTC

```typescript
// Guardar en DB: siempre UTC
const utcDate = fromZonedTime(localDate, timezone).toISOString()

// Mostrar al usuario: siempre en timezone del recinto
const display = formatInRecintoTz(utcTimestamp, timezone)
```

### Patrón de formularios

```typescript
const form = useForm<FormData>({
  resolver: zodResolver(schema),
  defaultValues: { /* siempre definir valores iniciales */ },
})

const mutation = useMutation({
  mutationFn: (data: FormData) => apiCall(data),
  onSuccess: () => {
    toast.success('Guardado correctamente')
    queryClient.invalidateQueries({ queryKey: [...] })
  },
  onError: (error: Error) => {
    toast.error(translateSupabaseError(error.message))
  },
})
```

### Protección de páginas por rol

```typescript
// En Server Component (page.tsx):
const { data: { user } } = await supabase.auth.getUser()
if (user?.app_metadata?.role !== 'system_admin') redirect('/')

// En Client Component (ocultar UI):
<RoleGuard allowedRoles={['system_admin', 'sport_place_admin']} userRole={authUser.role}>
  <SensitiveComponent />
</RoleGuard>
```

---

## 13. Variables de entorno

```env
# .env.local (NO commitear)
NEXT_PUBLIC_SUPABASE_URL=https://bllagjrfhctdvcwyeott.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=<desde Dashboard → Settings → API → anon public>
SUPABASE_SERVICE_ROLE_KEY=<desde Dashboard → Settings → API → service_role>
```

> **Obtener keys**: Supabase Dashboard → proyecto `sports-court` → Settings → API

---

## Resumen de sesiones

| Sesión | Contenido | Criterio de completado |
|--------|-----------|----------------------|
| **1** | Scaffolding, Next.js, shadcn/ui, dependencias | `npm run dev` sin errores |
| **2** | Supabase clients, tipos TS, middleware auth | Middleware redirige sin login, tipos compilan |
| **3** | Layout, sidebar, API layer, utilidades | Sidebar con items según rol |
| **4** | Login UI, Dashboard home | Login funciona, dashboard muestra datos reales |
| **5** | Agenda / Calendario FullCalendar | Vista semanal con eventos coloreados |
| **6** | Reservas (CRUD), Bloqueos | Crear/confirmar/cancelar reserva completo |
| **7** | Clientes, Pagos | Perfil cliente + historial + registrar pago |
| **8** | Recintos, Canchas, Usuarios | CRUD recintos + invitar usuarios |
| **9** | Configuración, errores, mobile, pruebas | App completa y funcional |

---

*Plan generado para el proyecto sports-court-management.*
*Proyecto Supabase: `bllagjrfhctdvcwyeott` (sports-court, us-east-1, ACTIVE_HEALTHY)*
*Backend completamente implementado con migraciones 001-007 aplicadas.*
