/// <reference path="../edge-runtime.d.ts" />
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";

function sanitizeSmsText(raw: string): string {
  return raw
    .replace(/[\u2014\u2013\u2212]/g, "-") // em-dash, en-dash, minus -> ASCII hyphen
    .replace(/[\u2018\u2019\u2032]/g, "'") // curly single quotes -> ASCII apostrophe
    .replace(/[\u201C\u201D\u2033]/g, '"') // curly double quotes -> ASCII quote
    .replace(/\u2026/g, "...") // ellipsis -> three dots
    .replace(/\u20B1/g, "PHP ") // Peso sign -> GSM-7 safe PHP
    .replace(/\u00A0/g, " ") // non-breaking space -> space
    .replace(/[ \t]{2,}/g, " ")
    .trim();
}

function normalizePhPhone(raw: string): string {
  const trimmed = raw.trim();
  const digits = trimmed.replace(/\D/g, "");
  if (digits.length === 11 && digits.startsWith("09")) {
    return `+63${digits.substring(1)}`;
  }
  if (digits.length === 10 && digits.startsWith("9")) {
    return `+63${digits}`;
  }
  if (digits.length === 12 && digits.startsWith("63")) {
    return `+${digits}`;
  }
  if (trimmed.startsWith("+") && digits.length >= 10) {
    return `+${digits}`;
  }
  return digits;
}

function normalizePhPhoneForSemaphore(e164Phone: string): string {
  const digits = e164Phone.replace(/\D/g, "");
  if (digits.length === 12 && digits.startsWith("639")) {
    return `0${digits.substring(2)}`;
  }
  if (digits.length === 11 && digits.startsWith("09")) {
    return digits;
  }
  return digits;
}

Deno.serve(async (req: Request) => {
  const corsHeaders = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
  };

  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // 1. Authenticate caller via Supabase JWT
    const authHeader = req.headers.get("Authorization");
    if (!authHeader || !authHeader.startsWith("Bearer ")) {
      return new Response(
        JSON.stringify({ success: false, error: "Missing or invalid authorization token" }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }
    const token = authHeader.replace("Bearer ", "");

    const supabaseUrl = Deno.env.get("SUPABASE_URL") || "";
    const supabaseServiceKey =
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || Deno.env.get("SUPABASE_ANON_KEY") || "";
    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    const {
      data: { user },
      error: authError,
    } = await supabase.auth.getUser(token);
    if (authError || !user) {
      return new Response(
        JSON.stringify({ success: false, error: "Unauthorized: Invalid or expired session" }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 2. Fast-path staff check (in-memory JWT metadata / staff email first, DB fallback in parallel)
    const allowedRoles = ["admin", "clerk", "inspector", "cashier", "staff", "superadmin"];
    const metaRole = (user.user_metadata?.role || "").toString().toLowerCase();
    const userEmail = (user.email || "").toLowerCase();

    let isStaff =
      allowedRoles.includes(metaRole) ||
      userEmail.includes("tcaaslaughterhouse") ||
      userEmail.endsWith("@tabaco.gov.ph") ||
      userEmail.includes("admin") ||
      userEmail.includes("clerk") ||
      userEmail.includes("inspector");

    if (!isStaff) {
      const [profileRes, staffSettingRes] = await Promise.all([
        supabase.from("profiles").select("role").eq("id", user.id).maybeSingle(),
        userEmail
          ? supabase
              .from("system_settings")
              .select("value")
              .eq("key", "staff_accounts")
              .maybeSingle()
          : Promise.resolve({ data: null }),
      ]);

      const profileRole = (profileRes?.data?.role || "").toString().toLowerCase();
      if (allowedRoles.includes(profileRole)) {
        isStaff = true;
      } else if (staffSettingRes?.data?.value && Array.isArray(staffSettingRes.data.value)) {
        const match = staffSettingRes.data.value.find(
          (s: Record<string, unknown>) =>
            String(s?.email || "").toLowerCase() === userEmail && s?.isActive !== false
        );
        if (match) isStaff = true;
      }
    }

    if (!isStaff) {
      return new Response(
        JSON.stringify({ success: false, error: "Forbidden: Staff role required to send SMS" }),
        { status: 403, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 3. Parse request payload and sanitize to GSM-7 safe text for fast single-part delivery
    const body = await req.json();
    const rawPhone = (body?.phone ?? "").toString().trim();
    const message = sanitizeSmsText((body?.message ?? "").toString());

    if (!rawPhone || !message) {
      return new Response(
        JSON.stringify({ success: false, error: "Both phone and message are required" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const recipient = normalizePhPhone(rawPhone);
    if (!recipient || recipient.replace(/\D/g, "").length < 10) {
      return new Response(
        JSON.stringify({ success: false, error: "Invalid phone number format" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 4. Determine SMS provider (Semaphore primary if configured, else TextBee fallback)
    const forcedProvider = (Deno.env.get("SMS_PROVIDER") || "").trim().toLowerCase();
    const semaphoreApiKey = (Deno.env.get("SEMAPHORE_API_KEY") || "").trim();
    const rawSenderName = (Deno.env.get("SEMAPHORE_SENDER_NAME") || "").trim();
    const textBeeApiKey = (Deno.env.get("TEXTBEE_API_KEY") || "").trim();
    const textBeeDeviceId = (Deno.env.get("TEXTBEE_DEVICE_ID") || "").trim();

    const useSemaphore =
      forcedProvider === "semaphore" ||
      (forcedProvider !== "textbee" && semaphoreApiKey.length > 0);

    if (useSemaphore) {
      if (!semaphoreApiKey) {
        return new Response(
          JSON.stringify({
            success: false,
            error: "Semaphore SMS is selected, but SEMAPHORE_API_KEY secret is missing in Supabase.",
          }),
          { status: 503, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      if (rawSenderName.length > 11) {
        return new Response(
          JSON.stringify({
            success: false,
            error: `SEMAPHORE_SENDER_NAME ("${rawSenderName}") exceeds the 11-character Philippine telco limit.`,
          }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      const semaphoreNumber = normalizePhPhoneForSemaphore(recipient);
      const semaphorePayload: Record<string, string> = {
        apikey: semaphoreApiKey,
        number: semaphoreNumber,
        message,
      };
      if (rawSenderName.length > 0) {
        semaphorePayload.sendername = rawSenderName;
      }

      const semRes = await fetch("https://api.semaphore.co/api/v4/messages", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
        },
        body: JSON.stringify(semaphorePayload),
      });

      const semText = await semRes.text();
      let semData: unknown = semText;
      try {
        semData = JSON.parse(semText);
      } catch {
        // keep raw text
      }

      if (!semRes.ok) {
        return new Response(
          JSON.stringify({
            success: false,
            provider: "semaphore",
            error: `Semaphore API error (${semRes.status})`,
            details: semData,
          }),
          { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      return new Response(
        JSON.stringify({
          success: true,
          provider: "semaphore",
          senderName: rawSenderName || "Semaphore",
          recipient: semaphoreNumber,
          providerResponse: semData,
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 5. Fallback: TextBee Gateway API
    if (!textBeeApiKey || !textBeeDeviceId) {
      return new Response(
        JSON.stringify({
          success: false,
          error:
            "SMS gateway is not configured yet (set SEMAPHORE_API_KEY or TEXTBEE_API_KEY + TEXTBEE_DEVICE_ID secrets in Supabase).",
        }),
        { status: 503, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const textBeeUrl = `https://api.textbee.dev/api/v1/gateway/devices/${encodeURIComponent(textBeeDeviceId)}/send-sms`;
    const tbController = new AbortController();
    const tbTimeout = setTimeout(() => tbController.abort(), 12000);
    let tbRes: Response;
    try {
      tbRes = await fetch(textBeeUrl, {
        method: "POST",
        headers: {
          "x-api-key": textBeeApiKey,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          recipients: [recipient],
          message,
        }),
        signal: tbController.signal,
      });
    } finally {
      clearTimeout(tbTimeout);
    }

    const tbText = await tbRes.text();
    let tbData: unknown = tbText;
    try {
      tbData = JSON.parse(tbText);
    } catch {
      // keep raw text
    }

    if (!tbRes.ok) {
      const tbDetail =
        typeof tbData === "object" && tbData !== null && "message" in (tbData as Record<string, unknown>)
          ? String((tbData as Record<string, unknown>).message)
          : typeof tbData === "string"
            ? tbData
            : JSON.stringify(tbData);
      return new Response(
        JSON.stringify({
          success: false,
          provider: "textbee",
          error: `TextBee API error (${tbRes.status}): ${tbDetail}`,
          details: tbData,
        }),
        { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    return new Response(
      JSON.stringify({
        success: true,
        provider: "textbee",
        senderName: "SIM",
        recipient,
        providerResponse: tbData,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (err) {
    return new Response(
      JSON.stringify({
        success: false,
        error: err instanceof Error ? err.message : String(err),
      }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
