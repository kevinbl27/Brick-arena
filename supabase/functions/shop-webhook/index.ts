// Brick Arena – Stripe meldet eine fertige Zahlung. Wir glauben der Nachricht nicht blind,
// sondern holen die Checkout-Session selbst bei Stripe ab und schreiben erst dann Diamanten gut.
import { createClient } from "npm:@supabase/supabase-js@2";

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("ok");
  try {
    const ev = await req.json();
    const t = ev?.type || "";
    if (t !== "checkout.session.completed" && t !== "checkout.session.async_payment_succeeded") return new Response("ignored");
    const sid = ev?.data?.object?.id || "";
    if (!/^cs_[A-Za-z0-9_]+$/.test(sid)) return new Response("bad", { status: 400 });
    const key = Deno.env.get("STRIPE_SECRET_KEY");
    if (!key) return new Response("nokey", { status: 500 });
    const r = await fetch("https://api.stripe.com/v1/checkout/sessions/" + sid, { headers: { Authorization: "Bearer " + key } });
    if (!r.ok) return new Response("notfound", { status: 400 });
    const s = await r.json();
    if (s.payment_status !== "paid" || !s.metadata?.user_id || !s.metadata?.pack) return new Response("unpaid");
    const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    const { error } = await admin.rpc("ba_shop_credit", { uid: s.metadata.user_id, pack: s.metadata.pack, session: s.id, cents: s.amount_total ?? null, live: !!s.livemode });
    if (error) return new Response("db", { status: 500 });
    return new Response("ok");
  } catch (_e) {
    return new Response("err", { status: 500 });
  }
});
