-- =============================================================================
-- Word'It | 4_verify_install.sql | Installation check (read-only)
-- =============================================================================
-- What it does : Checks that the installation is complete: the database, the
--                levels, the rewards, the storage bucket and the pictures. It
--                only reads; it never changes anything, so you can run it at
--                any time.
-- Where to run : Supabase Dashboard > SQL Editor > New query > Run.
-- Result       : One row per check. Rows 1 to 13 should say PASS. Row 13 says
--                TODO until the pictures are uploaded (Step 3). INFO rows only
--                report numbers. For the security rules themselves, run
--                5_security_tests.sql.
-- =============================================================================

with app_tables(name) as (
  values ('public.achievement_defs'), ('public.coin_packs'), ('public.daily_quest_defs'), ('public.entitlement_products'),
         ('public.game_config'), ('public.player_inventory'), ('public.player_progress'), ('public.player_quests'),
         ('public.player_stage_rewards'), ('public.puzzle_clues'), ('public.puzzles'), ('public.spin_prizes'),
         ('public.stages'), ('public.store_items'),
         ('private.achievement_claims'), ('private.blocked_name_words'), ('private.coin_ledger'), ('private.entitlements'),
         ('private.friendships'), ('private.leaderboard_cache'), ('private.leaderboard_weekly'), ('private.player_profiles'),
         ('private.player_requests'), ('private.purchases'), ('private.puzzle_solutions'), ('private.rate_counters'),
         ('private.rate_limits'), ('private.reward_claims'), ('private.spins'), ('private.ssv_rewards'), ('private.store_buys')
),
app_views(name) as (
  values ('daily_today'), ('player_levels'), ('player_stages'), ('puzzle_boards')
),
game_functions(name) as (
  values ('game_achievements'), ('game_ad_reward'), ('game_ad_status'), ('game_add_friend'), ('game_answer_invite'),
         ('game_buy_item'), ('game_claim_achievement'), ('game_claim_comeback'), ('game_claim_quest'),
         ('game_credit_purchase'), ('game_daily_status'), ('game_favorite_friend'), ('game_leaderboard'),
         ('game_record_ssv'), ('game_refund_purchase'), ('game_remove_friend'), ('game_revoke_entitlement'),
         ('game_set_entitlement'), ('game_set_profile'), ('game_social_status'), ('game_spin'),
         ('game_start_session'), ('game_submit_guess'), ('game_transfer_entitlements'), ('game_use_hint'),
         ('game_use_shuffle')
),
found_tables as (
  select t.name, c.relrowsecurity as rls
  from app_tables t
  join pg_class c on c.oid = to_regclass(t.name) and c.relkind = 'r'
),
found_views as (
  select v.name, coalesce(c.reloptions::text like '%security_invoker=true%', false) as invoker
  from app_views v
  join pg_class c on c.oid = to_regclass('public.' || v.name) and c.relkind = 'v'
),
found_functions as (
  select p.oid, p.proname
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.proname in (select name from game_functions)
),
app_writes as (
  select n.nspname || '.' || c.relname as rel
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  cross join (values ('anon'), ('authenticated')) as r(role)
  where n.nspname in ('public', 'private') and c.relkind in ('r', 'v')
    and (has_table_privilege(r.role, c.oid, 'insert') or has_table_privilege(r.role, c.oid, 'update')
      or has_table_privilege(r.role, c.oid, 'delete') or has_table_privilege(r.role, c.oid, 'truncate'))
),
stage_levels as (
  select s.kind, count(distinct s.id) as stages, count(p.id) as levels
  from public.stages s left join public.puzzles p on p.stage_id = s.id
  group by s.kind
),
incomplete_levels as (
  select p.id
  from public.puzzles p
  left join private.puzzle_solutions s on s.puzzle_id = p.id
  where s.puzzle_id is null or (select count(*) from public.puzzle_clues c where c.puzzle_id = p.id) <> 2
),
unsolvable as (
  select p.id
  from public.puzzles p
  join private.puzzle_solutions s on s.puzzle_id = p.id
  where char_length(s.answer) <> p.answer_length
     or exists (
       select 1 from regexp_split_to_table(s.answer, '') as a(ch)
       group by a.ch
       having count(*) > (select count(*) from unnest(p.tile_letters) as t(l) where t.l = a.ch)
     )
),
cfg as (
  select * from public.game_config where id
),
pictures(path) as (
  select image_path from public.puzzle_clues where image_path is not null
  union select cover_path from public.stages where cover_path is not null
  union select 'cards/' || id || '.webp' from public.stages where kind = 'stage'
),
uploaded(path) as (
  select name from storage.objects where bucket_id = 'game-images'
),
missing as (
  select path from pictures except select path from uploaded
),
checks(n, check_name, status, detail) as (
  select 1, 'Tables installed (1_schema.sql)',
         case when (select count(*) from found_tables) = 31 then 'PASS' else 'FAIL' end,
         (select count(*) from found_tables) || ' of 31 tables found (14 public, 17 private)'
  union all
  select 2, 'Row-level security on every table',
         case when (select count(*) from found_tables where rls) = 31 then 'PASS' else 'FAIL' end,
         (select count(*) from found_tables where rls) || ' of 31 tables protected'
  union all
  select 3, 'Views installed and reading as the signed-in player',
         case when (select count(*) from found_views where invoker) = 4 then 'PASS' else 'FAIL' end,
         (select count(*) from found_views) || ' of 4 views found, ' || (select count(*) from found_views where invoker) || ' with security_invoker'
  union all
  select 4, 'Game functions installed',
         case when (select count(*) from found_functions) = 26 then 'PASS' else 'FAIL' end,
         (select count(*) from found_functions) || ' of 26 game functions found'
  union all
  select 5, 'The app can only read: no table accepts writes from it',
         case when not exists (select 1 from app_writes) then 'PASS' else 'FAIL' end,
         coalesce('writable: ' || (select string_agg(distinct rel, ', ') from app_writes), 'every change goes through the game function')
  union all
  select 6, 'The private schema is closed to the app (answers, coins, friends)',
         case when to_regnamespace('private') is not null
                   and not has_schema_privilege('anon', 'private', 'usage')
                   and not has_schema_privilege('authenticated', 'private', 'usage') then 'PASS' else 'FAIL' end,
         'no access for anon or authenticated'
  union all
  select 7, 'Only the server can run the game functions',
         case when (select count(*) from found_functions) = 26
                   and not exists (select 1 from found_functions f
                                   where has_function_privilege('anon', f.oid, 'execute')
                                      or has_function_privilege('authenticated', f.oid, 'execute')
                                      or not has_function_privilege('service_role', f.oid, 'execute'))
              then 'PASS' else 'FAIL' end,
         'service_role (the game Edge Function) only'
  union all
  select 8, 'Storage bucket for the pictures',
         case when exists (select 1 from storage.buckets where id = 'game-images' and public) then 'PASS' else 'FAIL' end,
         coalesce((select 'game-images, public, ' || coalesce((file_size_limit / 1024)::text || ' KB per file', 'no size limit')
                          || ', ' || coalesce(array_to_string(allowed_mime_types, ' '), 'any file type')
                   from storage.buckets where id = 'game-images'), 'bucket game-images is missing: run 1_schema.sql again')
  union all
  select 9, 'Stages and levels (2_levels.sql)',
         case when coalesce((select stages from stage_levels where kind = 'stage'), 0) >= 1
                   and coalesce((select levels from stage_levels where kind = 'daily'), 0) >= 1
                   and not exists (select 1 from incomplete_levels) then 'PASS' else 'FAIL' end,
         coalesce((select stages from stage_levels where kind = 'stage'), 0) || ' stages, '
         || coalesce((select levels from stage_levels where kind = 'stage'), 0) || ' levels, '
         || coalesce((select levels from stage_levels where kind = 'daily'), 0) || ' daily puzzles'
         || coalesce('; without 2 pictures or an answer: ' || (select string_agg(id, ', ' order by id) from incomplete_levels), '')
  union all
  select 10, 'Every level can be solved with its 10 letters',
         case when not exists (select 1 from unsolvable) and exists (select 1 from public.puzzles) then 'PASS' else 'FAIL' end,
         coalesce('check the letters or the answer of ' || (select string_agg(id, ', ' order by id) from unsolvable),
                  (select count(*) from public.puzzles) || ' levels checked')
  union all
  select 11, 'Picture address (2_levels.sql)',
         case when (select image_base_url from cfg) ~ '^https://[a-z0-9]{20}\.supabase\.co/storage/v1/object/public/game-images/$'
              then 'PASS' else 'FAIL' end,
         coalesce((select image_base_url from cfg), 'no settings row: run 2_levels.sql')
  union all
  select 12, 'Rewards, store, prize wheel and goals (3_economy.sql)',
         case when exists (select 1 from public.store_items where is_active)
                   and (select count(*) from public.spin_prizes where is_active) >= 2
                   and exists (select 1 from public.achievement_defs where is_active)
                   and exists (select 1 from public.daily_quest_defs where is_active) then 'PASS' else 'FAIL' end,
         coalesce((select starter_coins || ' welcome coins, ' || level_coins || ' per level' from cfg), 'no settings row')
         || ', ' || (select count(*) from public.store_items where is_active) || ' store items, '
         || (select count(*) from public.spin_prizes where is_active) || ' wheel prizes, '
         || (select count(*) from public.achievement_defs where is_active) || ' achievements, '
         || (select count(*) from public.daily_quest_defs where is_active) || ' daily quests'
  union all
  select 13, 'Pictures uploaded (Step 3)',
         case when not exists (select 1 from missing) then 'PASS' else 'TODO' end,
         (select count(*) from pictures) - (select count(*) from missing) || ' of ' || (select count(*) from pictures) || ' pictures found'
         || coalesce('; missing, for example ' || (select string_agg(path, ', ') from (select path from missing order by path limit 3) m), '')
  union all
  select 14, 'Reward videos: AdMob server-side verification',
         'INFO',
         coalesce((select case when ssv_required then 'on: video rewards wait for Google''s callback'
                               else 'off (the default; README.md, Step 7)' end
                          || ', ' || ad_reward_daily_cap || ' free videos a day per player' from cfg), 'no settings row')
  union all
  select 15, 'Players',
         'INFO',
         (select count(*) from public.player_inventory) || ' players, '
         || (select count(*) from public.player_progress where solved_at is not null) || ' levels solved, '
         || (select count(*) / 2 from private.friendships where status = 'accepted') || ' friendships, '
         || (select count(*) from private.friendships where status = 'pending') || ' invites waiting'
)
select n, check_name, status, detail from checks order by n;
