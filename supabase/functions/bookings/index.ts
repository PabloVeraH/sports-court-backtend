import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient, SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";

// ============================================================
// Edge Function: /bookings
// Gestión de reservas para panel interno y app externa
//
// Rutas:
//   POST   /bookings           → crear reserva
//   PUT    /bookings/:id       → editar reserva
//   DELETE /bookings/:id       → cancelar reserva (soft)
//   POST   /bookings/:id/pay   → registrar pago
// ============================================================

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

// ── Tipos ─────────────────────────────────────────────────────

interface CreateBookingBody {
  court_id:        string;
  start_at:        string;        // ISO 8601 UTC, ej: "2025-03-10T19:00:00Z"
  customer_rut?:   string;        // buscar cliente existente por RUT
  customer_email?: string;        // buscar cliente existente por email
  customer?: {                    // crear nuevo cliente si no existe
    first_name:     string;
    last_name:      string;
    rut_normalized: string;
    phone:          string;
    email?:         string;
  };
  notes?: string;
}

interface UpdateBookingBody {
  booking_status?: "pending" | "confirmed" | "cancelled" | "no_show";
  notes?:          string;
  customer_id?:    string;
}

interface RegisterPaymentBody {
  amount:     number;
  method:     "cash" | "transfer" | "card" | "other";
  reference?: string;
  notes?:     string;
}

// ── Handler principal ─────────────────────────────────────────

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
  );

  // ── Autenticación ───────────────────────────────────────────
  const token = req.headers.get("Authorization")?.replace("Bearer ", "");
  if (!token) return err(401, "UNAUTHORIZED", "Token requerido");

  const {
    data: { user },
    error: authErr,
  } = await supabase.auth.getUser(token);
  if (authErr || !user) return err(401, "INVALID_TOKEN", "Token inválido o expirado");

  // ── Routing ─────────────────────────────────────────────────
  const url      = new URL(req.url);
  const segments = url.pathname.split("/").filter(Boolean);
  const last     = segments.at(-1)!;
  const secondLast = segments.at(-2);

  try {
    // POST /bookings
    if (req.method === "POST" && last === "bookings") {
      return await createBooking(req, supabase, user);
    }

    // PUT /bookings/:id
    if (req.method === "PUT" && secondLast === "bookings") {
      return await updateBooking(req, supabase, user, last);
    }

    // DELETE /bookings/:id
    if (req.method === "DELETE" && secondLast === "bookings") {
      return await cancelBooking(supabase, user, last);
    }

    // POST /bookings/:id/pay
    if (req.method === "POST" && last === "pay" && segments.at(-3) === "bookings") {
      const bookingId = segments.at(-2)!;
      return await registerPayment(req, supabase, user, bookingId);
    }

    return err(404, "NOT_FOUND", "Endpoint no encontrado");
  } catch (e) {
    console.error("[bookings]", e);
    return err(500, "INTERNAL_ERROR", e.message);
  }
});

// ============================================================
// Crear Reserva
// ============================================================
async function createBooking(req: Request, sb: SupabaseClient, user: any) {
  const body: CreateBookingBody = await req.json();
  const { court_id, start_at, customer_rut, customer_email, customer, notes } = body;

  if (!court_id || !start_at) {
    return err(400, "MISSING_FIELDS", "Requeridos: court_id, start_at");
  }

  // ── Validar start_at ───────────────────────────────────────
  const startDate = new Date(start_at);
  if (isNaN(startDate.getTime())) {
    return err(400, "INVALID_DATE", "start_at no es una fecha ISO 8601 válida");
  }

  const minutes = startDate.getUTCMinutes();
  if (minutes !== 0 && minutes !== 30) {
    return err(400, "INVALID_START_TIME", "La reserva debe iniciar en :00 o :30 minutos");
  }

  if (startDate < new Date()) {
    return err(400, "PAST_DATE", "No se pueden crear reservas en el pasado");
  }

  // ── Obtener cancha ─────────────────────────────────────────
  const { data: court, error: courtErr } = await sb
    .from("courts")
    .select("id, sport_place_id, price_per_hour, is_active")
    .eq("id", court_id)
    .maybeSingle();

  if (courtErr || !court) return err(404, "COURT_NOT_FOUND", "Cancha no encontrada");
  if (!court.is_active)   return err(400, "COURT_INACTIVE", "La cancha está inactiva");

  // ── Verificar acceso al recinto ────────────────────────────
  const role = await getRole(sb, user, court.sport_place_id);
  if (!role) return err(403, "FORBIDDEN", "Sin acceso a este recinto");

  // ── Resolver o crear cliente ───────────────────────────────
  let customerId: string;
  try {
    customerId = await resolveOrCreateCustomer(sb, {
      customer_rut,
      customer_email,
      customer,
    });
  } catch (e) {
    return err(400, "CUSTOMER_ERROR", e.message);
  }

  // ── end_at = start_at + 60 minutos ─────────────────────────
  const end_at = new Date(startDate.getTime() + 3_600_000).toISOString();

  // ── Insertar booking ───────────────────────────────────────
  // El EXCLUDE constraint detecta solapes atómicamente.
  // Los triggers validan horario del recinto.
  const { data: booking, error: insErr } = await sb
    .from("court_events")
    .insert({
      court_id,
      sport_place_id:      court.sport_place_id,
      event_type:          "booking",
      start_at,
      end_at,
      booking_status:      "pending",
      blocks_availability: true,
      customer_id:         customerId,
      booked_by:           user.id,
      price_snapshot:      court.price_per_hour,
      booking_notes:       notes ?? null,
    })
    .select()
    .single();

  if (insErr) {
    // Código PostgreSQL para exclusion constraint violation
    if (insErr.code === "23P01") {
      return err(409, "SLOT_UNAVAILABLE",
        "El horario solicitado ya está ocupado o bloqueado en esta cancha");
    }
    if (insErr.message?.includes("OUTSIDE_HOURS")) {
      return err(400, "OUTSIDE_HOURS",
        "La reserva está fuera del horario de funcionamiento del recinto");
    }
    if (insErr.message?.includes("CLOSED_DAY")) {
      return err(400, "CLOSED_DAY", "El recinto está cerrado ese día de la semana");
    }
    if (insErr.message?.includes("chk_booking_start_minutes")) {
      return err(400, "INVALID_START_TIME", "La reserva debe iniciar en :00 o :30 minutos");
    }
    throw insErr;
  }

  return json(201, {
    data: booking,
    message: "Reserva creada correctamente en estado 'pending'",
  });
}

// ============================================================
// Editar Reserva
// ============================================================
async function updateBooking(
  req: Request,
  sb: SupabaseClient,
  user: any,
  bookingId: string
) {
  const body: UpdateBookingBody = await req.json();

  // ── Obtener booking actual ─────────────────────────────────
  const { data: current, error: fetchErr } = await sb
    .from("court_events")
    .select("sport_place_id, booking_status, event_type")
    .eq("id", bookingId)
    .maybeSingle();

  if (fetchErr || !current) {
    return err(404, "NOT_FOUND", "Reserva no encontrada");
  }
  if (current.event_type !== "booking") {
    return err(400, "NOT_BOOKING", "El evento no es una reserva");
  }
  if (current.booking_status === "cancelled") {
    return err(400, "ALREADY_CANCELLED", "No se puede editar una reserva cancelada");
  }

  // ── Verificar acceso ───────────────────────────────────────
  const role = await getRole(sb, user, current.sport_place_id);
  if (!role) return err(403, "FORBIDDEN", "Sin acceso a este recinto");

  // ── Restricciones según rol ────────────────────────────────
  if (role === "sport_place_integration") {
    const allowed = ["confirmed", "cancelled"];
    if (body.booking_status && !allowed.includes(body.booking_status)) {
      return err(
        403,
        "ROLE_RESTRICTION",
        "El rol integration solo puede confirmar o cancelar reservas"
      );
    }
    // Integration no puede cambiar cliente ni notas directamente
    if (body.customer_id) {
      return err(403, "ROLE_RESTRICTION", "El rol integration no puede cambiar el cliente");
    }
  }

  // ── Construir patch ────────────────────────────────────────
  const patch: Record<string, unknown> = {};

  if (body.booking_status !== undefined) {
    patch.booking_status = body.booking_status;
    // El trigger sincroniza blocks_availability, pero lo enviamos
    // explícitamente para claridad y evitar un round-trip extra
    patch.blocks_availability =
      ["pending", "confirmed"].includes(body.booking_status);
  }
  if (body.notes       !== undefined) patch.booking_notes = body.notes;
  if (body.customer_id !== undefined) patch.customer_id   = body.customer_id;

  if (Object.keys(patch).length === 0) {
    return err(400, "NO_CHANGES", "No se enviaron campos para actualizar");
  }

  // ── Actualizar ─────────────────────────────────────────────
  const { data: updated, error: updErr } = await sb
    .from("court_events")
    .update(patch)
    .eq("id", bookingId)
    .select()
    .single();

  if (updErr) {
    if (updErr.code === "23P01") {
      return err(409, "SLOT_UNAVAILABLE", "El nuevo horario entra en conflicto con otra reserva");
    }
    throw updErr;
  }

  return json(200, { data: updated });
}

// ============================================================
// Cancelar Reserva (soft-delete: cambia estado a 'cancelled')
// ============================================================
async function cancelBooking(sb: SupabaseClient, user: any, bookingId: string) {
  const { data: current } = await sb
    .from("court_events")
    .select("sport_place_id, booking_status, event_type")
    .eq("id", bookingId)
    .maybeSingle();

  if (!current) return err(404, "NOT_FOUND", "Reserva no encontrada");
  if (current.event_type !== "booking") return err(400, "NOT_BOOKING", "El evento no es una reserva");
  if (current.booking_status === "cancelled") {
    return err(400, "ALREADY_CANCELLED", "La reserva ya está cancelada");
  }

  const role = await getRole(sb, user, current.sport_place_id);
  if (!role) return err(403, "FORBIDDEN", "Sin acceso a este recinto");

  const { data, error } = await sb
    .from("court_events")
    .update({
      booking_status:      "cancelled",
      blocks_availability: false,
    })
    .eq("id", bookingId)
    .select()
    .single();

  if (error) throw error;

  return json(200, {
    data,
    message: "Reserva cancelada. El slot queda disponible para nuevas reservas.",
  });
}

// ============================================================
// Registrar Pago
// ============================================================
async function registerPayment(
  req: Request,
  sb: SupabaseClient,
  user: any,
  bookingId: string
) {
  const body: RegisterPaymentBody = await req.json();
  const { amount, method, reference, notes } = body;

  if (!amount || !method) {
    return err(400, "MISSING_FIELDS", "Requeridos: amount, method");
  }
  if (amount <= 0) {
    return err(400, "INVALID_AMOUNT", "El monto debe ser mayor a 0");
  }

  const { data: booking } = await sb
    .from("court_events")
    .select("sport_place_id, event_type, booking_status")
    .eq("id", bookingId)
    .maybeSingle();

  if (!booking) return err(404, "BOOKING_NOT_FOUND", "Reserva no encontrada");
  if (booking.event_type !== "booking") {
    return err(400, "NOT_BOOKING", "Solo se pueden registrar pagos en bookings");
  }
  if (booking.booking_status === "cancelled") {
    return err(400, "CANCELLED_BOOKING", "No se pueden registrar pagos en reservas canceladas");
  }

  // integration NO puede registrar pagos
  const role = await getRole(sb, user, booking.sport_place_id);
  if (!role) return err(403, "FORBIDDEN", "Sin acceso");
  if (role === "sport_place_integration") {
    return err(403, "ROLE_RESTRICTION", "El rol integration no puede registrar pagos");
  }

  const { data: payment, error: payErr } = await sb
    .from("payments")
    .insert({
      booking_id:  bookingId,
      amount,
      method,
      status:      "completed",
      reference:   reference ?? null,
      recorded_by: user.id,
      notes:       notes ?? null,
    })
    .select()
    .single();

  if (payErr) throw payErr;

  return json(201, {
    data: payment,
    message: `Pago de $${amount} registrado correctamente`,
  });
}

// ============================================================
// Helpers
// ============================================================

async function resolveOrCreateCustomer(
  sb: SupabaseClient,
  params: {
    customer_rut?:   string;
    customer_email?: string;
    customer?:       any;
  }
): Promise<string> {
  const { customer_rut, customer_email, customer } = params;

  // 1. Buscar por RUT normalizado
  if (customer_rut) {
    const normalized = customer_rut.toUpperCase().replace(/[.\-\s]/g, "");
    const { data } = await sb
      .from("customers")
      .select("id")
      .eq("rut_normalized", normalized)
      .maybeSingle();
    if (data) return data.id;
  }

  // 2. Buscar por email
  if (customer_email) {
    const { data } = await sb
      .from("customers")
      .select("id")
      .eq("email", customer_email)
      .maybeSingle();
    if (data) return data.id;
  }

  // 3. Crear nuevo cliente con datos mínimos
  if (customer) {
    if (!customer.first_name || !customer.last_name || !customer.rut_normalized || !customer.phone) {
      throw new Error("Para crear un cliente se requiere: first_name, last_name, rut_normalized, phone");
    }

    const { data, error } = await sb
      .from("customers")
      .insert({
        first_name:     customer.first_name.trim(),
        last_name:      customer.last_name.trim(),
        rut_normalized: customer.rut_normalized.toUpperCase().replace(/[.\-\s]/g, ""),
        phone:          customer.phone.trim(),
        email:          customer.email?.trim() ?? null,
      })
      .select("id")
      .single();

    if (error) {
      // Violación de unicidad de RUT
      if (error.code === "23505") {
        throw new Error("Ya existe un cliente registrado con ese RUT");
      }
      throw new Error(`Error al crear cliente: ${error.message}`);
    }

    return data.id;
  }

  throw new Error(
    "Cliente no encontrado. Proporcione customer_rut, customer_email o datos completos del cliente."
  );
}

async function getRole(
  sb: SupabaseClient,
  user: any,
  sportPlaceId: string
): Promise<string | null> {
  if (user.app_metadata?.role === "system_admin") return "system_admin";

  const { data } = await sb
    .from("memberships")
    .select("role")
    .eq("user_id", user.id)
    .eq("sport_place_id", sportPlaceId)
    .eq("is_active", true)
    .maybeSingle();

  return data?.role ?? null;
}

// ── Respuestas HTTP ──────────────────────────────────────────
const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, "Content-Type": "application/json" },
  });

const err = (status: number, code: string, message: string) =>
  json(status, { error: { code, message } });
