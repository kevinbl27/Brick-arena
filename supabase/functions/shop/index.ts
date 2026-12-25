// Brick Arena – Diamanten-Shop: Bezahlfenster öffnen und Zahlung bestätigen (Stripe Checkout)
import { createClient } from "npm:@supabase/supabase-js@2";

const SITE = "https://www.brick-arena.com";
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...cors, "Content-Type": "application/json" } });

async function stripe(path: string, method = "GET", body?: URLSearchParams) {
  const key = Deno.env.get("STRIPE_SECRET_KEY");
  if (!key) throw new Error("nokey");
  const r = await fetch("https://api.stripe.com/v1/" + path, {
    method,
    headers: { Authorization: "Bearer " + key, "Content-Type": "application/x-www-form-urlencoded" },
    body: body ? body.toString() : undefined,
  });
  const j = await r.json();
  if (!r.ok) throw new Error(j?.error?.message || "stripe");
  return j;
}

async function credit(session: any) {
  if (!session || session.payment_status !== "paid") return { ok: false, err: "unpaid" };
  const uid = session.metadata?.user_id, pack = session.metadata?.pack;
  if (!uid || !pack) return { ok: false, err: "meta" };
  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { data, error } = await admin.rpc("ba_shop_credit", { uid, pack, session: session.id, cents: session.amount_total ?? null, live: !!session.livemode });
  if (error) return { ok: false, err: "db" };
  return { ok: true, diamonds: data };
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const auth = req.headers.get("Authorization") || "";
    const userDb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, { global: { headers: { Authorization: auth } } });
    const { data: u } = await userDb.auth.getUser();
    if (!u?.user) return json({ ok: false, err: "login" }, 401);
    const { data: can } = await userDb.rpc("ba_shop_can");
    if (!can) return json({ ok: false, err: "closed" }, 403);
    const b = await req.json().catch(() => ({}));

    if (b.action === "checkout") {
      const { data: p } = await userDb.from("ba_packs").select("id,stripe_price,diamonds,once").eq("id", String(b.pack || "")).maybeSingle();
      if (!p?.stripe_price) return json({ ok: false, err: "pack" }, 400);
      if (p.once) {
        const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
        const { data: had } = await admin.from("ba_purchases").select("id").eq("user_id", u.user.id).eq("ref", p.id).limit(1);
        if (had && had.length) return json({ ok: false, err: "owned" }, 409);
      }
      const q = new URLSearchParams();
      q.set("mode", "payment");
      q.set("line_items[0][price]", p.stripe_price);
      q.set("line_items[0][quantity]", "1");
      q.set("success_url", SITE + "/?shop=ok&sid={CHECKOUT_SESSION_ID}");
      q.set("cancel_url", SITE + "/?shop=cancel");
      q.set("client_reference_id", u.user.id);
      q.set("metadata[user_id]", u.user.id);
      q.set("metadata[pack]", p.id);
      q.set("payment_intent_data[metadata][user_id]", u.user.id);
      q.set("payment_intent_data[metadata][pack]", p.id);
      q.set("locale", "de");
      q.set("submit_type", "pay");
      const s = await stripe("checkout/sessions", "POST", q);
      return json({ ok: true, url: s.url });
    }

    if (b.action === "confirm") {
      const sid = String(b.sid || "");
      if (!/^cs_[A-Za-z0-9_]+$/.test(sid)) return json({ ok: false, err: "sid" }, 400);
      const s = await stripe("checkout/sessions/" + sid);
      if (s.metadata?.user_id !== u.user.id) return json({ ok: false, err: "owner" }, 403);
      return json(await credit(s));
    }
    return json({ ok: false, err: "action" }, 400);
  } catch (e) {
    return json({ ok: false, err: String((e as Error).message || e) }, 500);
  }
});
