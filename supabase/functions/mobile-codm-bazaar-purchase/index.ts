import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const URL = Deno.env.get("SUPABASE_URL") || "";
const ANON = Deno.env.get("SUPABASE_ANON_KEY") || "";
const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
const BAZAAR_SECRET = Deno.env.get("CAFEBAZAAR_PISHKHAN_API_SECRET") || "";
const PACKAGE_NAME = "com.fluttergo.alishams_mobile";
const VALIDATE_URL = "https://pardakht.cafebazaar.ir/devapi/v2/api/validate/";
const ADMIN_URL = "https://alishams.ir/admin-panel.html#codmcp";
const ORIGINS = new Set(["https://alishams.ir", "https://www.alishams.ir"]);

const PACKAGES: Record<string, { cp: number; base: number; fee: number; total: number }> = {
  alishams_codm_cp_80: { cp: 80, base: 279000, fee: 20000, total: 299000 },
  alishams_codm_cp_160: { cp: 160, base: 555000, fee: 39000, total: 594000 },
  alishams_codm_cp_240: { cp: 240, base: 835000, fee: 58000, total: 893000 },
  alishams_codm_cp_320: { cp: 320, base: 1120000, fee: 78000, total: 1198000 },
  alishams_codm_cp_420: { cp: 420, base: 1750000, fee: 123000, total: 1873000 },
  alishams_codm_cp_880: { cp: 880, base: 3500000, fee: 245000, total: 3745000 },
  alishams_codm_cp_2400: { cp: 2400, base: 8750000, fee: 613000, total: 9363000 },
  alishams_codm_cp_5000: { cp: 5000, base: 17500000, fee: 1225000, total: 18725000 },
  alishams_codm_cp_10800: { cp: 10800, base: 35900000, fee: 2513000, total: 38413000 },
};

const headers = (origin: string) => ({
  "Access-Control-Allow-Origin": ORIGINS.has(origin) ? origin : "https://alishams.ir",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
  "Content-Type": "application/json; charset=utf-8",
  "Cache-Control": "no-store",
});
const reply = (data: unknown, status: number, origin: string) =>
  new Response(JSON.stringify(data), { status, headers: headers(origin) });
const clean = (v: unknown, n: number) => String(v ?? "").trim().slice(0, n);
const safe = (v: unknown, n: number) =>
  clean(v, n).replace(/[<>&]/g, c => ({ "<": "‹", ">": "›", "&": "＆" }[c] || c));
const b64 = (b: Uint8Array) => btoa(String.fromCharCode(...b));

async function encryptSecret(value: string) {
  const material = new TextEncoder().encode(SERVICE + "|alishams-codm-account-credentials-v1");
  const raw = await crypto.subtle.digest("SHA-256", material);
  const key = await crypto.subtle.importKey("raw", raw, { name: "AES-GCM" }, false, ["encrypt"]);
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const cipher = await crypto.subtle.encrypt({ name: "AES-GCM", iv }, key, new TextEncoder().encode(value));
  return { ciphertext: b64(new Uint8Array(cipher)), iv: b64(iv) };
}

async function validatePurchase(productId: string, token: string) {
  if (!BAZAAR_SECRET) throw new Error("Bazaar API secret is not configured.");
  const url = VALIDATE_URL + encodeURIComponent(PACKAGE_NAME) + "/inapp/" +
    encodeURIComponent(productId) + "/purchases/" + encodeURIComponent(token) + "/";
  const response = await fetch(url, {
    headers: { "CAFEBAZAAR-PISHKHAN-API-SECRET": BAZAAR_SECRET, "Accept": "application/json" },
  });
  const raw = await response.text();
  let data: Record<string, unknown> = {};
  try { const parsed = JSON.parse(raw); if (parsed && typeof parsed === "object") data = parsed; } catch { /* invalid API response */ }
  return { response, data };
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin") || "";
  if (req.method === "OPTIONS") return new Response("ok", { headers: headers(origin) });
  if (req.method !== "POST") return reply({ ok: false, error: "Method not allowed." }, 405, origin);
  if (origin && !ORIGINS.has(origin)) return reply({ ok: false, error: "Origin not allowed." }, 403, origin);

  try {
    if (!URL || !ANON || !SERVICE) return reply({ ok: false, error: "سرویس سفارش موقتاً در دسترس نیست." }, 503, origin);
    if (!BAZAAR_SECRET) return reply({ ok: false, error: "تنظیمات امن بازار در سرور ثبت نشده است." }, 503, origin);

    const jwt = (req.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "");
    if (!jwt) return reply({ ok: false, error: "برای ادامه وارد حساب کاربری شو." }, 401, origin);
    const auth = createClient(URL, ANON, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: authData, error: authError } = await auth.auth.getUser(jwt);
    const user = authData?.user;
    if (authError || !user?.id) return reply({ ok: false, error: "نشست کاربری معتبر نیست." }, 401, origin);
    if (!user.email_confirmed_at) return reply({ ok: false, error: "ابتدا ایمیل حساب کاربری را تأیید کن." }, 403, origin);

    const body = await req.json().catch(() => ({}));
    const productId = clean(body.product_id, 100);
    const purchaseToken = clean(body.purchase_token, 4096);
    const developerPayload = clean(body.developer_payload, 200);
    const expectedPayload = "codm:" + user.id;
    const pack = PACKAGES[productId];
    if (!pack) return reply({ ok: false, error: "شناسه بسته CP معتبر نیست." }, 400, origin);
    if (purchaseToken.length < 8) return reply({ ok: false, error: "توکن خرید معتبر نیست." }, 400, origin);
    if (developerPayload !== expectedPayload) return reply({ ok: false, error: "این خرید به حساب فعلی تعلق ندارد." }, 403, origin);

    const fullName = clean(body.full_name, 120);
    const phone = clean(body.phone, 40);
    const uid = clean(body.player_uid, 40);
    const region = clean(body.region, 30) || "Global";
    const accountEmail = clean(body.game_account_email, 254).toLowerCase();
    const accountName = clean(body.game_account_name, 100);
    const accountLevel = Number(body.game_account_level);
    const accountPassword = String(body.game_account_password ?? "").slice(0, 256);
    const twoFactor = body.two_factor_enabled === true || String(body.two_factor_enabled) === "true";
    const otpReady = body.customer_online_for_otp === true || String(body.customer_online_for_otp) === "true";
    const accountConsent = body.account_access_consent === true || String(body.account_access_consent) === "true";

    if (fullName.length < 2 || phone.length < 7 || !/^\S+@\S+\.\S+$/.test(accountEmail) ||
        accountName.length < 2 || !Number.isInteger(accountLevel) || accountLevel < 1 ||
        accountLevel > 5000 || accountPassword.length < 4) {
      return reply({ ok: false, error: "اطلاعات نام، تماس و اکانت بازی را کامل و صحیح وارد کن." }, 400, origin);
    }
    if (twoFactor && !otpReady) return reply({ ok: false, error: "برای اکانت دومرحله‌ای باید هنگام دریافت کد در دسترس باشی." }, 400, origin);
    if (!accountConsent) return reply({ ok: false, error: "تأیید اجازه دسترسی موقت به اکانت الزامی است." }, 400, origin);

    const db = createClient(URL, SERVICE, { auth: { persistSession: false, autoRefreshToken: false } });
    let { data: purchase, error: purchaseError } = await db.from("codm_cp_bazaar_purchases")
      .select("*").eq("purchase_token", purchaseToken).maybeSingle();
    if (purchaseError) throw purchaseError;

    if (!purchase) {
      const inserted = await db.from("codm_cp_bazaar_purchases").insert({
        user_id: user.id, purchase_token: purchaseToken, product_id: productId,
        order_id: crypto.randomUUID(), status: "pending",
      }).select("*").single();
      if (inserted.error) {
        if (inserted.error.code !== "23505") throw inserted.error;
        const retry = await db.from("codm_cp_bazaar_purchases").select("*")
          .eq("purchase_token", purchaseToken).maybeSingle();
        if (retry.error || !retry.data) throw retry.error || new Error("Purchase record not found.");
        purchase = retry.data;
      } else purchase = inserted.data;
    }

    if (purchase.user_id !== user.id || purchase.product_id !== productId) {
      return reply({ ok: false, error: "این توکن قبلاً برای خرید دیگری استفاده شده است." }, 409, origin);
    }

    const { response: validationResponse, data: verification } = await validatePurchase(productId, purchaseToken);
    if (!validationResponse.ok) {
      if (String(verification.error || "") === "not_found") {
        return reply({ ok: false, error: "بازار این خرید را تأیید نکرد." }, 409, origin);
      }
      console.error("Bazaar validation failed:", validationResponse.status, verification.error);
      return reply({ ok: false, error: "تأیید پرداخت از بازار ناموفق بود. دوباره تلاش کن." }, 503, origin);
    }
    if (Number(verification.purchaseState) !== 0) return reply({ ok: false, error: "خرید در بازار لغو یا بازپرداخت شده است." }, 409, origin);
    if (String(verification.developerPayload || "") !== expectedPayload) {
      return reply({ ok: false, error: "مالکیت خرید با حساب کاربری مطابقت ندارد." }, 403, origin);
    }
    if (verification.productId && String(verification.productId) !== productId) {
      return reply({ ok: false, error: "شناسه محصول تأییدشده با سفارش مطابقت ندارد." }, 409, origin);
    }

    const existingOrder = await db.from("codm_cp_orders").select("id,package_cp,total_price,status,payment_status,payment_provider,created_at")
      .eq("id", purchase.order_id).maybeSingle();
    if (existingOrder.error) throw existingOrder.error;
    if (existingOrder.data) {
      if (purchase.status !== "completed") {
        await db.from("codm_cp_bazaar_purchases").update({ status: "completed", updated_at: new Date().toISOString() }).eq("id", purchase.id);
      }
      return reply({ ok: true, already_registered: true, order: existingOrder.data }, 200, origin);
    }

    const encrypted = await encryptSecret(accountPassword);
    const now = new Date().toISOString();
    const { data: order, error: orderError } = await db.from("codm_cp_orders").insert({
      id: purchase.order_id,
      user_id: user.id,
      customer_name: fullName,
      customer_email: user.email,
      phone,
      player_uid: uid,
      player_name: accountName,
      region,
      game_account_email: accountEmail,
      game_account_name: accountName,
      game_account_level: accountLevel,
      game_account_password_ciphertext: encrypted.ciphertext,
      game_account_password_iv: encrypted.iv,
      two_factor_enabled: twoFactor,
      customer_online_for_otp: otpReady,
      account_access_consent: accountConsent,
      package_cp: pack.cp,
      base_price: pack.base,
      supply_fee: pack.fee,
      total_price: pack.total,
      payment_provider: "cafebazaar",
      transaction_ref: "BAZAAR:" + clean(verification.orderId || purchaseToken, 140),
      payment_date: now,
      receipt_path: "",
      receipt_mime: "",
      receipt_size: 0,
      status: "pending",
      payment_status: "verified",
    }).select("id,package_cp,base_price,supply_fee,total_price,status,payment_status,payment_provider,created_at").single();

    if (orderError) {
      const retryOrder = await db.from("codm_cp_orders").select("id,package_cp,total_price,status,payment_status,payment_provider,created_at")
        .eq("id", purchase.order_id).maybeSingle();
      if (retryOrder.error || !retryOrder.data) throw orderError;
      return reply({ ok: true, already_registered: true, order: retryOrder.data }, 200, origin);
    }

    await db.from("codm_cp_bazaar_purchases").update({ status: "completed", updated_at: now }).eq("id", purchase.id);

    let telegramSent = false;
    const bot = Deno.env.get("TELEGRAM_BOT_TOKEN");
    const chat = Deno.env.get("TELEGRAM_CHAT_ID");
    if (bot && chat) {
      try {
        const message = "🎮 سفارش جدید CP کالاف دیوتی موبایل | Alishams\n\n" +
          "👤 نام: " + safe(fullName, 120) + "\n📧 ایمیل: " + safe(user.email, 254) +
          "\n📱 تماس: " + safe(phone, 40) + "\n🆔 UID: " + safe(uid, 40) +
          "\n🎯 نام بازیکن: " + safe(accountName, 80) + "\n🌍 منطقه: " + safe(region, 30) +
          "\n📦 بسته: " + pack.cp.toLocaleString("fa-IR") + " CP" +
          "\n💳 روش پرداخت: بازار، تأیید خودکار" +
          "\n💰 مبلغ پرداختی: " + pack.total.toLocaleString("fa-IR") + " تومان" +
          "\n🕒 زمان: " + new Date(order.created_at).toLocaleString("fa-IR", { timeZone: "Asia/Tehran" }) +
          "\n\nمدیریت: " + ADMIN_URL;
        const sent = await fetch("https://api.telegram.org/bot" + bot + "/sendMessage", {
          method: "POST", headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ chat_id: chat, text: message, disable_web_page_preview: true }),
        });
        const result = await sent.json();
        telegramSent = sent.ok && result.ok === true;
      } catch (error) { console.error("Telegram notification failed:", error); }
    }
    await db.from("codm_cp_orders").update({ telegram_sent: telegramSent }).eq("id", order.id);
    return reply({ ok: true, order: { ...order, telegram_sent: telegramSent } }, 201, origin);
  } catch (error) {
    console.error("mobile-codm-bazaar-purchase", error);
    return reply({ ok: false, error: "ثبت سفارش CP ناموفق بود. دوباره تلاش کن." }, 500, origin);
  }
});
