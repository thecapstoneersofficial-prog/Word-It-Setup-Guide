-- =============================================================================
-- Word'It | 3_economy.sql | Rewards, prices and goals
-- =============================================================================
-- What it does : Sets the game's numbers: welcome coins and level rewards, the
--                daily puzzle and streak bonus, the reward-video limits, the
--                weekly race points, the welcome-back gift and the daily spin.
--                It also fills the Coin Store (packs and bundles), the prize
--                wheel, the 12 achievements, the 3 daily quests and the coin
--                pack list for future in-app purchases.
-- Where to run : Supabase Dashboard > SQL Editor > New query, after
--                2_levels.sql has finished.
-- How to use   : Paste the whole file and click Run. To change a reward or a
--                price later, edit it here and run the file again.
-- Safe to run  : One transaction. Every row is updated by its id, and players
--                keep their coins and progress.
--                The Coin Store's pack and bundle cards show their prices in
--                the app: if you change a price here, change it on its card
--                too (README.md, "Customising").
-- Next step    : 4_verify_install.sql.
-- =============================================================================

begin;

do $preflight$
begin
  if to_regclass('public.store_items') is null then
    raise exception 'Run 1_schema.sql first.';
  end if;
  if not exists (select 1 from public.game_config where id) then
    raise exception 'Run 2_levels.sql first: it creates the settings row this file updates.';
  end if;
end
$preflight$;

update public.game_config set
  starter_coins = 100,       -- welcome coins for a new player
  level_coins = 10,          -- first solve of a level
  no_hint_coins = 5,         -- extra when the level was solved without a hint
  stage_clear_coins = 50,    -- once per stage, with the stage-clear hint and shuffle
  daily_coins = 25,          -- the daily puzzle
  streak_bonus_coins = 5,    -- extra per streak day after the first...
  streak_bonus_cap = 5,      -- ...up to this many days (+25 at most)
  daily_timezone = 'UTC',    -- the daily puzzle and quests turn over at midnight here
  ad_reward_daily_cap = 5,   -- rewarded videos a player may watch a day, each for 1 hint or 1 shuffle
  -- More reward videos, all optional (a day here is the daily puzzle's day):
  ad_double_daily_cap = 3,       -- "double your coins" after a level, a day (the daily puzzle and a stage clear don't count)
  ad_double_window_minutes = 120, -- how long after a solve its coins can still be doubled
  ad_word_daily_cap = 3,         -- "reveal a word" (SUN of SUNFLOWER), a day
  ad_skip_daily_cap = 1,         -- "skip this level", a day (never on the daily puzzle)
  ad_store_coins = 20,           -- the Coin Store's free-coins video...
  ad_store_daily_cap = 3,        -- ...this many times a day
  ad_gift_hints = 1,             -- the daily gift video on Daily Quests, once a day
  ad_gift_shuffles = 1,
  streak_save_days = 7,          -- a video saves a streak broken by one missed day, once in this many days
  vip_daily_hints = 3,           -- the VIP subscription's daily bundle
  vip_daily_shuffles = 3,
  -- Friends and the weekly race (a week starts on Monday at midnight in daily_timezone):
  points_level = 10,             -- race points for each new level solved (a level skipped with a video scores 0)
  points_no_hint = 5,            -- extra points when it was solved without a hint
  points_daily = 20,             -- the daily puzzle
  leaderboard_size = 50,         -- players in the world list
  leaderboard_cache_seconds = 60, -- the world list is rebuilt at most this often
  max_friends = 100,
  max_pending_invites = 20,      -- invites a player can have waiting, sent or received
  -- The welcome-back gift: away this long (0 turns it off)...
  comeback_after_hours = 48,
  comeback_hints = 1,
  comeback_shuffles = 1,
  comeback_coins = 30,
  comeback_big_after_days = 7,   -- ...and after this many days, the bigger gift
  comeback_big_hints = 3,
  comeback_big_shuffles = 3,
  comeback_big_coins = 100,
  -- The daily spin (Events and the Coin Store open it):
  spin_daily_free = 1,           -- free spins a day
  spin_video_cap = 1,            -- extra spins a day after a reward video
  -- AdMob server-side verification. Leave false until SSV is set up for your own ad units (README.md, Step 7):
  -- when true, every video reward waits for Google's signed callback to the admob-ssv function.
  ssv_required = false,
  updated_at = now()
where id;

-- Hint and shuffle packs and bundles bought with coins (the Coin Store shows the same titles and prices).
-- A bundle holds `hints` and `shuffles`. daily_limit > 0: sold that many times a game day; the first such
-- item is the Store's daily deal. was_coins: what the same items cost in the 3-packs (the deal shows it
-- crossed out; the Store's "Save" ribbons are worked out from it).
insert into public.store_items (id, title, kind, quantity, hints, shuffles, price_coins, was_coins, daily_limit, sort_order, is_active) values
  ('hints_3', '3 Hints', 'hints', 3, 0, 0, 100, null, 0, 1, true),
  ('hints_10', '10 Hints', 'hints', 10, 0, 0, 300, 333, 0, 2, true),
  ('shuffles_3', '3 Shuffles', 'shuffles', 3, 0, 0, 50, null, 0, 3, true),
  ('shuffles_10', '10 Shuffles', 'shuffles', 10, 0, 0, 150, 167, 0, 4, true),
  ('daily_deal', 'Daily deal', 'bundle', 6, 3, 3, 90, 150, 1, 5, true),
  ('bundle_starter', 'Starter bundle', 'bundle', 4, 2, 2, 80, 100, 0, 6, true),
  ('bundle_explorer', 'Explorer bundle', 'bundle', 10, 5, 5, 190, 250, 0, 7, true),
  ('bundle_master', 'Master bundle', 'bundle', 20, 10, 10, 360, 500, 0, 8, true)
on conflict (id) do update set title = excluded.title, kind = excluded.kind, quantity = excluded.quantity,
  hints = excluded.hints, shuffles = excluded.shuffles, price_coins = excluded.price_coins,
  was_coins = excluded.was_coins, daily_limit = excluded.daily_limit,
  sort_order = excluded.sort_order, is_active = excluded.is_active;

-- The daily spin's wheel, clockwise from the top in sort_order. weight: each prize's chance out of the
-- total of the active weights (here out of 100). The app draws the segments from this list.
insert into public.spin_prizes (id, label, kind, amount, weight, sort_order, is_active) values
  ('coins_10', '10 coins', 'coins', 10, 30, 1, true),
  ('hint_1', '1 hint', 'hints', 1, 15, 2, true),
  ('coins_25', '25 coins', 'coins', 25, 20, 3, true),
  ('shuffle_1', '1 shuffle', 'shuffles', 1, 15, 4, true),
  ('coins_50', '50 coins', 'coins', 50, 10, 5, true),
  ('hints_2', '2 hints', 'hints', 2, 5, 6, true),
  ('coins_100', '100 coins', 'coins', 100, 3, 7, true),
  ('shuffles_3', '3 shuffles', 'shuffles', 3, 2, 8, true)
on conflict (id) do update set label = excluded.label, kind = excluded.kind, amount = excluded.amount,
  weight = excluded.weight, sort_order = excluded.sort_order, is_active = excluded.is_active;

-- Achievements: lifetime goals, each paid once. kind: levels, no_hint, stages, streak, friends,
-- week_points, quests or spins (see private.player_stats in 1_schema.sql). icon picks the app's art:
-- star, trophy, eye, flag, flame, check, friends or spin.
insert into public.achievement_defs (id, title, description, kind, target, coins, icon, sort_order, is_active) values
  ('first_word', 'First word', 'Solve your first level.', 'levels', 1, 10, 'star', 1, true),
  ('word_finder', 'Word finder', 'Solve 10 levels.', 'levels', 10, 25, 'star', 2, true),
  ('word_master', 'Word master', 'Solve 50 levels.', 'levels', 50, 100, 'trophy', 3, true),
  ('sharp_eye', 'Sharp eye', 'Solve 10 levels without a hint.', 'no_hint', 10, 40, 'eye', 4, true),
  ('stage_clear', 'Stage clear', 'Solve every level of a stage.', 'stages', 1, 30, 'flag', 5, true),
  ('all_rounder', 'All-rounder', 'Clear 3 stages.', 'stages', 3, 100, 'flag', 6, true),
  ('on_fire', 'On fire', 'Reach a 3-day daily streak.', 'streak', 3, 20, 'flame', 7, true),
  ('unstoppable', 'Unstoppable', 'Reach a 7-day daily streak.', 'streak', 7, 60, 'flame', 8, true),
  ('quest_hunter', 'Quest hunter', 'Collect 10 daily quest rewards.', 'quests', 10, 40, 'check', 9, true),
  ('good_company', 'Good company', 'Add your first friend.', 'friends', 1, 20, 'friends', 10, true),
  ('racer', 'Racer', 'Score 100 race points in one week.', 'week_points', 100, 30, 'trophy', 11, true),
  ('lucky_spinner', 'Lucky spinner', 'Spin the daily wheel 7 times.', 'spins', 7, 30, 'spin', 12, true)
on conflict (id) do update set title = excluded.title, description = excluded.description, kind = excluded.kind,
  target = excluded.target, coins = excluded.coins, icon = excluded.icon, sort_order = excluded.sort_order,
  is_active = excluded.is_active;

-- Coin packs sold for money. Create products with these ids in App Store Connect and Google Play,
-- attach them to a RevenueCat offering, and point the RevenueCat webhook at the `purchases` function.
insert into public.coin_packs (product_id, title, coins, price_label, sort_order, is_active) values
  ('wordit_coins_50', '50 Coins', 50, '$0.49', 1, true),
  ('wordit_coins_100', '100 Coins', 100, '$0.99', 2, true),
  ('wordit_coins_250', '250 Coins', 250, '$1.99', 3, true),
  ('wordit_coins_500', '500 Coins', 500, '$3.99', 4, true)
on conflict (product_id) do update set title = excluded.title, coins = excluded.coins,
  price_label = excluded.price_label, sort_order = excluded.sort_order, is_active = excluded.is_active;

-- Remove Ads (a one-time product) and VIP (a monthly subscription), sold for money through RevenueCat.
-- Create products with these ids in Google Play (and App Store Connect), attach them to RevenueCat
-- entitlements, and point the RevenueCat webhook at the `purchases` function (README.md, "Limitations").
-- The app shows them only when the app constants enableRemoveAds / enableVip are true (both are off).
insert into public.entitlement_products (product_id, entitlement, title, description, price_label, sort_order, is_active) values
  ('wordit_remove_ads', 'no_ads', 'Remove ads', 'No ads between levels, forever. Free videos stay optional.', '$2.99', 1, true),
  ('wordit_vip_monthly', 'vip', 'VIP', 'No ads between levels, plus 3 hints and 3 shuffles every day.', '$1.99 / month', 2, true)
on conflict (product_id) do update set entitlement = excluded.entitlement, title = excluded.title,
  description = excluded.description, price_label = excluded.price_label, sort_order = excluded.sort_order,
  is_active = excluded.is_active;

-- Daily quests. kind: solve_daily (today's daily puzzle), solve_levels (levels first solved today),
-- solve_no_hint (levels first solved today without a hint). target is how many.
insert into public.daily_quest_defs (id, title, description, kind, target, coins, sort_order, is_active) values
  ('daily_puzzle', 'Daily Champion', 'Solve today''s daily puzzle.', 'solve_daily', 1, 25, 1, true),
  ('solve_three', 'Word Explorer', 'Solve 3 new levels today.', 'solve_levels', 3, 30, 2, true),
  ('no_hint', 'Sharp Eye', 'Solve a new level without using a hint.', 'solve_no_hint', 1, 20, 3, true)
on conflict (id) do update set title = excluded.title, description = excluded.description, kind = excluded.kind,
  target = excluded.target, coins = excluded.coins, sort_order = excluded.sort_order, is_active = excluded.is_active;

commit;

-- Done. You should see "Success. No rows returned". Next: 4_verify_install.sql.
