// Edge Function "record_download".
//
// Registra la descarga de una colección del marketplace por el usuario
// autenticado, de forma atómica e idempotente (no cuenta dos veces la misma
// descarga del mismo usuario), delegando toda la lógica transaccional a la
// función de Postgres `public.record_download` (ver
// supabase/migrations/20260722162415_record_download_function.sql) — un
// solo `rpc()` = una sola transacción real en la base de datos.
//
// Invocar desde Flutter con supabase_flutter:
//   await Supabase.instance.client.functions.invoke(
//     'record_download',
//     body: {'collection_id': collectionId},
//   );
// (el paquete ya manda el JWT del usuario en el header Authorization).

import "@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "@supabase/supabase-js";

const UUID_REGEX = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function jsonResponse(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  // Preflight de CORS, por si esto también se llega a invocar desde un
  // cliente web (esta app tiene target web además de Android/iOS).
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return jsonResponse({ success: false, error: "Method not allowed" }, 405);
  }

  const authHeader = req.headers.get("Authorization");
  if (!authHeader) {
    return jsonResponse({ success: false, error: "Falta el header Authorization" }, 401);
  }

  let body: { collection_id?: unknown };
  try {
    body = await req.json();
  } catch {
    return jsonResponse({ success: false, error: "Body JSON inválido" }, 400);
  }

  const collectionId = body?.collection_id;
  if (typeof collectionId !== "string" || !UUID_REGEX.test(collectionId)) {
    return jsonResponse({ success: false, error: "collection_id inválido o ausente" }, 400);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

  // Cliente "como el usuario que llama": solo para validar su JWT (vencido,
  // manipulado, etc.) y extraer su user id. Nunca se usa para escribir.
  const callerClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false },
  });

  const { data: userData, error: userError } = await callerClient.auth.getUser();
  if (userError || !userData?.user) {
    return jsonResponse({ success: false, error: "Token inválido o expirado" }, 401);
  }
  const userId = userData.user.id;

  // Cliente con service_role: el único que puede llamar a
  // public.record_download (ver el `revoke`/`grant` en la migración) y el
  // único con permiso para tocar downloads_count, que la RLS le niega al
  // usuario normal.
  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false },
  });

  const { data: result, error: rpcError } = await adminClient.rpc("record_download", {
    p_user_id: userId,
    p_collection_id: collectionId,
  });

  if (rpcError) {
    console.error("record_download rpc error:", rpcError);
    return jsonResponse({ success: false, error: "Error interno al registrar la descarga" }, 500);
  }

  switch (result) {
    case "recorded":
    case "already_downloaded":
      // Ambos son "éxito" desde la perspectiva del cliente: la descarga
      // queda registrada (o ya lo estaba) — es idempotente a propósito.
      return jsonResponse({ success: true }, 200);
    case "not_approved":
      return jsonResponse(
        { success: false, error: "La colección no está aprobada todavía" },
        403,
      );
    case "not_found":
      return jsonResponse({ success: false, error: "La colección no existe" }, 404);
    default:
      console.error("record_download: resultado inesperado del RPC:", result);
      return jsonResponse({ success: false, error: "Respuesta inesperada del servidor" }, 500);
  }
});
