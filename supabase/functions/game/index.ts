// Word'It game actions: one authenticated endpoint.
// POST { op, ... }
//   start_session                                   stages, wallet, daily puzzle, quests
//   daily_status                                    wallet, daily puzzle, streak, quests
//   submit_guess   { puzzleId, guess, requestId }
//   use_hint       { puzzleId, revision, requestId, board? }
//                  board: the answer slots as shown, a letter per slot, "_" for an empty one; the hint
//                  goes to the first slot that is empty or wrong (without it, the first unrevealed letter)
//   use_shuffle    { puzzleId, tileIds, revision, requestId }
//   buy_item       { itemId, price, requestId }     price: the coin price the player saw
//   claim_quest    { questId, requestId }
//   ad_status                                       reward videos left today, Remove Ads / VIP, wallet
//   ad_reward      { kind, ref?, requestId }        after a watched reward video (see game_ad_reward in sql/1_schema.sql):
//                  kind "hints" | "shuffles" | "store_coins" | "gift" | "streak" | "vip_daily" (no ref),
//                  "double" | "word" | "skip" (ref: a puzzle id), "quest_double" (ref: a quest id)
//   delete_account { confirm: "DELETE" }            deletes the player and all their data
//   social_status                                   profile, friend code, friends, invites both ways
//   add_friend     { code }                         invites by friend code (accepts their invite if they sent one)
//   answer_invite  { code, accept }                 accept: true or false
//   remove_friend  { code }                         unfriends, or cancels an invite the player sent
//   favorite_friend { code, favorite }
//   set_profile    { displayName, avatar }          avatar 0-11
//   leaderboard    { scope }                        this week's race: "world" (cached top list) or "friends"
//   claim_comeback { requestId }                    the welcome-back gift after a long break
//   spin           { requestId, video? }            the daily wheel: the free spin, or an extra one after a video
//   achievements                                    lifetime achievements with progress
//   claim_achievement { achievementId, requestId }  pays a reached achievement once
// With game_config.ssv_required on, a video reward (ad_reward, spin with video) waits for AdMob's signed
// callback (the admob-ssv function); this function asks the database again for a few seconds meanwhile.
// The player is always the verified session user; the body never names a player.
// Other players are only ever named by display name, avatar and friend code.
// Game outcomes (solved, incorrect, empty, not_enough, ...) are HTTP 200 with a `status`;
// 4xx/5xx mean the request itself failed and can be retried with the same requestId.
// Every action is rate limited per player in the database (private.rate_limit in sql/1_schema.sql):
// over the limit the answer is HTTP 429 with a Retry-After header, and nothing was stored.
import { createClient } from 'npm:@supabase/supabase-js@2';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const json = (status: number, body: unknown, headers: Record<string, string> = {}) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json', ...headers } });

const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
  auth: { persistSession: false, autoRefreshToken: false },
});

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const PUZZLE = /^p[0-9]{3}$/;
const TILE = /^t[0-9]{2}$/;
const ID = /^[a-z][a-z0-9_]{1,31}$/;
const BOARD = /^[A-Z_]{1,32}$/;

const bad = (message: string) => json(400, { status: 'error', message });

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  if (req.method !== 'POST') return json(405, { status: 'error', message: 'Use POST.' });

  const token = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '').trim();
  if (!token) return json(401, { status: 'error', message: 'Sign in to play.' });
  const { data: auth, error: authError } = await admin.auth.getUser(token);
  if (authError || !auth?.user) {
    return json(401, { status: 'error', message: 'Your session expired. Reopen the game to continue.' });
  }
  const player = auth.user.id;

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return bad('The request was not valid JSON.');
  }

  const op = String(body.op ?? '');
  const puzzleId = String(body.puzzleId ?? '');
  const requestId = String(body.requestId ?? '');
  const revision = Number.isInteger(body.revision) ? (body.revision as number) : null;

  const needsPuzzle = op === 'submit_guess' || op === 'use_hint' || op === 'use_shuffle';
  const needsRequest = needsPuzzle || op === 'buy_item' || op === 'claim_quest' || op === 'ad_reward' ||
    op === 'claim_comeback' || op === 'spin' || op === 'claim_achievement';
  // A friend code as typed; the database cleans and checks it, and answers a bad one with a message.
  const code = String(body.code ?? '').slice(0, 32);
  if (needsPuzzle && !PUZZLE.test(puzzleId)) return bad('Unknown level.');
  if (needsRequest && !UUID.test(requestId)) return bad('Missing request id.');

  // Each action is a database call that can be made again (see the 'pending' retry below).
  let call: () => PromiseLike<{ data: unknown; error: { message: string; code?: string; hint?: string } | null }>;
  switch (op) {
    case 'start_session':
      call = () => admin.rpc('game_start_session', { p_player: player });
      break;
    case 'daily_status':
      call = () => admin.rpc('game_daily_status', { p_player: player });
      break;
    case 'submit_guess':
      call = () => admin.rpc('game_submit_guess', {
        p_player: player,
        p_puzzle: puzzleId,
        p_guess: String(body.guess ?? '').slice(0, 64),
        p_request: requestId,
      });
      break;
    case 'use_hint': {
      // An unreadable board is ignored: the hint then reveals the first letter not yet revealed.
      const board = String(body.board ?? '').toUpperCase();
      call = () => admin.rpc('game_use_hint', {
        p_player: player,
        p_puzzle: puzzleId,
        p_revision: revision,
        p_request: requestId,
        p_board: BOARD.test(board) ? board : null,
      });
      break;
    }
    case 'use_shuffle': {
      const tileIds = Array.isArray(body.tileIds) ? body.tileIds.map(String) : [];
      if (tileIds.length > 10 || !tileIds.every((t) => TILE.test(t))) {
        return bad('Those letters are not on this board.');
      }
      call = () => admin.rpc('game_use_shuffle', {
        p_player: player,
        p_puzzle: puzzleId,
        p_tile_ids: tileIds,
        p_revision: revision,
        p_request: requestId,
      });
      break;
    }
    case 'buy_item': {
      const itemId = String(body.itemId ?? '');
      if (!ID.test(itemId)) return bad('Unknown store item.');
      const price = Number.isInteger(body.price) ? (body.price as number) : null;
      call = () => admin.rpc('game_buy_item', { p_player: player, p_item: itemId, p_expected_price: price, p_request: requestId });
      break;
    }
    case 'claim_quest': {
      const questId = String(body.questId ?? '');
      if (!ID.test(questId)) return bad('Unknown quest.');
      call = () => admin.rpc('game_claim_quest', { p_player: player, p_quest: questId, p_request: requestId });
      break;
    }
    case 'ad_status':
      call = () => admin.rpc('game_ad_status', { p_player: player });
      break;
    case 'ad_reward': {
      const kind = String(body.kind ?? '');
      const ref = String(body.ref ?? '');
      let refArg: string | null = null;
      if (kind === 'double' || kind === 'word' || kind === 'skip') {
        if (!PUZZLE.test(ref)) return bad('Unknown level.');
        refArg = ref;
      } else if (kind === 'quest_double') {
        if (!ID.test(ref)) return bad('Unknown quest.');
        refArg = ref;
      } else if (!['hints', 'shuffles', 'store_coins', 'gift', 'streak', 'vip_daily'].includes(kind)) {
        return bad('Unknown reward.');
      }
      call = () => admin.rpc('game_ad_reward', { p_player: player, p_kind: kind, p_request: requestId, p_ref: refArg });
      break;
    }
    case 'delete_account': {
      if (body.confirm !== 'DELETE') return bad('Confirm that you want to delete your account.');
      // Deleting the auth user removes the player's inventory, progress, quests and coin history (on delete cascade).
      const { error } = await admin.auth.admin.deleteUser(player);
      if (error) {
        console.error(op, error.message);
        return json(500, { status: 'error', message: 'Your account could not be deleted. Try again.' });
      }
      return json(200, { status: 'deleted', message: 'Your account and progress were deleted.' });
    }
    case 'social_status':
      call = () => admin.rpc('game_social_status', { p_player: player });
      break;
    case 'add_friend':
      call = () => admin.rpc('game_add_friend', { p_player: player, p_code: code });
      break;
    case 'answer_invite':
      call = () => admin.rpc('game_answer_invite', { p_player: player, p_code: code, p_accept: body.accept === true });
      break;
    case 'remove_friend':
      call = () => admin.rpc('game_remove_friend', { p_player: player, p_code: code });
      break;
    case 'favorite_friend':
      call = () => admin.rpc('game_favorite_friend', { p_player: player, p_code: code, p_favorite: body.favorite === true });
      break;
    case 'set_profile': {
      const avatar = Number.isInteger(body.avatar) ? (body.avatar as number) : null;
      call = () => admin.rpc('game_set_profile', {
        p_player: player,
        p_name: String(body.displayName ?? '').slice(0, 40),
        p_avatar: avatar,
      });
      break;
    }
    case 'leaderboard':
      call = () => admin.rpc('game_leaderboard', { p_player: player, p_scope: body.scope === 'friends' ? 'friends' : 'world' });
      break;
    case 'claim_comeback':
      call = () => admin.rpc('game_claim_comeback', { p_player: player, p_request: requestId });
      break;
    case 'spin':
      call = () => admin.rpc('game_spin', { p_player: player, p_request: requestId, p_video: body.video === true });
      break;
    case 'achievements':
      call = () => admin.rpc('game_achievements', { p_player: player });
      break;
    case 'claim_achievement': {
      const achievementId = String(body.achievementId ?? '');
      if (!ID.test(achievementId)) return bad('Unknown achievement.');
      call = () => admin.rpc('game_claim_achievement', {
        p_player: player,
        p_achievement: achievementId,
        p_request: requestId,
      });
      break;
    }
    default:
      return bad('Unknown action.');
  }

  let { data, error } = await call();
  // A video reward waiting for AdMob's server-side verification answers 'pending' and stores nothing,
  // so asking again with the same request id is safe. Google's callback usually lands within seconds.
  for (let tries = 0; tries < 4 && !error && (op === 'ad_reward' || op === 'spin') &&
    (data as { status?: string } | null)?.status === 'pending'; tries++) {
    await new Promise((resolve) => setTimeout(resolve, 1500));
    ({ data, error } = await call());
  }
  if (error) {
    // Over the player's rate limit for this action: the hint holds the seconds until it resets.
    if (error.code === 'PT429') {
      const wait = Math.min(86400, Math.max(1, Number.parseInt(error.hint ?? '', 10) || 60));
      console.warn(op, 'rate limited');
      return json(429, {
        status: 'rate_limited',
        message: 'Too many tries in a short time. Wait a moment, then try again.',
        retryAfter: wait,
      }, { 'Retry-After': String(wait) });
    }
    console.error(op, error.message);
    return json(500, { status: 'error', message: 'The game server could not save that. Try again.' });
  }
  return json(200, data);
});
