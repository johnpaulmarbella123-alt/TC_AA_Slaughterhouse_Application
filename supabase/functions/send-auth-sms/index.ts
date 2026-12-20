/// <reference path="../edge-runtime.d.ts" />
import { Webhook } from "https://esm.sh/standardwebhooks@1.0.0";

function normalizePhPhone(raw: string): string {
  const digits = raw.replace(/\D/g, "");
  if (digits.startsWith("63") && digits.length >= 12) {
    return `+${digits}`;
  }
  if (digits.startsWith("09") && digits.length === 11) {
    return `+63${digits.slice(1)}`;
  }
  if (digits.startsWith("9") && digits.length === 10) {
    return `+63${digits}`;
  }
  return raw.startsWith("+") ? raw : `+${digits}`;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { "Content-Type": "application/json" },
    });
  }

  try {
    const payloadText = await req.text();
    const hookSecret = (Deno.env.get("SEND_SMS_HOOK_SECRET") || "").trim();

    let payload: any;
    if (hookSecret) {
      const cleanSecret = hookSecret.replace(/^v1,whsec_/, "");
      const headers = Object.fromEntries(req.headers);
      const wh = new Webhook(cleanSecret);
      payload = wh.verify(payloadText, headers);
    } else {
      payload = JSON.parse(payloadText);
    }

    const rawPhone = (payload?.user?.phone ?? payload?.phone ?? "").toString().trim();
    const otp = (payload?.sms?.otp ?? payload?.otp ?? "").toString().trim();

    if (!rawPhone || !otp) {
      return new Response(
        JSON.stringify({
          error: { http_code: 400, message: "Missing phone number or OTP in hook payload." },
        }),
        { status: 400, headers: { "Content-Type": "application/json" } }
      );
    }

    const textBeeApiKey = (Deno.env.get("TEXTBEE_API_KEY") || "").trim();
    const textBeeDeviceId = (Deno.env.get("TEXTBEE_DEVICE_ID") || "").trim();

    if (!textBeeApiKey || !textBeeDeviceId) {
      return new Response(
        JSON.stringify({
          error: {
            http_code: 500,
            message: "TEXTBEE_API_KEY or TEXTBEE_DEVICE_ID is not configured in Supabase Secrets.",
          },
        }),
        { status: 500, headers: { "Content-Type": "application/json" } }
      );
    }

    const recipient = normalizePhPhone(rawPhone);
    const smsMessage =
      `[Tabaco City Slaughterhouse] Your verification code is: ${otp}. Valid for 10 minutes. Do not share this code.`;

    const tbRes = await fetch(
      `https://api.textbee.dev/api/v1/gateway/devices/${textBeeDeviceId}/send-sms`,
      {
        method: "POST",
        headers: {
          "x-api-key": textBeeApiKey,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          recipients: [recipient],
          message: smsMessage,
        }),
      }
    );

    const tbText = await tbRes.text();
    if (!tbRes.ok) {
      console.error(`TextBee OTP SMS error (${tbRes.status}):`, tbText);
      return new Response(
        JSON.stringify({
          error: {
            http_code: 502,
            message: `TextBee SMS gateway failed (${tbRes.status}): ${tbText}`,
          },
        }),
        { status: 502, headers: { "Content-Type": "application/json" } }
      );
    }

    console.log(`OTP SMS dispatched via TextBee to ${recipient}`);
    return new Response(JSON.stringify({}), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    });
  } catch (err: any) {
    console.error("send-auth-sms hook error:", err);
    return new Response(
      JSON.stringify({
        error: {
          http_code: 500,
          message: err?.message || "Failed to send OTP SMS.",
        },
      }),
      { status: 500, headers: { "Content-Type": "application/json" } }
    );
  }
});
