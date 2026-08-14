# Contexto del Proyecto — Sistema de Administración de Canchas Deportivas

## Estado actual

**PENDIENTE**: Ejecutar migraciones SQL en el proyecto Supabase `sport-court` usando el MCP de Supabase (recién configurado).

El MCP de Supabase fue configurado en esta sesión con un Personal Access Token. Al leer esto, el MCP ya debería estar disponible como herramienta.

---

## Lo que se hizo en la sesión anterior

Se diseñó la arquitectura completa y se generaron todos los archivos del proyecto en:
`/home/pablete/Documentos/Proyectos_ia/Claude/sports-court-management/`

### Archivos generados

```
sports-court-management/
├── CLAUDE.md                               ← este archivo
├── README.md
├── docs/
│   ├── requirements.md
│   ├── implementation-guide.md
│   └── architectural-report.md
├── supabase/
│   ├── migrations/
│   │   ├── 001_extensions_and_enums.sql    ← ejecutar primero
│   │   ├── 002_tables.sql
│   │   ├── 003_indexes_and_constraints.sql
│   │   ├── 004_functions_and_triggers.sql
│   │   ├── 005_rls_policies.sql
│   │   ├── 006_availability_rpc.sql
│   │   └── 007_seed_data.sql               ← solo dev/staging
│   └── functions/
│       ├── availability/index.ts
│       └── bookings/index.ts
└── queries/
    └── useful_queries.sql
```

---

## Tarea inmediata al iniciar nueva sesión

1. **Verificar que el MCP de Supabase está disponible** (buscar herramientas con "supabase" en el nombre)
2. **Conectarse al proyecto** llamado `sport-court` en Supabase
3. **Ejecutar las migraciones en orden estricto**:
   - `001_extensions_and_enums.sql`
   - `002_tables.sql`
   - `003_indexes_and_constraints.sql`
   - `004_functions_and_triggers.sql`
   - `005_rls_policies.sql`
   - `006_availability_rpc.sql`
   - `007_seed_data.sql` (preguntar al usuario si quiere seed data)
4. **Verificar** que cada migración se ejecutó sin errores
5. **Confirmar** al usuario que el sistema está listo

---

## Decisiones arquitectónicas clave (resumen)

- **Tabla unificada `court_events`** para bookings y bloqueos (Opción A)
- **EXCLUDE USING gist** para prevenir solapes de forma atómica
- **`system_admin`** identificado por `app_metadata.role` en JWT (no en tabla)
- **RUT chileno** único global, normalizado por trigger
- **4 roles**: `system_admin`, `sport_place_admin`, `sport_place_worker`, `sport_place_integration`
- **Edge Functions** como fachada para la app externa (sin exponer service_role)
- **RLS** habilitado en las 12 tablas

---

## Proyecto Supabase

- **Nombre del proyecto**: `sport-court`
- **MCP configurado**: Sí (token en `~/.claude.json` bajo `mcpServers.supabase`)
- **Acceso**: Personal Access Token del usuario

---

## Notas para el desarrollador

- Los archivos SQL están listos y comentados — no modificar antes de ejecutar
- El orden de las migraciones es crítico (cada una depende de la anterior)
- La migración `003` requiere que la extensión `btree_gist` esté activa (se instala en `001`)
- Si alguna migración falla, leer el error, corregir el archivo correspondiente y re-ejecutar solo esa migración
