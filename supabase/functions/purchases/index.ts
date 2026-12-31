// Word'It store sales: the RevenueCat webhook.
// RevenueCat posts every store event here:
//  - a coin pack (public.coin_packs) credits its coins once per store transaction; a refund takes them back.
//  - Remove Ads and VIP (public.entitlement_products) turn on with a purchase or renewal, and off when the
//    subscription expires or the store refunds it. A restore on another account (TRANSFER) moves them there.
// The app never reports a purchase itself, so a modified app cannot create coins or unlock VIP.
//
// Setup (once): set the function secret REVENUECAT_WEBHOOK_SECRET to a long random value,
// then in RevenueCat > Integrations > Webhooks use this function's URL and put the same
// value in the authorization header field. Deploy with JWT verification off (RevenueCat sends
// no Supabase token); without the secret the function refuses every call.
// The app must log in to RevenueCat with the Supabase user id (Purchases.logIn(userId)).
import { createClient } from 'npm:@supabase/supabase-js@2';

const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
  auth: { persistSession: false, autoRefreshToken: false },
});

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// Events that start or extend access to Remove Ads or VIP. A CANCELLATION only turns auto-renew off
// (access lasts until EXPIRATION), unless its cancel_reason is CUSTOMER_SUPPORT: a refund.
const TURNS_ON = new Set([
  'INITIAL_PURCHASE', 'RENEWAL', 'NON_RENEWING_PURCHASE', 'UNCANCELLATION',
  'SUBSCRIPTION_EXTENDED', 'TEMPORARY_ENTITLEMENT_GRANT', 'REFUND_REVERSED',
]);

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

const msToIso = (v: unknown) => (typeof v === 'number' && Number.isFinite(v) ? new Date(v).toISOString() : null);

const uuids = (v: unknown) => (Array.isArray(v) ? v : [v]).map((x) => String(x ?? '')).filter((x) => UUID.test(x));

// Constant-time comparison, so the secret cannot be guessed from response times.
async function sameSecret(given: string, expected: string): Promise<boolean> {
  const enc = new TextEncoder();
  const [a, b] = await Promise.all([
    crypto.subtle.digest('SHA-256', enc.encode(given)),
    crypto.subtle.digest('SHA-256', enc.encode(expected)),
  ]);
  const x = new Uint8Array(a);
  const y = new Uint8Array(b);
  let diff = 0;
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ y[i];
  return diff === 0;
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json(405, { error: 'Use POST.' });

  const secret = Deno.env.get('REVENUECAT_WEBHOOK_SECRET') ?? '';
  if (secret.length < 24) return json(503, { error: 'Purchases are not set up.' });
  const header = (req.headers.get('Authorization') ?? '').trim();
  const given = header.replace(/^Bearer\s+/i, '');
  if (!(await sameSecret(given, secret))) return json(401, { error: 'Unauthorized.' });

  let body: { event?: Record<string, unknown> };
  try {
    body = await req.json();
  } catch {
    return json(400, { error: 'Invalid JSON.' });
  }
  const e = body.event ?? {};
  const type = String(e.type ?? '');
  const transaction = String(e.transaction_id ?? e.id ?? '');
  const product = String(e.product_id ?? '');
  const store = e.store == null ? null : String(e.store);
  const environment = e.environment == null ? null : String(e.environment);
  const expiresAt = msToIso(e.expiration_at_ms);
  const eventAt = msToIso(e.event_timestamp_ms);
  // The player: the first Supabase user id among the RevenueCat app user ids.
  const player = [...uuids(e.app_user_id), ...uuids(e.original_app_user_id), ...uuids(e.aliases)][0] ?? null;
  // Keep only what support needs; RevenueCat events can carry more personal data.
  const event = {
    id: e.id ?? null, type, product_id: product, transaction_id: transaction, store, environment,
    app_user_id: e.app_user_id ?? null, purchased_at_ms: e.purchased_at_ms ?? null,
    expiration_at_ms: e.expiration_at_ms ?? null, event_timestamp_ms: e.event_timestamp_ms ?? null,
    cancel_reason: e.cancel_reason ?? null, expiration_reason: e.expiration_reason ?? null,
    period_type: e.period_type ?? null, price: e.price ?? null, currency: e.currency ?? null,
  };

  if (type === 'TEST') return json(200, { status: 'ok' });

  if (type === 'TRANSFER') {
    // Restore purchases on another account: RevenueCat moved the purchases from these app user ids.
    const to = uuids(e.transferred_to)[0] ?? null;
    const result = await admin.rpc('game_transfer_entitlements', {
      p_from: uuids(e.transferred_from), p_to: to, p_event_at: eventAt,
      p_event: { ...event, transferred_from: uuids(e.transferred_from), transferred_to: uuids(e.transferred_to) },
    });
    if (result.error) {
      console.error(type, result.error.message);
      return json(500, { error: 'Could not move the purchases.' });
    }
    return json(200, result.data);
  }

  // Remove Ads and VIP products are listed in public.entitlement_products; everything else is a coin pack.
  const { data: ent, error: entError } = await admin
    .from('entitlement_products').select('entitlement').eq('product_id', product).maybeSingle();
  if (entError) {
    console.error(type, entError.message);
    return json(500, { error: 'Could not read the products.' });
  }
  const refund = type === 'CANCELLATION' && String(e.cancel_reason ?? '') === 'CUSTOMER_SUPPORT';

  let result;
  if (ent) {
    if (TURNS_ON.has(type)) {
      result = await admin.rpc('game_set_entitlement', {
        p_player: player, p_product: product, p_transaction: transaction || null, p_store: store,
        p_environment: environment, p_expires_at: expiresAt, p_event_at: eventAt, p_event: event,
      });
    } else if (type === 'EXPIRATION' || refund) {
      result = await admin.rpc('game_revoke_entitlement', {
        p_player: player, p_product: product, p_reason: refund ? 'refund' : 'expired',
        p_event_at: eventAt, p_event: event,
      });
    } else {
      return json(200, { status: 'ignored', type });
    }
  } else if (type === 'NON_RENEWING_PURCHASE' || type === 'INITIAL_PURCHASE') {
    // Coin packs are consumables, which RevenueCat reports as NON_RENEWING_PURCHASE.
    if (!transaction) return json(200, { status: 'ignored', reason: 'no transaction id' });
    result = await admin.rpc('game_credit_purchase', {
      p_player: player, p_transaction: transaction, p_product: product,
      p_store: store, p_environment: environment, p_event: event,
    });
  } else if (refund) {
    // A refund granted by Apple or Google support.
    result = await admin.rpc('game_refund_purchase', { p_transaction: transaction, p_event: event });
  } else {
    return json(200, { status: 'ignored', type });
  }

  if (result.error) {
    console.error(type, result.error.message);
    // A 5xx makes RevenueCat retry later; every step is idempotent, so a retry is safe.
    return json(500, { error: 'Could not record the purchase.' });
  }
  return json(200, result.data);
});
