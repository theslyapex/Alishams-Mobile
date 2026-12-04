import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || "";
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY") || "";
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
const BAZAAR_SECRET = Deno.env.get("CAFEBAZAAR_PISHKHAN_API_SECRET") || "";
const PACKAGE_NAME = "com.fluttergo.alishams_mobile";
const PRODUCT_ID = "alishams_plus_30d";
const PRICE_TOMAN = 2890000;
const BAZAAR_API = "https://pardakht.cafebazaar.ir/devapi/v2/api";
const ORIGINS = new Set(["https://alishams.ir", "https://www.alishams.ir"]);

const headers = (origin: string) => ({
  "Access-Control-Allow-Origin": ORIGINS.has(origin) ? origin : "https://alishams.ir",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
  "Content-Type": "application/json; charset=utf-8",
  "Cache-Control": "no-store",
});
const out = (body: unknown, status: number, origin: string) =>
  new Response(JSON.stringify(body), { status, headers: headers(origin) });

function safeJson(value: string): Record<string, unknown> {
  try {
    const parsed = JSON.parse(value);
    return parsed && typeof parsed === "object" ? parsed : {};
  } catch {
    return {};
  }
}

async function validatePurchase(productId: string, token: string) {
  const url = BAZAAR_API + "/validate/" + encodeURIComponent(PACKAGE_NAME) +
    "/inapp/" + encodeURIComponent(productId) + "/purchases/" +
    encodeURIComponent(token) + "/";
  const response = await fetch(url, {
    method: "GET",
    headers: {
      "CAFEBAZAAR-PISHKHAN-API-SECRET": BAZAAR_SECRET,
      "Accept": "application/json",
    },
  });
  return { response, data: safeJson(await response.text()) };
}

async function requireMfaIfEnrolled(authClient: any, token: string) {
  const [
    { data: claimsData, error: claimsError },
    { data: factorsData, error: factorsError },
  ] = await Promise.all([
    authClient.auth.getClaims(token),
    authClient.auth.mfa.listFactors(),
  ]);
  if (claimsError || factorsError) {
    return { ok: false, status: 503, message: "بررسی امنیت نشست انجام نشد؛ دوباره تلاش کن." };
  }
  const factors = [...(factorsData?.totp || []), ...(factorsData?.phone || [])];
  const enrolled = factors.some((factor: any) => factor.status === "verified");
  const aal = (claimsData?.claims as Record<string, unknown> | undefined)?.aal;
  if (enrolled && aal !== "aal2") {
    return { ok: false, status: 403, message: "برای ادامه، ابتدا کد تأیید دومرحله‌ای را وارد کن." };
  }
  return { ok: true, status: 200, message: "" };
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin") || "";
  if (req.method === "OPTIONS") return new Response("ok", { headers: headers(origin) });
  if (req.method !== "POST") return out({ ok: false, error: "Method not allowed." }, 405, origin);
  if (origin && !ORIGINS.has(origin)) return out({ ok: false, error: "Origin not allowed." }, 403, origin);

  try {
    if (!SUPABASE_URL || !SUPABASE_ANON_KEY || !SERVICE_ROLE_KEY || !BAZAAR_SECRET) {
      return out({ ok: false, error: "تنظیمات امن پرداخت بازار در سرور کامل نیست." }, 503, origin);
    }

    const authorization = req.headers.get("Authorization") || "";
    const jwt = authorization.replace(/^Bearer\s+/i, "");
    if (!jwt) return out({ ok: false, error: "نشست کاربری معتبر نیست." }, 401, origin);

    const auth = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { headers: { Authorization: `Bearer ${jwt}` } },
    });
    const { data: authData, error: authError } = await auth.auth.getUser(jwt);
    const user = authData?.user;
    if (authError || !user?.id || !user.email) {
      return out({ ok: false, error: "برای خرید پلاس+ وارد حساب کاربری شو." }, 401, origin);
    }

    const mfa = await requireMfaIfEnrolled(auth, jwt);
    if (!mfa.ok) return out({ ok: false, error: mfa.message }, mfa.status, origin);

    const { data: levelData, error: levelError } = await auth.rpc("get_my_account_level_status");
    if (levelError) {
      console.error("Plus account-level verification failed:", levelError.message);
      return out({ ok: false, error: "بررسی سطح حساب انجام نشد. دوباره تلاش کن." }, 503, origin);
    }
    const levelRow = Array.isArray(levelData) ? levelData[0] : levelData;
    if (Number(levelRow?.level) !== 3 || levelRow?.level3_status !== "approved") {
      return out({ ok: false, error: "برای خرید پلاس+ باید سطح ۳ حساب توسط مدیریت تأیید شده باشد." }, 403, origin);
    }

    const body = await req.json().catch(() => ({}));
    const productId = String(body?.product_id || "");
    const token = String(body?.purchase_token || "").trim();
    const orderId = String(body?.order_id || "").slice(0, 160);
    const payload = String(body?.developer_payload || "");
    const expectedPayload = "alishams:" + user.id;

    if (productId !== PRODUCT_ID) return out({ ok: false, error: "شناسه محصول پلاس+ معتبر نیست." }, 400, origin);
    if (token.length < 8 || token.length > 4096) return out({ ok: false, error: "توکن خرید معتبر نیست." }, 400, origin);
    if (payload !== expectedPayload) return out({ ok: false, error: "این خرید به حساب کاربری فعلی تعلق ندارد." }, 403, origin);

    const db = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const reference = "cafebazaar:" + token;

    let { data: purchase, error: findError } = await db
      .from("plus_purchase_records")
      .select("*")
      .eq("payment_reference", reference)
      .maybeSingle();
    if (findError) throw findError;

    if (purchase && (purchase.user_id !== user.id || purchase.payment_provider !== "cafebazaar")) {
      return out({ ok: false, error: "این توکن قبلاً به خرید دیگری اختصاص یافته است." }, 409, origin);
    }

    if (!purchase) {
      const inserted = await db.from("plus_purchase_records").insert({
        user_id: user.id,
        email: user.email,
        amount_toman: PRICE_TOMAN,
        discount_percent: 10,
        payment_status: "pending",
        payment_provider: "cafebazaar",
        payment_reference: reference,
      }).select("*").single();

      if (inserted.error) {
        if (inserted.error.code !== "23505") throw inserted.error;
        const retry = await db.from("plus_purchase_records").select("*")
          .eq("payment_reference", reference).maybeSingle();
        if (retry.error || !retry.data) throw retry.error || new Error("Purchase record could not be loaded.");
        purchase = retry.data;
      } else {
        purchase = inserted.data;
      }
    }

    if (purchase.payment_status === "paid") {
      return out({ ok: true, duplicate: true, consume_required: false, membership: { starts_at: purchase.starts_at, ends_at: purchase.ends_at } }, 200, origin);
    }

    const validation = await validatePurchase(productId, token);
    if (!validation.response.ok) {
      const code = String(validation.data.error || "");
      if (code === "not_found") return out({ ok: false, error: "بازار این خرید را تأیید نکرد." }, 409, origin);
      console.error("Bazaar validation failed:", validation.response.status, code);
      return out({ ok: false, error: "اعتبارسنجی خرید در بازار ناموفق بود. تنظیمات API پیشخان را بررسی کن." }, 503, origin);
    }

    if (Number(validation.data.purchaseState) !== 0) {
      return out({ ok: false, error: "این خرید در بازار لغو یا بازپرداخت شده است." }, 409, origin);
    }
    if (String(validation.data.developerPayload || "") !== expectedPayload) {
      return out({ ok: false, error: "اطلاعات مالکیت خرید با حساب کاربری مطابقت ندارد." }, 403, origin);
    }

    const consumptionState = Number(validation.data.consumptionState);
    if (consumptionState !== 0 && consumptionState !== 1) {
      return out({ ok: false, error: "وضعیت مصرف خرید در بازار معتبر نیست." }, 409, origin);
    }
    if (consumptionState === 1) {
      return out({ ok: false, error: "این خرید قبلاً مصرف شده و سابقه فعال‌سازی معتبر ندارد." }, 409, origin);
    }

    const { data: finalized, error: finalizeError } = await db.rpc(
      "finalize_cafebazaar_plus_purchase",
      { p_purchase_id: purchase.id },
    );
    if (finalizeError || finalized?.ok !== true) {
      console.error("Plus Bazaar finalization failed:", finalizeError);
      return out({ ok: false, error: "خرید تأیید شد اما فعال‌سازی عضویت کامل نشد. بازیابی خرید را دوباره اجرا کن." }, 503, origin);
    }

    return out({
      ok: true,
      duplicate: Boolean(finalized.duplicate),
      consume_required: true,
      membership: { starts_at: finalized.starts_at, ends_at: finalized.ends_at },
    }, 200, origin);
  } catch (error) {
    console.error("mobile-plus-bazaar-purchase", error);
    return out({ ok: false, error: "پردازش خرید پلاس+ در سرور ناموفق بود." }, 500, origin);
  }
});
