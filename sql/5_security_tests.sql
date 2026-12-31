-- =============================================================================
-- Word'It | 5_security_tests.sql | Automated security tests (read-only)
-- =============================================================================
-- What it does : Creates three test players inside a block that is ROLLED BACK
--                at the end, then checks that:
--                  - the app can only read: it can't write any table, reach the
--                    private schema or run a game function itself
--                  - a player sees only their own wallet, progress and quests,
--                    and never an answer
--                  - the server keeps the rules: locked levels, rewards paid
--                    once per request, store prices, daily limits
--                  - friends lists and race boards never show account ids
--                  - every player action has a rate limit, and a player over
--                    it is told to wait without changing anything
--                  - deleting a player deletes all of their game data
--                Nothing it creates is kept.
-- Where to run : Supabase Dashboard > SQL Editor > New query > Run, after
--                3_economy.sql. Also runs automatically on every push to GitHub
--                (tests/run.mjs).
-- Result       : One row per check. Every row should say PASS.
-- =============================================================================

drop table if exists pg_temp.wi_security_results;
create temp table wi_security_results (n integer, area text, check_name text, status text, detail text);

do $tests$
declare
  r          jsonb := '[]'::jsonb;   -- the results survive the rollback below
  v_a        uuid := gen_random_uuid();
  v_b        uuid := gen_random_uuid();
  v_c        uuid := gen_random_uuid();
  v_cfg      public.game_config;
  v_stage    text;
  v_l1       text;
  v_ans1     text;
  v_l2       text;
  v_ans2     text;
  v_item     public.store_items;
  v_deal     public.store_items;
  v_ach      text;
  v_req      uuid;
  v_res      jsonb;
  v_res2     jsonb;
  v_coins    integer;
  v_coins2   integer;
  v_hints    integer;
  v_count    integer;
  v_text     text;
  v_code_a   text;
  v_code_b   text;
  v_ok       boolean;
  v_bad      text;
  v_rel      record;
begin
  begin
    -- ===================== setup (as the database owner) =====================
    select * into v_cfg from public.game_config where id;
    select p.stage_id, p.id, s.answer into v_stage, v_l1, v_ans1
      from public.puzzles p
      join public.stages st on st.id = p.stage_id
      join private.puzzle_solutions s on s.puzzle_id = p.id
     where st.kind = 'stage' and st.is_published and p.is_published
     order by st.sort_order, p.level_number limit 1;
    select p.id, s.answer into v_l2, v_ans2
      from public.puzzles p
      join private.puzzle_solutions s on s.puzzle_id = p.id
     where p.stage_id = v_stage and p.is_published
       and p.level_number > (select level_number from public.puzzles where id = v_l1)
     order by p.level_number limit 1;
    select * into v_item from public.store_items where is_active and daily_limit = 0 order by price_coins, sort_order limit 1;
    select * into v_deal from public.store_items where is_active and daily_limit > 0 order by sort_order limit 1;
    select id into v_ach from public.achievement_defs where is_active and kind = 'levels' and target <= 1 order by sort_order limit 1;

    insert into auth.users (id, aud, role) values (v_a, 'authenticated', 'authenticated'), (v_b, 'authenticated', 'authenticated');
    perform public.game_start_session(v_a);
    perform public.game_start_session(v_b);

    r := r || jsonb_build_array(jsonb_build_array('Setup', 'Two test players and two levels of the same stage to play',
           v_cfg.id is not null and v_l1 is not null and v_l2 is not null and v_item.id is not null,
           coalesce(v_l1, '?') || ' and ' || coalesce(v_l2, '?')));

    -- ===================== structure =====================
    select string_agg(n.nspname || '.' || c.relname, ', ') into v_bad
      from pg_class c join pg_namespace n on n.oid = c.relnamespace
     where n.nspname in ('public', 'private') and c.relkind = 'r' and not c.relrowsecurity;
    r := r || jsonb_build_array(jsonb_build_array('Structure', 'Row-level security is on for every table', v_bad is null, coalesce(v_bad, '')));

    select string_agg(c.relname, ', ') into v_bad
      from pg_class c join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'public' and c.relkind = 'v'
       and not coalesce(c.reloptions::text like '%security_invoker=true%', false);
    r := r || jsonb_build_array(jsonb_build_array('Structure', 'Every view reads with the player''s own permissions (security_invoker)', v_bad is null, coalesce(v_bad, '')));

    select string_agg(distinct n.nspname || '.' || c.relname, ', ') into v_bad
      from pg_class c join pg_namespace n on n.oid = c.relnamespace
      cross join (values ('anon'), ('authenticated')) as x(role)
     where n.nspname in ('public', 'private') and c.relkind in ('r', 'v')
       and (has_table_privilege(x.role, c.oid, 'insert') or has_table_privilege(x.role, c.oid, 'update')
         or has_table_privilege(x.role, c.oid, 'delete') or has_table_privilege(x.role, c.oid, 'truncate'));
    r := r || jsonb_build_array(jsonb_build_array('Structure', 'The app can''t write to any table or view', v_bad is null, coalesce(v_bad, '')));

    r := r || jsonb_build_array(jsonb_build_array('Structure', 'The private schema (answers, coins, friends) is closed to the app',
           not has_schema_privilege('anon', 'private', 'usage') and not has_schema_privilege('authenticated', 'private', 'usage'), ''));

    select string_agg(p.proname, ', ') into v_bad
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname in ('public', 'private')
       and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
       and (has_function_privilege('anon', p.oid, 'execute') or has_function_privilege('authenticated', p.oid, 'execute'));
    r := r || jsonb_build_array(jsonb_build_array('Structure', 'The app can run no database function itself', v_bad is null, coalesce(v_bad, '')));

    select string_agg(p.proname, ', ') into v_bad
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname like 'game\_%' and not has_function_privilege('service_role', p.oid, 'execute');
    r := r || jsonb_build_array(jsonb_build_array('Structure', 'The game Edge Function (service_role) can run every game function', v_bad is null, coalesce(v_bad, '')));

    select string_agg(n.nspname || '.' || p.proname, ', ') into v_bad
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname in ('public', 'private') and p.prosecdef
       and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
       and not exists (select 1 from unnest(coalesce(p.proconfig, '{}'::text[])) as c(setting) where c.setting like 'search_path=%');
    r := r || jsonb_build_array(jsonb_build_array('Structure', 'Every server function has a fixed search_path', v_bad is null, coalesce(v_bad, '')));

    select string_agg(n.nspname || '.' || c.relname || '.' || a.attname, ', ') into v_bad
      from pg_attribute a join pg_class c on c.oid = a.attrelid join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'public' and c.relkind in ('r', 'v') and not a.attisdropped
       and a.attname in ('answer', 'accepted_variants', 'clue_reading', 'explanation');
    r := r || jsonb_build_array(jsonb_build_array('Structure', 'No table or view the app can read has an answer column', v_bad is null, coalesce(v_bad, '')));

    -- ===================== game rules (as the server) =====================
    select coins, hints into v_coins, v_hints from public.player_inventory where player_id = v_a;
    r := r || jsonb_build_array(jsonb_build_array('Rules', 'A new player gets the welcome coins, hints and shuffles',
           v_coins = v_cfg.starter_coins and v_hints = v_cfg.starter_hints
           and (select shuffles from public.player_inventory where player_id = v_a) = v_cfg.starter_shuffles,
           v_coins || ' coins, ' || v_hints || ' hints'));

    v_res := public.game_submit_guess(v_a, v_l2, v_ans2, gen_random_uuid());
    r := r || jsonb_build_array(jsonb_build_array('Rules', 'A locked level refuses even the right answer',
           v_res ->> 'status' = 'unavailable'
           and (select coins from public.player_inventory where player_id = v_a) = v_coins, coalesce(v_res ->> 'status', '')));

    v_res := public.game_submit_guess(v_a, v_l1, 'WRONGWORD', gen_random_uuid());
    r := r || jsonb_build_array(jsonb_build_array('Rules', 'A wrong guess pays nothing and doesn''t give the answer away',
           v_res ->> 'status' = 'incorrect' and position(v_ans1 in upper(v_res::text)) = 0
           and (select coins from public.player_inventory where player_id = v_a) = v_coins, coalesce(v_res ->> 'status', '')));

    v_req := gen_random_uuid();
    v_res := public.game_submit_guess(v_a, v_l1, lower(v_ans1), v_req);
    select coins into v_coins2 from public.player_inventory where player_id = v_a;
    r := r || jsonb_build_array(jsonb_build_array('Rules', 'The right answer solves the level and pays the level reward',
           v_res ->> 'status' = 'solved' and v_coins2 = v_coins + v_cfg.level_coins + v_cfg.no_hint_coins,
           coalesce(v_res ->> 'status', '') || ', ' || v_coins || ' -> ' || v_coins2 || ' coins'));

    v_res2 := public.game_submit_guess(v_a, v_l1, v_ans1, v_req);
    -- A retry gets the first reply back, marked "replayed".
    r := r || jsonb_build_array(jsonb_build_array('Rules', 'The same request again (a retry) gets the same reply and pays nothing more',
           (v_res2 - 'replayed') = v_res and coalesce((v_res2 ->> 'replayed')::boolean, false)
           and (select coins from public.player_inventory where player_id = v_a) = v_coins2,
           coalesce(v_res2 ->> 'status', '') || ', replayed: ' || coalesce(v_res2 ->> 'replayed', 'no')));

    v_res2 := public.game_submit_guess(v_a, v_l1, v_ans1, gen_random_uuid());
    r := r || jsonb_build_array(jsonb_build_array('Rules', 'Replaying a solved level pays nothing',
           (select coins from public.player_inventory where player_id = v_a) = v_coins2, coalesce(v_res2 ->> 'status', '')));

    v_req := gen_random_uuid();
    v_res := public.game_use_hint(v_a, v_l2, null, v_req, null);
    v_res2 := public.game_use_hint(v_a, v_l2, null, v_req, null);
    r := r || jsonb_build_array(jsonb_build_array('Rules', 'A hint reveals one letter and is charged once per request',
           v_res ->> 'status' = 'revealed' and (v_res2 - 'replayed') = v_res
           and (select hints from public.player_inventory where player_id = v_a) = v_hints - 1,
           coalesce(v_res ->> 'status', '') || ', ' || (select hints from public.player_inventory where player_id = v_a) || ' of ' || v_hints || ' hints left'));

    update public.player_inventory set coins = 0 where player_id = v_a;
    v_res := public.game_buy_item(v_a, v_item.id, v_item.price_coins, gen_random_uuid());
    r := r || jsonb_build_array(jsonb_build_array('Store', 'A player can''t buy what they can''t afford, and coins never go below 0',
           v_res ->> 'status' = 'not_enough' and (select coins from public.player_inventory where player_id = v_a) = 0,
           coalesce(v_res ->> 'status', '')));

    update public.player_inventory set coins = 1000 where player_id = v_a;
    v_res := public.game_buy_item(v_a, v_item.id, v_item.price_coins - 1, gen_random_uuid());
    r := r || jsonb_build_array(jsonb_build_array('Store', 'The server charges its own price, never the one the app sends',
           v_res ->> 'status' = 'price_changed' and (select coins from public.player_inventory where player_id = v_a) = 1000,
           coalesce(v_res ->> 'status', '')));

    v_req := gen_random_uuid();
    v_res := public.game_buy_item(v_a, v_item.id, v_item.price_coins, v_req);
    v_res2 := public.game_buy_item(v_a, v_item.id, v_item.price_coins, v_req);
    r := r || jsonb_build_array(jsonb_build_array('Store', 'A purchase is charged once, even when the request is sent twice',
           v_res ->> 'status' = 'bought' and (v_res2 - 'replayed') = v_res
           and (select coins from public.player_inventory where player_id = v_a) = 1000 - v_item.price_coins,
           v_item.id || ': ' || coalesce(v_res ->> 'status', '') || ', ' || (select coins from public.player_inventory where player_id = v_a) || ' coins left'));

    if v_deal.id is not null then
      perform public.game_buy_item(v_a, v_deal.id, v_deal.price_coins, gen_random_uuid());
      for i in 2 .. v_deal.daily_limit loop
        perform public.game_buy_item(v_a, v_deal.id, v_deal.price_coins, gen_random_uuid());
      end loop;
      v_res := public.game_buy_item(v_a, v_deal.id, v_deal.price_coins, gen_random_uuid());
      r := r || jsonb_build_array(jsonb_build_array('Store', 'The daily deal sells only its daily limit',
             v_res ->> 'status' = 'limit', v_deal.id || ': ' || coalesce(v_res ->> 'status', '')));
    end if;

    v_res := public.game_spin(v_a, gen_random_uuid(), false);
    v_count := v_cfg.spin_daily_free;
    for i in 2 .. v_count loop
      v_res := public.game_spin(v_a, gen_random_uuid(), false);
    end loop;
    v_res2 := public.game_spin(v_a, gen_random_uuid(), false);
    r := r || jsonb_build_array(jsonb_build_array('Rules', 'The free spin works once a day, as set in 3_economy.sql',
           v_res ->> 'status' = 'spun' and v_res2 ->> 'status' = 'limit',
           coalesce(v_res ->> 'status', '') || ', then ' || coalesce(v_res2 ->> 'status', '')));

    if v_ach is not null then
      v_res := public.game_claim_achievement(v_a, v_ach, gen_random_uuid());
      v_res2 := public.game_claim_achievement(v_a, v_ach, gen_random_uuid());
      r := r || jsonb_build_array(jsonb_build_array('Rules', 'An achievement pays once',
             v_res ->> 'status' = 'claimed' and v_res2 ->> 'status' = 'claimed_already',
             v_ach || ': ' || coalesce(v_res ->> 'status', '') || ', then ' || coalesce(v_res2 ->> 'status', '')));
      v_res := public.game_claim_achievement(v_b, v_ach, gen_random_uuid());
      r := r || jsonb_build_array(jsonb_build_array('Rules', 'An achievement not reached yet pays nothing',
             v_res ->> 'status' = 'not_done', coalesce(v_res ->> 'status', '')));
    end if;

    -- ===================== friends and the race =====================
    v_code_a := public.game_social_status(v_a) -> 'profile' ->> 'code';
    v_code_b := public.game_social_status(v_b) -> 'profile' ->> 'code';
    v_res := public.game_add_friend(v_a, v_code_b);
    v_res2 := public.game_answer_invite(v_b, v_code_a, true);
    r := r || jsonb_build_array(jsonb_build_array('Friends', 'Players become friends by code: an invite, then an answer',
           v_res ->> 'status' = 'invited' and v_res2 ->> 'status' = 'friends',
           coalesce(v_res ->> 'status', '') || ', then ' || coalesce(v_res2 ->> 'status', '')));

    v_text := public.game_social_status(v_a)::text || public.game_social_status(v_b)::text
              || public.game_leaderboard(v_a, 'world')::text || public.game_leaderboard(v_a, 'friends')::text;
    r := r || jsonb_build_array(jsonb_build_array('Friends', 'Friends lists and race boards never show account ids',
           position(v_a::text in v_text) = 0 and position(v_b::text in v_text) = 0, ''));

    -- ===================== rate limits (as the server) =====================
    select string_agg(p.proname, ', ' order by p.proname) into v_bad
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname like 'game\_%'
       and p.proname not in ('game_set_entitlement', 'game_revoke_entitlement', 'game_transfer_entitlements',
                             'game_credit_purchase', 'game_refund_purchase', 'game_record_ssv')
       and position('private.rate_limit(p_player' in p.prosrc) = 0;
    r := r || jsonb_build_array(jsonb_build_array('Limits', 'Every player action has a rate limit (the signed purchase and ad webhooks have none)',
           v_bad is null, coalesce('no limit: ' || v_bad, '')));

    -- For this test a player may send 3 guesses a minute (rolled back with the rest).
    insert into private.rate_limits (action, max_calls, per_seconds) values ('submit_guess', 3, 60)
    on conflict (action) do update set max_calls = 3, per_seconds = 60;
    v_count := 0;
    for i in 1 .. 3 loop
      v_res := public.game_submit_guess(v_b, v_l1, 'WRONGWORD', gen_random_uuid());
      if v_res ->> 'status' = 'incorrect' then v_count := v_count + 1; end if;
    end loop;
    v_ok := false; v_text := '';
    begin
      v_res := public.game_submit_guess(v_b, v_l1, v_ans1, gen_random_uuid());
    exception when sqlstate 'PT429' then
      v_ok := true;
      get stacked diagnostics v_text = pg_exception_hint;
    end;
    r := r || jsonb_build_array(jsonb_build_array('Limits', 'A player over the limit is told to wait, and that call changes nothing',
           v_count = 3 and v_ok and v_text ~ '^[0-9]+$'
           and not exists (select 1 from public.player_progress where player_id = v_b and puzzle_id = v_l1 and solved_at is not null),
           v_count || ' guesses checked, then ' || case when v_ok then 'refused (wait ' || v_text || ' s), the right answer unchecked' else 'not refused' end));

    insert into auth.users (id, aud, role) values (v_c, 'authenticated', 'authenticated');
    v_ok := true; v_text := '';
    begin
      v_res := public.game_submit_guess(v_c, v_l1, 'WRONGWORD', gen_random_uuid());
      v_text := coalesce(v_res ->> 'status', '');
    exception when sqlstate 'PT429' then v_ok := false; v_text := 'refused';
    end;
    r := r || jsonb_build_array(jsonb_build_array('Limits', 'Each player has their own limit: another player can still play',
           v_ok and v_text = 'incorrect', v_text));

    update private.rate_counters set window_start = window_start - interval '61 seconds'
     where player_id = v_b and action = 'submit_guess';
    v_ok := true; v_text := '';
    begin
      v_res := public.game_submit_guess(v_b, v_l1, 'WRONGWORD', gen_random_uuid());
      v_text := coalesce(v_res ->> 'status', '');
    exception when sqlstate 'PT429' then v_ok := false; v_text := 'refused';
    end;
    r := r || jsonb_build_array(jsonb_build_array('Limits', 'Once the minute is over, the player can play again',
           v_ok and v_text = 'incorrect', v_text));

    -- ===================== signed out (anon) =====================
    perform set_config('request.jwt.claims', jsonb_build_object('role', 'anon')::text, true);
    perform set_config('request.jwt.claim.sub', '', true);
    execute 'set local role anon';
    select (select count(*) from public.player_inventory) + (select count(*) from public.player_progress)
         + (select count(*) from public.player_quests) + (select count(*) from public.player_stage_rewards)
      into v_count;
    r := r || jsonb_build_array(jsonb_build_array('Signed out', 'Signed-out visitors see no player''s wallet, progress or quests',
           v_count = 0, v_count || ' rows visible'));
    select count(*) into v_count from public.stages;
    r := r || jsonb_build_array(jsonb_build_array('Signed out', 'Signed-out visitors can read the stage list (the catalog is public)',
           v_count > 0, v_count || ' stages'));
    v_ok := false; v_text := '';
    begin
      execute 'select count(*) from private.puzzle_solutions' into v_count;
    exception when insufficient_privilege then v_ok := true; v_text := sqlerrm;
    end;
    r := r || jsonb_build_array(jsonb_build_array('Signed out', 'Signed-out visitors can''t read the answers', v_ok, v_text));
    execute 'reset role';

    -- ===================== player B tries to reach A =====================
    perform set_config('request.jwt.claims', jsonb_build_object('sub', v_b, 'role', 'authenticated')::text, true);
    perform set_config('request.jwt.claim.sub', v_b::text, true);
    execute 'set local role authenticated';

    select count(*), count(*) filter (where player_id = v_b) into v_count, v_coins from public.player_inventory;
    r := r || jsonb_build_array(jsonb_build_array('Players', 'A player sees only their own wallet',
           v_count = 1 and v_coins = 1, v_count || ' wallet rows visible'));

    select (select count(*) from public.player_progress where player_id = v_a)
         + (select count(*) from public.player_quests where player_id = v_a)
         + (select count(*) from public.player_stage_rewards where player_id = v_a)
      into v_count;
    r := r || jsonb_build_array(jsonb_build_array('Players', 'A player can''t see another player''s progress, quests or stage rewards',
           v_count = 0, v_count || ' rows of the other player visible'));

    select status into v_text from public.player_levels where puzzle_id = v_l1;
    select is_solved into v_ok from public.puzzle_boards where puzzle_id = v_l1;
    r := r || jsonb_build_array(jsonb_build_array('Players', 'The level views show each player their own state only',
           v_text = 'available' and v_ok = false, v_l1 || ' for the other player: ' || coalesce(v_text, '?')));

    v_ok := false; v_text := '';
    begin
      execute 'update public.player_inventory set coins = 99999, hints = 999 where player_id = $1' using v_b;
    exception when insufficient_privilege then v_ok := true; v_text := sqlerrm;
    end;
    r := r || jsonb_build_array(jsonb_build_array('Players', 'A player can''t change their own coins or hints', v_ok, v_text));

    v_ok := false; v_text := '';
    begin
      execute 'insert into public.player_progress (player_id, puzzle_id, puzzle_revision, solved_at) values ($1, $2, 1, now())' using v_b, v_l2;
    exception when insufficient_privilege then v_ok := true; v_text := sqlerrm;
    end;
    r := r || jsonb_build_array(jsonb_build_array('Players', 'A player can''t mark a level as solved', v_ok, v_text));

    v_ok := false; v_text := '';
    begin
      execute 'select count(*) from private.puzzle_solutions' into v_count;
    exception when insufficient_privilege then v_ok := true; v_text := sqlerrm;
    end;
    r := r || jsonb_build_array(jsonb_build_array('Players', 'A player can''t read the answers', v_ok, v_text));

    v_ok := false; v_text := '';
    begin
      execute 'select count(*) from private.coin_ledger' into v_count;
    exception when insufficient_privilege then v_ok := true; v_text := sqlerrm;
    end;
    r := r || jsonb_build_array(jsonb_build_array('Players', 'A player can''t read the coin ledger', v_ok, v_text));

    v_ok := false; v_text := '';
    begin
      execute 'select count(*) from private.friendships' into v_count;
    exception when insufficient_privilege then v_ok := true; v_text := sqlerrm;
    end;
    r := r || jsonb_build_array(jsonb_build_array('Players', 'A player can''t read anyone''s friends list directly', v_ok, v_text));

    v_ok := false; v_text := '';
    begin
      execute 'select public.game_submit_guess($1, $2, $3, gen_random_uuid())' into v_res using v_b, v_l1, v_ans1;
    exception when insufficient_privilege then v_ok := true; v_text := sqlerrm;
    end;
    r := r || jsonb_build_array(jsonb_build_array('Players', 'A player can''t call the game functions directly (only through the game Edge Function)', v_ok, v_text));

    v_ok := false; v_text := '';
    begin
      execute 'select public.game_start_session($1)' into v_res using v_a;
    exception when insufficient_privilege then v_ok := true; v_text := sqlerrm;
    end;
    r := r || jsonb_build_array(jsonb_build_array('Players', 'A player can''t act as another player', v_ok, v_text));

    execute 'reset role';
    select coins into v_count from public.player_inventory where player_id = v_b;
    r := r || jsonb_build_array(jsonb_build_array('Players', 'After those attempts the player''s wallet is unchanged',
           v_count = v_cfg.starter_coins, v_count || ' coins'));

    -- ===================== deleting a player =====================
    delete from auth.users where id = v_a;
    v_bad := null;
    for v_rel in
      select n.nspname, c.relname, a.attname
        from pg_attribute a join pg_class c on c.oid = a.attrelid join pg_namespace n on n.oid = c.relnamespace
       where n.nspname in ('public', 'private') and c.relkind = 'r' and not a.attisdropped
         and a.attname in ('player_id', 'friend_id')
       order by 1, 2, 3
    loop
      execute format('select count(*) from %I.%I where %I = $1', v_rel.nspname, v_rel.relname, v_rel.attname) into v_count using v_a;
      if v_count > 0 then
        v_bad := coalesce(v_bad || ', ', '') || v_rel.nspname || '.' || v_rel.relname || ' (' || v_count || ')';
      end if;
    end loop;
    r := r || jsonb_build_array(jsonb_build_array('Accounts', 'Deleting a player deletes all of their game data, friendships included',
           v_bad is null, coalesce(v_bad, '')));

    -- Undo everything above.
    raise exception using errcode = 'P0001', message = 'wi_security_tests_rollback';
  exception when others then
    if sqlerrm <> 'wi_security_tests_rollback' then
      r := r || jsonb_build_array(jsonb_build_array('Error', 'The test run stopped early', false, sqlerrm));
    end if;
  end;

  insert into wi_security_results (n, area, check_name, status, detail)
  select x.ord, x.e ->> 0, x.e ->> 1, case when (x.e ->> 2)::boolean then 'PASS' else 'FAIL' end, x.e ->> 3
    from jsonb_array_elements(r) with ordinality as x(e, ord);
end
$tests$;

select n, area, check_name, status, detail from wi_security_results order by n;
