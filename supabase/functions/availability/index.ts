import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

// ============================================================
// Edge Function: GET /availability
// Consulta disponibilidad de canchas sin exponer PII
// ============================================================

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });

  try {
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
    );

    // ── Autenticar ──────────────────────────────────────────
    const token = req.headers.get("Authorization")?.replace("Bearer ", "");
    if (!token) return err(401, "UNAUTHORIZED", "Token requerido");

    const {
      data: { user },
      error: authErr,
    } = await supabase.auth.getUser(token);
    if (authErr || !user) return err(401, "INVALID_TOKEN", "Token inválido o expirado");

    // ── Parámetros ──────────────────────────────────────────
    const url       = new URL(req.url);
    const spId      = url.searchParams.get("sport_place_id");
    const dateFrom  = url.searchParams.get("date_from");  // YYYY-MM-DD
    const dateTo    = url.searchParams.get("date_to");    // YYYY-MM-DD
    const courtId   = url.searchParams.get("court_id") ?? null;

    if (!spId || !dateFrom || !dateTo) {
      return err(
        400,
        "MISSING_PARAMS",
        "Requeridos: sport_place_id, date_from (YYYY-MM-DD), date_to (YYYY-MM-DD)"
      );
    }

    // Validar rango de fechas (máximo 31 días para evitar queries costosos)
    const daysDiff =
      (new Date(dateTo).getTime() - new Date(dateFrom).getTime()) /
      (1000 * 60 * 60 * 24);
    if (daysDiff < 0) {
      return err(400, "INVALID_DATE_RANGE", "date_from debe ser anterior a date_to");
    }
    if (daysDiff > 31) {
      return err(400, "DATE_RANGE_TOO_LARGE", "El rango máximo es 31 días");
    }

    // ── Verificar acceso al recinto ─────────────────────────
    const isAdmin = user.app_metadata?.role === "system_admin";
    if (!isAdmin) {
      const { data: mem } = await supabase
        .from("memberships")
        .select("role")
        .eq("user_id", user.id)
        .eq("sport_place_id", spId)
        .eq("is_active", true)
        .maybeSingle();

      if (!mem) {
        return err(403, "FORBIDDEN", "Sin acceso a este recinto");
      }
    }

    // ── Consultar disponibilidad vía RPC ────────────────────
    // RPC usa SECURITY DEFINER y NO retorna PII
    const { data, error: rpcErr } = await supabase.rpc("get_availability", {
      p_sport_place_id: spId,
      p_date_from: dateFrom,
      p_date_to: dateTo,
      p_court_id: courtId,
    });

    if (rpcErr) throw rpcErr;

    return json(200, {
      data,
      meta: {
        sport_place_id: spId,
        date_from: dateFrom,
        date_to: dateTo,
        court_id: courtId,
        total: data?.length ?? 0,
      },
    });
  } catch (e) {
    console.error("[availability]", e);
    return err(500, "INTERNAL_ERROR", e.message);
  }
});

// ── Helpers ───────────────────────────────────────────────────
const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, "Content-Type": "application/json" },
  });

const err = (status: number, code: string, message: string) =>
  json(status, { error: { code, message } });
