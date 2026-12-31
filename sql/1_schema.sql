-- =============================================================================
-- Word'It | 1_schema.sql | The whole database
-- =============================================================================
-- What it does : Installs everything the Word'It game needs in your Supabase
--                project: 31 tables (17 of them in a "private" schema the app
--                can't reach, which holds the answers, the coin ledger, the
--                friends lists and the rate limits), 4 views, 26 game functions
--                and 36 helper functions, row-level security on every table,
--                read-only access for the app, a rate limit on every player
--                action, and the public storage bucket "game-images" for the
--                pictures.
-- Where to run : Supabase Dashboard > SQL Editor > New query > paste > Run.
-- Safe to run  : It runs in one transaction and checks the project first. If
--                something is wrong, it stops with a message and changes nothing.
--                You can run it again later: it adds what is missing and replaces
--                the views and functions. It never deletes players or progress.
-- Next step    : 2_levels.sql.
-- =============================================================================

begin;

do $preflight$
begin
  if current_setting('server_version_num')::integer < 150000 then
    raise exception 'Word''It needs Postgres 15 or newer, and this database runs %. Create a new Supabase project: new projects run a newer Postgres.', current_setting('server_version');
  end if;
  if to_regclass('auth.users') is null or to_regclass('storage.buckets') is null then
    raise exception 'This database has no auth.users or storage.buckets table, so it is not a Supabase project. Run this file in the SQL Editor of your Supabase project.';
  end if;
  if to_regclass('public.stages') is not null and not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'stages' and column_name = 'cover_path') then
    raise exception 'This project already has a table public.stages that is not Word''It''s. Create a new, empty Supabase project and run this file there.';
  end if;
end
$preflight$;

create schema if not exists private;
revoke all on schema private from public;
revoke all on schema private from anon, authenticated;

-- ============================================================ catalog
create table if not exists public.stages (
  id text primary key check (id ~ '^[a-z][a-z0-9_]{1,31}$'),
  title text not null check (char_length(title) between 1 and 40),
  description text not null,
  icon text not null,
  cover_path text not null,
  cover_alt text not null,
  sort_order integer not null,
  is_published boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.puzzles (
  id text primary key check (id ~ '^p[0-9]{3}$'),
  stage_id text not null references public.stages (id) on delete cascade,
  level_number integer not null check (level_number between 1 and 999),
  answer_length integer not null check (answer_length between 5 and 10),
  tile_ids text[] not null check (cardinality(tile_ids) = 10),
  tile_letters text[] not null check (
    cardinality(tile_letters) = 10 and array_to_string(tile_letters, '') ~ '^[A-Z]{10}$'
  ),
  revision integer not null default 1 check (revision >= 1),
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  unique (stage_id, level_number)
);

create table if not exists public.puzzle_clues (
  puzzle_id text not null references public.puzzles (id) on delete cascade,
  clue_order smallint not null check (clue_order in (1, 2)),
  image_path text not null,
  alt_text text not null,
  credit_name text not null,
  credit_url text not null,
  license text not null default 'Pexels License',
  primary key (puzzle_id, clue_order)
);

create table if not exists private.puzzle_solutions (
  puzzle_id text primary key references public.puzzles (id) on delete cascade,
  answer text not null check (answer ~ '^[A-Z]{5,10}$'),
  accepted_variants text[] not null default '{}',
  clue_reading text not null,
  explanation text not null
);

create table if not exists public.game_config (
  id boolean primary key default true check (id),
  starter_hints integer not null default 2 check (starter_hints between 0 and 99),
  starter_shuffles integer not null default 2 check (starter_shuffles between 0 and 99),
  stage_clear_hints integer not null default 1 check (stage_clear_hints between 0 and 99),
  stage_clear_shuffles integer not null default 1 check (stage_clear_shuffles between 0 and 99),
  image_base_url text not null,
  updated_at timestamptz not null default now()
);

-- ============================================================ players
create table if not exists public.player_inventory (
  player_id uuid primary key references auth.users (id) on delete cascade,
  hints integer not null default 0 check (hints >= 0),
  shuffles integer not null default 0 check (shuffles >= 0),
  starter_granted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.player_progress (
  id bigint generated always as identity primary key,
  player_id uuid not null references auth.users (id) on delete cascade,
  puzzle_id text not null references public.puzzles (id) on delete cascade,
  puzzle_revision integer not null,
  revealed_positions integer[] not null default '{}',
  revealed_letters text[] not null default '{}',
  attempts integer not null default 0 check (attempts >= 0),
  solved_at timestamptz,
  revision integer not null default 0 check (revision >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (player_id, puzzle_id)
);
create index if not exists player_progress_puzzle_idx on public.player_progress (puzzle_id);

create table if not exists public.player_stage_rewards (
  player_id uuid not null references auth.users (id) on delete cascade,
  stage_id text not null references public.stages (id) on delete cascade,
  hints integer not null check (hints >= 0),
  shuffles integer not null check (shuffles >= 0),
  awarded_at timestamptz not null default now(),
  primary key (player_id, stage_id)
);
create index if not exists player_stage_rewards_stage_idx on public.player_stage_rewards (stage_id);

create table if not exists private.player_requests (
  player_id uuid not null references auth.users (id) on delete cascade,
  request_id uuid not null,
  op text not null,
  puzzle_id text,
  response jsonb not null,
  created_at timestamptz not null default now(),
  primary key (player_id, request_id)
);
create index if not exists player_requests_created_idx on private.player_requests (created_at);

-- ============================================================ v2: daily puzzle, coins, store, quests, analytics
-- A 'daily' stage is a hidden pool: one of its puzzles is the daily puzzle each day.
alter table public.stages add column if not exists kind text not null default 'stage';
do $$
begin
  alter table public.stages add constraint stages_kind_check check (kind in ('stage', 'daily'));
exception when duplicate_object then null;
end $$;

alter table public.game_config
  add column if not exists starter_coins integer not null default 100 check (starter_coins between 0 and 100000),
  add column if not exists level_coins integer not null default 10 check (level_coins between 0 and 10000),
  add column if not exists no_hint_coins integer not null default 5 check (no_hint_coins between 0 and 10000),
  add column if not exists stage_clear_coins integer not null default 50 check (stage_clear_coins between 0 and 100000),
  add column if not exists daily_coins integer not null default 25 check (daily_coins between 0 and 100000),
  add column if not exists streak_bonus_coins integer not null default 5 check (streak_bonus_coins between 0 and 10000),
  add column if not exists streak_bonus_cap integer not null default 5 check (streak_bonus_cap between 0 and 365),
  -- The daily puzzle and quests turn over at midnight in this IANA time zone, e.g. 'Asia/Manila'.
  add column if not exists daily_timezone text not null default 'UTC';

alter table public.player_inventory
  add column if not exists coins integer not null default 0 check (coins >= 0),
  add column if not exists starter_coins_granted boolean not null default false,
  add column if not exists daily_streak integer not null default 0 check (daily_streak >= 0),
  add column if not exists best_streak integer not null default 0 check (best_streak >= 0),
  add column if not exists last_daily_day date;

-- Per-level play data, to find levels that are too hard (see private.puzzle_difficulty).
alter table public.player_progress
  add column if not exists wrong_guesses integer not null default 0 check (wrong_guesses >= 0),
  add column if not exists hints_used integer not null default 0 check (hints_used >= 0),
  add column if not exists shuffles_used integer not null default 0 check (shuffles_used >= 0),
  add column if not exists play_day date;
create index if not exists player_progress_player_solved_idx on public.player_progress (player_id, solved_at);

-- Coin prices of the hint and shuffle packs. The server charges these, never a price the app sends.
create table if not exists public.store_items (
  id text primary key check (id ~ '^[a-z][a-z0-9_]{1,31}$'),
  title text not null check (char_length(title) between 1 and 40),
  kind text not null check (kind in ('hints', 'shuffles')),
  quantity integer not null check (quantity between 1 and 999),
  price_coins integer not null check (price_coins between 1 and 1000000),
  sort_order integer not null default 0,
  is_active boolean not null default true
);

-- Coin packs sold for money. product_id is the App Store / Google Play product id; RevenueCat reports the sale.
create table if not exists public.coin_packs (
  product_id text primary key check (product_id ~ '^[A-Za-z0-9_.]{3,100}$'),
  title text not null check (char_length(title) between 1 and 40),
  coins integer not null check (coins between 1 and 1000000),
  price_label text not null,
  sort_order integer not null default 0,
  is_active boolean not null default true
);

create table if not exists public.daily_quest_defs (
  id text primary key check (id ~ '^[a-z][a-z0-9_]{1,31}$'),
  title text not null check (char_length(title) between 1 and 40),
  description text not null check (char_length(description) between 1 and 120),
  kind text not null check (kind in ('solve_levels', 'solve_no_hint', 'solve_daily')),
  target integer not null check (target between 1 and 100),
  coins integer not null check (coins between 1 and 100000),
  sort_order integer not null default 0,
  is_active boolean not null default true
);

create table if not exists public.player_quests (
  player_id uuid not null references auth.users (id) on delete cascade,
  day date not null,
  quest_id text not null references public.daily_quest_defs (id) on delete cascade,
  coins integer not null check (coins >= 0),
  claimed_at timestamptz not null default now(),
  primary key (player_id, day, quest_id)
);
create index if not exists player_quests_quest_idx on public.player_quests (quest_id);

-- Every coin change, at most once per ref ('solve:p001', 'daily:2026-12-30', 'buy:<request>', 'iap:<transaction>').
create table if not exists private.coin_ledger (
  id bigint generated always as identity primary key,
  player_id uuid not null references auth.users (id) on delete cascade,
  ref text not null check (char_length(ref) between 1 and 160),
  delta integer not null check (delta <> 0),
  reason text not null,
  balance_after integer not null check (balance_after >= 0),
  created_at timestamptz not null default now(),
  unique (player_id, ref)
);
create index if not exists coin_ledger_player_idx on private.coin_ledger (player_id, created_at desc);

-- Store sales reported by the RevenueCat webhook, one row per store transaction; kept after an account is deleted.
create table if not exists private.purchases (
  transaction_id text primary key check (char_length(transaction_id) between 1 and 200),
  player_id uuid references auth.users (id) on delete set null,
  product_id text not null,
  coins integer not null default 0,
  store text,
  environment text,
  status text not null check (status in ('credited', 'refunded', 'ignored')),
  note text,
  event jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists purchases_player_idx on private.purchases (player_id);

-- ============================================================ v3: rewarded video ads
-- A rewarded video gives one free hint or shuffle, up to ad_reward_daily_cap videos a day
-- (the day turns over with the daily puzzle, in game_config.daily_timezone).
alter table public.game_config
  add column if not exists ad_reward_daily_cap integer not null default 5 check (ad_reward_daily_cap between 0 and 100);

alter table public.player_inventory
  add column if not exists ad_rewards_day date,
  add column if not exists ad_rewards_used integer not null default 0 check (ad_rewards_used >= 0);

-- ============================================================ v4: more reward videos, Remove Ads and VIP
-- Every reward video is the player's choice; none plays by itself. Caps count per game day.
-- (ad_rewards_day / ad_rewards_used above are no longer used: private.reward_claims counts every video.)
alter table public.game_config
  add column if not exists ad_double_daily_cap integer not null default 3 check (ad_double_daily_cap between 0 and 100),
  add column if not exists ad_double_window_minutes integer not null default 120 check (ad_double_window_minutes between 1 and 10080),
  add column if not exists ad_word_daily_cap integer not null default 3 check (ad_word_daily_cap between 0 and 100),
  add column if not exists ad_skip_daily_cap integer not null default 1 check (ad_skip_daily_cap between 0 and 100),
  add column if not exists ad_store_coins integer not null default 20 check (ad_store_coins between 0 and 100000),
  add column if not exists ad_store_daily_cap integer not null default 3 check (ad_store_daily_cap between 0 and 100),
  add column if not exists ad_gift_hints integer not null default 1 check (ad_gift_hints between 0 and 99),
  add column if not exists ad_gift_shuffles integer not null default 1 check (ad_gift_shuffles between 0 and 99),
  add column if not exists streak_save_days integer not null default 7 check (streak_save_days between 1 and 365),
  add column if not exists vip_daily_hints integer not null default 3 check (vip_daily_hints between 0 and 99),
  add column if not exists vip_daily_shuffles integer not null default 3 check (vip_daily_shuffles between 0 and 99);

-- The streak a player lost by missing exactly one day, so a video can bring it back even after
-- they already played today's puzzle; streak_saved_on limits saves to one per streak_save_days.
alter table public.player_inventory
  add column if not exists lost_streak integer not null default 0 check (lost_streak >= 0),
  add column if not exists lost_streak_day date,
  add column if not exists streak_saved_on date;

-- Every reward the server paid after a video (or as a VIP perk), at most once per (kind, ref).
-- kind: hints, shuffles, double, double_stage, double_daily, word, skip, store_coins, quest_double, gift, streak, vip_daily.
create table if not exists private.reward_claims (
  id bigint generated always as identity primary key,
  player_id uuid not null references auth.users (id) on delete cascade,
  kind text not null check (kind ~ '^[a-z_]{2,32}$'),
  ref text not null check (char_length(ref) between 1 and 160),
  day date not null,
  request_id uuid not null,
  coins integer not null default 0,
  hints integer not null default 0,
  shuffles integer not null default 0,
  created_at timestamptz not null default now(),
  unique (player_id, kind, ref)
);
create index if not exists reward_claims_player_day_idx on private.reward_claims (player_id, day);

-- Remove Ads (one-time) and VIP (subscription), sold through Google Play and the App Store.
-- product_id is the store product id; RevenueCat reports the sale to the `purchases` function.
create table if not exists public.entitlement_products (
  product_id text primary key check (product_id ~ '^[A-Za-z0-9_.:-]{3,100}$'),
  entitlement text not null check (entitlement in ('no_ads', 'vip')),
  title text not null check (char_length(title) between 1 and 40),
  description text not null default '' check (char_length(description) <= 160),
  price_label text not null,
  sort_order integer not null default 0,
  is_active boolean not null default true
);

-- What each player owns. expires_at null: never expires (Remove Ads). VIP holds the end of the paid period.
create table if not exists private.entitlements (
  player_id uuid not null references auth.users (id) on delete cascade,
  entitlement text not null check (entitlement in ('no_ads', 'vip')),
  product_id text not null,
  transaction_id text,
  store text,
  environment text,
  expires_at timestamptz,
  revoked_at timestamptz,
  event jsonb,
  event_at timestamptz,
  updated_at timestamptz not null default now(),
  primary key (player_id, entitlement)
);

alter table private.reward_claims enable row level security;
alter table private.entitlements enable row level security;
alter table public.entitlement_products enable row level security;
revoke all on private.reward_claims, private.entitlements from public, anon, authenticated;
revoke all on public.entitlement_products from public, anon, authenticated;
grant select on public.entitlement_products to anon, authenticated;
-- The `purchases` webhook reads the catalog to tell Remove Ads and VIP apart from coin packs.
grant select on public.entitlement_products to service_role;
drop policy if exists entitlement_products_read on public.entitlement_products;
create policy entitlement_products_read on public.entitlement_products for select to anon, authenticated
  using (is_active);

-- ============================================================ row level security
alter table public.stages enable row level security;
alter table public.puzzles enable row level security;
alter table public.puzzle_clues enable row level security;
alter table public.game_config enable row level security;
alter table public.player_inventory enable row level security;
alter table public.player_progress enable row level security;
alter table public.player_stage_rewards enable row level security;
alter table private.puzzle_solutions enable row level security;
alter table private.player_requests enable row level security;

-- Explicit grants: read-only for app roles, no writes from clients at all.
revoke all on public.stages, public.puzzles, public.puzzle_clues, public.game_config,
  public.player_inventory, public.player_progress, public.player_stage_rewards
  from public, anon, authenticated;
revoke all on private.puzzle_solutions, private.player_requests from public, anon, authenticated;
grant select on public.stages, public.puzzles, public.puzzle_clues, public.game_config,
  public.player_inventory, public.player_progress, public.player_stage_rewards
  to anon, authenticated;

drop policy if exists stages_read on public.stages;
create policy stages_read on public.stages for select to anon, authenticated
  using (is_published);

drop policy if exists puzzles_read on public.puzzles;
create policy puzzles_read on public.puzzles for select to anon, authenticated
  using (is_published and exists (select 1 from public.stages s where s.id = stage_id));

drop policy if exists clues_read on public.puzzle_clues;
create policy clues_read on public.puzzle_clues for select to anon, authenticated
  using (exists (select 1 from public.puzzles p where p.id = puzzle_id));

drop policy if exists config_read on public.game_config;
create policy config_read on public.game_config for select to anon, authenticated
  using (true);

drop policy if exists inventory_read_own on public.player_inventory;
create policy inventory_read_own on public.player_inventory for select to authenticated
  using (player_id = (select auth.uid()));

drop policy if exists progress_read_own on public.player_progress;
create policy progress_read_own on public.player_progress for select to authenticated
  using (player_id = (select auth.uid()));

drop policy if exists rewards_read_own on public.player_stage_rewards;
create policy rewards_read_own on public.player_stage_rewards for select to authenticated
  using (player_id = (select auth.uid()));

-- v2 tables: the catalog is readable, a player reads only their own claims, coins move only on the server.
alter table public.store_items enable row level security;
alter table public.coin_packs enable row level security;
alter table public.daily_quest_defs enable row level security;
alter table public.player_quests enable row level security;
alter table private.coin_ledger enable row level security;
alter table private.purchases enable row level security;

revoke all on public.store_items, public.coin_packs, public.daily_quest_defs, public.player_quests
  from public, anon, authenticated;
revoke all on private.coin_ledger, private.purchases from public, anon, authenticated;
grant select on public.store_items, public.coin_packs, public.daily_quest_defs, public.player_quests
  to anon, authenticated;

drop policy if exists store_items_read on public.store_items;
create policy store_items_read on public.store_items for select to anon, authenticated
  using (is_active);

drop policy if exists coin_packs_read on public.coin_packs;
create policy coin_packs_read on public.coin_packs for select to anon, authenticated
  using (is_active);

drop policy if exists quest_defs_read on public.daily_quest_defs;
create policy quest_defs_read on public.daily_quest_defs for select to anon, authenticated
  using (is_active);

drop policy if exists player_quests_read_own on public.player_quests;
create policy player_quests_read_own on public.player_quests for select to authenticated
  using (player_id = (select auth.uid()));

-- ============================================================ per-player views (RLS of the caller applies)
drop view if exists public.puzzle_boards;
drop view if exists public.player_stages;
drop view if exists public.player_levels;
drop view if exists public.daily_today;

-- Today's daily puzzle: the daily pool turns over one puzzle a day, at midnight in game_config.daily_timezone.
create view public.daily_today with (security_invoker = true) as
with cfg as (
  select (now() at time zone c.daily_timezone)::date as day, c.daily_timezone as tz
  from public.game_config c
  where c.id
),
pool as (
  select
    p.id,
    (row_number() over (order by p.level_number) - 1)::integer as idx,
    (count(*) over ())::integer as n
  from public.puzzles p
  join public.stages s on s.id = p.stage_id
  where s.kind = 'daily' and s.is_published and p.is_published
)
select
  cfg.day,
  pool.id as puzzle_id,
  ((cfg.day + 1)::timestamp at time zone cfg.tz) as resets_at
from cfg
left join pool on pool.idx = (((cfg.day - date '2026-01-01') % pool.n) + pool.n) % pool.n;

-- A daily puzzle counts as solved only on the day it was played; only today's daily puzzle is open.
create view public.player_levels with (security_invoker = true) as
with lv as (
  select
    p.id as puzzle_id,
    p.stage_id,
    p.level_number,
    p.answer_length,
    s.kind as stage_kind,
    (pp.solved_at is not null and (s.kind <> 'daily' or pp.play_day = d.day)) as is_solved,
    pp.solved_at,
    lag(pp.solved_at is not null, 1, true) over (partition by p.stage_id order by p.level_number) as prev_solved,
    coalesce(p.id = d.puzzle_id, false) as is_today
  from public.puzzles p
  join public.stages s on s.id = p.stage_id
  left join public.daily_today d on true
  left join public.player_progress pp
    on pp.puzzle_id = p.id and pp.player_id = (select auth.uid())
)
select
  puzzle_id,
  stage_id,
  level_number,
  answer_length,
  is_solved,
  case when stage_kind = 'daily' then is_today else (is_solved or prev_solved) end as is_unlocked,
  case
    when is_solved then 'solved'
    when (case when stage_kind = 'daily' then is_today else prev_solved end) then 'available'
    else 'locked'
  end as status,
  solved_at
from lv;

create view public.player_stages with (security_invoker = true) as
select
  s.id as stage_id,
  s.title,
  s.description,
  s.icon,
  s.sort_order,
  cfg.image_base_url || s.cover_path as cover_url,
  s.cover_alt,
  count(l.puzzle_id)::integer as total_levels,
  (count(l.puzzle_id) filter (where l.is_solved))::integer as solved_levels,
  (count(l.puzzle_id) > 0 and bool_and(coalesce(l.is_solved, false))) as is_complete,
  (array_agg(l.puzzle_id order by l.level_number) filter (where l.is_unlocked and not l.is_solved))[1] as next_puzzle_id,
  (array_agg(l.level_number order by l.level_number) filter (where l.is_unlocked and not l.is_solved))[1] as next_level_number,
  (array_agg(l.puzzle_id order by l.level_number))[1] as first_puzzle_id
from public.stages s
cross join public.game_config cfg
left join public.player_levels l on l.stage_id = s.id
where s.kind = 'stage'
group by s.id, cfg.image_base_url;

create view public.puzzle_boards with (security_invoker = true) as
select
  p.id as puzzle_id,
  p.stage_id,
  p.level_number,
  p.answer_length,
  p.revision as puzzle_revision,
  p.tile_ids,
  p.tile_letters,
  s.title as stage_title,
  s.icon as stage_icon,
  cfg.image_base_url || s.cover_path as cover_url,
  cfg.image_base_url || c1.image_path as left_image_url,
  c1.alt_text as left_alt,
  cfg.image_base_url || c2.image_path as right_image_url,
  c2.alt_text as right_alt,
  coalesce(l.is_solved, false) as is_solved,
  coalesce(l.is_unlocked, false) as is_unlocked,
  coalesce(pp.revision, 0) as progress_revision,
  case when pp.puzzle_revision = p.revision and (s.kind <> 'daily' or pp.play_day = d.day)
    then pp.revealed_positions else '{}'::integer[] end as revealed_positions,
  case when pp.puzzle_revision = p.revision and (s.kind <> 'daily' or pp.play_day = d.day)
    then pp.revealed_letters else '{}'::text[] end as revealed_letters,
  coalesce(inv.hints, 0) as hints,
  coalesce(inv.shuffles, 0) as shuffles,
  (select count(*) from public.puzzles p2 where p2.stage_id = p.stage_id)::integer as stage_levels,
  case when s.kind = 'daily' then null else (select p3.id from public.puzzles p3
    where p3.stage_id = p.stage_id and p3.level_number > p.level_number
    order by p3.level_number limit 1) end as next_puzzle_id,
  s.kind as stage_kind,
  coalesce(inv.coins, 0) as coins
from public.puzzles p
join public.stages s on s.id = p.stage_id
cross join public.game_config cfg
left join public.daily_today d on true
left join public.puzzle_clues c1 on c1.puzzle_id = p.id and c1.clue_order = 1
left join public.puzzle_clues c2 on c2.puzzle_id = p.id and c2.clue_order = 2
left join public.player_levels l on l.puzzle_id = p.id
left join public.player_progress pp on pp.puzzle_id = p.id and pp.player_id = (select auth.uid())
left join public.player_inventory inv on inv.player_id = (select auth.uid());

revoke all on public.daily_today, public.player_levels, public.player_stages, public.puzzle_boards
  from public, anon, authenticated;
grant select on public.daily_today, public.player_levels, public.player_stages, public.puzzle_boards
  to anon, authenticated;

-- ============================================================ private helpers
create or replace function private.ensure_player(p_player uuid)
returns public.player_inventory
language plpgsql security definer set search_path = ''
as $$
declare
  v_inv public.player_inventory;
  v_cfg public.game_config;
begin
  select * into v_cfg from public.game_config where id;
  if not found then
    raise exception 'game_config row is missing';
  end if;

  insert into public.player_inventory (player_id, hints, shuffles, starter_granted_at)
  values (p_player, v_cfg.starter_hints, v_cfg.starter_shuffles, now())
  on conflict (player_id) do nothing;

  select * into v_inv from public.player_inventory where player_id = p_player;
  -- Welcome coins, once per player (players from before coins existed get them too).
  if not v_inv.starter_coins_granted then
    perform private.grant_coins(p_player, v_cfg.starter_coins, 'starter', 'Welcome coins');
    update public.player_inventory set starter_coins_granted = true, updated_at = now()
    where player_id = p_player
    returning * into v_inv;
  end if;
  return v_inv;
end;
$$;

-- Adds coins once per ref and writes the ledger; returns the coins added (0 when the ref was already paid).
create or replace function private.grant_coins(p_player uuid, p_amount integer, p_ref text, p_reason text)
returns integer
language plpgsql security definer set search_path = ''
as $$
declare
  v_balance integer;
begin
  if p_amount is null or p_amount <= 0 then
    return 0;
  end if;
  select coins into v_balance from public.player_inventory where player_id = p_player for update;
  if not found then
    raise exception 'player % has no inventory', p_player;
  end if;
  insert into private.coin_ledger (player_id, ref, delta, reason, balance_after)
  values (p_player, p_ref, p_amount, p_reason, v_balance + p_amount)
  on conflict (player_id, ref) do nothing;
  if not found then
    return 0;
  end if;
  update public.player_inventory set coins = v_balance + p_amount, updated_at = now()
  where player_id = p_player;
  return p_amount;
end;
$$;

-- Takes coins when the balance covers them; false when it does not (nothing changes then).
create or replace function private.spend_coins(p_player uuid, p_amount integer, p_ref text, p_reason text)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare
  v_balance integer;
begin
  if p_amount is null or p_amount <= 0 then
    raise exception 'a spend must be positive';
  end if;
  select coins into v_balance from public.player_inventory where player_id = p_player for update;
  if not found or v_balance < p_amount then
    return false;
  end if;
  insert into private.coin_ledger (player_id, ref, delta, reason, balance_after)
  values (p_player, p_ref, -p_amount, p_reason, v_balance - p_amount)
  on conflict (player_id, ref) do nothing;
  if not found then
    return false;
  end if;
  update public.player_inventory set coins = v_balance - p_amount, updated_at = now()
  where player_id = p_player;
  return true;
end;
$$;

create or replace function private.wallet(p_inv public.player_inventory)
returns jsonb
language sql immutable set search_path = ''
as $$
  select jsonb_build_object(
    'hints', coalesce(p_inv.hints, 0),
    'shuffles', coalesce(p_inv.shuffles, 0),
    'coins', coalesce(p_inv.coins, 0)
  );
$$;

-- What the player bought: Remove Ads (noAds) or VIP (vip, which removes ads too).
create or replace function private.entitlement_state(p_player uuid)
returns jsonb
language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'noAds', coalesce(bool_or(e.entitlement in ('no_ads', 'vip')), false),
    'vip', coalesce(bool_or(e.entitlement = 'vip'), false)
  )
  from private.entitlements e
  where e.player_id = p_player
    and e.revoked_at is null
    -- An hour of grace covers a renewal that the store reports a little late.
    and (e.expires_at is null or e.expires_at > now() - interval '1 hour');
$$;

-- The reward videos and perks the player can still use today, merged into game responses.
-- Each cap counts the rewards paid on this game day (it turns over with the daily puzzle).
create or replace function private.ad_state(p_inv public.player_inventory)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_cfg public.game_config;
  v_day date;
  v_ent jsonb;
  v_videos integer;
  v_doubles integer;
  v_words integer;
  v_skips integer;
  v_store integer;
  v_gifts integer;
  v_vip_claims integer;
  v_legacy integer;
  v_vip boolean;
begin
  select * into v_cfg from public.game_config where id;
  select t.day into v_day from public.daily_today t;
  v_ent := private.entitlement_state(p_inv.player_id);
  v_vip := coalesce((v_ent->>'vip')::boolean, false);
  select
    (count(*) filter (where rc.kind in ('hints', 'shuffles')))::integer,
    (count(*) filter (where rc.kind = 'double'))::integer,
    (count(*) filter (where rc.kind = 'word'))::integer,
    (count(*) filter (where rc.kind = 'skip'))::integer,
    (count(*) filter (where rc.kind = 'store_coins'))::integer,
    (count(*) filter (where rc.kind = 'gift'))::integer,
    (count(*) filter (where rc.kind = 'vip_daily'))::integer
  into v_videos, v_doubles, v_words, v_skips, v_store, v_gifts, v_vip_claims
  from private.reward_claims rc
  where rc.player_id = p_inv.player_id and rc.day = v_day;
  -- Free videos counted before v4 (the day the counter moved to reward_claims).
  v_legacy := case when p_inv.ad_rewards_day = v_day then coalesce(p_inv.ad_rewards_used, 0) else 0 end;
  return jsonb_build_object(
    'adRewardsLeft', greatest(coalesce(v_cfg.ad_reward_daily_cap, 0) - v_videos - v_legacy, 0),
    'adRewardsCap', coalesce(v_cfg.ad_reward_daily_cap, 0),
    'doubleLeft', greatest(coalesce(v_cfg.ad_double_daily_cap, 0) - v_doubles, 0),
    'wordLeft', greatest(coalesce(v_cfg.ad_word_daily_cap, 0) - v_words, 0),
    'skipLeft', greatest(coalesce(v_cfg.ad_skip_daily_cap, 0) - v_skips, 0),
    'storeCoins', coalesce(v_cfg.ad_store_coins, 0),
    'storeCoinsLeft', case when coalesce(v_cfg.ad_store_coins, 0) > 0
      then greatest(coalesce(v_cfg.ad_store_daily_cap, 0) - v_store, 0) else 0 end,
    'giftReady', v_gifts = 0 and coalesce(v_cfg.ad_gift_hints, 0) + coalesce(v_cfg.ad_gift_shuffles, 0) > 0,
    'giftHints', coalesce(v_cfg.ad_gift_hints, 0),
    'giftShuffles', coalesce(v_cfg.ad_gift_shuffles, 0),
    'noAds', coalesce((v_ent->>'noAds')::boolean, false),
    'vip', v_vip,
    'vipReady', v_vip and v_vip_claims = 0
      and coalesce(v_cfg.vip_daily_hints, 0) + coalesce(v_cfg.vip_daily_shuffles, 0) > 0,
    'vipHints', coalesce(v_cfg.vip_daily_hints, 0),
    'vipShuffles', coalesce(v_cfg.vip_daily_shuffles, 0)
  );
end;
$$;

-- Today's quests with the player's progress. Progress counts levels first solved today (game time zone).
create or replace function private.quest_list(p_player uuid)
returns jsonb
language sql stable security definer set search_path = ''
as $$
  with d as (
    select t.day, t.puzzle_id, c.daily_timezone as tz
    from public.daily_today t
    cross join public.game_config c
    where c.id
  ),
  solved as (
    select pp.puzzle_id, pp.hints_used
    from public.player_progress pp
    cross join d
    where pp.player_id = p_player
      and pp.solved_at is not null
      and (pp.solved_at at time zone d.tz)::date = d.day
  ),
  counts as (
    select
      count(*)::integer as levels,
      (count(*) filter (where hints_used = 0))::integer as no_hint,
      (count(*) filter (where puzzle_id = (select puzzle_id from d)))::integer as daily
    from solved
  ),
  q as (
    select
      qd.*,
      case qd.kind when 'solve_levels' then c.levels when 'solve_no_hint' then c.no_hint else c.daily end as done_count,
      (pq.quest_id is not null) as claimed,
      -- A video doubled this quest's reward today.
      exists (
        select 1 from private.reward_claims rc
        where rc.player_id = p_player and rc.kind = 'quest_double'
          and rc.ref = to_char((select day from d), 'YYYY-MM-DD') || ':' || qd.id
      ) as doubled
    from public.daily_quest_defs qd
    cross join counts c
    left join public.player_quests pq
      on pq.player_id = p_player and pq.quest_id = qd.id and pq.day = (select day from d)
    where qd.is_active
  )
  select coalesce(jsonb_agg(jsonb_build_object(
      'questId', q.id,
      'title', q.title,
      'description', q.description,
      'kind', q.kind,
      'target', q.target,
      'progress', least(q.done_count, q.target),
      'coins', q.coins,
      'done', q.done_count >= q.target,
      'claimed', q.claimed,
      'doubled', q.doubled
    ) order by q.sort_order, q.id), '[]'::jsonb)
  from q;
$$;

-- The daily puzzle, streak and quests, merged into game responses.
create or replace function private.daily_state(p_player uuid)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_day date;
  v_puzzle text;
  v_resets timestamptz;
  v_inv public.player_inventory;
  v_cfg public.game_config;
  v_quests jsonb;
  v_solved boolean;
  v_next_streak integer;
  v_save integer := 0;
begin
  select t.day, t.puzzle_id, t.resets_at into v_day, v_puzzle, v_resets from public.daily_today t;
  select * into v_inv from public.player_inventory where player_id = p_player;
  select * into v_cfg from public.game_config where id;
  v_quests := private.quest_list(p_player);
  -- The streak a video can save: one that broke by a single missed day (before or after today's
  -- puzzle), at most once every streak_save_days days. 0 when there is none.
  if v_inv.player_id is not null
     and coalesce(v_inv.streak_saved_on, date '1900-01-01') <= v_day - coalesce(v_cfg.streak_save_days, 7) then
    if v_inv.last_daily_day = v_day - 2 and v_inv.daily_streak >= 2 then
      v_save := v_inv.daily_streak;
    elsif v_inv.last_daily_day = v_day and v_inv.lost_streak_day = v_day and v_inv.lost_streak >= 2 then
      v_save := v_inv.lost_streak;
    end if;
  end if;
  -- The streak the next daily solve reaches, so the screen can show its reward.
  v_next_streak := case
    when v_inv.last_daily_day = v_day then coalesce(v_inv.daily_streak, 1)
    when v_inv.last_daily_day = v_day - 1 then coalesce(v_inv.daily_streak, 0) + 1
    else 1 end;
  select exists (
    select 1 from public.player_progress pp
    where pp.player_id = p_player and pp.puzzle_id = v_puzzle
      and pp.solved_at is not null and pp.play_day = v_day
  ) into v_solved;
  return jsonb_build_object(
    'dailyPuzzleId', coalesce(v_puzzle, ''),
    'dailySolved', coalesce(v_solved, false),
    'day', coalesce(to_char(v_day, 'YYYY-MM-DD'), ''),
    -- A streak lives while the last daily puzzle solved was today's or yesterday's.
    'streak', case when v_inv.last_daily_day >= v_day - 1 then v_inv.daily_streak else 0 end,
    'bestStreak', coalesce(v_inv.best_streak, 0),
    'dailyReward', coalesce(v_cfg.daily_coins, 0)
      + coalesce(v_cfg.streak_bonus_coins, 0)
        * least(greatest(v_next_streak - 1, 0), coalesce(v_cfg.streak_bonus_cap, 0)),
    'resetsInMinutes', greatest(0, ceil(extract(epoch from (v_resets - now())) / 60))::integer,
    'quests', v_quests,
    'questsReady', (
      select count(*)::integer from jsonb_array_elements(v_quests) e(q)
      where (e.q->>'done')::boolean and not (e.q->>'claimed')::boolean
    ),
    'streakSave', v_save
  ) || case when v_inv.player_id is null then '{}'::jsonb else private.ad_state(v_inv) end;
end;
$$;

-- Serializes every game action of one player and returns the stored answer of a repeated request.
create or replace function private.begin_request(p_player uuid, p_request uuid, p_op text)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_row private.player_requests;
begin
  if p_player is null then raise exception 'player is required'; end if;
  if p_request is null then raise exception 'request id is required'; end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:' || p_player::text, 0));
  select * into v_row from private.player_requests
  where player_id = p_player and request_id = p_request;
  if not found then
    return null;
  end if;
  if v_row.op <> p_op then
    return jsonb_build_object('status', 'error', 'message', 'This request id was already used for another action.');
  end if;
  return v_row.response || jsonb_build_object('replayed', true);
end;
$$;

create or replace function private.finish_request(p_player uuid, p_request uuid, p_op text, p_puzzle text, p_response jsonb)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
begin
  insert into private.player_requests (player_id, request_id, op, puzzle_id, response)
  values (p_player, p_request, p_op, p_puzzle, p_response)
  on conflict (player_id, request_id) do nothing;
  return p_response;
end;
$$;

-- The player's progress row for a puzzle, locked; revealed letters reset when the puzzle was edited.
create or replace function private.progress_row(p_player uuid, p_puzzle public.puzzles)
returns public.player_progress
language plpgsql security definer set search_path = ''
as $$
declare
  v public.player_progress;
  v_day date;
begin
  insert into public.player_progress (player_id, puzzle_id, puzzle_revision)
  values (p_player, p_puzzle.id, p_puzzle.revision)
  on conflict (player_id, puzzle_id) do nothing;

  select * into v from public.player_progress
  where player_id = p_player and puzzle_id = p_puzzle.id
  for update;

  if v.puzzle_revision <> p_puzzle.revision then
    update public.player_progress
    set puzzle_revision = p_puzzle.revision, revealed_positions = '{}', revealed_letters = '{}', updated_at = now()
    where id = v.id
    returning * into v;
  end if;

  -- A daily puzzle starts fresh each day it comes round in the pool.
  if exists (select 1 from public.stages s where s.id = p_puzzle.stage_id and s.kind = 'daily') then
    select t.day into v_day from public.daily_today t;
    if v.play_day is distinct from v_day then
      update public.player_progress
      set play_day = v_day, revealed_positions = '{}', revealed_letters = '{}', solved_at = null,
          attempts = 0, wrong_guesses = 0, hints_used = 0, shuffles_used = 0, updated_at = now()
      where id = v.id
      returning * into v;
    end if;
  end if;
  return v;
end;
$$;

-- Level 1 of a stage is open; a later level opens once the level before it is solved.
-- In the daily pool only today's daily puzzle is open.
create or replace function private.puzzle_is_available(p_player uuid, p_puzzle public.puzzles)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select coalesce(coalesce(p_puzzle.is_published, false)
    and exists (select 1 from public.stages s where s.id = p_puzzle.stage_id and s.is_published)
    and case
    when exists (select 1 from public.stages s where s.id = p_puzzle.stage_id and s.kind = 'daily')
      then coalesce(p_puzzle.id = (select t.puzzle_id from public.daily_today t), false)
    else (
      not exists (
        select 1 from public.puzzles q
        where q.stage_id = p_puzzle.stage_id and q.is_published and q.level_number < p_puzzle.level_number
      )
      or exists (
        select 1 from public.player_progress pp
        where pp.player_id = p_player and pp.puzzle_id = p_puzzle.id and pp.solved_at is not null
      )
      or exists (
        select 1 from public.player_progress pp
        where pp.player_id = p_player and pp.solved_at is not null
          and pp.puzzle_id = (
            select q.id from public.puzzles q
            where q.stage_id = p_puzzle.stage_id and q.is_published and q.level_number < p_puzzle.level_number
            order by q.level_number desc
            limit 1
          )
      )
    )
    end, false);
$$;

create or replace function private.board_state(p_prog public.player_progress, p_inv public.player_inventory)
returns jsonb
language sql immutable set search_path = ''
as $$
  select jsonb_build_object(
    'revision', coalesce(p_prog.revision, 0),
    'revealedPositions', to_jsonb(coalesce(p_prog.revealed_positions, '{}'::integer[])),
    'revealedLetters', to_jsonb(coalesce(p_prog.revealed_letters, '{}'::text[])),
    'hints', coalesce(p_inv.hints, 0),
    'shuffles', coalesce(p_inv.shuffles, 0),
    'coins', coalesce(p_inv.coins, 0)
  );
$$;

-- Every published stage with the player's progress, in carousel order.
create or replace function private.stage_summaries(p_player uuid)
returns jsonb
language sql stable security definer set search_path = ''
as $$
  with lv as (
    select
      p.id,
      p.stage_id,
      p.level_number,
      (pp.solved_at is not null) as solved,
      lag(pp.solved_at is not null, 1, true) over (partition by p.stage_id order by p.level_number) as prev_solved
    from public.puzzles p
    left join public.player_progress pp on pp.puzzle_id = p.id and pp.player_id = p_player
    where p.is_published
  )
  select coalesce(jsonb_agg(jsonb_build_object(
      'stageId', s.id,
      'title', s.title,
      'description', s.description,
      'icon', s.icon,
      'coverUrl', cfg.image_base_url || s.cover_path,
      'coverAlt', s.cover_alt,
      'totalLevels', coalesce(x.total, 0),
      'solvedLevels', coalesce(x.solved, 0),
      'isComplete', coalesce(x.total, 0) > 0 and x.solved = x.total,
      'nextPuzzleId', x.next_id,
      'nextLevelNumber', x.next_level,
      'firstPuzzleId', x.first_id
    ) order by s.sort_order), '[]'::jsonb)
  from public.stages s
  cross join public.game_config cfg
  left join lateral (
    select
      count(*)::integer as total,
      (count(*) filter (where lv.solved))::integer as solved,
      (array_agg(lv.id order by lv.level_number) filter (where not lv.solved and lv.prev_solved))[1] as next_id,
      (array_agg(lv.level_number order by lv.level_number) filter (where not lv.solved and lv.prev_solved))[1] as next_level,
      (array_agg(lv.id order by lv.level_number))[1] as first_id
    from lv
    where lv.stage_id = s.id
  ) x on true
  where s.is_published and s.kind = 'stage';
$$;

-- ============================================================ game actions (service role only)
create or replace function public.game_start_session(p_player uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_inv public.player_inventory;
  v_cfg public.game_config;
begin
  perform private.rate_limit(p_player, 'start_session');
  if p_player is null then raise exception 'player is required'; end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:' || p_player::text, 0));
  v_inv := private.ensure_player(p_player);
  perform private.ensure_profile(p_player);
  select * into v_cfg from public.game_config where id;
  -- Back after a long break (v5): a welcome-back gift waits until it is claimed; a later break replaces it.
  if v_inv.last_seen_at is not null and coalesce(v_cfg.comeback_after_hours, 0) > 0
     and v_inv.last_seen_at < now() - make_interval(hours => v_cfg.comeback_after_hours) then
    update public.player_inventory
    set comeback_from = v_inv.last_seen_at,
        comeback_hours = (extract(epoch from (now() - v_inv.last_seen_at)) / 3600)::integer,
        comeback_big = v_inv.last_seen_at < now() - make_interval(days => v_cfg.comeback_big_after_days)
    where player_id = p_player;
  end if;
  update public.player_inventory set last_seen_at = now()
  where player_id = p_player
  returning * into v_inv;
  return jsonb_build_object('status', 'ok', 'stages', private.stage_summaries(p_player))
    || private.wallet(v_inv)
    || private.daily_state(p_player)
    || private.comeback_state(v_inv)
    || private.social_badge(p_player)
    || private.extras_badge(p_player);
end;
$$;

-- The daily puzzle, streak, quests and wallet, for the Daily Quests screen.
create or replace function public.game_daily_status(p_player uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_inv public.player_inventory;
begin
  perform private.rate_limit(p_player, 'daily_status');
  if p_player is null then raise exception 'player is required'; end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:' || p_player::text, 0));
  v_inv := private.ensure_player(p_player);
  perform private.touch_seen(p_player);
  return jsonb_build_object('status', 'ok') || private.wallet(v_inv) || private.daily_state(p_player)
    || private.week_state(p_player) || private.comeback_state(v_inv) || private.social_badge(p_player)
    || private.store_state(p_player) || private.spin_state(p_player) || private.extras_badge(p_player);
end;
$$;

create or replace function public.game_submit_guess(p_player uuid, p_puzzle text, p_guess text, p_request uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_cached jsonb;
  v_pz public.puzzles;
  v_sol private.puzzle_solutions;
  v_prog public.player_progress;
  v_inv public.player_inventory;
  v_cfg public.game_config;
  v_guess text;
  v_first boolean := false;
  v_daily boolean;
  v_day date;
  v_next text;
  v_complete boolean := false;
  v_reward_hints integer := 0;
  v_reward_shuffles integer := 0;
  v_reward_coins integer := 0;
  v_stage_reward boolean := false;
  v_double integer := 0;
  v_points integer := 0;
begin
  perform private.rate_limit(p_player, 'submit_guess');
  v_cached := private.begin_request(p_player, p_request, 'submit_guess');
  if v_cached is not null then return v_cached; end if;
  v_inv := private.ensure_player(p_player);
  perform private.touch_seen(p_player);

  select * into v_pz from public.puzzles where id = p_puzzle;
  if not found then
    return private.finish_request(p_player, p_request, 'submit_guess', p_puzzle, jsonb_build_object(
      'status', 'unavailable', 'message', 'This level is no longer in the game.') || private.wallet(v_inv));
  end if;
  v_daily := exists (select 1 from public.stages s where s.id = v_pz.stage_id and s.kind = 'daily');
  if not private.puzzle_is_available(p_player, v_pz) then
    return private.finish_request(p_player, p_request, 'submit_guess', p_puzzle, jsonb_build_object(
      'status', 'unavailable',
      'message', case when v_daily
        then 'This daily puzzle has ended. Open Daily Quests for today''s puzzle.'
        else 'This level is locked. Solve the level before it first.' end)
      || private.wallet(v_inv));
  end if;

  select * into v_sol from private.puzzle_solutions where puzzle_id = v_pz.id;
  if v_sol.answer is null then
    raise exception 'puzzle % has no solution', v_pz.id;
  end if;
  v_guess := upper(regexp_replace(left(coalesce(p_guess, ''), 64), '[^A-Za-z]', '', 'g'));
  v_prog := private.progress_row(p_player, v_pz);

  if v_guess is distinct from v_sol.answer
     and not (v_guess = any (coalesce(v_sol.accepted_variants, '{}'::text[]))) then
    -- Wrong guesses count only until the level is first solved (replays do not skew the data).
    update public.player_progress
    set attempts = attempts + 1,
        wrong_guesses = wrong_guesses + case when solved_at is null then 1 else 0 end,
        updated_at = now()
    where id = v_prog.id returning * into v_prog;
    return private.finish_request(p_player, p_request, 'submit_guess', p_puzzle,
      jsonb_build_object('status', 'incorrect', 'message', 'Not quite. Tap a letter to swap it out.')
      || private.board_state(v_prog, v_inv));
  end if;

  if v_prog.solved_at is null then
    v_first := true;
    update public.player_progress
    set solved_at = now(), attempts = attempts + 1, revision = revision + 1, updated_at = now()
    where id = v_prog.id returning * into v_prog;
  end if;

  select * into v_cfg from public.game_config where id;

  if v_daily then
    -- The daily puzzle: coins plus a streak bonus, once per day.
    if v_first then
      v_day := v_prog.play_day;
      -- A streak that broke by one missed day is kept as lost_streak, so a video can bring it back today.
      update public.player_inventory
      set lost_streak = case when last_daily_day = v_day - 2 then daily_streak else lost_streak end,
          lost_streak_day = case when last_daily_day = v_day - 2 then v_day else lost_streak_day end,
          daily_streak = case
            when last_daily_day = v_day then daily_streak
            when last_daily_day = v_day - 1 then daily_streak + 1
            else 1
          end,
          last_daily_day = v_day,
          updated_at = now()
      where player_id = p_player;
      update public.player_inventory
      set best_streak = greatest(best_streak, daily_streak)
      where player_id = p_player
      returning * into v_inv;
      v_reward_coins := v_reward_coins + private.grant_coins(p_player,
        v_cfg.daily_coins
          + v_cfg.streak_bonus_coins * least(greatest(v_inv.daily_streak - 1, 0), v_cfg.streak_bonus_cap),
        'daily:' || to_char(v_day, 'YYYY-MM-DD'), 'Daily puzzle');
    end if;
  else
    select q.id into v_next from public.puzzles q
    where q.stage_id = v_pz.stage_id and q.is_published and q.level_number > v_pz.level_number
    order by q.level_number limit 1;

    select not exists (
      select 1 from public.puzzles q
      left join public.player_progress pp on pp.puzzle_id = q.id and pp.player_id = p_player
      where q.stage_id = v_pz.stage_id and q.is_published and pp.solved_at is null
    ) into v_complete;

    if v_first then
      v_reward_coins := v_reward_coins
        + private.grant_coins(p_player, v_cfg.level_coins, 'solve:' || v_pz.id, 'Solved a level');
      if v_prog.hints_used = 0 then
        v_reward_coins := v_reward_coins
          + private.grant_coins(p_player, v_cfg.no_hint_coins, 'nohint:' || v_pz.id, 'Solved without a hint');
      end if;
    end if;

    if v_first and v_complete then
      insert into public.player_stage_rewards (player_id, stage_id, hints, shuffles)
      values (p_player, v_pz.stage_id, v_cfg.stage_clear_hints, v_cfg.stage_clear_shuffles)
      on conflict (player_id, stage_id) do nothing;
      if found then
        v_stage_reward := true;
        v_reward_hints := v_cfg.stage_clear_hints;
        v_reward_shuffles := v_cfg.stage_clear_shuffles;
        update public.player_inventory
        set hints = hints + v_reward_hints, shuffles = shuffles + v_reward_shuffles, updated_at = now()
        where player_id = p_player;
        v_reward_coins := v_reward_coins
          + private.grant_coins(p_player, v_cfg.stage_clear_coins, 'stage:' || v_pz.stage_id, 'Cleared a stage');
      end if;
    end if;
  end if;

  -- Weekly race points (v5), for real first solves only: a level skipped with a video scores nothing.
  if v_first then
    if v_daily then
      v_points := coalesce(v_cfg.points_daily, 0);
    elsif not exists (
      select 1 from private.reward_claims rc
      where rc.player_id = p_player and rc.kind = 'skip' and rc.ref = v_pz.id
    ) then
      v_points := coalesce(v_cfg.points_level, 0)
        + case when v_prog.hints_used = 0 then coalesce(v_cfg.points_no_hint, 0) else 0 end;
    end if;
    perform private.add_points(p_player, v_points);
  end if;

  select * into v_inv from public.player_inventory where player_id = p_player;

  -- The coins a video would add again (game_ad_reward kind 'double'): always for the daily puzzle
  -- and the solve that clears a stage, otherwise while today's doubles last. 0: no offer.
  if v_first and v_reward_coins > 0
     and (v_daily or v_stage_reward or coalesce((private.ad_state(v_inv)->>'doubleLeft')::integer, 0) > 0) then
    v_double := v_reward_coins;
  end if;

  return private.finish_request(p_player, p_request, 'submit_guess', p_puzzle, jsonb_build_object(
    'status', 'solved',
    'firstSolve', v_first,
    'isDaily', v_daily,
    'word', v_sol.answer,
    'clueReading', v_sol.clue_reading,
    'explanation', v_sol.explanation,
    'nextPuzzleId', v_next,
    'stageComplete', v_complete,
    'reward', jsonb_build_object('hints', v_reward_hints, 'shuffles', v_reward_shuffles, 'coins', v_reward_coins),
    'doubleCoins', v_double,
    'points', v_points,
    'stages', private.stage_summaries(p_player)
  ) || private.board_state(v_prog, v_inv) || private.daily_state(p_player));
end;
$$;

-- p_board: what the answer slots show now, one letter per slot and "_" for an empty one.
-- The hint goes to the first slot, not yet revealed, that is empty or holds a wrong letter,
-- so letters the player already placed right are not wasted. With no board (an older app),
-- or when every slot is right, it reveals the first letter not yet revealed.
drop function if exists public.game_use_hint(uuid, text, integer, uuid);
create or replace function public.game_use_hint(p_player uuid, p_puzzle text, p_revision integer, p_request uuid, p_board text default null)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_cached jsonb;
  v_pz public.puzzles;
  v_sol private.puzzle_solutions;
  v_prog public.player_progress;
  v_inv public.player_inventory;
  v_pos integer;
  v_letter text;
  v_board text;
begin
  perform private.rate_limit(p_player, 'use_hint');
  v_cached := private.begin_request(p_player, p_request, 'use_hint');
  if v_cached is not null then return v_cached; end if;
  v_inv := private.ensure_player(p_player);

  select * into v_pz from public.puzzles where id = p_puzzle;
  if not found or not private.puzzle_is_available(p_player, v_pz) then
    return private.finish_request(p_player, p_request, 'use_hint', p_puzzle, jsonb_build_object(
      'status', 'unavailable', 'message', 'This level is not open right now. Go back and pick another one.')
      || private.wallet(v_inv));
  end if;

  v_prog := private.progress_row(p_player, v_pz);
  if v_prog.solved_at is not null then
    return private.finish_request(p_player, p_request, 'use_hint', p_puzzle,
      jsonb_build_object('status', 'replay', 'message', 'Hints are off when you replay a solved level.')
      || private.board_state(v_prog, v_inv));
  end if;
  if p_revision is not null and p_revision <> v_prog.revision then
    return private.finish_request(p_player, p_request, 'use_hint', p_puzzle,
      jsonb_build_object('status', 'conflict', 'message', 'This level changed on another device, so the board was refreshed.')
      || private.board_state(v_prog, v_inv));
  end if;
  if v_inv.hints <= 0 then
    return private.finish_request(p_player, p_request, 'use_hint', p_puzzle,
      jsonb_build_object('status', 'empty', 'message', 'No hints left. Clear a stage, or buy more with coins in the store.')
      || private.board_state(v_prog, v_inv));
  end if;

  select * into v_sol from private.puzzle_solutions where puzzle_id = v_pz.id;
  if v_sol.answer is null then
    raise exception 'puzzle % has no solution', v_pz.id;
  end if;
  v_board := upper(coalesce(p_board, ''));
  if v_board !~ '^[A-Z_]+$' or char_length(v_board) <> char_length(v_sol.answer) then
    v_board := null;
  end if;
  select min(g) into v_pos
  from generate_series(0, char_length(v_sol.answer) - 1) g
  where not (g = any (v_prog.revealed_positions))
    and (v_board is null or substr(v_board, g + 1, 1) <> upper(substr(v_sol.answer, g + 1, 1)));
  if v_pos is null then
    select min(g) into v_pos
    from generate_series(0, char_length(v_sol.answer) - 1) g
    where not (g = any (v_prog.revealed_positions));
  end if;
  if v_pos is null then
    return private.finish_request(p_player, p_request, 'use_hint', p_puzzle,
      jsonb_build_object('status', 'nothing_to_reveal', 'message', 'Every letter is already revealed.')
      || private.board_state(v_prog, v_inv));
  end if;

  v_letter := substr(v_sol.answer, v_pos + 1, 1);
  update public.player_progress
  set revealed_positions = array_append(revealed_positions, v_pos),
      revealed_letters = array_append(revealed_letters, v_letter),
      hints_used = hints_used + 1,
      revision = revision + 1,
      updated_at = now()
  where id = v_prog.id returning * into v_prog;
  update public.player_inventory set hints = hints - 1, updated_at = now()
  where player_id = p_player returning * into v_inv;

  return private.finish_request(p_player, p_request, 'use_hint', p_puzzle,
    jsonb_build_object('status', 'revealed', 'position', v_pos, 'letter', v_letter)
    || private.board_state(v_prog, v_inv));
end;
$$;

-- p_tile_ids: the tiles the player can still move, in the order they are shown.
create or replace function public.game_use_shuffle(p_player uuid, p_puzzle text, p_tile_ids text[], p_revision integer, p_request uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_cached jsonb;
  v_pz public.puzzles;
  v_prog public.player_progress;
  v_inv public.player_inventory;
  v_old text;
  v_new_seq text;
  v_new text[];
  i integer;
begin
  perform private.rate_limit(p_player, 'use_shuffle');
  v_cached := private.begin_request(p_player, p_request, 'use_shuffle');
  if v_cached is not null then return v_cached; end if;
  v_inv := private.ensure_player(p_player);

  select * into v_pz from public.puzzles where id = p_puzzle;
  if not found or not private.puzzle_is_available(p_player, v_pz) then
    return private.finish_request(p_player, p_request, 'use_shuffle', p_puzzle, jsonb_build_object(
      'status', 'unavailable', 'message', 'This level is not open right now. Go back and pick another one.')
      || private.wallet(v_inv));
  end if;

  v_prog := private.progress_row(p_player, v_pz);
  if v_prog.solved_at is not null then
    return private.finish_request(p_player, p_request, 'use_shuffle', p_puzzle,
      jsonb_build_object('status', 'replay', 'message', 'Shuffles are off when you replay a solved level.')
      || private.board_state(v_prog, v_inv));
  end if;
  if p_revision is not null and p_revision <> v_prog.revision then
    return private.finish_request(p_player, p_request, 'use_shuffle', p_puzzle,
      jsonb_build_object('status', 'conflict', 'message', 'This level changed on another device, so the board was refreshed.')
      || private.board_state(v_prog, v_inv));
  end if;
  if v_inv.shuffles <= 0 then
    return private.finish_request(p_player, p_request, 'use_shuffle', p_puzzle,
      jsonb_build_object('status', 'empty', 'message', 'No shuffles left. Clear a stage, or buy more with coins in the store.')
      || private.board_state(v_prog, v_inv));
  end if;
  if p_tile_ids is null
     or cardinality(p_tile_ids) <> (select count(distinct t) from unnest(p_tile_ids) t)
     or not (p_tile_ids <@ v_pz.tile_ids) then
    return private.finish_request(p_player, p_request, 'use_shuffle', p_puzzle,
      jsonb_build_object('status', 'invalid', 'message', 'Those letters are not on this board. Reopen the level and try again.')
      || private.board_state(v_prog, v_inv));
  end if;
  if (select count(distinct v_pz.tile_letters[array_position(v_pz.tile_ids, t)]) from unnest(p_tile_ids) t) < 2 then
    return private.finish_request(p_player, p_request, 'use_shuffle', p_puzzle,
      jsonb_build_object('status', 'cannot_shuffle', 'message', 'Fewer than two letters are left to shuffle.')
      || private.board_state(v_prog, v_inv));
  end if;

  select string_agg(v_pz.tile_letters[array_position(v_pz.tile_ids, t)], '' order by o)
  into v_old from unnest(p_tile_ids) with ordinality u(t, o);

  for i in 1..8 loop
    select array_agg(t order by random()) into v_new from unnest(p_tile_ids) t;
    select string_agg(v_pz.tile_letters[array_position(v_pz.tile_ids, t)], '' order by o)
    into v_new_seq from unnest(v_new) with ordinality u(t, o);
    exit when v_new_seq <> v_old;
  end loop;
  if v_new_seq = v_old then
    -- With two or more different letters, rotating by one always changes what the player sees.
    v_new := p_tile_ids[2:] || p_tile_ids[1:1];
  end if;

  update public.player_inventory set shuffles = shuffles - 1, updated_at = now()
  where player_id = p_player returning * into v_inv;
  update public.player_progress set shuffles_used = shuffles_used + 1, updated_at = now()
  where id = v_prog.id returning * into v_prog;

  return private.finish_request(p_player, p_request, 'use_shuffle', p_puzzle,
    jsonb_build_object('status', 'shuffled', 'tileOrder', to_jsonb(v_new))
    || private.board_state(v_prog, v_inv));
end;
$$;

-- Buys a hint or shuffle pack, or a bundle of both, with coins. p_expected_price is the price the player saw;
-- a changed price is refused. An item with a daily_limit (the daily deal) sells that many times a game day.
create or replace function public.game_buy_item(p_player uuid, p_item text, p_expected_price integer, p_request uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_cached jsonb;
  v_inv public.player_inventory;
  v_item public.store_items;
  v_day date;
  v_bought integer;
begin
  perform private.rate_limit(p_player, 'buy_item');
  v_cached := private.begin_request(p_player, p_request, 'buy_item');
  if v_cached is not null then return v_cached; end if;
  v_inv := private.ensure_player(p_player);
  select t.day into v_day from public.daily_today t;

  select * into v_item from public.store_items where id = p_item and is_active;
  if not found then
    return private.finish_request(p_player, p_request, 'buy_item', null, jsonb_build_object(
      'status', 'unavailable', 'message', 'That item is no longer in the store.')
      || private.wallet(v_inv) || private.store_state(p_player));
  end if;
  if p_expected_price is not null and p_expected_price <> v_item.price_coins then
    return private.finish_request(p_player, p_request, 'buy_item', null, jsonb_build_object(
      'status', 'price_changed', 'itemId', v_item.id, 'price', v_item.price_coins,
      'message', format('%s now costs %s coins. Check the price, then buy again.', v_item.title, v_item.price_coins))
      || private.wallet(v_inv) || private.store_state(p_player));
  end if;
  if v_item.daily_limit > 0 then
    select b.bought into v_bought from private.store_buys b
    where b.player_id = p_player and b.item_id = v_item.id and b.day = v_day;
    if coalesce(v_bought, 0) >= v_item.daily_limit then
      return private.finish_request(p_player, p_request, 'buy_item', null, jsonb_build_object(
        'status', 'limit', 'itemId', v_item.id, 'price', v_item.price_coins,
        'message', format('You already bought today''s %s. A new one comes tomorrow.', lower(v_item.title)))
        || private.wallet(v_inv) || private.store_state(p_player));
    end if;
  end if;
  if not private.spend_coins(p_player, v_item.price_coins, 'buy:' || p_request::text, 'Bought ' || v_item.title) then
    return private.finish_request(p_player, p_request, 'buy_item', null, jsonb_build_object(
      'status', 'not_enough', 'itemId', v_item.id, 'price', v_item.price_coins,
      'message', format('You need %s more coins. Solve levels and daily quests to earn them.',
        greatest(v_item.price_coins - v_inv.coins, 1)))
      || private.wallet(v_inv) || private.store_state(p_player));
  end if;

  update public.player_inventory
  set hints = hints + case v_item.kind when 'hints' then v_item.quantity when 'bundle' then v_item.hints else 0 end,
      shuffles = shuffles + case v_item.kind when 'shuffles' then v_item.quantity when 'bundle' then v_item.shuffles else 0 end,
      updated_at = now()
  where player_id = p_player
  returning * into v_inv;
  if v_item.daily_limit > 0 then
    insert into private.store_buys as b (player_id, item_id, day, bought)
    values (p_player, v_item.id, v_day, 1)
    on conflict (player_id, item_id, day) do update set bought = b.bought + 1;
  end if;

  return private.finish_request(p_player, p_request, 'buy_item', null, jsonb_build_object(
    'status', 'bought', 'itemId', v_item.id, 'kind', v_item.kind, 'quantity', v_item.quantity,
    'price', v_item.price_coins, 'message', format('%s added.', v_item.title),
    'reward', jsonb_build_object(
      'hints', case v_item.kind when 'hints' then v_item.quantity when 'bundle' then v_item.hints else 0 end,
      'shuffles', case v_item.kind when 'shuffles' then v_item.quantity when 'bundle' then v_item.shuffles else 0 end,
      'coins', 0))
    || private.wallet(v_inv) || private.store_state(p_player));
end;
$$;

-- Pays a finished daily quest's coins, once per quest per day.
create or replace function public.game_claim_quest(p_player uuid, p_quest text, p_request uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_cached jsonb;
  v_inv public.player_inventory;
  v_def public.daily_quest_defs;
  v_day date;
  v_quest jsonb;
  v_granted integer;
begin
  perform private.rate_limit(p_player, 'claim_quest');
  v_cached := private.begin_request(p_player, p_request, 'claim_quest');
  if v_cached is not null then return v_cached; end if;
  v_inv := private.ensure_player(p_player);
  select t.day into v_day from public.daily_today t;

  select * into v_def from public.daily_quest_defs where id = p_quest and is_active;
  if not found then
    return private.finish_request(p_player, p_request, 'claim_quest', null, jsonb_build_object(
      'status', 'unavailable', 'message', 'That quest is not on today''s list.')
      || private.wallet(v_inv) || private.daily_state(p_player));
  end if;

  select e.q into v_quest from jsonb_array_elements(private.quest_list(p_player)) e(q)
  where e.q->>'questId' = p_quest;
  if coalesce((v_quest->>'claimed')::boolean, false) then
    return private.finish_request(p_player, p_request, 'claim_quest', null, jsonb_build_object(
      'status', 'claimed_already', 'questId', v_def.id, 'message', 'You already collected this reward today.')
      || private.wallet(v_inv) || private.daily_state(p_player));
  end if;
  if not coalesce((v_quest->>'done')::boolean, false) then
    return private.finish_request(p_player, p_request, 'claim_quest', null, jsonb_build_object(
      'status', 'not_ready', 'questId', v_def.id, 'message', format('Not done yet: %s', v_def.description))
      || private.wallet(v_inv) || private.daily_state(p_player));
  end if;

  insert into public.player_quests (player_id, day, quest_id, coins)
  values (p_player, v_day, v_def.id, v_def.coins)
  on conflict (player_id, day, quest_id) do nothing;
  v_granted := private.grant_coins(p_player, v_def.coins,
    'quest:' || to_char(v_day, 'YYYY-MM-DD') || ':' || v_def.id, 'Quest: ' || v_def.title);
  select * into v_inv from public.player_inventory where player_id = p_player;

  return private.finish_request(p_player, p_request, 'claim_quest', null, jsonb_build_object(
    'status', 'claimed', 'questId', v_def.id,
    'reward', jsonb_build_object('hints', 0, 'shuffles', 0, 'coins', v_granted),
    'message', format('+%s coins', v_granted))
    || private.wallet(v_inv) || private.daily_state(p_player));
end;
$$;

-- How many rewarded videos the player may still watch today. The app asks before it plays one.
create or replace function public.game_ad_status(p_player uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_inv public.player_inventory;
begin
  perform private.rate_limit(p_player, 'ad_status');
  if p_player is null then raise exception 'player is required'; end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:' || p_player::text, 0));
  v_inv := private.ensure_player(p_player);
  return jsonb_build_object('status', 'ok') || private.wallet(v_inv) || private.ad_state(v_inv);
end;
$$;

-- Stores and returns an ad_reward answer with the player's current wallet and video counts.
create or replace function private.ad_reply(
  p_player uuid, p_request uuid, p_status text, p_kind text, p_message text, p_extra jsonb default '{}'::jsonb)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_inv public.player_inventory;
begin
  select * into v_inv from public.player_inventory where player_id = p_player;
  return private.finish_request(p_player, p_request, 'ad_reward', null,
    jsonb_build_object('status', p_status, 'kind', coalesce(p_kind, ''), 'message', p_message)
    || private.wallet(v_inv) || private.ad_state(v_inv) || coalesce(p_extra, '{}'::jsonb));
end;
$$;

-- Pays the reward of a video the ad SDK reported as watched (and the VIP bundle, which needs no video).
-- p_kind and p_ref:
--   hints | shuffles   one of each when the player ran out (ad_reward_daily_cap a day)
--   double             p_ref: a puzzle id. The coins of its first solve again: the daily puzzle once a day,
--                      the solve that cleared a stage once per stage, other levels ad_double_daily_cap a day,
--                      within ad_double_window_minutes of the solve
--   word               p_ref: an unsolved puzzle id. Shows one of the two words (ad_word_daily_cap a day)
--   skip               p_ref: an unsolved stage puzzle id. Shows every letter; the app then submits it
--   store_coins        ad_store_coins coins (ad_store_daily_cap a day)
--   quest_double       p_ref: a quest id claimed today. Its coins again
--   gift               ad_gift_hints and ad_gift_shuffles, once a day
--   streak             saves a streak broken by one missed day, once every streak_save_days days
--   vip_daily          VIP only: vip_daily_hints and vip_daily_shuffles, once a day
-- Every reward is paid at most once (private.reward_claims), and a repeated request id returns the first answer.
-- With your own ad units, turn on AdMob server-side verification (game_config.ssv_required, README.md Step 7).
drop function if exists public.game_ad_reward(uuid, text, uuid);
create or replace function public.game_ad_reward(p_player uuid, p_kind text, p_request uuid, p_ref text default null)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_cached jsonb;
  v_inv public.player_inventory;
  v_cfg public.game_config;
  v_day date;
  v_day_text text;
  v_ad jsonb;
  v_pz public.puzzles;
  v_sol private.puzzle_solutions;
  v_prog public.player_progress;
  v_daily boolean := false;
  v_kind text;
  v_ref text;
  v_coins integer := 0;
  v_hints integer := 0;
  v_shuffles integer := 0;
  v_granted integer := 0;
  v_len integer;
  v_first_word text;
  v_split integer;
  v_positions integer[];
  v_letters text[];
  v_stage_at timestamptz;
  v_quest public.player_quests;
  v_save smallint := 0;
  v_msg text;
begin
  perform private.rate_limit(p_player, 'ad_reward');
  v_cached := private.begin_request(p_player, p_request, 'ad_reward');
  if v_cached is not null then return v_cached; end if;
  v_inv := private.ensure_player(p_player);
  select * into v_cfg from public.game_config where id;
  select t.day into v_day from public.daily_today t;
  v_day_text := to_char(v_day, 'YYYY-MM-DD');
  v_ad := private.ad_state(v_inv);

  if p_kind is null or p_kind not in ('hints', 'shuffles', 'double', 'word', 'skip', 'store_coins',
      'quest_double', 'gift', 'streak', 'vip_daily') then
    return private.ad_reply(p_player, p_request, 'unavailable', p_kind, 'That reward is not available.');
  end if;

  -- v6: with game_config.ssv_required on, a video reward waits for Google's server-side verification
  -- (private.ssv_rewards, written by the admob-ssv function). 'pending' is not stored, so the same
  -- request id can ask again once the confirmation arrives. The VIP bundle needs no video.
  if p_kind <> 'vip_daily' and not private.ssv_confirmed(p_player, p_request) then
    return jsonb_build_object('status', 'pending', 'kind', p_kind,
      'message', 'Your reward is on its way. Try again in a moment.')
      || private.wallet(v_inv) || v_ad;
  end if;

  if p_kind in ('hints', 'shuffles') then
    if coalesce((v_ad->>'adRewardsLeft')::integer, 0) <= 0 then
      return private.ad_reply(p_player, p_request, 'limit', p_kind, 'You watched today''s free videos. More tomorrow.');
    end if;
    v_kind := p_kind;
    v_ref := p_request::text;
    v_hints := case when p_kind = 'hints' then 1 else 0 end;
    v_shuffles := case when p_kind = 'shuffles' then 1 else 0 end;

  elsif p_kind = 'store_coins' then
    if coalesce((v_ad->>'storeCoinsLeft')::integer, 0) <= 0 then
      return private.ad_reply(p_player, p_request, 'limit', p_kind, 'You watched today''s coin videos. More tomorrow.');
    end if;
    v_kind := p_kind;
    v_ref := p_request::text;
    v_coins := v_cfg.ad_store_coins;

  elsif p_kind = 'gift' then
    if not coalesce((v_ad->>'giftReady')::boolean, false) then
      return private.ad_reply(p_player, p_request, 'claimed_already', p_kind,
        'You opened today''s gift. A new one comes tomorrow.');
    end if;
    v_kind := p_kind;
    v_ref := v_day_text;
    v_hints := v_cfg.ad_gift_hints;
    v_shuffles := v_cfg.ad_gift_shuffles;

  elsif p_kind = 'vip_daily' then
    if not coalesce((v_ad->>'vip')::boolean, false) then
      return private.ad_reply(p_player, p_request, 'not_vip', p_kind, 'The daily bundle comes with VIP.');
    end if;
    if not coalesce((v_ad->>'vipReady')::boolean, false) then
      return private.ad_reply(p_player, p_request, 'claimed_already', p_kind,
        'You collected today''s VIP bundle. A new one comes tomorrow.');
    end if;
    v_kind := p_kind;
    v_ref := v_day_text;
    v_hints := v_cfg.vip_daily_hints;
    v_shuffles := v_cfg.vip_daily_shuffles;

  elsif p_kind = 'quest_double' then
    select * into v_quest from public.player_quests
    where player_id = p_player and day = v_day and quest_id = coalesce(p_ref, '');
    if not found or v_quest.coins <= 0 then
      return private.ad_reply(p_player, p_request, 'unavailable', p_kind,
        'Collect this quest''s reward first, then double it.', private.daily_state(p_player));
    end if;
    v_kind := p_kind;
    v_ref := v_day_text || ':' || v_quest.quest_id;
    v_coins := v_quest.coins;

  elsif p_kind = 'streak' then
    select * into v_inv from public.player_inventory where player_id = p_player for update;
    if coalesce(v_inv.streak_saved_on, date '1900-01-01') > v_day - coalesce(v_cfg.streak_save_days, 7) then
      return private.ad_reply(p_player, p_request, 'limit', p_kind,
        format('You can save a streak once every %s days.', coalesce(v_cfg.streak_save_days, 7)),
        private.daily_state(p_player));
    end if;
    if v_inv.last_daily_day = v_day - 2 and v_inv.daily_streak >= 2 then
      v_save := 1;  -- missed yesterday, today's puzzle not played yet
    elsif v_inv.last_daily_day = v_day and v_inv.lost_streak_day = v_day and v_inv.lost_streak >= 2 then
      v_save := 2;  -- missed yesterday, today's puzzle already restarted the streak
    else
      return private.ad_reply(p_player, p_request, 'unavailable', p_kind,
        'There is no streak to save right now.', private.daily_state(p_player));
    end if;
    v_kind := p_kind;
    v_ref := v_day_text;

  elsif p_kind = 'double' then
    select * into v_pz from public.puzzles where id = coalesce(p_ref, '');
    if found then
      v_daily := exists (select 1 from public.stages s where s.id = v_pz.stage_id and s.kind = 'daily');
      select * into v_prog from public.player_progress where player_id = p_player and puzzle_id = v_pz.id;
    end if;
    if v_pz.id is null or v_prog.solved_at is null then
      return private.ad_reply(p_player, p_request, 'unavailable', p_kind, 'Solve this level first.');
    end if;
    if v_daily then
      if v_prog.play_day is distinct from v_day then
        return private.ad_reply(p_player, p_request, 'unavailable', p_kind, 'This daily puzzle has ended.');
      end if;
      select l.delta into v_coins from private.coin_ledger l
      where l.player_id = p_player and l.ref = 'daily:' || v_day_text;
      v_kind := 'double_daily';
      v_ref := v_day_text;
    else
      if v_prog.solved_at < now() - make_interval(mins => coalesce(v_cfg.ad_double_window_minutes, 120)) then
        return private.ad_reply(p_player, p_request, 'unavailable', p_kind,
          'This bonus has ended. Solve a new level to double its coins.');
      end if;
      select coalesce(sum(l.delta), 0)::integer into v_coins from private.coin_ledger l
      where l.player_id = p_player and l.ref in ('solve:' || v_pz.id, 'nohint:' || v_pz.id);
      select r.awarded_at into v_stage_at from public.player_stage_rewards r
      where r.player_id = p_player and r.stage_id = v_pz.stage_id;
      if v_stage_at is not null and v_stage_at = v_prog.solved_at then
        -- This solve cleared the stage: the stage coins are doubled too, once per stage.
        v_coins := v_coins + coalesce((select l.delta from private.coin_ledger l
          where l.player_id = p_player and l.ref = 'stage:' || v_pz.stage_id), 0);
        v_kind := 'double_stage';
        v_ref := v_pz.stage_id;
      else
        if coalesce((v_ad->>'doubleLeft')::integer, 0) <= 0 then
          return private.ad_reply(p_player, p_request, 'limit', p_kind,
            'You used today''s coin doubles. More tomorrow.');
        end if;
        v_kind := 'double';
        v_ref := v_pz.id;
      end if;
    end if;
    if coalesce(v_coins, 0) <= 0 then
      return private.ad_reply(p_player, p_request, 'unavailable', p_kind, 'This level has no coins to double.');
    end if;

  else  -- word, skip
    select * into v_pz from public.puzzles where id = coalesce(p_ref, '');
    if not found or not private.puzzle_is_available(p_player, v_pz) then
      return private.ad_reply(p_player, p_request, 'unavailable', p_kind,
        'This level is not open right now. Go back and pick another one.');
    end if;
    v_daily := exists (select 1 from public.stages s where s.id = v_pz.stage_id and s.kind = 'daily');
    if p_kind = 'skip' and v_daily then
      return private.ad_reply(p_player, p_request, 'unavailable', p_kind,
        'The daily puzzle can''t be skipped. Try Reveal a word instead.');
    end if;
    v_prog := private.progress_row(p_player, v_pz);
    if v_prog.solved_at is not null then
      return private.ad_reply(p_player, p_request, 'replay', p_kind, 'You already solved this level.',
        private.board_state(v_prog, v_inv));
    end if;
    if p_kind = 'word' and coalesce((v_ad->>'wordLeft')::integer, 0) <= 0 then
      return private.ad_reply(p_player, p_request, 'limit', p_kind,
        'You used today''s word reveals. More tomorrow.', private.board_state(v_prog, v_inv));
    end if;
    if p_kind = 'skip' and coalesce((v_ad->>'skipLeft')::integer, 0) <= 0 then
      return private.ad_reply(p_player, p_request, 'limit', p_kind, 'You used today''s skip. A new one comes tomorrow.',
        private.board_state(v_prog, v_inv));
    end if;

    select * into v_sol from private.puzzle_solutions where puzzle_id = v_pz.id;
    if v_sol.answer is null then
      raise exception 'puzzle % has no solution', v_pz.id;
    end if;
    v_len := char_length(v_sol.answer);
    -- The first word is the part of clue_reading before '+' ('SUN + FLOWER' -> 3 letters), or half the answer.
    v_first_word := upper(regexp_replace(split_part(v_sol.clue_reading, '+', 1), '[^A-Za-z]', '', 'g'));
    v_split := case
      when char_length(v_first_word) between 1 and v_len - 1 and left(v_sol.answer, char_length(v_first_word)) = v_first_word
        then char_length(v_first_word)
      else ceil(v_len / 2.0)::integer end;

    select coalesce(array_agg(g order by g), '{}'::integer[]) into v_positions
    from generate_series(0, v_len - 1) g
    where not (g = any (v_prog.revealed_positions)) and (p_kind = 'skip' or g < v_split);
    if p_kind = 'word' and cardinality(v_positions) = 0 then
      -- The first word is already showing: show the second one.
      select coalesce(array_agg(g order by g), '{}'::integer[]) into v_positions
      from generate_series(v_split, v_len - 1) g
      where not (g = any (v_prog.revealed_positions));
    end if;
    if cardinality(v_positions) = 0 then
      return private.ad_reply(p_player, p_request, 'nothing_to_reveal', p_kind, 'Every letter is already revealed.',
        private.board_state(v_prog, v_inv));
    end if;
    select array_agg(substr(v_sol.answer, u.pos + 1, 1) order by u.o) into v_letters
    from unnest(v_positions) with ordinality u(pos, o);
    v_kind := p_kind;
    v_ref := v_pz.id;
  end if;

  -- Each reward once: a second claim of the same kind and ref pays nothing.
  insert into private.reward_claims (player_id, kind, ref, day, request_id, coins, hints, shuffles)
  values (p_player, v_kind, v_ref, v_day, p_request, coalesce(v_coins, 0), coalesce(v_hints, 0), coalesce(v_shuffles, 0))
  on conflict (player_id, kind, ref) do nothing;
  if not found then
    return private.ad_reply(p_player, p_request, 'claimed_already', p_kind, case
      when p_kind in ('double', 'quest_double') then 'You already doubled these coins.'
      when p_kind = 'word' then 'You already revealed a word on this level.'
      when p_kind = 'skip' then 'You already skipped this level.'
      else 'You already collected this reward.' end,
      case when p_kind in ('quest_double', 'gift', 'streak', 'vip_daily') then private.daily_state(p_player)
        when p_kind in ('word', 'skip') then private.board_state(v_prog, v_inv)
        else '{}'::jsonb end);
  end if;

  if coalesce(v_coins, 0) > 0 then
    v_granted := private.grant_coins(p_player, v_coins, 'ad:' || v_kind || ':' || v_ref, case v_kind
      when 'store_coins' then 'Video: coins'
      when 'quest_double' then 'Video: doubled quest'
      else 'Video: doubled coins' end);
  end if;
  if coalesce(v_hints, 0) > 0 or coalesce(v_shuffles, 0) > 0 then
    update public.player_inventory
    set hints = hints + coalesce(v_hints, 0), shuffles = shuffles + coalesce(v_shuffles, 0), updated_at = now()
    where player_id = p_player;
  end if;

  if v_kind = 'streak' then
    if v_save = 1 then
      update public.player_inventory
      set last_daily_day = v_day - 1, streak_saved_on = v_day, updated_at = now()
      where player_id = p_player;
    else
      update public.player_inventory
      set daily_streak = lost_streak + daily_streak,
          best_streak = greatest(best_streak, lost_streak + daily_streak),
          lost_streak_day = null, streak_saved_on = v_day, updated_at = now()
      where player_id = p_player;
    end if;
    select * into v_inv from public.player_inventory where player_id = p_player;
    return private.ad_reply(p_player, p_request, 'granted', p_kind,
      format('Your %s-day streak is safe.', v_inv.daily_streak),
      jsonb_build_object('reward', jsonb_build_object('hints', 0, 'shuffles', 0, 'coins', 0))
      || private.daily_state(p_player));
  end if;

  if v_kind in ('word', 'skip') then
    -- A revealed word counts as a hint: the level no longer pays the no-hint bonus.
    update public.player_progress
    set revealed_positions = revealed_positions || v_positions,
        revealed_letters = revealed_letters || v_letters,
        hints_used = hints_used + 1,
        revision = revision + 1,
        updated_at = now()
    where id = v_prog.id returning * into v_prog;
    select * into v_inv from public.player_inventory where player_id = p_player;
    return private.ad_reply(p_player, p_request, 'revealed', p_kind,
      case when p_kind = 'skip' then 'Every letter is revealed.' else 'A word is revealed.' end,
      private.board_state(v_prog, v_inv));
  end if;

  v_msg := case when v_granted > 0 then format('+%s coins', v_granted) else concat_ws(' and ',
    case when v_hints > 0 then format('+%s %s', v_hints, case when v_hints = 1 then 'hint' else 'hints' end) end,
    case when v_shuffles > 0 then format('+%s %s', v_shuffles, case when v_shuffles = 1 then 'shuffle' else 'shuffles' end) end)
  end;
  return private.ad_reply(p_player, p_request, 'granted', p_kind, coalesce(nullif(v_msg, ''), 'Reward added.'),
    jsonb_build_object(
      'quantity', coalesce(v_hints, 0) + coalesce(v_shuffles, 0),
      'questId', case when v_kind = 'quest_double' then v_quest.quest_id end,
      'reward', jsonb_build_object('hints', coalesce(v_hints, 0), 'shuffles', coalesce(v_shuffles, 0), 'coins', v_granted))
    || case when v_kind in ('quest_double', 'gift', 'vip_daily') then private.daily_state(p_player) else '{}'::jsonb end);
end;
$$;

-- ============================================================ Remove Ads and VIP (RevenueCat webhook only)
-- Turns Remove Ads or VIP on for a store purchase or renewal. p_expires_at: the end of the paid period
-- (ignored for Remove Ads, which never expires). p_event_at: when RevenueCat created the event; an event
-- older than the last one applied changes nothing, so a late retry can't undo a newer change.
create or replace function public.game_set_entitlement(
  p_player uuid, p_product text, p_transaction text, p_store text, p_environment text,
  p_expires_at timestamptz, p_event_at timestamptz, p_event jsonb)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_prod public.entitlement_products;
  v_old private.entitlements;
  v_row private.entitlements;
  v_expires timestamptz;
begin
  select * into v_prod from public.entitlement_products where product_id = p_product;
  if not found then
    return jsonb_build_object('status', 'ignored', 'reason', 'unknown product');
  end if;
  if p_player is null or not exists (select 1 from auth.users u where u.id = p_player) then
    return jsonb_build_object('status', 'ignored', 'reason', 'unknown player');
  end if;
  if v_prod.entitlement = 'vip' and p_expires_at is null then
    return jsonb_build_object('status', 'ignored', 'reason', 'a subscription event without an expiry');
  end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:' || p_player::text, 0));

  select * into v_old from private.entitlements where player_id = p_player and entitlement = v_prod.entitlement for update;
  if found and v_old.event_at is not null and p_event_at is not null and v_old.event_at > p_event_at then
    return jsonb_build_object('status', 'ignored', 'reason', 'an older event');
  end if;
  v_expires := case
    when v_prod.entitlement = 'no_ads' then null
    -- A renewal reported twice, or out of order, never shortens a paid period that is still running.
    when v_old.player_id is not null and v_old.revoked_at is null and v_old.expires_at > now()
      then greatest(v_old.expires_at, p_expires_at)
    else p_expires_at end;

  insert into private.entitlements as e (player_id, entitlement, product_id, transaction_id, store, environment,
    expires_at, revoked_at, event, event_at, updated_at)
  values (p_player, v_prod.entitlement, v_prod.product_id, p_transaction, p_store, p_environment,
    v_expires, null, p_event, p_event_at, now())
  on conflict (player_id, entitlement) do update set
    product_id = excluded.product_id,
    transaction_id = excluded.transaction_id,
    store = excluded.store,
    environment = excluded.environment,
    expires_at = excluded.expires_at,
    revoked_at = null,
    event = excluded.event,
    event_at = coalesce(excluded.event_at, e.event_at),
    updated_at = now()
  returning * into v_row;
  return jsonb_build_object('status', 'active', 'entitlement', v_row.entitlement, 'expiresAt', v_row.expires_at);
end;
$$;

-- Turns Remove Ads or VIP off: the subscription expired, or the store refunded the purchase.
create or replace function public.game_revoke_entitlement(
  p_player uuid, p_product text, p_reason text, p_event_at timestamptz, p_event jsonb)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_prod public.entitlement_products;
  v_old private.entitlements;
begin
  select * into v_prod from public.entitlement_products where product_id = p_product;
  if not found or p_player is null then
    return jsonb_build_object('status', 'ignored', 'reason', 'unknown product or player');
  end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:' || p_player::text, 0));
  select * into v_old from private.entitlements
  where player_id = p_player and entitlement = v_prod.entitlement for update;
  -- Only the product that is active now: an old plan expiring after a switch leaves the new one on.
  if not found or v_old.revoked_at is not null or v_old.product_id <> p_product then
    return jsonb_build_object('status', 'ignored', 'reason', 'not active');
  end if;
  if v_old.event_at is not null and p_event_at is not null and v_old.event_at > p_event_at then
    return jsonb_build_object('status', 'ignored', 'reason', 'an older event');
  end if;
  update private.entitlements
  set revoked_at = now(), event = coalesce(p_event, event), event_at = coalesce(p_event_at, event_at), updated_at = now()
  where player_id = p_player and entitlement = v_prod.entitlement;
  return jsonb_build_object('status', 'revoked', 'entitlement', v_prod.entitlement, 'reason', coalesce(p_reason, ''));
end;
$$;

-- Moves bought entitlements to the account that restored the purchase (RevenueCat TRANSFER event).
create or replace function public.game_transfer_entitlements(
  p_from uuid[], p_to uuid, p_event_at timestamptz, p_event jsonb)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_row private.entitlements;
  v_dest private.entitlements;
  v_moved integer := 0;
begin
  if p_to is null or not exists (select 1 from auth.users u where u.id = p_to) then
    return jsonb_build_object('status', 'ignored', 'reason', 'unknown player');
  end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:' || p_to::text, 0));
  for v_row in
    select * from private.entitlements e
    where e.player_id = any (coalesce(p_from, '{}'::uuid[])) and e.player_id <> p_to
      and e.revoked_at is null and (e.expires_at is null or e.expires_at > now())
    order by e.player_id, e.entitlement
    for update
  loop
    select * into v_dest from private.entitlements
    where player_id = p_to and entitlement = v_row.entitlement for update;
    insert into private.entitlements (player_id, entitlement, product_id, transaction_id, store, environment,
      expires_at, revoked_at, event, event_at, updated_at)
    values (p_to, v_row.entitlement, v_row.product_id, v_row.transaction_id, v_row.store, v_row.environment,
      v_row.expires_at, null, p_event, p_event_at, now())
    on conflict (player_id, entitlement) do update set
      product_id = excluded.product_id,
      transaction_id = excluded.transaction_id,
      store = excluded.store,
      environment = excluded.environment,
      -- Keep whichever lasts longer when the account already had one.
      expires_at = case
        when v_dest.revoked_at is null and v_dest.expires_at is null then null
        when excluded.expires_at is null then null
        when v_dest.revoked_at is null then greatest(v_dest.expires_at, excluded.expires_at)
        else excluded.expires_at end,
      revoked_at = null,
      event = excluded.event,
      event_at = excluded.event_at,
      updated_at = now();
    update private.entitlements
    set revoked_at = now(), event = p_event, event_at = p_event_at, updated_at = now()
    where player_id = v_row.player_id and entitlement = v_row.entitlement;
    v_moved := v_moved + 1;
  end loop;
  return jsonb_build_object('status', 'transferred', 'moved', v_moved);
end;
$$;

-- Credits a coin pack sold through the App Store or Google Play (called by the RevenueCat webhook).
-- Idempotent by store transaction id: a resent event changes nothing.
create or replace function public.game_credit_purchase(
  p_player uuid, p_transaction text, p_product text, p_store text, p_environment text, p_event jsonb)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_pack public.coin_packs;
  v_granted integer;
begin
  if p_transaction is null or char_length(p_transaction) = 0 then
    raise exception 'transaction id is required';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:purchase:' || p_transaction, 0));
  if exists (select 1 from private.purchases where transaction_id = p_transaction) then
    return jsonb_build_object('status', 'duplicate');
  end if;

  select * into v_pack from public.coin_packs where product_id = p_product;
  if not found then
    insert into private.purchases (transaction_id, player_id, product_id, store, environment, status, note, event)
    values (p_transaction, null, coalesce(p_product, ''), p_store, p_environment, 'ignored', 'unknown product', p_event);
    return jsonb_build_object('status', 'ignored', 'reason', 'unknown product');
  end if;
  if p_player is null or not exists (select 1 from auth.users u where u.id = p_player) then
    insert into private.purchases (transaction_id, player_id, product_id, store, environment, status, note, event)
    values (p_transaction, null, p_product, p_store, p_environment, 'ignored', 'unknown player', p_event);
    return jsonb_build_object('status', 'ignored', 'reason', 'unknown player');
  end if;

  perform pg_advisory_xact_lock(hashtextextended('wordit:' || p_player::text, 0));
  perform private.ensure_player(p_player);
  v_granted := private.grant_coins(p_player, v_pack.coins, 'iap:' || p_transaction, 'Bought ' || v_pack.title);
  insert into private.purchases (transaction_id, player_id, product_id, coins, store, environment, status, event)
  values (p_transaction, p_player, p_product, v_granted, p_store, p_environment, 'credited', p_event);
  return jsonb_build_object('status', 'credited', 'coins', v_granted);
end;
$$;

-- Takes back the coins of a refunded store purchase (never below zero).
create or replace function public.game_refund_purchase(p_transaction text, p_event jsonb)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_row private.purchases;
  v_balance integer;
  v_take integer := 0;
begin
  perform pg_advisory_xact_lock(hashtextextended('wordit:purchase:' || coalesce(p_transaction, ''), 0));
  select * into v_row from private.purchases where transaction_id = p_transaction for update;
  if not found or v_row.status <> 'credited' or v_row.player_id is null then
    return jsonb_build_object('status', 'ignored');
  end if;

  perform pg_advisory_xact_lock(hashtextextended('wordit:' || v_row.player_id::text, 0));
  select coins into v_balance from public.player_inventory where player_id = v_row.player_id for update;
  v_take := least(coalesce(v_balance, 0), v_row.coins);
  if v_take > 0 then
    insert into private.coin_ledger (player_id, ref, delta, reason, balance_after)
    values (v_row.player_id, 'refund:' || p_transaction, -v_take, 'Store refund', v_balance - v_take)
    on conflict (player_id, ref) do nothing;
    if found then
      update public.player_inventory set coins = v_balance - v_take, updated_at = now()
      where player_id = v_row.player_id;
    end if;
  end if;
  update private.purchases
  set status = 'refunded', note = format('refund took back %s coins', v_take),
      event = coalesce(p_event, event), updated_at = now()
  where transaction_id = p_transaction;
  return jsonb_build_object('status', 'refunded', 'coins', v_take);
end;
$$;

-- ============================================================ analytics (SQL editor / service role only)
-- Which levels are too hard: run `select * from private.puzzle_difficulty order by difficulty_score desc;`
-- minutes_to_solve runs from the player's first guess, hint or shuffle on the level to the solve.
drop view if exists private.puzzle_difficulty;
create view private.puzzle_difficulty as
select
  s.title as stage,
  p.level_number as level,
  p.id as puzzle_id,
  sol.answer,
  count(pp.id)::integer as players,
  count(pp.solved_at)::integer as solved,
  round(100.0 * count(pp.solved_at) / nullif(count(pp.id), 0), 1) as solve_rate_pct,
  round(avg(pp.wrong_guesses), 2) as avg_wrong_guesses,
  round(avg(pp.hints_used), 2) as avg_hints_used,
  round(avg(pp.shuffles_used), 2) as avg_shuffles_used,
  round((extract(epoch from percentile_cont(0.5) within group (order by pp.solved_at - pp.created_at)
    filter (where pp.solved_at is not null)) / 60.0)::numeric, 1) as median_minutes_to_solve,
  (count(*) filter (where pp.solved_at is null and pp.updated_at < now() - interval '1 day'))::integer as stuck_players,
  round(coalesce(avg(pp.wrong_guesses), 0) + 2 * coalesce(avg(pp.hints_used), 0)
    + 0.5 * coalesce(avg(pp.shuffles_used), 0)
    + (100 - coalesce(100.0 * count(pp.solved_at) / nullif(count(pp.id), 0), 100)) / 20.0, 2) as difficulty_score
from public.puzzles p
join public.stages s on s.id = p.stage_id
left join private.puzzle_solutions sol on sol.puzzle_id = p.id
left join public.player_progress pp on pp.puzzle_id = p.id
group by s.sort_order, s.title, p.level_number, p.id, sol.answer
order by s.sort_order, p.level_number;
revoke all on private.puzzle_difficulty from public, anon, authenticated;

-- Only the Edge Function (service role) may run game actions.
revoke all on function private.ensure_player(uuid) from public, anon, authenticated;
revoke all on function private.begin_request(uuid, uuid, text) from public, anon, authenticated;
revoke all on function private.finish_request(uuid, uuid, text, text, jsonb) from public, anon, authenticated;
revoke all on function private.progress_row(uuid, public.puzzles) from public, anon, authenticated;
revoke all on function private.puzzle_is_available(uuid, public.puzzles) from public, anon, authenticated;
revoke all on function private.board_state(public.player_progress, public.player_inventory) from public, anon, authenticated;
revoke all on function private.stage_summaries(uuid) from public, anon, authenticated;
revoke all on function public.game_start_session(uuid) from public, anon, authenticated;
revoke all on function public.game_submit_guess(uuid, text, text, uuid) from public, anon, authenticated;
revoke all on function public.game_use_hint(uuid, text, integer, uuid, text) from public, anon, authenticated;
revoke all on function public.game_use_shuffle(uuid, text, text[], integer, uuid) from public, anon, authenticated;
revoke all on function private.grant_coins(uuid, integer, text, text) from public, anon, authenticated;
revoke all on function private.spend_coins(uuid, integer, text, text) from public, anon, authenticated;
revoke all on function private.wallet(public.player_inventory) from public, anon, authenticated;
revoke all on function private.quest_list(uuid) from public, anon, authenticated;
revoke all on function private.daily_state(uuid) from public, anon, authenticated;
revoke all on function public.game_daily_status(uuid) from public, anon, authenticated;
revoke all on function public.game_buy_item(uuid, text, integer, uuid) from public, anon, authenticated;
revoke all on function public.game_claim_quest(uuid, text, uuid) from public, anon, authenticated;
revoke all on function public.game_credit_purchase(uuid, text, text, text, text, jsonb) from public, anon, authenticated;
revoke all on function public.game_refund_purchase(text, jsonb) from public, anon, authenticated;
revoke all on function private.ad_state(public.player_inventory) from public, anon, authenticated;
revoke all on function public.game_ad_status(uuid) from public, anon, authenticated;
revoke all on function public.game_ad_reward(uuid, text, uuid, text) from public, anon, authenticated;
revoke all on function private.entitlement_state(uuid) from public, anon, authenticated;
revoke all on function private.ad_reply(uuid, uuid, text, text, text, jsonb) from public, anon, authenticated;
revoke all on function public.game_set_entitlement(uuid, text, text, text, text, timestamptz, timestamptz, jsonb)
  from public, anon, authenticated;
revoke all on function public.game_revoke_entitlement(uuid, text, text, timestamptz, jsonb) from public, anon, authenticated;
revoke all on function public.game_transfer_entitlements(uuid[], uuid, timestamptz, jsonb) from public, anon, authenticated;
grant execute on function public.game_start_session(uuid) to service_role;
grant execute on function public.game_submit_guess(uuid, text, text, uuid) to service_role;
grant execute on function public.game_use_hint(uuid, text, integer, uuid, text) to service_role;
grant execute on function public.game_use_shuffle(uuid, text, text[], integer, uuid) to service_role;
grant execute on function public.game_daily_status(uuid) to service_role;
grant execute on function public.game_buy_item(uuid, text, integer, uuid) to service_role;
grant execute on function public.game_claim_quest(uuid, text, uuid) to service_role;
grant execute on function public.game_credit_purchase(uuid, text, text, text, text, jsonb) to service_role;
grant execute on function public.game_refund_purchase(text, jsonb) to service_role;
grant execute on function public.game_ad_status(uuid) to service_role;
grant execute on function public.game_ad_reward(uuid, text, uuid, text) to service_role;
grant execute on function public.game_set_entitlement(uuid, text, text, text, text, timestamptz, timestamptz, jsonb)
  to service_role;
grant execute on function public.game_revoke_entitlement(uuid, text, text, timestamptz, jsonb) to service_role;
grant execute on function public.game_transfer_entitlements(uuid[], uuid, timestamptz, jsonb) to service_role;

-- ============================================================ v5: profiles, friends, weekly race, welcome-back gift
-- Friends find each other by an 8-character friend code. Player ids never leave the server: every
-- social answer names players by display name, avatar number and friend code only.
alter table public.game_config
  -- Weekly race points: a new level solved, the extra for solving it without a hint, the daily puzzle.
  add column if not exists points_level integer not null default 10 check (points_level between 0 and 1000),
  add column if not exists points_no_hint integer not null default 5 check (points_no_hint between 0 and 1000),
  add column if not exists points_daily integer not null default 20 check (points_daily between 0 and 1000),
  -- The world list shows the top leaderboard_size players, rebuilt at most every leaderboard_cache_seconds.
  add column if not exists leaderboard_size integer not null default 50 check (leaderboard_size between 10 and 200),
  add column if not exists leaderboard_cache_seconds integer not null default 60
    check (leaderboard_cache_seconds between 0 and 3600),
  add column if not exists max_friends integer not null default 100 check (max_friends between 1 and 500),
  add column if not exists max_pending_invites integer not null default 20 check (max_pending_invites between 1 and 200),
  -- A welcome-back gift after comeback_after_hours away (0 turns it off); a bigger one after comeback_big_after_days.
  add column if not exists comeback_after_hours integer not null default 48 check (comeback_after_hours between 0 and 8760),
  add column if not exists comeback_hints integer not null default 1 check (comeback_hints between 0 and 99),
  add column if not exists comeback_shuffles integer not null default 1 check (comeback_shuffles between 0 and 99),
  add column if not exists comeback_coins integer not null default 30 check (comeback_coins between 0 and 100000),
  add column if not exists comeback_big_after_days integer not null default 7 check (comeback_big_after_days between 1 and 365),
  add column if not exists comeback_big_hints integer not null default 3 check (comeback_big_hints between 0 and 99),
  add column if not exists comeback_big_shuffles integer not null default 3 check (comeback_big_shuffles between 0 and 99),
  add column if not exists comeback_big_coins integer not null default 100 check (comeback_big_coins between 0 and 100000);

-- last_seen_at: the player's last game action (written at each session start and at most every 10 minutes after).
-- comeback_from: when the break began whose gift still waits (null: no gift waiting).
alter table public.player_inventory
  add column if not exists last_seen_at timestamptz,
  add column if not exists comeback_from timestamptz,
  add column if not exists comeback_hours integer not null default 0 check (comeback_hours >= 0),
  add column if not exists comeback_big boolean not null default false;

create table if not exists private.player_profiles (
  player_id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null check (char_length(display_name) between 2 and 16),
  avatar smallint not null default 0 check (avatar between 0 and 11),
  -- No I, O, 0 or 1, so a code read aloud or typed is never ambiguous.
  friend_code text not null unique check (friend_code ~ '^[A-HJ-NP-Z2-9]{8}$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Words a display name may not contain (case, spaces and symbols ignored), so nobody poses as the
-- game's staff. Add your own (lower-case letters and digits).
create table if not exists private.blocked_name_words (
  word text primary key check (word ~ '^[a-z0-9]{3,24}$')
);
insert into private.blocked_name_words (word) values
  ('admin'), ('administrator'), ('moderator'), ('support'), ('official'), ('staff'), ('system'),
  ('developer'), ('wordit')
on conflict (word) do nothing;

-- One row per direction. An invite is a single 'pending' row from the sender; accepting it makes
-- both rows 'accepted'. favorite is each player's own star for that friend.
create table if not exists private.friendships (
  player_id uuid not null references auth.users (id) on delete cascade,
  friend_id uuid not null references auth.users (id) on delete cascade,
  status text not null check (status in ('pending', 'accepted')),
  favorite boolean not null default false,
  created_at timestamptz not null default now(),
  accepted_at timestamptz,
  primary key (player_id, friend_id),
  check (player_id <> friend_id)
);
create index if not exists friendships_friend_idx on private.friendships (friend_id, status);

-- Weekly race points. A week starts on Monday at midnight in game_config.daily_timezone.
-- Ranks read the index below: the top list stops after leaderboard_size rows, and a player's own
-- rank counts only the rows ahead of them (at most 10,000; further back shows as 10K+).
create table if not exists private.leaderboard_weekly (
  week date not null,
  player_id uuid not null references auth.users (id) on delete cascade,
  points integer not null default 0 check (points >= 0),
  updated_at timestamptz not null default now(),
  primary key (week, player_id)
);
create index if not exists leaderboard_weekly_rank_idx on private.leaderboard_weekly (week, points desc, updated_at);
create index if not exists leaderboard_weekly_player_idx on private.leaderboard_weekly (player_id);

-- The world top list of each week, as last built (see game_leaderboard).
create table if not exists private.leaderboard_cache (
  week date primary key,
  top jsonb not null,
  computed_at timestamptz not null default now()
);

alter table private.player_profiles enable row level security;
alter table private.blocked_name_words enable row level security;
alter table private.friendships enable row level security;
alter table private.leaderboard_weekly enable row level security;
alter table private.leaderboard_cache enable row level security;
revoke all on private.player_profiles, private.blocked_name_words, private.friendships,
  private.leaderboard_weekly, private.leaderboard_cache from public, anon, authenticated;

-- A new random friend code: 8 of the 32 code characters, from the fully random bytes of a random UUID.
create or replace function private.new_friend_code()
returns text
language plpgsql volatile set search_path = ''
as $$
declare
  v_chars constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_bytes bytea := uuid_send(gen_random_uuid());
  v_code text := '';
  v_i integer;
begin
  -- Byte 6 holds the UUID version; bytes 0-5, 7 and 8 are random in their low 5 bits.
  foreach v_i in array array[0, 1, 2, 3, 4, 5, 7, 8] loop
    v_code := v_code || substr(v_chars, (get_byte(v_bytes, v_i) % 32) + 1, 1);
  end loop;
  return v_code;
end;
$$;

-- The player's profile, made on first use with a numbered name, a random avatar and a friend code.
create or replace function private.ensure_profile(p_player uuid)
returns private.player_profiles
language plpgsql security definer set search_path = ''
as $$
declare
  v private.player_profiles;
begin
  select * into v from private.player_profiles where player_id = p_player;
  if found then
    return v;
  end if;
  for attempt in 1..5 loop
    begin
      insert into private.player_profiles (player_id, display_name, avatar, friend_code)
      values (p_player, 'Player ' || lpad(floor(random() * 10000)::integer::text, 4, '0'),
              floor(random() * 12)::smallint, private.new_friend_code())
      on conflict (player_id) do nothing;
      select * into v from private.player_profiles where player_id = p_player;
      return v;
    exception when unique_violation then
      null; -- the friend code was taken (about one in a trillion): draw another
    end;
  end loop;
  raise exception 'could not make a friend code for %', p_player;
end;
$$;

create or replace function private.profile_json(p private.player_profiles)
returns jsonb
language sql immutable set search_path = ''
as $$
  select jsonb_build_object('name', coalesce(p.display_name, 'Player'), 'avatar', coalesce(p.avatar, 0),
    'code', coalesce(p.friend_code, ''));
$$;

-- A typed friend code in its stored form: capitals, no spaces or dashes ('k7qm-2xpa' -> 'K7QM2XPA').
create or replace function private.clean_code(p_code text)
returns text
language sql immutable set search_path = ''
as $$
  select upper(regexp_replace(left(coalesce(p_code, ''), 32), '[^A-Za-z0-9]', '', 'g'));
$$;

-- The Monday that starts this game week (in game_config.daily_timezone).
create or replace function private.game_week()
returns date
language sql stable security definer set search_path = ''
as $$
  select date_trunc('week', now() at time zone c.daily_timezone)::date
  from public.game_config c where c.id;
$$;

create or replace function private.add_points(p_player uuid, p_points integer)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if p_points is null or p_points <= 0 then
    return;
  end if;
  insert into private.leaderboard_weekly as l (week, player_id, points, updated_at)
  values (private.game_week(), p_player, p_points, now())
  on conflict (week, player_id) do update
    set points = l.points + excluded.points, updated_at = now();
end;
$$;

-- Notes that the player is active, at most one write every 10 minutes.
create or replace function private.touch_seen(p_player uuid)
returns void
language sql security definer set search_path = ''
as $$
  update public.player_inventory set last_seen_at = now()
  where player_id = p_player
    and (last_seen_at is null or last_seen_at < now() - interval '10 minutes');
$$;

-- The waiting welcome-back gift, merged into session answers.
create or replace function private.comeback_state(p_inv public.player_inventory)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_cfg public.game_config;
  v_big boolean := coalesce(p_inv.comeback_big, false);
  v_hints integer;
  v_shuffles integer;
  v_coins integer;
begin
  select * into v_cfg from public.game_config where id;
  v_hints := coalesce(case when v_big then v_cfg.comeback_big_hints else v_cfg.comeback_hints end, 0);
  v_shuffles := coalesce(case when v_big then v_cfg.comeback_big_shuffles else v_cfg.comeback_shuffles end, 0);
  v_coins := coalesce(case when v_big then v_cfg.comeback_big_coins else v_cfg.comeback_coins end, 0);
  return jsonb_build_object(
    'comebackReady', p_inv.comeback_from is not null and v_hints + v_shuffles + v_coins > 0,
    'comebackDays', greatest(1, coalesce(p_inv.comeback_hours, 0) / 24),
    'comebackHints', v_hints,
    'comebackShuffles', v_shuffles,
    'comebackCoins', v_coins
  );
end;
$$;

-- How many friend invites wait for the player's answer (the Friends tab badge).
create or replace function private.social_badge(p_player uuid)
returns jsonb
language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object('invitesWaiting', count(*)::integer)
  from private.friendships f
  where f.friend_id = p_player and f.status = 'pending';
$$;

-- The player's weekly race points and when the week ends.
create or replace function private.week_state(p_player uuid)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_week date := private.game_week();
  v_tz text;
  v_points integer;
begin
  select c.daily_timezone into v_tz from public.game_config c where c.id;
  select l.points into v_points from private.leaderboard_weekly l
  where l.week = v_week and l.player_id = p_player;
  return jsonb_build_object(
    'weekPoints', coalesce(v_points, 0),
    'weekEndsInMinutes', greatest(0,
      ceil(extract(epoch from (((v_week + 7)::timestamp at time zone v_tz) - now())) / 60))::integer
  );
end;
$$;

-- The player's profile, friends and invites both ways, for the Friends tab.
create or replace function private.social_state(p_player uuid)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_me private.player_profiles;
  v_cfg public.game_config;
  v_week date := private.game_week();
  v_day date;
begin
  select * into v_me from private.player_profiles where player_id = p_player;
  select * into v_cfg from public.game_config where id;
  select t.day into v_day from public.daily_today t;
  return jsonb_build_object(
    'profile', private.profile_json(v_me),
    'friends', coalesce((
      select jsonb_agg(jsonb_build_object(
          'name', p.display_name, 'avatar', p.avatar, 'code', p.friend_code, 'favorite', f.favorite,
          'points', coalesce(l.points, 0),
          'streak', case when inv.last_daily_day >= v_day - 1 then coalesce(inv.daily_streak, 0) else 0 end)
        order by f.favorite desc, coalesce(l.points, 0) desc, p.display_name)
      from private.friendships f
      join private.player_profiles p on p.player_id = f.friend_id
      left join private.leaderboard_weekly l on l.week = v_week and l.player_id = f.friend_id
      left join public.player_inventory inv on inv.player_id = f.friend_id
      where f.player_id = p_player and f.status = 'accepted'), '[]'::jsonb),
    'invites', coalesce((
      select jsonb_agg(private.profile_json(p) order by f.created_at desc)
      from private.friendships f
      join private.player_profiles p on p.player_id = f.player_id
      where f.friend_id = p_player and f.status = 'pending'), '[]'::jsonb),
    'sent', coalesce((
      select jsonb_agg(private.profile_json(p) order by f.created_at desc)
      from private.friendships f
      join private.player_profiles p on p.player_id = f.friend_id
      where f.player_id = p_player and f.status = 'pending'), '[]'::jsonb),
    'friendCount', (select count(*)::integer from private.friendships f
      where f.player_id = p_player and f.status = 'accepted'),
    'maxFriends', coalesce(v_cfg.max_friends, 100)
  ) || private.social_badge(p_player);
end;
$$;

create or replace function private.social_reply(p_player uuid, p_status text, p_message text)
returns jsonb
language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object('status', p_status, 'message', p_message) || private.social_state(p_player);
$$;

-- Accepts the invite p_them sent to p_player, when both friends lists have room.
create or replace function private.accept_invite(p_player uuid, p_them private.player_profiles, p_cfg public.game_config)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
begin
  if (select count(*) from private.friendships f
      where f.player_id = p_player and f.status = 'accepted') >= p_cfg.max_friends then
    return private.social_reply(p_player, 'limit',
      'Your friends list is full (' || p_cfg.max_friends || '). Remove a friend first.');
  end if;
  if (select count(*) from private.friendships f
      where f.player_id = p_them.player_id and f.status = 'accepted') >= p_cfg.max_friends then
    return private.social_reply(p_player, 'limit', p_them.display_name || '''s friends list is full.');
  end if;
  update private.friendships set status = 'accepted', accepted_at = now()
  where player_id = p_them.player_id and friend_id = p_player;
  insert into private.friendships (player_id, friend_id, status, accepted_at)
  values (p_player, p_them.player_id, 'accepted', now())
  on conflict (player_id, friend_id) do update set status = 'accepted', accepted_at = now();
  return private.social_reply(p_player, 'friends', 'You and ' || p_them.display_name || ' are friends now.');
end;
$$;

-- ============================================================ v5 game actions (service role only)
create or replace function public.game_social_status(p_player uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
begin
  perform private.rate_limit(p_player, 'social_status');
  if p_player is null then raise exception 'player is required'; end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:' || p_player::text, 0));
  perform private.ensure_player(p_player);
  perform private.ensure_profile(p_player);
  perform private.touch_seen(p_player);
  return jsonb_build_object('status', 'ok') || private.social_state(p_player);
end;
$$;

-- Invites the player with that friend code; when they already invited this player, it accepts instead.
create or replace function public.game_add_friend(p_player uuid, p_code text)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_cfg public.game_config;
  v_code text := private.clean_code(p_code);
  v_them private.player_profiles;
  v_mine private.friendships;
begin
  perform private.rate_limit(p_player, 'add_friend');
  if p_player is null then raise exception 'player is required'; end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:' || p_player::text, 0));
  perform private.ensure_player(p_player);
  perform private.ensure_profile(p_player);
  perform private.touch_seen(p_player);
  select * into v_cfg from public.game_config where id;
  if v_code !~ '^[A-HJ-NP-Z2-9]{8}$' then
    return private.social_reply(p_player, 'invalid', 'A friend code has 8 letters and numbers, like K7QM-2XPA.');
  end if;
  select * into v_them from private.player_profiles where friend_code = v_code;
  if not found then
    return private.social_reply(p_player, 'not_found', 'No player has that friend code. Check it and try again.');
  end if;
  if v_them.player_id = p_player then
    return private.social_reply(p_player, 'own_code', 'That is your own friend code. Share it with a friend instead.');
  end if;
  -- Serializes the two players' invites to each other.
  perform pg_advisory_xact_lock(hashtextextended('wordit:pair:'
    || least(p_player::text, v_them.player_id::text) || ':' || greatest(p_player::text, v_them.player_id::text), 0));
  select * into v_mine from private.friendships where player_id = p_player and friend_id = v_them.player_id;
  if found then
    return private.social_reply(p_player, 'already', case when v_mine.status = 'accepted'
      then 'You and ' || v_them.display_name || ' are already friends.'
      else 'Your invite to ' || v_them.display_name || ' is waiting for an answer.' end);
  end if;
  if exists (select 1 from private.friendships f
             where f.player_id = v_them.player_id and f.friend_id = p_player and f.status = 'pending') then
    return private.accept_invite(p_player, v_them, v_cfg);
  end if;
  if (select count(*) from private.friendships f
      where f.player_id = p_player and f.status = 'accepted') >= v_cfg.max_friends then
    return private.social_reply(p_player, 'limit',
      'Your friends list is full (' || v_cfg.max_friends || '). Remove a friend first.');
  end if;
  if (select count(*) from private.friendships f
      where f.player_id = p_player and f.status = 'pending') >= v_cfg.max_pending_invites then
    return private.social_reply(p_player, 'limit',
      'You have ' || v_cfg.max_pending_invites || ' invites waiting. Cancel one or wait for answers.');
  end if;
  if (select count(*) from private.friendships f
      where f.friend_id = v_them.player_id and f.status = 'pending') >= v_cfg.max_pending_invites then
    return private.social_reply(p_player, 'limit', v_them.display_name || ' has too many invites waiting. Try again later.');
  end if;
  insert into private.friendships (player_id, friend_id, status) values (p_player, v_them.player_id, 'pending');
  return private.social_reply(p_player, 'invited', 'Invite sent to ' || v_them.display_name || '.');
end;
$$;

create or replace function public.game_answer_invite(p_player uuid, p_code text, p_accept boolean)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_cfg public.game_config;
  v_them private.player_profiles;
begin
  perform private.rate_limit(p_player, 'answer_invite');
  if p_player is null then raise exception 'player is required'; end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:' || p_player::text, 0));
  perform private.ensure_player(p_player);
  perform private.ensure_profile(p_player);
  select * into v_cfg from public.game_config where id;
  select * into v_them from private.player_profiles where friend_code = private.clean_code(p_code);
  if not found or v_them.player_id = p_player then
    return private.social_reply(p_player, 'not_found', 'That invite is no longer waiting.');
  end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:pair:'
    || least(p_player::text, v_them.player_id::text) || ':' || greatest(p_player::text, v_them.player_id::text), 0));
  if not exists (select 1 from private.friendships f
                 where f.player_id = v_them.player_id and f.friend_id = p_player and f.status = 'pending') then
    return private.social_reply(p_player, 'not_found', 'That invite is no longer waiting.');
  end if;
  if coalesce(p_accept, false) then
    return private.accept_invite(p_player, v_them, v_cfg);
  end if;
  delete from private.friendships
  where player_id = v_them.player_id and friend_id = p_player and status = 'pending';
  return private.social_reply(p_player, 'declined', 'Invite from ' || v_them.display_name || ' declined.');
end;
$$;

-- Removes a friend on both sides, or cancels an invite the player sent.
create or replace function public.game_remove_friend(p_player uuid, p_code text)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_them private.player_profiles;
  v_was text;
begin
  perform private.rate_limit(p_player, 'remove_friend');
  if p_player is null then raise exception 'player is required'; end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:' || p_player::text, 0));
  perform private.ensure_profile(p_player);
  select * into v_them from private.player_profiles where friend_code = private.clean_code(p_code);
  if not found or v_them.player_id = p_player then
    return private.social_reply(p_player, 'not_found', 'That player is not on your list.');
  end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:pair:'
    || least(p_player::text, v_them.player_id::text) || ':' || greatest(p_player::text, v_them.player_id::text), 0));
  select f.status into v_was from private.friendships f
  where f.player_id = p_player and f.friend_id = v_them.player_id;
  if v_was is null then
    return private.social_reply(p_player, 'not_found', 'That player is not on your list.');
  end if;
  delete from private.friendships where player_id = p_player and friend_id = v_them.player_id;
  if v_was = 'accepted' then
    delete from private.friendships where player_id = v_them.player_id and friend_id = p_player;
  end if;
  return private.social_reply(p_player, 'removed', case when v_was = 'accepted'
    then v_them.display_name || ' is no longer on your friends list.'
    else 'Invite to ' || v_them.display_name || ' cancelled.' end);
end;
$$;

create or replace function public.game_favorite_friend(p_player uuid, p_code text, p_favorite boolean)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
begin
  perform private.rate_limit(p_player, 'favorite_friend');
  if p_player is null then raise exception 'player is required'; end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:' || p_player::text, 0));
  perform private.ensure_profile(p_player);
  update private.friendships f set favorite = coalesce(p_favorite, false)
  from private.player_profiles p
  where p.friend_code = private.clean_code(p_code)
    and f.player_id = p_player and f.friend_id = p.player_id and f.status = 'accepted';
  if not found then
    return private.social_reply(p_player, 'not_found', 'That player is not on your friends list.');
  end if;
  return private.social_reply(p_player, 'ok', case when coalesce(p_favorite, false)
    then 'Added to your favorites.' else 'Removed from your favorites.' end);
end;
$$;

-- Changes the player's display name (2 to 16 plain letters, digits, spaces, dots, dashes, underscores)
-- and avatar (0 to 11; null keeps it).
create or replace function public.game_set_profile(p_player uuid, p_name text, p_avatar integer)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_name text := btrim(regexp_replace(left(coalesce(p_name, ''), 40), '\s+', ' ', 'g'));
  v_key text;
begin
  perform private.rate_limit(p_player, 'set_profile');
  if p_player is null then raise exception 'player is required'; end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:' || p_player::text, 0));
  perform private.ensure_player(p_player);
  perform private.ensure_profile(p_player);
  if char_length(v_name) < 2 or char_length(v_name) > 16 then
    return private.social_reply(p_player, 'invalid', 'Use 2 to 16 characters for your name.');
  end if;
  if v_name !~ '^[A-Za-z0-9][A-Za-z0-9 ._-]*$' then
    return private.social_reply(p_player, 'invalid',
      'Use letters, numbers, spaces, dots, dashes or underscores, and start with a letter or number.');
  end if;
  v_key := lower(regexp_replace(v_name, '[^A-Za-z0-9]', '', 'g'));
  if exists (select 1 from private.blocked_name_words b where position(b.word in v_key) > 0) then
    return private.social_reply(p_player, 'invalid', 'That name is reserved. Pick another one.');
  end if;
  if p_avatar is not null and (p_avatar < 0 or p_avatar > 11) then
    return private.social_reply(p_player, 'invalid', 'Pick one of the avatars shown.');
  end if;
  update private.player_profiles
  set display_name = v_name, avatar = coalesce(p_avatar::smallint, avatar), updated_at = now()
  where player_id = p_player;
  return private.social_reply(p_player, 'saved', 'Profile saved.');
end;
$$;

-- This week's race. p_scope 'friends': the player and their friends. 'world': the top leaderboard_size
-- players, rebuilt at most every leaderboard_cache_seconds, so a busy game reads one cached row.
-- myRank is 0 before the player scores, and 10001 when 10,000 or more players are ahead.
create or replace function public.game_leaderboard(p_player uuid, p_scope text)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_cfg public.game_config;
  v_week date;
  v_scope text := case when p_scope = 'friends' then 'friends' else 'world' end;
  v_me private.player_profiles;
  v_mine private.leaderboard_weekly;
  v_cache private.leaderboard_cache;
  v_top jsonb;
  v_list jsonb;
  v_rank integer := 0;
  v_ahead integer := 0;
begin
  perform private.rate_limit(p_player, 'leaderboard');
  if p_player is null then raise exception 'player is required'; end if;
  perform private.ensure_player(p_player);
  v_me := private.ensure_profile(p_player);
  perform private.touch_seen(p_player);
  select * into v_cfg from public.game_config where id;
  v_week := private.game_week();
  select * into v_mine from private.leaderboard_weekly where week = v_week and player_id = p_player;

  if v_scope = 'friends' then
    with ids as (
      select p_player as player_id
      union
      select f.friend_id from private.friendships f where f.player_id = p_player and f.status = 'accepted'
    ), ranked as (
      select i.player_id, coalesce(l.points, 0) as points,
        row_number() over (order by coalesce(l.points, 0) desc, l.updated_at nulls last, i.player_id) as rn
      from ids i
      left join private.leaderboard_weekly l on l.week = v_week and l.player_id = i.player_id
    )
    select coalesce(jsonb_agg(jsonb_build_object(
        'rank', r.rn, 'name', coalesce(p.display_name, 'Player'), 'avatar', coalesce(p.avatar, 0),
        'points', r.points, 'me', r.player_id = p_player, 'code', coalesce(p.friend_code, ''))
        order by r.rn), '[]'::jsonb),
      coalesce(max(r.rn) filter (where r.player_id = p_player), 0)
    into v_list, v_rank
    from ranked r
    left join private.player_profiles p on p.player_id = r.player_id;
  else
    select * into v_cache from private.leaderboard_cache where week = v_week;
    if v_cache.week is not null
       and v_cache.computed_at >= now() - make_interval(secs => v_cfg.leaderboard_cache_seconds) then
      v_top := v_cache.top;
    elsif v_cache.week is not null and not pg_try_advisory_xact_lock(hashtextextended('wordit:leaderboard', 0)) then
      v_top := v_cache.top; -- another request is rebuilding it right now
    else
      select coalesce(jsonb_agg(jsonb_build_object(
          'rank', t.rn, 'name', coalesce(p.display_name, 'Player'), 'avatar', coalesce(p.avatar, 0),
          'points', t.points, 'pid', t.player_id) order by t.rn), '[]'::jsonb)
      into v_top
      from (
        select l.player_id, l.points, row_number() over (order by l.points desc, l.updated_at) as rn
        from private.leaderboard_weekly l
        where l.week = v_week and l.points > 0
        order by l.points desc, l.updated_at
        limit v_cfg.leaderboard_size
      ) t
      left join private.player_profiles p on p.player_id = t.player_id;
      insert into private.leaderboard_cache (week, top, computed_at) values (v_week, v_top, now())
      on conflict (week) do update set top = excluded.top, computed_at = excluded.computed_at;
      -- Old weeks are never shown again.
      delete from private.leaderboard_weekly where week < v_week - 56;
      delete from private.leaderboard_cache where week < v_week;
    end if;
    -- Player ids stay on the server: mark the player's own row, then drop the ids.
    select coalesce(jsonb_agg((e - 'pid') || jsonb_build_object('me', e->>'pid' = p_player::text, 'code', '')
        order by (e->>'rank')::integer), '[]'::jsonb)
    into v_list
    from jsonb_array_elements(v_top) e;
    if coalesce(v_mine.points, 0) > 0 then
      select count(*) into v_ahead from (
        select 1 from private.leaderboard_weekly l
        where l.week = v_week and l.points > v_mine.points
        limit 10000) x;
      if v_ahead < 10000 then
        select v_ahead + count(*) into v_ahead from (
          select 1 from private.leaderboard_weekly l
          where l.week = v_week and l.points = v_mine.points and l.updated_at < v_mine.updated_at
          limit 10000) x;
      end if;
      v_rank := least(v_ahead, 10000) + 1;
    end if;
  end if;

  return jsonb_build_object(
    'status', 'ok',
    'scope', v_scope,
    'leaders', v_list,
    'myRank', v_rank,
    'myPoints', coalesce(v_mine.points, 0),
    'profile', private.profile_json(v_me)
  ) || private.week_state(p_player) || private.social_badge(p_player);
end;
$$;

-- Pays the waiting welcome-back gift, once.
create or replace function public.game_claim_comeback(p_player uuid, p_request uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_cached jsonb;
  v_inv public.player_inventory;
  v_state jsonb;
  v_ref text;
  v_day date;
  v_hints integer;
  v_shuffles integer;
  v_coins integer;
begin
  perform private.rate_limit(p_player, 'claim_comeback');
  v_cached := private.begin_request(p_player, p_request, 'claim_comeback');
  if v_cached is not null then return v_cached; end if;
  v_inv := private.ensure_player(p_player);
  v_state := private.comeback_state(v_inv);
  if not coalesce((v_state->>'comebackReady')::boolean, false) then
    return private.finish_request(p_player, p_request, 'claim_comeback', null,
      jsonb_build_object('status', 'unavailable', 'message', 'There is no welcome-back gift waiting.')
      || private.wallet(v_inv) || v_state);
  end if;
  v_hints := (v_state->>'comebackHints')::integer;
  v_shuffles := (v_state->>'comebackShuffles')::integer;
  v_coins := (v_state->>'comebackCoins')::integer;
  v_ref := to_char(v_inv.comeback_from at time zone 'UTC', 'YYYYMMDD"T"HH24MISS');
  select t.day into v_day from public.daily_today t;
  insert into private.reward_claims (player_id, kind, ref, day, request_id, coins, hints, shuffles)
  values (p_player, 'comeback', v_ref, v_day, p_request, v_coins, v_hints, v_shuffles)
  on conflict (player_id, kind, ref) do nothing;
  if found then
    update public.player_inventory
    set hints = hints + v_hints, shuffles = shuffles + v_shuffles, updated_at = now()
    where player_id = p_player;
    perform private.grant_coins(p_player, v_coins, 'comeback:' || v_ref, 'Welcome-back gift');
  else
    v_hints := 0;
    v_shuffles := 0;
    v_coins := 0;
  end if;
  update public.player_inventory
  set comeback_from = null, comeback_hours = 0, comeback_big = false, updated_at = now()
  where player_id = p_player
  returning * into v_inv;
  return private.finish_request(p_player, p_request, 'claim_comeback', null, jsonb_build_object(
    'status', 'claimed',
    'message', 'Welcome back! Enjoy your gift.',
    'reward', jsonb_build_object('hints', v_hints, 'shuffles', v_shuffles, 'coins', v_coins)
  ) || private.wallet(v_inv) || private.comeback_state(v_inv));
end;
$$;

revoke all on function private.new_friend_code() from public, anon, authenticated;
revoke all on function private.ensure_profile(uuid) from public, anon, authenticated;
revoke all on function private.profile_json(private.player_profiles) from public, anon, authenticated;
revoke all on function private.clean_code(text) from public, anon, authenticated;
revoke all on function private.game_week() from public, anon, authenticated;
revoke all on function private.add_points(uuid, integer) from public, anon, authenticated;
revoke all on function private.touch_seen(uuid) from public, anon, authenticated;
revoke all on function private.comeback_state(public.player_inventory) from public, anon, authenticated;
revoke all on function private.social_badge(uuid) from public, anon, authenticated;
revoke all on function private.week_state(uuid) from public, anon, authenticated;
revoke all on function private.social_state(uuid) from public, anon, authenticated;
revoke all on function private.social_reply(uuid, text, text) from public, anon, authenticated;
revoke all on function private.accept_invite(uuid, private.player_profiles, public.game_config)
  from public, anon, authenticated;
revoke all on function public.game_social_status(uuid) from public, anon, authenticated;
revoke all on function public.game_add_friend(uuid, text) from public, anon, authenticated;
revoke all on function public.game_answer_invite(uuid, text, boolean) from public, anon, authenticated;
revoke all on function public.game_remove_friend(uuid, text) from public, anon, authenticated;
revoke all on function public.game_favorite_friend(uuid, text, boolean) from public, anon, authenticated;
revoke all on function public.game_set_profile(uuid, text, integer) from public, anon, authenticated;
revoke all on function public.game_leaderboard(uuid, text) from public, anon, authenticated;
revoke all on function public.game_claim_comeback(uuid, uuid) from public, anon, authenticated;
grant execute on function public.game_social_status(uuid) to service_role;
grant execute on function public.game_add_friend(uuid, text) to service_role;
grant execute on function public.game_answer_invite(uuid, text, boolean) to service_role;
grant execute on function public.game_remove_friend(uuid, text) to service_role;
grant execute on function public.game_favorite_friend(uuid, text, boolean) to service_role;
grant execute on function public.game_set_profile(uuid, text, integer) to service_role;
grant execute on function public.game_leaderboard(uuid, text) to service_role;
grant execute on function public.game_claim_comeback(uuid, uuid) to service_role;

-- ============================================================ v6: bundles, daily deal, daily spin, achievements, ad verification
-- A bundle (kind 'bundle') holds `hints` and `shuffles` together. An item with daily_limit > 0 sells that
-- many times a game day; the first such item is the Coin Store's daily deal. was_coins is what the same
-- hints and shuffles cost in the smallest packs (the Store shows the saving).
alter table public.store_items
  add column if not exists hints integer not null default 0 check (hints between 0 and 999),
  add column if not exists shuffles integer not null default 0 check (shuffles between 0 and 999),
  add column if not exists daily_limit integer not null default 0 check (daily_limit between 0 and 99),
  add column if not exists was_coins integer check (was_coins is null or was_coins between 1 and 1000000);
alter table public.store_items drop constraint if exists store_items_kind_check;
alter table public.store_items add constraint store_items_kind_check check (kind in ('hints', 'shuffles', 'bundle'));
alter table public.store_items drop constraint if exists store_items_bundle_check;
alter table public.store_items add constraint store_items_bundle_check
  check (kind <> 'bundle' or hints + shuffles between 1 and 999);

-- How many of a limited item a player bought on a game day.
create table if not exists private.store_buys (
  player_id uuid not null references auth.users (id) on delete cascade,
  item_id text not null,
  day date not null,
  bought integer not null default 0 check (bought >= 0),
  primary key (player_id, item_id, day)
);

alter table public.game_config
  -- The daily spin: this many free spins a game day, and this many more after a video.
  add column if not exists spin_daily_free integer not null default 1 check (spin_daily_free between 0 and 10),
  add column if not exists spin_video_cap integer not null default 1 check (spin_video_cap between 0 and 10),
  -- AdMob server-side verification: when true, a video reward waits for Google's signed callback
  -- (the admob-ssv function). Turn it on only after SSV is set up for your own ad units (README.md Step 7).
  add column if not exists ssv_required boolean not null default false;

-- The wheel's segments, clockwise from the top in sort_order. weight is each prize's chance out of the
-- total weight of the active prizes (0: shown on the wheel, never drawn).
create table if not exists public.spin_prizes (
  id text primary key check (id ~ '^[a-z][a-z0-9_]{1,31}$'),
  label text not null check (char_length(label) between 1 and 16),
  kind text not null check (kind in ('coins', 'hints', 'shuffles')),
  amount integer not null check (amount between 1 and 100000),
  weight integer not null check (weight between 0 and 10000),
  sort_order integer not null default 0,
  is_active boolean not null default true
);

create table if not exists private.spins (
  id bigint generated always as identity primary key,
  player_id uuid not null references auth.users (id) on delete cascade,
  day date not null,
  via text not null check (via in ('free', 'video')),
  request_id uuid not null,
  prize_id text not null,
  kind text not null,
  amount integer not null,
  created_at timestamptz not null default now()
);
create index if not exists spins_player_day_idx on private.spins (player_id, day);

-- Achievements: lifetime goals, each paid once. kind names the counter in private.player_stats:
-- levels (stage levels solved; a skipped level doesn't count), no_hint, stages (cleared), streak (best
-- daily streak), friends, week_points (best week in the race), quests (rewards collected), spins.
create table if not exists public.achievement_defs (
  id text primary key check (id ~ '^[a-z][a-z0-9_]{1,31}$'),
  title text not null check (char_length(title) between 1 and 40),
  description text not null check (char_length(description) between 1 and 120),
  kind text not null check (kind in ('levels', 'no_hint', 'stages', 'streak', 'friends', 'week_points', 'quests', 'spins')),
  target integer not null check (target between 1 and 100000),
  coins integer not null default 0 check (coins between 0 and 100000),
  icon text not null default 'star' check (icon ~ '^[a-z_]{2,24}$'),
  sort_order integer not null default 0,
  is_active boolean not null default true
);

create table if not exists private.achievement_claims (
  player_id uuid not null references auth.users (id) on delete cascade,
  achievement_id text not null,
  coins integer not null default 0,
  claimed_at timestamptz not null default now(),
  primary key (player_id, achievement_id)
);

-- Rewarded videos that Google's AdMob server-side verification confirmed (written by the admob-ssv function).
-- In the callback, user_id is the player id and custom_data the request id the app gave the ad.
create table if not exists private.ssv_rewards (
  transaction_id text primary key check (char_length(transaction_id) between 1 and 200),
  player_id uuid references auth.users (id) on delete cascade,
  request_id uuid,
  ad_unit text,
  reward_item text,
  reward_amount integer,
  received_at timestamptz not null default now()
);
create index if not exists ssv_rewards_request_idx on private.ssv_rewards (player_id, request_id);

alter table private.store_buys enable row level security;
alter table public.spin_prizes enable row level security;
alter table private.spins enable row level security;
alter table public.achievement_defs enable row level security;
alter table private.achievement_claims enable row level security;
alter table private.ssv_rewards enable row level security;
revoke all on private.store_buys, private.spins, private.achievement_claims, private.ssv_rewards
  from public, anon, authenticated;
revoke all on public.spin_prizes, public.achievement_defs from public, anon, authenticated;
grant select on public.spin_prizes, public.achievement_defs to anon, authenticated;
drop policy if exists spin_prizes_read on public.spin_prizes;
create policy spin_prizes_read on public.spin_prizes for select to anon, authenticated using (is_active);
drop policy if exists achievement_defs_read on public.achievement_defs;
create policy achievement_defs_read on public.achievement_defs for select to anon, authenticated using (is_active);

-- The Coin Store's daily deal (the first active item with a daily limit) and how many are left today.
create or replace function private.store_state(p_player uuid)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_day date;
  v_item public.store_items;
  v_bought integer;
begin
  select t.day into v_day from public.daily_today t;
  select * into v_item from public.store_items i
  where i.is_active and i.daily_limit > 0
  order by i.sort_order, i.id
  limit 1;
  if not found then
    return jsonb_build_object('dealId', '', 'dealTitle', '', 'dealHints', 0, 'dealShuffles', 0,
      'dealPrice', 0, 'dealWas', 0, 'dealLeft', 0);
  end if;
  select b.bought into v_bought from private.store_buys b
  where b.player_id = p_player and b.item_id = v_item.id and b.day = v_day;
  return jsonb_build_object(
    'dealId', v_item.id,
    'dealTitle', v_item.title,
    'dealHints', case v_item.kind when 'bundle' then v_item.hints when 'hints' then v_item.quantity else 0 end,
    'dealShuffles', case v_item.kind when 'bundle' then v_item.shuffles when 'shuffles' then v_item.quantity else 0 end,
    'dealPrice', v_item.price_coins,
    'dealWas', coalesce(v_item.was_coins, v_item.price_coins),
    'dealLeft', greatest(v_item.daily_limit - coalesce(v_bought, 0), 0)
  );
end;
$$;

-- The wheel and the spins left today, for the Daily Spin screen.
create or replace function private.spin_state(p_player uuid)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_cfg public.game_config;
  v_day date;
  v_free integer;
  v_video integer;
  v_open boolean;
begin
  select * into v_cfg from public.game_config where id;
  select t.day into v_day from public.daily_today t;
  select (count(*) filter (where s.via = 'free'))::integer, (count(*) filter (where s.via = 'video'))::integer
  into v_free, v_video
  from private.spins s
  where s.player_id = p_player and s.day = v_day;
  v_open := exists (select 1 from public.spin_prizes p where p.is_active and p.weight > 0);
  return jsonb_build_object(
    'spinReady', v_open and coalesce(v_cfg.spin_daily_free, 0) > coalesce(v_free, 0),
    'spinVideoLeft', case when v_open
      then greatest(coalesce(v_cfg.spin_video_cap, 0) - coalesce(v_video, 0), 0) else 0 end,
    'spinPrizes', coalesce((
      select jsonb_agg(jsonb_build_object('prizeId', p.id, 'label', p.label, 'kind', p.kind, 'amount', p.amount)
        order by p.sort_order, p.id)
      from public.spin_prizes p
      where p.is_active), '[]'::jsonb)
  );
end;
$$;

-- Lifetime counters for achievements (see public.achievement_defs.kind).
create or replace function private.player_stats(p_player uuid)
returns jsonb
language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'levels', (select count(*)::integer from public.player_progress pp
      join public.puzzles p on p.id = pp.puzzle_id
      join public.stages s on s.id = p.stage_id and s.kind = 'stage'
      where pp.player_id = p_player and pp.solved_at is not null
        and not exists (select 1 from private.reward_claims rc
          where rc.player_id = p_player and rc.kind = 'skip' and rc.ref = pp.puzzle_id)),
    'no_hint', (select count(*)::integer from public.player_progress pp
      join public.puzzles p on p.id = pp.puzzle_id
      join public.stages s on s.id = p.stage_id and s.kind = 'stage'
      where pp.player_id = p_player and pp.solved_at is not null and pp.hints_used = 0),
    'stages', (select count(*)::integer from public.player_stage_rewards r where r.player_id = p_player),
    'streak', coalesce((select i.best_streak from public.player_inventory i where i.player_id = p_player), 0),
    'friends', (select count(*)::integer from private.friendships f
      where f.player_id = p_player and f.status = 'accepted'),
    'week_points', coalesce((select max(l.points) from private.leaderboard_weekly l where l.player_id = p_player), 0),
    'quests', (select count(*)::integer from public.player_quests q where q.player_id = p_player),
    'spins', (select count(*)::integer from private.spins s where s.player_id = p_player)
  );
$$;

-- Every active achievement with the player's progress: rewards to collect first, then the ones in
-- progress, then the collected ones.
create or replace function private.achievement_list(p_player uuid)
returns jsonb
language sql stable security definer set search_path = ''
as $$
  with st as (select private.player_stats(p_player) as s),
  a as (
    select d.*, coalesce((st.s->>d.kind)::integer, 0) as count_now, (c.achievement_id is not null) as claimed
    from public.achievement_defs d
    cross join st
    left join private.achievement_claims c on c.player_id = p_player and c.achievement_id = d.id
    where d.is_active
  )
  select coalesce(jsonb_agg(jsonb_build_object(
      'achievementId', a.id,
      'title', a.title,
      'description', a.description,
      'kind', a.kind,
      'icon', a.icon,
      'target', a.target,
      'progress', least(a.count_now, a.target),
      'coins', a.coins,
      'done', a.count_now >= a.target,
      'claimed', a.claimed
    ) order by case when a.claimed then 2 when a.count_now >= a.target then 0 else 1 end, a.sort_order, a.id),
    '[]'::jsonb)
  from a;
$$;

create or replace function private.achievement_state(p_player uuid)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_list jsonb := private.achievement_list(p_player);
begin
  return jsonb_build_object(
    'achievements', v_list,
    'achievementsReady', (select count(*)::integer from jsonb_array_elements(v_list) e(a)
      where (e.a->>'done')::boolean and not (e.a->>'claimed')::boolean),
    'achievementsClaimed', (select count(*)::integer from jsonb_array_elements(v_list) e(a)
      where (e.a->>'claimed')::boolean),
    'achievementsTotal', jsonb_array_length(v_list)
  );
end;
$$;

-- Badges for the tab bar and the Events screen: a free spin waiting, achievement rewards to collect.
create or replace function private.extras_badge(p_player uuid)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_spin jsonb := private.spin_state(p_player);
  v_ach jsonb := private.achievement_state(p_player);
begin
  return jsonb_build_object(
    'spinReady', coalesce((v_spin->>'spinReady')::boolean, false),
    'achievementsReady', coalesce((v_ach->>'achievementsReady')::integer, 0)
  );
end;
$$;

-- True when a video reward may be paid: verification is off, or Google's callback for this request arrived.
create or replace function private.ssv_confirmed(p_player uuid, p_request uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select not coalesce((select c.ssv_required from public.game_config c where c.id), false)
    or exists (select 1 from private.ssv_rewards r where r.player_id = p_player and r.request_id = p_request);
$$;

-- Records one AdMob reward callback whose signature the admob-ssv function verified.
-- Returns 'recorded', 'duplicate', 'no_player' (no known player in user_id, such as AdMob's console test;
-- nothing is kept) or 'invalid'.
create or replace function public.game_record_ssv(p_transaction text, p_user text, p_custom text,
  p_ad_unit text, p_item text, p_amount integer)
returns text
language plpgsql security definer set search_path = ''
as $$
declare
  v_uuid constant text := '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$';
  v_player uuid;
  v_request uuid;
begin
  if coalesce(p_transaction, '') = '' or char_length(p_transaction) > 200 then
    return 'invalid';
  end if;
  if coalesce(p_user, '') ~ v_uuid then
    v_player := p_user::uuid;
  end if;
  if v_player is null or not exists (select 1 from auth.users u where u.id = v_player) then
    return 'no_player';
  end if;
  if coalesce(p_custom, '') ~ v_uuid then
    v_request := p_custom::uuid;
  end if;
  insert into private.ssv_rewards (transaction_id, player_id, request_id, ad_unit, reward_item, reward_amount)
  values (p_transaction, v_player, v_request, left(p_ad_unit, 200), left(p_item, 100), p_amount)
  on conflict (transaction_id) do nothing;
  return case when found then 'recorded' else 'duplicate' end;
end;
$$;

-- Spins the daily wheel: the day's free spin, or (p_video) an extra spin after a watched video.
-- The server draws the prize; the app turns the wheel to prizeIndex (the segment in sort_order, from 0).
create or replace function public.game_spin(p_player uuid, p_request uuid, p_video boolean default false)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_cached jsonb;
  v_inv public.player_inventory;
  v_state jsonb;
  v_day date;
  v_prize public.spin_prizes;
  v_index integer;
  v_via text := case when coalesce(p_video, false) then 'video' else 'free' end;
  v_coins integer := 0;
  v_hints integer := 0;
  v_shuffles integer := 0;
begin
  perform private.rate_limit(p_player, 'spin');
  v_cached := private.begin_request(p_player, p_request, 'spin');
  if v_cached is not null then return v_cached; end if;
  v_inv := private.ensure_player(p_player);
  select t.day into v_day from public.daily_today t;
  v_state := private.spin_state(p_player);
  if v_via = 'video' and coalesce((v_state->>'spinVideoLeft')::integer, 0) <= 0 then
    return private.finish_request(p_player, p_request, 'spin', null, jsonb_build_object(
      'status', 'limit', 'message', 'You used today''s extra spin. Come back tomorrow.')
      || private.wallet(v_inv) || v_state);
  end if;
  if v_via = 'free' and not coalesce((v_state->>'spinReady')::boolean, false) then
    return private.finish_request(p_player, p_request, 'spin', null, jsonb_build_object(
      'status', 'limit', 'message', 'You already spun today. Come back tomorrow for a free spin.')
      || private.wallet(v_inv) || v_state);
  end if;
  -- Not stored, like ad_reward's: the same request id asks again once Google's callback arrives.
  if v_via = 'video' and not private.ssv_confirmed(p_player, p_request) then
    return jsonb_build_object('status', 'pending', 'message', 'Your spin is on its way. Try again in a moment.')
      || private.wallet(v_inv) || v_state;
  end if;

  -- A weighted draw: each prize wins with its weight out of the total.
  select * into v_prize from public.spin_prizes p
  where p.is_active and p.weight > 0
  order by -ln(1.0 - random()) / p.weight
  limit 1;
  if not found then
    return private.finish_request(p_player, p_request, 'spin', null, jsonb_build_object(
      'status', 'unavailable', 'message', 'The wheel is closed right now.') || private.wallet(v_inv) || v_state);
  end if;
  select x.idx into v_index from (
    select p.id, (row_number() over (order by p.sort_order, p.id) - 1)::integer as idx
    from public.spin_prizes p
    where p.is_active) x
  where x.id = v_prize.id;

  insert into private.spins (player_id, day, via, request_id, prize_id, kind, amount)
  values (p_player, v_day, v_via, p_request, v_prize.id, v_prize.kind, v_prize.amount);
  if v_prize.kind = 'coins' then
    v_coins := private.grant_coins(p_player, v_prize.amount, 'spin:' || p_request::text, 'Daily spin');
  else
    v_hints := case when v_prize.kind = 'hints' then v_prize.amount else 0 end;
    v_shuffles := case when v_prize.kind = 'shuffles' then v_prize.amount else 0 end;
    update public.player_inventory
    set hints = hints + v_hints, shuffles = shuffles + v_shuffles, updated_at = now()
    where player_id = p_player;
  end if;
  select * into v_inv from public.player_inventory where player_id = p_player;
  return private.finish_request(p_player, p_request, 'spin', null, jsonb_build_object(
    'status', 'spun',
    'prizeIndex', v_index,
    'prizeId', v_prize.id,
    'message', format('You won %s!', v_prize.label),
    'reward', jsonb_build_object('hints', v_hints, 'shuffles', v_shuffles, 'coins', v_coins))
    || private.wallet(v_inv) || private.spin_state(p_player) || private.extras_badge(p_player));
end;
$$;

create or replace function public.game_achievements(p_player uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_inv public.player_inventory;
begin
  perform private.rate_limit(p_player, 'achievements');
  if p_player is null then raise exception 'player is required'; end if;
  perform pg_advisory_xact_lock(hashtextextended('wordit:' || p_player::text, 0));
  v_inv := private.ensure_player(p_player);
  perform private.touch_seen(p_player);
  return jsonb_build_object('status', 'ok') || private.wallet(v_inv) || private.achievement_state(p_player);
end;
$$;

-- Pays a reached achievement's coins, once.
create or replace function public.game_claim_achievement(p_player uuid, p_achievement text, p_request uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_cached jsonb;
  v_inv public.player_inventory;
  v_def public.achievement_defs;
  v_count integer;
  v_granted integer := 0;
begin
  perform private.rate_limit(p_player, 'claim_achievement');
  v_cached := private.begin_request(p_player, p_request, 'claim_achievement');
  if v_cached is not null then return v_cached; end if;
  v_inv := private.ensure_player(p_player);
  select * into v_def from public.achievement_defs where id = p_achievement and is_active;
  if not found then
    return private.finish_request(p_player, p_request, 'claim_achievement', null, jsonb_build_object(
      'status', 'unavailable', 'message', 'That achievement is not available.')
      || private.wallet(v_inv) || private.achievement_state(p_player));
  end if;
  v_count := coalesce((private.player_stats(p_player)->>v_def.kind)::integer, 0);
  if v_count < v_def.target then
    return private.finish_request(p_player, p_request, 'claim_achievement', null, jsonb_build_object(
      'status', 'not_done', 'achievementId', v_def.id,
      'message', format('Keep going: %s of %s.', v_count, v_def.target))
      || private.wallet(v_inv) || private.achievement_state(p_player));
  end if;
  insert into private.achievement_claims (player_id, achievement_id, coins)
  values (p_player, v_def.id, v_def.coins)
  on conflict (player_id, achievement_id) do nothing;
  if not found then
    return private.finish_request(p_player, p_request, 'claim_achievement', null, jsonb_build_object(
      'status', 'claimed_already', 'achievementId', v_def.id, 'message', 'You already collected this reward.')
      || private.wallet(v_inv) || private.achievement_state(p_player));
  end if;
  v_granted := private.grant_coins(p_player, v_def.coins, 'achievement:' || v_def.id, 'Achievement: ' || v_def.title);
  select * into v_inv from public.player_inventory where player_id = p_player;
  return private.finish_request(p_player, p_request, 'claim_achievement', null, jsonb_build_object(
    'status', 'claimed', 'achievementId', v_def.id,
    'message', case when v_granted > 0 then format('%s: +%s coins', v_def.title, v_granted)
      else v_def.title || ' unlocked.' end,
    'reward', jsonb_build_object('hints', 0, 'shuffles', 0, 'coins', v_granted))
    || private.wallet(v_inv) || private.achievement_state(p_player));
end;
$$;

revoke all on function private.store_state(uuid) from public, anon, authenticated;
revoke all on function private.spin_state(uuid) from public, anon, authenticated;
revoke all on function private.player_stats(uuid) from public, anon, authenticated;
revoke all on function private.achievement_list(uuid) from public, anon, authenticated;
revoke all on function private.achievement_state(uuid) from public, anon, authenticated;
revoke all on function private.extras_badge(uuid) from public, anon, authenticated;
revoke all on function private.ssv_confirmed(uuid, uuid) from public, anon, authenticated;
revoke all on function public.game_record_ssv(text, text, text, text, text, integer) from public, anon, authenticated;
revoke all on function public.game_spin(uuid, uuid, boolean) from public, anon, authenticated;
revoke all on function public.game_achievements(uuid) from public, anon, authenticated;
revoke all on function public.game_claim_achievement(uuid, text, uuid) from public, anon, authenticated;
grant execute on function public.game_record_ssv(text, text, text, text, text, integer) to service_role;
grant execute on function public.game_spin(uuid, uuid, boolean) to service_role;
grant execute on function public.game_achievements(uuid) to service_role;
grant execute on function public.game_claim_achievement(uuid, text, uuid) to service_role;

-- ============================================================ v8: rate limits
-- Each of the 20 player actions above starts with private.rate_limit: a player may run an action
-- at most max_calls times in per_seconds. A call over the limit stops with SQLSTATE PT429 before
-- it reads or changes anything else (the counter update is rolled back with it). PostgREST answers
-- PT429 with HTTP 429, and the game Edge Function passes it on with a Retry-After header.
-- Every player and every action counts on its own. The webhooks (game_set_entitlement and the
-- other purchase functions, game_record_ssv) are signed by RevenueCat or Google and not limited.
-- Change a limit:  update private.rate_limits set max_calls = 60 where action = 'submit_guess';
-- An action without a row gets 60 calls a minute. Running this file again keeps your changes.
create table if not exists private.rate_limits (
  action text primary key check (action ~ '^[a-z][a-z_]{1,31}$'),
  max_calls integer not null check (max_calls between 1 and 100000),
  per_seconds integer not null check (per_seconds between 1 and 86400)
);

create table if not exists private.rate_counters (
  player_id uuid not null references auth.users (id) on delete cascade,
  action text not null,
  window_start timestamptz not null,
  calls integer not null check (calls >= 0),
  primary key (player_id, action)
);

alter table private.rate_limits enable row level security;
alter table private.rate_counters enable row level security;
revoke all on private.rate_limits, private.rate_counters from public, anon, authenticated;

-- Far above what a person playing reaches, low enough to stop scripts. ad_reward and spin allow
-- for the game function asking again while a reward video waits for AdMob's callback.
insert into private.rate_limits (action, max_calls, per_seconds) values
  ('start_session', 60, 60), ('daily_status', 60, 60), ('ad_status', 60, 60),
  ('social_status', 60, 60), ('leaderboard', 60, 60), ('achievements', 60, 60),
  ('submit_guess', 30, 60), ('use_hint', 30, 60), ('use_shuffle', 30, 60),
  ('buy_item', 20, 60), ('claim_quest', 20, 60), ('claim_achievement', 30, 60), ('claim_comeback', 10, 60),
  ('ad_reward', 30, 60), ('spin', 30, 60),
  ('add_friend', 20, 3600), ('answer_invite', 30, 60), ('remove_friend', 30, 60), ('favorite_friend', 30, 60),
  ('set_profile', 10, 600)
on conflict (action) do nothing;

-- Counts one call of p_action for p_player in a fixed time window, and stops the call when it
-- goes over the limit. The hint of the PT429 error is the number of seconds until the window ends.
create or replace function private.rate_limit(p_player uuid, p_action text)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_max integer;
  v_secs integer;
  v_row private.rate_counters;
begin
  if p_player is null then raise exception 'player is required'; end if;
  select r.max_calls, r.per_seconds into v_max, v_secs from private.rate_limits r where r.action = p_action;
  if not found then
    v_max := 60;
    v_secs := 60;
  end if;
  insert into private.rate_counters as c (player_id, action, window_start, calls)
  values (p_player, p_action, now(), 1)
  on conflict (player_id, action) do update
  set calls = case when c.window_start > now() - v_secs * interval '1 second' then c.calls + 1 else 1 end,
      window_start = case when c.window_start > now() - v_secs * interval '1 second' then c.window_start else now() end
  returning * into v_row;
  if v_row.calls > v_max then
    raise sqlstate 'PT429' using
      message = 'Too many tries in a short time. Wait a moment, then try again.',
      hint = greatest(1, ceil(extract(epoch from (v_row.window_start + v_secs * interval '1 second' - now()))))::integer::text;
  end if;
end;
$$;

revoke all on function private.rate_limit(uuid, text) from public, anon, authenticated;

-- ============================================================ storage
-- The pictures: public, so the app can show them without signing in. Only you
-- can upload (Supabase Dashboard > Storage); the app has no upload rights.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('game-images', 'game-images', true, 1048576, array['image/webp'])
on conflict (id) do update set public = true, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

commit;

-- Done. You should see "Success. No rows returned". Next: 2_levels.sql.
