// AdMob rewarded-ad server-side verification (SSV) callback. Deploy with verify_jwt OFF: Google calls it.
// In AdMob: Apps > your app > Ad units > the rewarded unit > Server-side verification, set the callback URL
//   https://<project-ref>.supabase.co/functions/v1/admob-ssv
// Google signs every callback. This function checks the signature against Google's published keys, then
// records the reward (private.ssv_rewards) for the player id the app sent as user_id and the request id it
// sent as custom_data (see the custom action showRewardedAd). With game_config.ssv_required = true the game
// pays a video reward only once its callback is recorded; with false (the default) callbacks are only kept.
// Answers: 200 when the signature is valid (recorded or not), 400 for a malformed call, 403 for a bad signature.
import { createClient } from 'npm:@supabase/supabase-js@2';

const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
  auth: { persistSession: false, autoRefreshToken: false },
});

// --- verify begin (tests/ssv/verify_test.mjs runs this part on its own)
const KEYS_URL = 'https://www.gstatic.com/admob/reward/verifier-keys.json';
const KEY_TTL_MS = 6 * 60 * 60 * 1000;
let keyCache: { at: number; keys: Map<string, CryptoKey> } | null = null;

// Google's verifier keys by key id, cached for a few hours. refresh: fetch again (a key id was unknown).
async function googleKeys(refresh: boolean): Promise<Map<string, CryptoKey>> {
  if (!refresh && keyCache && Date.now() - keyCache.at < KEY_TTL_MS) return keyCache.keys;
  const res = await fetch(KEYS_URL);
  if (!res.ok) throw new Error(`verifier keys: HTTP ${res.status}`);
  const body = (await res.json()) as { keys?: { keyId: number | string; base64: string }[] };
  const keys = new Map<string, CryptoKey>();
  for (const k of body.keys ?? []) {
    const spki = Uint8Array.from(atob(k.base64), (c) => c.charCodeAt(0));
    keys.set(String(k.keyId),
      await crypto.subtle.importKey('spki', spki, { name: 'ECDSA', namedCurve: 'P-256' }, false, ['verify']));
  }
  keyCache = { at: Date.now(), keys };
  return keys;
}

function fromBase64Url(text: string): Uint8Array {
  const b64 = text.replace(/-/g, '+').replace(/_/g, '/');
  return Uint8Array.from(atob(b64 + '==='.slice((b64.length + 3) % 4)), (c) => c.charCodeAt(0));
}

// An ASN.1 DER ECDSA signature, SEQUENCE { INTEGER r, INTEGER s }, as the 64-byte r||s that WebCrypto checks.
function derToRaw(der: Uint8Array): Uint8Array | null {
  let i = 0;
  if (der[i++] !== 0x30) return null;
  let seqLen = der[i++];
  if (seqLen & 0x80) {
    const n = seqLen & 0x7f;
    seqLen = 0;
    for (let k = 0; k < n; k++) seqLen = (seqLen << 8) | der[i++];
  }
  if (i + seqLen !== der.length) return null;
  const raw = new Uint8Array(64);
  for (let part = 0; part < 2; part++) {
    if (der[i++] !== 0x02) return null;
    let len = der[i++];
    let start = i;
    i += len;
    if (i > der.length) return null;
    while (len > 32 && der[start] === 0) {
      start++;
      len--;
    }
    if (len > 32) return null;
    raw.set(der.subarray(start, start + len), part * 32 + (32 - len));
  }
  return raw;
}

// Checks a callback's raw query string (no leading '?'). Google signs everything before '&signature=';
// signature and key_id are always the last two parameters.
async function verifyCallback(
  rawQuery: string,
  keysFor: (refresh: boolean) => Promise<Map<string, CryptoKey>> = googleKeys,
): Promise<'ok' | 'malformed' | 'unknown_key' | 'bad_signature'> {
  const at = rawQuery.indexOf('&signature=');
  if (at <= 0) return 'malformed';
  const params = new URLSearchParams(rawQuery);
  const signature = params.get('signature') ?? '';
  const keyId = params.get('key_id') ?? '';
  if (!signature || !/^[0-9]{1,20}$/.test(keyId)) return 'malformed';
  let key = (await keysFor(false)).get(keyId);
  if (!key) key = (await keysFor(true)).get(keyId);
  if (!key) return 'unknown_key';
  let der: Uint8Array;
  try {
    der = fromBase64Url(signature);
  } catch {
    return 'malformed';
  }
  const raw = derToRaw(der);
  if (!raw) return 'bad_signature';
  const ok = await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, key, raw,
    new TextEncoder().encode(rawQuery.slice(0, at)));
  return ok ? 'ok' : 'bad_signature';
}
// --- verify end

Deno.serve(async (req) => {
  if (req.method !== 'GET') return new Response('Use GET.', { status: 405 });
  const rawQuery = new URL(req.url).search.replace(/^\?/, '');
  let result;
  try {
    result = await verifyCallback(rawQuery);
  } catch (e) {
    // Google's keys could not be read: 500 makes AdMob send the callback again later.
    console.error('ssv keys', String(e));
    return new Response('Try again later.', { status: 500 });
  }
  if (result === 'malformed' || result === 'unknown_key') return new Response('Not a reward callback.', { status: 400 });
  if (result !== 'ok') return new Response('Bad signature.', { status: 403 });

  const params = new URLSearchParams(rawQuery);
  const amount = Number.parseInt(params.get('reward_amount') ?? '', 10);
  const { data, error } = await admin.rpc('game_record_ssv', {
    p_transaction: params.get('transaction_id') ?? '',
    p_user: params.get('user_id') ?? '',
    p_custom: params.get('custom_data') ?? '',
    p_ad_unit: params.get('ad_unit') ?? '',
    p_item: params.get('reward_item') ?? '',
    p_amount: Number.isFinite(amount) ? amount : null,
  });
  if (error) {
    console.error('ssv record', error.message);
    return new Response('Try again later.', { status: 500 });
  }
  return new Response(String(data ?? 'ok'), { status: 200 });
});
