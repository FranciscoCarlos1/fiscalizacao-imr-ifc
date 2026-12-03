import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const OWNER_EMAIL = "francisco.sousa@ifc.edu.br";
const ROLES = ["administrator", "fiscal_editor", "consultation"] as const;
type AppRole = (typeof ROLES)[number];

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function respond(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function isAppRole(value: unknown): value is AppRole {
  return typeof value === "string" && ROLES.includes(value as AppRole);
}

Deno.serve(async (request: Request): Promise<Response> => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return respond(405, { error: "Método não permitido." });
  }

  const authorization = request.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) {
    return respond(401, { error: "Autenticação obrigatória." });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return respond(500, { error: "Configuração do Supabase incompleta na função." });
  }

  const callerClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: callerData, error: callerError } = await callerClient.auth.getUser();
  if (callerError || !callerData.user) {
    return respond(401, { error: "Sessão inválida ou expirada." });
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: callerRole, error: callerRoleError } = await adminClient
    .from("sgf_imr_user_roles")
    .select("role")
    .eq("user_id", callerData.user.id)
    .maybeSingle();

  if (callerRoleError) {
    console.error("Could not verify caller role:", callerRoleError.message);
    return respond(500, { error: "Não foi possível verificar o nível de acesso." });
  }
  if (callerRole?.role !== "administrator") {
    return respond(403, { error: "Apenas administradores podem gerenciar usuários." });
  }

  let body: Record<string, unknown>;
  try {
    body = await request.json();
  } catch {
    return respond(400, { error: "Corpo da solicitação inválido." });
  }

  if (body.action === "list") {
    const users = [];
    for (let page = 1; page <= 100; page += 1) {
      const { data, error } = await adminClient.auth.admin.listUsers({ page, perPage: 1000 });
      if (error) {
        console.error("Could not list Auth users:", error.message);
        return respond(500, { error: "Não foi possível carregar os usuários." });
      }
      users.push(...data.users);
      if (!data.nextPage) break;
    }

    const { data: roles, error: rolesError } = await adminClient
      .from("sgf_imr_user_roles")
      .select("user_id, role");
    if (rolesError) {
      console.error("Could not list app roles:", rolesError.message);
      return respond(500, { error: "Não foi possível carregar os níveis de acesso." });
    }

    const roleByUserId = new Map(roles.map((entry) => [entry.user_id, entry.role]));
    return respond(200, {
      users: users.map((user) => ({
        id: user.id,
        email: user.email ?? "",
        role: roleByUserId.get(user.id) ?? "",
        createdAt: user.created_at,
        lastSignInAt: user.last_sign_in_at,
      })),
    });
  }

  if (body.action === "invite") {
    const email = typeof body.email === "string" ? body.email.trim().toLowerCase() : "";
    const role = body.role;
    if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || !isAppRole(role)) {
      return respond(400, { error: "Informe um e-mail válido e um nível de acesso." });
    }

    const { data, error } = await adminClient.auth.admin.inviteUserByEmail(email, {
      redirectTo: "https://franciscocarlos1.github.io/fiscalizacao-imr-ifc/",
    });
    if (error || !data.user) {
      console.error("Could not invite user:", error?.message ?? "No user returned.");
      return respond(400, {
        error: error?.message ?? "O Supabase não retornou o usuário convidado.",
      });
    }

    const { error: roleError } = await adminClient
      .from("sgf_imr_user_roles")
      .upsert({ user_id: data.user.id, role }, { onConflict: "user_id" });
    if (roleError) {
      console.error("Could not assign invited user's role:", roleError.message);
      return respond(500, {
        error: "O convite foi criado, mas não foi possível salvar o nível de acesso.",
      });
    }

    return respond(200, { user: { id: data.user.id, email: data.user.email, role } });
  }

  if (body.action === "set-role") {
    const userId = typeof body.userId === "string" ? body.userId : "";
    const role = body.role;
    if (!/^[0-9a-f]{8}-[0-9a-f-]{27}$/i.test(userId) || !isAppRole(role)) {
      return respond(400, { error: "Usuário ou nível de acesso inválido." });
    }

    const { data: targetData, error: targetError } = await adminClient.auth.admin.getUserById(userId);
    if (targetError || !targetData.user) {
      return respond(404, { error: "Usuário não encontrado." });
    }
    if (targetData.user.email?.toLowerCase() === OWNER_EMAIL && role !== "administrator") {
      return respond(400, { error: "O administrador principal não pode perder esse nível." });
    }

    const { data: currentRole, error: currentRoleError } = await adminClient
      .from("sgf_imr_user_roles")
      .select("role")
      .eq("user_id", userId)
      .maybeSingle();
    if (currentRoleError) {
      console.error("Could not read target user's role:", currentRoleError.message);
      return respond(500, { error: "Não foi possível verificar o nível atual do usuário." });
    }

    if (currentRole?.role === "administrator" && role !== "administrator") {
      const { count, error: countError } = await adminClient
        .from("sgf_imr_user_roles")
        .select("user_id", { count: "exact", head: true })
        .eq("role", "administrator");
      if (countError) {
        console.error("Could not count administrators:", countError.message);
        return respond(500, { error: "Não foi possível confirmar os administradores ativos." });
      }
      if ((count ?? 0) <= 1) {
        return respond(409, { error: "O sistema precisa manter pelo menos um administrador." });
      }
    }

    const { error: updateError } = await adminClient
      .from("sgf_imr_user_roles")
      .upsert({ user_id: userId, role }, { onConflict: "user_id" });
    if (updateError) {
      console.error("Could not update user's role:", updateError.message);
      return respond(500, { error: "Não foi possível salvar o nível de acesso." });
    }

    return respond(200, { user: { id: userId, email: targetData.user.email, role } });
  }

  return respond(400, { error: "Ação não reconhecida." });
});
