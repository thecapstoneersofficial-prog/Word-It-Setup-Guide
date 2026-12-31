-- =============================================================================
-- Word'It | 2_levels.sql | The levels and the daily puzzles
-- =============================================================================
-- What it does : Adds the 3 stages (Nature, Sports and Food) with 17 levels
--                each, 51 in all, and the pool of 6 daily puzzles. Each level
--                gets its two pictures, their credits and its answer. The
--                answers go to private.puzzle_solutions, which the app can't
--                read: only the server checks a guess.
-- Where to run : Supabase Dashboard > SQL Editor > New query, after
--                1_schema.sql has finished.
-- How to use   : 1. Put your Project URL in the EDIT HERE line below.
--                2. Paste the whole file into the SQL Editor and click Run.
-- Safe to run  : The URL is checked before anything is saved, in one
--                transaction. Run it again any time: every row is updated by
--                its id, and players keep their progress.
-- Next step    : 3_economy.sql.
-- =============================================================================

begin;

do $levels$
declare
  -- ===== EDIT HERE ==========================================================
  project_url text := 'https://YOUR-PROJECT-REF.supabase.co';   -- your Project URL (README.md, Step 1)
  -- ==========================================================================
begin
  project_url := lower(regexp_replace(trim(project_url), '/+$', ''));
  if to_regclass('public.puzzles') is null then
    raise exception 'Run 1_schema.sql first.';
  end if;
  if project_url !~ '^https://[a-z0-9]{20}\.supabase\.co$' then
    raise exception 'Put your Project URL in the EDIT HERE line first (README.md, Step 1). It looks like https://abcdefghijklmnopqrst.supabase.co. Got "%".', project_url;
  end if;
  -- Where the app loads the pictures from (Step 3 uploads them there).
  insert into public.game_config (id, starter_hints, starter_shuffles, stage_clear_hints, stage_clear_shuffles, image_base_url)
  values (true, 2, 2, 1, 1, project_url || '/storage/v1/object/public/game-images/')
  on conflict (id) do update set image_base_url = excluded.image_base_url, updated_at = now();
end
$levels$;

-- ============================================================ stages and levels
-- The answers and clue readings are listed in CONTENT.md.
insert into public.stages (id, title, description, icon, cover_path, cover_alt, sort_order, is_published) values
  ('nature', 'Nature', 'Explore the beauty of the natural world with images of plants, animals, and breathtaking landscapes.', 'tree', 'covers/nature.webp', 'Aerial view of an evergreen forest', 1, true),
  ('sports', 'Sports', 'From the thrill of the game to iconic equipment, these puzzles combine your love of sports with a fun and challenging word game.', 'volleyball', 'covers/sports.webp', 'Numbered lanes of a red running track', 2, true),
  ('food', 'Food', 'Satisfy your craving for word puzzles! From delicious dishes to popular snacks, these puzzles will whet your appetite for fun.', 'burger', 'covers/food.webp', 'Trays of colourful food seen from above', 3, true)
on conflict (id) do update set title = excluded.title, description = excluded.description, icon = excluded.icon,
  cover_path = excluded.cover_path, cover_alt = excluded.cover_alt, sort_order = excluded.sort_order, is_published = excluded.is_published;

insert into public.puzzles (id, stage_id, level_number, answer_length, tile_ids, tile_letters, revision, is_published) values
  ('p001', 'nature', 1, 9, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['R', 'L', 'U', 'E', 'O', 'W', 'N', 'F', 'S', 'T']::text[], 1, true),
  ('p002', 'nature', 2, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['I', 'R', 'R', 'L', 'E', 'N', 'D', 'A', 'O', 'P']::text[], 1, true),
  ('p003', 'nature', 3, 9, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['I', 'F', 'L', 'A', 'K', 'W', 'E', 'N', 'S', 'O']::text[], 1, true),
  ('p004', 'nature', 4, 9, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['O', 'O', 'B', 'T', 'G', 'I', 'N', 'M', 'L', 'H']::text[], 1, true),
  ('p005', 'nature', 5, 7, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['O', 'N', 'I', 'W', 'B', 'E', 'D', 'A', 'R', 'T']::text[], 1, true),
  ('p006', 'food', 1, 7, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['E', 'R', 'C', 'T', 'P', 'K', 'A', 'A', 'S', 'N']::text[], 1, true),
  ('p007', 'food', 2, 7, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['C', 'A', 'C', 'L', 'O', 'T', 'K', 'E', 'P', 'U']::text[], 1, true),
  ('p008', 'food', 3, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['L', 'R', 'E', 'G', 'N', 'P', 'A', 'G', 'T', 'O']::text[], 1, true),
  ('p009', 'food', 4, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['M', 'E', 'R', 'A', 'I', 'A', 'L', 'L', 'T', 'B']::text[], 1, true),
  ('p010', 'food', 5, 10, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['E', 'E', 'A', 'E', 'H', 'E', 'S', 'C', 'K', 'C']::text[], 1, true),
  ('p011', 'sports', 1, 10, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['E', 'A', 'L', 'T', 'L', 'A', 'S', 'B', 'K', 'B']::text[], 1, true),
  ('p012', 'sports', 2, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['N', 'O', 'L', 'E', 'L', 'O', 'A', 'T', 'F', 'B']::text[], 1, true),
  ('p013', 'sports', 3, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['H', 'D', 'A', 'L', 'B', 'E', 'A', 'O', 'L', 'N']::text[], 1, true),
  ('p014', 'sports', 4, 10, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['K', 'B', 'E', 'A', 'D', 'T', 'S', 'A', 'O', 'R']::text[], 1, true),
  ('p015', 'sports', 5, 9, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['N', 'S', 'T', 'B', 'O', 'R', 'W', 'A', 'D', 'O']::text[], 1, true),
  ('p016', 'nature', 6, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['H', 'E', 'F', 'A', 'I', 'S', 'T', 'L', 'S', 'R']::text[], 1, true),
  ('p017', 'nature', 7, 9, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['F', 'N', 'E', 'T', 'A', 'W', 'R', 'L', 'L', 'A']::text[], 1, true),
  ('p018', 'food', 6, 9, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['T', 'P', 'L', 'E', 'P', 'N', 'I', 'P', 'E', 'A']::text[], 1, true),
  ('p019', 'food', 7, 10, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['S', 'A', 'R', 'R', 'E', 'Y', 'B', 'R', 'T', 'W']::text[], 1, true),
  ('p020', 'sports', 6, 7, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['D', 'V', 'T', 'K', 'L', 'I', 'O', 'S', 'E', 'Y']::text[], 1, true),
  ('p021', 'sports', 7, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['A', 'E', 'M', 'I', 'I', 'W', 'S', 'S', 'T', 'U']::text[], 1, true),
  ('p022', 'nature', 8, 7, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['U', 'Y', 'G', 'R', 'A', 'D', 'B', 'E', 'S', 'L']::text[], 1, true),
  ('p023', 'nature', 9, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['E', 'E', 'A', 'R', 'T', 'O', 'S', 'S', 'H', 'L']::text[], 1, true),
  ('p024', 'nature', 10, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['R', 'L', 'O', 'F', 'A', 'B', 'L', 'E', 'U', 'G']::text[], 1, true),
  ('p025', 'nature', 11, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['R', 'E', 'H', 'G', 'O', 'H', 'G', 'S', 'D', 'E']::text[], 1, true),
  ('p026', 'nature', 12, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['X', 'T', 'O', 'F', 'E', 'R', 'L', 'V', 'O', 'G']::text[], 1, true),
  ('p027', 'nature', 13, 9, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['Y', 'T', 'U', 'F', 'L', 'S', 'E', 'B', 'T', 'R']::text[], 1, true),
  ('p028', 'nature', 14, 9, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['O', 'U', 'S', 'L', 'E', 'T', 'E', 'H', 'E', 'R']::text[], 1, true),
  ('p029', 'nature', 15, 9, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['E', 'W', 'O', 'H', 'R', 'T', 'S', 'R', 'M', 'A']::text[], 1, true),
  ('p030', 'nature', 16, 9, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['O', 'S', 'O', 'L', 'T', 'D', 'O', 'A', 'T', 'R']::text[], 1, true),
  ('p031', 'nature', 17, 10, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['S', 'T', 'E', 'C', 'L', 'S', 'D', 'A', 'A', 'N']::text[], 1, true),
  ('p032', 'food', 8, 6, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['O', 'R', 'C', 'E', 'A', 'T', 'U', 'S', 'P', 'N']::text[], 1, true),
  ('p033', 'food', 9, 6, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['P', 'L', 'A', 'R', 'S', 'T', 'E', 'C', 'O', 'T']::text[], 1, true),
  ('p034', 'food', 10, 7, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['R', 'T', 'E', 'S', 'A', 'A', 'O', 'M', 'N', 'L']::text[], 1, true),
  ('p035', 'food', 11, 9, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['M', 'E', 'U', 'S', 'B', 'H', 'R', 'G', 'R', 'A']::text[], 1, true),
  ('p036', 'food', 12, 9, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['K', 'R', 'S', 'K', 'I', 'H', 'M', 'L', 'A', 'E']::text[], 1, true),
  ('p037', 'food', 13, 9, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['N', 'O', 'E', 'B', 'Y', 'C', 'H', 'S', 'M', 'O']::text[], 1, true),
  ('p038', 'food', 14, 9, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['D', 'A', 'C', 'C', 'S', 'N', 'A', 'N', 'E', 'Y']::text[], 1, true),
  ('p039', 'food', 15, 10, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['E', 'O', 'R', 'A', 'L', 'T', 'E', 'M', 'N', 'W']::text[], 1, true),
  ('p040', 'food', 16, 10, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['G', 'R', 'T', 'R', 'F', 'U', 'E', 'I', 'A', 'P']::text[], 1, true),
  ('p041', 'food', 17, 10, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['R', 'T', 'C', 'S', 'I', 'K', 'B', 'D', 'A', 'E']::text[], 1, true),
  ('p042', 'sports', 8, 7, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['T', 'N', 'K', 'P', 'E', 'A', 'S', 'D', 'E', 'L']::text[], 1, true),
  ('p043', 'sports', 9, 7, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['N', 'R', 'E', 'R', 'C', 'T', 'A', 'S', 'A', 'C']::text[], 1, true),
  ('p044', 'sports', 10, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['S', 'O', 'N', 'L', 'E', 'P', 'G', 'O', 'T', 'A']::text[], 1, true),
  ('p045', 'sports', 11, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['N', 'H', 'A', 'R', 'B', 'A', 'D', 'D', 'E', 'S']::text[], 1, true),
  ('p046', 'sports', 12, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['B', 'O', 'N', 'T', 'R', 'S', 'L', 'I', 'A', 'A']::text[], 1, true),
  ('p047', 'sports', 13, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['T', 'C', 'E', 'E', 'A', 'L', 'R', 'O', 'S', 'H']::text[], 1, true),
  ('p048', 'sports', 14, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['S', 'I', 'R', 'E', 'F', 'D', 'N', 'A', 'U', 'W']::text[], 1, true),
  ('p049', 'sports', 15, 9, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['A', 'S', 'E', 'C', 'T', 'T', 'H', 'O', 'P', 'W']::text[], 1, true),
  ('p050', 'sports', 16, 10, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['E', 'K', 'E', 'L', 'L', 'T', 'T', 'B', 'E', 'L']::text[], 1, true),
  ('p051', 'sports', 17, 10, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['G', 'A', 'U', 'M', 'U', 'R', 'T', 'D', 'O', 'H']::text[], 1, true)
on conflict (id) do update set stage_id = excluded.stage_id, level_number = excluded.level_number, answer_length = excluded.answer_length,
  tile_ids = excluded.tile_ids, tile_letters = excluded.tile_letters, is_published = excluded.is_published;

insert into public.puzzle_clues (puzzle_id, clue_order, image_path, alt_text, credit_name, credit_url, license) values
  ('p001', 1, 'nature/p001/a.webp', 'A bright sun disk glowing in an orange sky', 'Sam Clickx', 'https://www.pexels.com/photo/the-sun-across-the-orange-sky-14472872/', 'Pexels License'),
  ('p001', 2, 'nature/p001/b.webp', 'A single pink flower on a pink background', 'Mike Murray', 'https://www.pexels.com/photo/pink-flower-on-pink-background-5907666/', 'Pexels License'),
  ('p002', 1, 'nature/p002/a.webp', 'Heavy rain streaks falling under a street light at night', 'Xuân Thống Trần', 'https://www.pexels.com/photo/19129175/', 'Pexels License'),
  ('p002', 2, 'nature/p002/b.webp', 'A single water drop splashing into still water', 'Quang Nguyen Vinh', 'https://www.pexels.com/photo/10615852/', 'Pexels License'),
  ('p003', 1, 'nature/p003/a.webp', 'Fresh white snow covering tree branches', 'cottonbro studio', 'https://www.pexels.com/photo/7353576/', 'Pexels License'),
  ('p003', 2, 'nature/p003/b.webp', 'Golden breakfast cereal flakes falling against a dark background', 'Lucas', 'https://www.pexels.com/photo/a-few-cornflakes-fall-in-bowl-13463686/', 'Pexels License'),
  ('p004', 1, 'nature/p004/a.webp', 'A full moon on a black night sky', 'Ludwig Kwan', 'https://www.pexels.com/photo/6974208/', 'Pexels License'),
  ('p004', 2, 'nature/p004/b.webp', 'A glowing light bulb in the dark', 'Daniel Reche', 'https://www.pexels.com/photo/1556704/', 'Pexels License'),
  ('p005', 1, 'nature/p005/a.webp', 'Rain splashing onto a wet surface', 'Pixabay', 'https://www.pexels.com/photo/rain-drops-459451/', 'Pexels License'),
  ('p005', 2, 'nature/p005/b.webp', 'A large red ribbon bow', 'Laura James', 'https://www.pexels.com/photo/gift-box-decorated-with-red-ribbon-6102143/', 'Pexels License'),
  ('p006', 1, 'food/p006/a.webp', 'An empty black frying pan on a wooden table', 'Engin Akyurt', 'https://www.pexels.com/photo/cast-iron-skillet-on-table-with-species-1435909/', 'Pexels License'),
  ('p006', 2, 'food/p006/b.webp', 'A slice of chocolate layer cake on a plate', 'Cesar Eduardo', 'https://www.pexels.com/photo/30699756/', 'Pexels License'),
  ('p007', 1, 'food/p007/a.webp', 'A plain white cup on a saucer', 'Artem Podrez', 'https://www.pexels.com/photo/6800935/', 'Pexels License'),
  ('p007', 2, 'food/p007/b.webp', 'A slice of striped layer cake with berry filling', 'Natalia Sevruk', 'https://www.pexels.com/photo/28042335/', 'Pexels License'),
  ('p008', 1, 'food/p008/a.webp', 'A single brown egg on a dark surface', 'Ben Molyneux', 'https://www.pexels.com/photo/19891634/', 'Pexels License'),
  ('p008', 2, 'food/p008/b.webp', 'A green leafy plant in a white pot', 'Zoe Tao', 'https://www.pexels.com/photo/12207825/', 'Pexels License'),
  ('p009', 1, 'food/p009/a.webp', 'A raw cut of red meat on a wooden board', 'Kristya Nugraha', 'https://www.pexels.com/photo/close-up-of-raw-steak-meat-5045090/', 'Pexels License'),
  ('p009', 2, 'food/p009/b.webp', 'A yellow ball on a black background', 'icon0 com', 'https://www.pexels.com/photo/floating-tennis-ball-226584/', 'Pexels License'),
  ('p010', 1, 'food/p010/a.webp', 'Wedges of yellow hard cheese', 'Ilo Frey', 'https://www.pexels.com/photo/close-up-of-rustic-cheese-wheels-and-wedges-38770265/', 'Pexels License'),
  ('p010', 2, 'food/p010/b.webp', 'A round two-layer cake with white frosting', 'Yulia Oliinychenko', 'https://www.pexels.com/photo/studio-shot-of-a-creamy-cake-19651099/', 'Pexels License'),
  ('p011', 1, 'sports/p011/a.webp', 'An empty woven wicker basket with a handle', 'Tofros.com', 'https://www.pexels.com/photo/white-wicker-basket-on-brick-surface-274050/', 'Pexels License'),
  ('p011', 2, 'sports/p011/b.webp', 'A striped ball floating in a blue pool', 'Andres Victorero', 'https://www.pexels.com/photo/beach-ball-floating-on-water-7449674/', 'Pexels License'),
  ('p012', 1, 'sports/p012/a.webp', 'A bare foot standing on tiptoe', 'ROCKETMANN TEAM', 'https://www.pexels.com/photo/9486779/', 'Pexels License'),
  ('p012', 2, 'sports/p012/b.webp', 'A yellow ball resting on green grass', 'Simon Gough', 'https://www.pexels.com/photo/soccer-ball-on-grass-15589132/', 'Pexels License'),
  ('p013', 1, 'sports/p013/a.webp', 'An open hand with the palm facing forward', 'Kevin Malik', 'https://www.pexels.com/photo/person-s-hand-doing-stop-hand-sign-9017588/', 'Pexels License'),
  ('p013', 2, 'sports/p013/b.webp', 'A pastel striped ball on a pale pink floor', 'Rodion Kutsaiev', 'https://www.pexels.com/photo/white-yellow-and-blue-ball-8566875/', 'Pexels License'),
  ('p014', 1, 'sports/p014/a.webp', 'A white roller skate with pink wheels', 'Laura Stanley', 'https://www.pexels.com/photo/2005992/', 'Pexels License'),
  ('p014', 2, 'sports/p014/b.webp', 'A flat rectangular wooden board', 'Engin Akyurt', 'https://www.pexels.com/photo/a-chopping-board-on-a-wooden-surface-7415265/', 'Pexels License'),
  ('p015', 1, 'sports/p015/a.webp', 'Deep snow covering the ground beside a wooden fence', 'Vlad Chețan', 'https://www.pexels.com/photo/3509418/', 'Pexels License'),
  ('p015', 2, 'sports/p015/b.webp', 'Long wooden boards standing side by side', 'Vladimir Gladkov', 'https://www.pexels.com/photo/6208155/', 'Pexels License'),
  ('p016', 1, 'nature/p016/a.webp', 'A glittering gold star decoration hanging on a string', 'Burak The Weekender', 'https://www.pexels.com/photo/close-up-photography-of-star-covered-with-glitters-735871/', 'Pexels License'),
  ('p016', 2, 'nature/p016/b.webp', 'An orange fish swimming against a black background', 'Daniel Franco', 'https://www.pexels.com/photo/goldfish-on-black-background-15443896/', 'Pexels License'),
  ('p017', 1, 'nature/p017/a.webp', 'Rippling blue water lit by sunlight', 'Pixabay', 'https://www.pexels.com/photo/blue-body-of-water-261152/', 'Pexels License'),
  ('p017', 2, 'nature/p017/b.webp', 'Orange autumn maple leaves against a blue sky', 'AS Photography', 'https://www.pexels.com/photo/orange-maple-tree-during-daytime-94848/', 'Pexels License'),
  ('p018', 1, 'food/p018/a.webp', 'A pine branch with green needles and small cones', 'Brett Sayles', 'https://www.pexels.com/photo/close-up-photo-of-pine-tree-1073072/', 'Pexels License'),
  ('p018', 2, 'food/p018/b.webp', 'A single red apple on a white surface', 'Evgeniy Alekseyev', 'https://www.pexels.com/photo/one-red-apple-7333127/', 'Pexels License'),
  ('p019', 1, 'food/p019/a.webp', 'A glass full of pink drinking straws on a blue background', 'Arturo A', 'https://www.pexels.com/photo/close-up-of-a-glass-with-pink-plastic-straws-15049105/', 'Pexels License'),
  ('p019', 2, 'food/p019/b.webp', 'A pile of fresh blueberries', 'K', 'https://www.pexels.com/photo/close-up-photo-of-blueberries-2539170/', 'Pexels License'),
  ('p020', 1, 'sports/p020/a.webp', 'A blue sky with fluffy white clouds', 'icon0 com', 'https://www.pexels.com/photo/blue-sky-and-white-clouds-231009/', 'Pexels License'),
  ('p020', 2, 'sports/p020/b.webp', 'A man diving head first into a swimming pool', 'Kindel Media', 'https://www.pexels.com/photo/a-man-diving-in-the-pool-8688192/', 'Pexels License'),
  ('p021', 1, 'sports/p021/a.webp', 'A swimmer doing front crawl in a pool lane', 'David Hou', 'https://www.pexels.com/photo/competitive-swimmer-in-action-in-a-pool-30191394/', 'Pexels License'),
  ('p021', 2, 'sports/p021/b.webp', 'A dark suit, shirt and tie on a wooden hanger', 'Alexander Mass', 'https://www.pexels.com/photo/a-suit-and-tie-hanging-on-a-hanger-27871997/', 'Pexels License'),
  ('p022', 1, 'nature/p022/a.webp', 'A smiling woman in a white top with her arms crossed', 'Alexander Mass', 'https://www.pexels.com/photo/elegant-portrait-of-a-confident-woman-39325101/', 'Pexels License'),
  ('p022', 2, 'nature/p022/b.webp', 'A striped beetle on a green leaf', 'cassius cardoso', 'https://www.pexels.com/photo/close-up-of-a-beetle-sitting-on-a-leaf-26545021/', 'Pexels License'),
  ('p023', 1, 'nature/p023/a.webp', 'Deep blue sea meeting a clear sky at the horizon', 'Je Hwan Lee', 'https://www.pexels.com/photo/endless-blue-ocean-horizon-under-clear-sky-36475851/', 'Pexels License'),
  ('p023', 2, 'nature/p023/b.webp', 'A brown horse with a white blaze looking out of a stable window', 'Ali Senan Köroğlu', 'https://www.pexels.com/photo/close-up-portrait-of-a-brown-horse-in-a-barn-32286998/', 'Pexels License'),
  ('p024', 1, 'nature/p024/a.webp', 'A pale bull standing in a green pasture', 'Antonio López', 'https://www.pexels.com/photo/majestic-bull-in-natural-pastoral-landscape-35844489/', 'Pexels License'),
  ('p024', 2, 'nature/p024/b.webp', 'A bright green frog sitting on a rock', 'Fotis Michalainas', 'https://www.pexels.com/photo/vibrant-green-frog-resting-on-rocky-terrain-30835534/', 'Pexels License'),
  ('p025', 1, 'nature/p025/a.webp', 'A neatly trimmed green hedge beside a path', 'Haberdoedas Photography', 'https://www.pexels.com/photo/tranquil-alley-with-lush-green-hedges-32460001/', 'Pexels License'),
  ('p025', 2, 'nature/p025/b.webp', 'A young pig standing on a gravel farmyard', 'Keith Cassill', 'https://www.pexels.com/photo/piglet-on-a-farm-in-ohio-usa-37073014/', 'Pexels License'),
  ('p026', 1, 'nature/p026/a.webp', 'A red fox looking straight at the camera', 'Tomáš Malík', 'https://www.pexels.com/photo/a-fox-sitting-outdoors-23914490/', 'Pexels License'),
  ('p026', 2, 'nature/p026/b.webp', 'Two hands in white protective gloves', 'Sora Shimazaki', 'https://www.pexels.com/photo/anonymous-woman-hands-in-protective-gloves-in-blue-studio-5938655/', 'Pexels License'),
  ('p027', 1, 'nature/p027/a.webp', 'A soft block of yellow butter in a dish', 'Lupa Byds', 'https://www.pexels.com/photo/stick-of-butter-on-a-cutting-board-12162627/', 'Pexels License'),
  ('p027', 2, 'nature/p027/b.webp', 'A housefly resting on a green leaf', 'Eco Graphy', 'https://www.pexels.com/photo/fly-on-leaf-19057181/', 'Pexels License'),
  ('p028', 1, 'nature/p028/a.webp', 'A single tree on a green hill under a cloudy sky', 'Volker Thimm', 'https://www.pexels.com/photo/a-tree-in-the-middle-of-a-field-10018238/', 'Pexels License'),
  ('p028', 2, 'nature/p028/b.webp', 'A two-storey house with a white garage door', 'Curtis Adams', 'https://www.pexels.com/photo/white-and-gray-house-under-the-blue-sky-4832530/', 'Pexels License'),
  ('p029', 1, 'nature/p029/a.webp', 'Planet Earth seen from space', 'Zelch Csaba', 'https://www.pexels.com/photo/earth-from-space-showing-continents-and-oceans-30596254/', 'Pexels License'),
  ('p029', 2, 'nature/p029/b.webp', 'A pink worm crawling across damp soil', 'Leni', 'https://www.pexels.com/photo/earthworm-on-brown-soil-7670144/', 'Pexels License'),
  ('p030', 1, 'nature/p030/a.webp', 'A brown warty toad on rocky ground', 'Helmut Retsch', 'https://www.pexels.com/photo/close-up-of-a-common-toad-on-rocky-ground-37017323/', 'Pexels License'),
  ('p030', 2, 'nature/p030/b.webp', 'Two tall wooden stools in a kitchen', 'Max Vakhtbovych', 'https://www.pexels.com/photo/wooden-stools-placed-near-cabinets-in-kitchen-7046171/', 'Pexels License'),
  ('p031', 1, 'nature/p031/a.webp', 'Wind ripples across a sand dune', 'MART PRODUCTION', 'https://www.pexels.com/photo/photo-of-sand-dunes-in-a-desert-8869381/', 'Pexels License'),
  ('p031', 2, 'nature/p031/b.webp', 'A tall stone castle with many towers above a forest', 'Travel with Lenses', 'https://www.pexels.com/photo/majestic-eltz-castle-surrounded-by-lush-forests-38279152/', 'Pexels License'),
  ('p032', 1, 'food/p032/a.webp', 'A bowl of green peas with an open pea pod', 'R Khalil', 'https://www.pexels.com/photo/green-peas-on-white-ceramic-bowl-768089/', 'Pexels License'),
  ('p032', 2, 'food/p032/b.webp', 'Close-up of walnuts in their shells', 'Mustafa Akın', 'https://www.pexels.com/photo/close-up-of-unshelled-walnuts-for-health-and-nutrition-39432877/', 'Pexels License'),
  ('p033', 1, 'food/p033/a.webp', 'A cup of tea with a slice of lemon', 'betül nur akyürek', 'https://www.pexels.com/photo/tea-cup-with-lemon-slice-by-lakeside-34835064/', 'Pexels License'),
  ('p033', 2, 'food/p033/b.webp', 'Large steel cooking pots on a stove', 'Mateusz Feliksik', 'https://www.pexels.com/photo/stainless-steel-pots-on-a-stove-13533551/', 'Pexels License'),
  ('p034', 1, 'food/p034/a.webp', 'Golden oat seed heads against a green background', 'Irshad Ahmad', 'https://www.pexels.com/photo/close-up-of-oat-plant-with-green-background-33742338/', 'Pexels License'),
  ('p034', 2, 'food/p034/b.webp', 'A plated dinner of meat, carrots and asparagus', 'Rene Terp', 'https://www.pexels.com/photo/cooked-meat-with-vegetable-garnish-on-white-plate-1327393/', 'Pexels License'),
  ('p035', 1, 'food/p035/a.webp', 'Slices of ham on a serving board', 'TUBARONES PHOTOGRAPHY', 'https://www.pexels.com/photo/ham-slices-with-chive-9670688/', 'Pexels License'),
  ('p035', 2, 'food/p035/b.webp', 'A tall burger with cheese and bacon on a wooden board', 'Natan Machado Fotografia Gastronômica', 'https://www.pexels.com/photo/delicious-burgers-on-wooden-boards-on-table-15010285/', 'Pexels License'),
  ('p036', 1, 'food/p036/a.webp', 'A glass of milk on a stone ledge', 'Pixabay', 'https://www.pexels.com/photo/clear-milk-glass-236010/', 'CC0'),
  ('p036', 2, 'food/p036/b.webp', 'Two people shaking hands', 'Bia Limova', 'https://www.pexels.com/photo/professional-handshake-in-business-meeting-33175650/', 'Pexels License'),
  ('p037', 1, 'food/p037/a.webp', 'Small jars of honey with wooden dippers', 'Rachel Claire', 'https://www.pexels.com/photo/honey-in-glass-jars-5865194/', 'Pexels License'),
  ('p037', 2, 'food/p037/b.webp', 'A woman combing her long hair with a wooden comb', 'cottonbro studio', 'https://www.pexels.com/photo/woman-in-white-crew-neck-shirt-combing-her-hair-6144285/', 'Pexels License'),
  ('p038', 1, 'food/p038/a.webp', 'A pile of colourful wrapped sweets', 'Ilo Frey', 'https://www.pexels.com/photo/selective-focus-photography-of-candies-2350388/', 'Pexels License'),
  ('p038', 2, 'food/p038/b.webp', 'Colourful walking canes laid out side by side', 'Dai Walk', 'https://www.pexels.com/photo/colorful-designer-walking-canes-display-38029990/', 'Pexels License'),
  ('p039', 1, 'food/p039/a.webp', 'A tall glass of water by a turquoise sea', 'Ela F. Yegen Koumpos', 'https://www.pexels.com/photo/glass-of-water-by-the-turquoise-sea-34199673/', 'Pexels License'),
  ('p039', 2, 'food/p039/b.webp', 'Half an orange melon on a linen cloth', 'Cup of Couple', 'https://www.pexels.com/photo/a-sliced-melon-on-a-piece-of-cloth-7657263/', 'Pexels License'),
  ('p040', 1, 'food/p040/a.webp', 'A bunch of ripe purple grapes on the vine', 'Tahir Xəlfəquliyev', 'https://www.pexels.com/photo/close-up-of-ripe-purple-grapes-in-vineyard-33344322/', 'Pexels License'),
  ('p040', 2, 'food/p040/b.webp', 'Baskets of oranges and other fruit at a market', 'M Kamran Arvi', 'https://www.pexels.com/photo/fruit-in-baskets-16243826/', 'Pexels License'),
  ('p041', 1, 'food/p041/a.webp', 'Two golden loaves of bread', 'Pixabay', 'https://www.pexels.com/photo/two-brown-baked-breads-on-table-209206/', 'CC0'),
  ('p041', 2, 'food/p041/b.webp', 'A bundle of thin wooden sticks tied together', 'Umar Aliyu', 'https://www.pexels.com/photo/bundle-of-wooden-sticks-in-outdoor-market-34599424/', 'Pexels License'),
  ('p042', 1, 'sports/p042/a.webp', 'A woman in sportswear holding her knee', 'Kindel Media', 'https://www.pexels.com/photo/close-up-of-woman-sitting-while-holding-knees-7298645/', 'Pexels License'),
  ('p042', 2, 'sports/p042/b.webp', 'A brown notepad with a pen', 'Cup of Couple', 'https://www.pexels.com/photo/close-up-shot-of-a-pen-on-a-notepad-7657381/', 'Pexels License'),
  ('p043', 1, 'sports/p043/a.webp', 'Women sprinting in a track race', 'William Warby', 'https://www.pexels.com/photo/women-running-on-track-19613736/', 'Pexels License'),
  ('p043', 2, 'sports/p043/b.webp', 'A red vintage car parked on a street', 'ENIO ENGENHEIRO', 'https://www.pexels.com/photo/vintage-cars-in-sunset-light-on-urban-street-36709317/', 'Pexels License'),
  ('p044', 1, 'sports/p044/a.webp', 'A football goal with a net on a grass field', 'Andrew Patrick Photo', 'https://www.pexels.com/photo/soccer-field-surrounded-by-trees-18026260/', 'Pexels License'),
  ('p044', 2, 'sports/p044/b.webp', 'A row of old wooden posts in the countryside', 'Candid Flaneur', 'https://www.pexels.com/photo/rustic-wooden-fence-in-english-countryside-32549256/', 'Pexels License'),
  ('p045', 1, 'sports/p045/a.webp', 'Side view of a young man''s head', 'Bryce Carithers', 'https://www.pexels.com/photo/man-in-black-crew-neck-shirt-8929305/', 'Pexels License'),
  ('p045', 2, 'sports/p045/b.webp', 'A rock band playing guitars on stage', 'Pixabay', 'https://www.pexels.com/photo/group-of-four-men-rock-band-210887/', 'CC0'),
  ('p046', 1, 'sports/p046/a.webp', 'Big white sails against a sunset sky', 'Airam Dato-on', 'https://www.pexels.com/photo/white-sails-of-sailboat-at-sunset-15186521/', 'Pexels License'),
  ('p046', 2, 'sports/p046/b.webp', 'A small rowing boat tied at a dock', 'Amoria Made', 'https://www.pexels.com/photo/serene-rowboat-by-tranquil-dockside-waters-29547116/', 'Pexels License'),
  ('p047', 1, 'sports/p047/a.webp', 'A pair of grey sneakers on a shiny display', 'Luis Quintero', 'https://www.pexels.com/photo/shoes-on-display-13536939/', 'Pexels License'),
  ('p047', 2, 'sports/p047/b.webp', 'Close-up of white lace fabric with a flower pattern', 'Maria Tyutina', 'https://www.pexels.com/photo/close-up-of-lace-fabric-7498815/', 'Pexels License'),
  ('p048', 1, 'sports/p048/a.webp', 'A white wind turbine under a blue sky', 'Scott Platt', 'https://www.pexels.com/photo/white-wind-turbines-under-the-blue-sky-10174791/', 'Pexels License'),
  ('p048', 2, 'sports/p048/b.webp', 'A surfer riding a turquoise wave, seen from above', 'Jess Loiterton', 'https://www.pexels.com/photo/man-creating-waves-wile-surfi-5232570/', 'Pexels License'),
  ('p049', 1, 'sports/p049/a.webp', 'A red stop sign against a blue sky', 'Efrem Efre', 'https://www.pexels.com/photo/sign-26148069/', 'Pexels License'),
  ('p049', 2, 'sports/p049/b.webp', 'A black wristwatch with a white face', 'Brunxs', 'https://www.pexels.com/photo/minimalist-black-and-white-analog-wristwatch-33524465/', 'Pexels License'),
  ('p050', 1, 'sports/p050/a.webp', 'A copper kettle and a steel kettle on a kitchen counter', 'H. Hümâ Yardim', 'https://www.pexels.com/photo/stainless-kettles-on-the-gas-stove-12974474/', 'Pexels License'),
  ('p050', 2, 'sports/p050/b.webp', 'A shiny golden bell hanging against the sky', 'Esmerald Heqimaj', 'https://www.pexels.com/photo/golden-bell-hanging-against-blue-sky-34445331/', 'Pexels License'),
  ('p051', 1, 'sports/p051/a.webp', 'A smiling mouth with pink lipstick', 'Shiny Diamond', 'https://www.pexels.com/photo/close-up-photo-of-woman-with-pink-lipstick-smiling-3762402/', 'Pexels License'),
  ('p051', 2, 'sports/p051/b.webp', 'A ceremonial guard in a red uniform and tall black hat', 'Sergio Benitez', 'https://www.pexels.com/photo/canadian-ceremonial-guard-in-traditional-uniform-35107257/', 'Pexels License')
on conflict (puzzle_id, clue_order) do update set image_path = excluded.image_path, alt_text = excluded.alt_text,
  credit_name = excluded.credit_name, credit_url = excluded.credit_url, license = excluded.license;

insert into private.puzzle_solutions (puzzle_id, answer, accepted_variants, clue_reading, explanation) values
  ('p001', 'SUNFLOWER', '{}', 'SUN + FLOWER', 'Young sunflowers turn to follow the sun across the sky.'),
  ('p002', 'RAINDROP', '{}', 'RAIN + DROP', 'A falling raindrop is shaped more like a bun than a teardrop.'),
  ('p003', 'SNOWFLAKE', '{}', 'SNOW + FLAKE', 'Most snowflakes have six sides because of the way ice crystals grow.'),
  ('p004', 'MOONLIGHT', '{}', 'MOON + LIGHT', 'Moonlight is sunlight bouncing off the surface of the Moon.'),
  ('p005', 'RAINBOW', '{}', 'RAIN + BOW', 'Sunlight bends through raindrops and spreads into a curved, coloured bow.'),
  ('p006', 'PANCAKE', '{}', 'PAN + CAKE', 'A pancake is a thin, flat cake cooked in a frying pan.'),
  ('p007', 'CUPCAKE', '{}', 'CUP + CAKE', 'Early cupcakes were baked in cups, and their ingredients were measured by the cup.'),
  ('p008', 'EGGPLANT', '{}', 'EGG + PLANT', 'Early eggplants were small, white and shaped like eggs.'),
  ('p009', 'MEATBALL', '{}', 'MEAT + BALL', 'A meatball is minced meat rolled into a ball and cooked.'),
  ('p010', 'CHEESECAKE', '{}', 'CHEESE + CAKE', 'Cheesecake gets its creamy filling from soft cheese such as cream cheese.'),
  ('p011', 'BASKETBALL', '{}', 'BASKET + BALL', 'The first basketball games used a peach basket as the hoop.'),
  ('p012', 'FOOTBALL', '{}', 'FOOT + BALL', 'Football players move the ball mostly with their feet.'),
  ('p013', 'HANDBALL', '{}', 'HAND + BALL', 'In handball, players pass and throw the ball with their hands.'),
  ('p014', 'SKATEBOARD', '{}', 'SKATE + BOARD', 'The first skateboards were roller-skate wheels fixed to wooden boards.'),
  ('p015', 'SNOWBOARD', '{}', 'SNOW + BOARD', 'An early snowboard, the Snurfer, was made by joining two skis together.'),
  ('p016', 'STARFISH', '{}', 'STAR + FISH', 'Starfish are not fish at all. They are sea stars, cousins of sea urchins.'),
  ('p017', 'WATERFALL', '{}', 'WATER + FALL', 'Angel Falls in Venezuela is the tallest waterfall in the world, at 979 metres.'),
  ('p018', 'PINEAPPLE', '{}', 'PINE + APPLE', 'European explorers named the fruit pineapple because it looked like a pine cone.'),
  ('p019', 'STRAWBERRY', '{}', 'STRAW + BERRY', 'A strawberry carries its seeds on the outside, about 200 on each berry.'),
  ('p020', 'SKYDIVE', '{}', 'SKY + DIVE', 'Skydivers fall at about 200 km/h before they open their parachutes.'),
  ('p021', 'SWIMSUIT', '{}', 'SWIM + SUIT', 'Early swimsuits were made of wool, which grew heavy in the water.'),
  ('p022', 'LADYBUG', '{}', 'LADY + BUG', 'Ladybugs eat aphids, tiny insects that damage garden plants.'),
  ('p023', 'SEAHORSE', '{}', 'SEA + HORSE', 'Seahorse fathers carry the eggs in a pouch until the babies hatch.'),
  ('p024', 'BULLFROG', '{}', 'BULL + FROG', 'The bullfrog is named for its deep call, which sounds like a bellowing bull.'),
  ('p025', 'HEDGEHOG', '{}', 'HEDGE + HOG', 'Hedgehogs got their name from searching hedges for food and grunting like pigs.'),
  ('p026', 'FOXGLOVE', '{}', 'FOX + GLOVE', 'Foxglove flowers grow in tall spikes of bells. The plant is poisonous to eat.'),
  ('p027', 'BUTTERFLY', '{}', 'BUTTER + FLY', 'Butterflies taste with their feet.'),
  ('p028', 'TREEHOUSE', '{}', 'TREE + HOUSE', 'A treehouse rests on the tree itself, so builders choose strong, healthy trees.'),
  ('p029', 'EARTHWORM', '{}', 'EARTH + WORM', 'Earthworms have no lungs. They breathe through their skin.'),
  ('p030', 'TOADSTOOL', '{}', 'TOAD + STOOL', 'Toadstool is an old name for a mushroom, often one that is poisonous.'),
  ('p031', 'SANDCASTLE', '{}', 'SAND + CASTLE', 'Damp sand builds a stronger castle than dry sand, because water helps the grains stick.'),
  ('p032', 'PEANUT', '{}', 'PEA + NUT', 'Peanuts are not true nuts. They are legumes, like peas and beans.'),
  ('p033', 'TEAPOT', '{}', 'TEA + POT', 'Teapots were first made in China hundreds of years ago.'),
  ('p034', 'OATMEAL', '{}', 'OAT + MEAL', 'Oatmeal is oats cooked in water or milk until soft.'),
  ('p035', 'HAMBURGER', '{}', 'HAM + BURGER', 'The hamburger is named after the city of Hamburg in Germany, not after ham.'),
  ('p036', 'MILKSHAKE', '{}', 'MILK + SHAKE', 'A milkshake is milk and ice cream shaken or blended until frothy.'),
  ('p037', 'HONEYCOMB', '{}', 'HONEY + COMB', 'Bees build honeycomb from wax, in six-sided cells that store honey.'),
  ('p038', 'CANDYCANE', '{}', 'CANDY + CANE', 'A candy cane is a striped candy stick with a hook, like a walking cane.'),
  ('p039', 'WATERMELON', '{}', 'WATER + MELON', 'A watermelon is about 92 percent water.'),
  ('p040', 'GRAPEFRUIT', '{}', 'GRAPE + FRUIT', 'Grapefruits grow in bunches on the tree, a bit like grapes.'),
  ('p041', 'BREADSTICK', '{}', 'BREAD + STICK', 'Breadsticks, called grissini in Italy, first came from the city of Turin.'),
  ('p042', 'KNEEPAD', '{}', 'KNEE + PAD', 'Kneepads protect your knees when you skate, play volleyball or slide.'),
  ('p043', 'RACECAR', '{}', 'RACE + CAR', 'RACECAR reads the same forwards and backwards.'),
  ('p044', 'GOALPOST', '{}', 'GOAL + POST', 'The posts of a football goal stand 7.32 metres apart.'),
  ('p045', 'HEADBAND', '{}', 'HEAD + BAND', 'A sports headband soaks up sweat so it does not run into your eyes.'),
  ('p046', 'SAILBOAT', '{}', 'SAIL + BOAT', 'A sailboat can travel into the wind by zigzagging, which sailors call tacking.'),
  ('p047', 'SHOELACE', '{}', 'SHOE + LACE', 'The small plastic tip at the end of a shoelace is called an aglet.'),
  ('p048', 'WINDSURF', '{}', 'WIND + SURF', 'Windsurfers steer by tilting the sail forward and back.'),
  ('p049', 'STOPWATCH', '{}', 'STOP + WATCH', 'Sprint races are timed to a hundredth of a second.'),
  ('p050', 'KETTLEBELL', '{}', 'KETTLE + BELL', 'A kettlebell is an iron ball with a handle, shaped a bit like a kettle.'),
  ('p051', 'MOUTHGUARD', '{}', 'MOUTH + GUARD', 'A mouthguard protects your teeth in sports like boxing, hockey and rugby.')
on conflict (puzzle_id) do update set answer = excluded.answer, accepted_variants = excluded.accepted_variants,
  clue_reading = excluded.clue_reading, explanation = excluded.explanation;

-- ============================================================ daily puzzles
-- The hidden 'daily' stage turns over one of these puzzles a day (see public.daily_today).
-- They reuse pictures from the stage levels, so their credits are copied from those rows.
insert into public.stages (id, title, description, icon, cover_path, cover_alt, sort_order, is_published, kind) values
  ('daily', 'Daily puzzle', 'A new two-picture word every day.', 'star', 'covers/nature.webp', 'Aerial view of an evergreen forest', 99, true, 'daily')
on conflict (id) do update set title = excluded.title, description = excluded.description, icon = excluded.icon,
  cover_path = excluded.cover_path, cover_alt = excluded.cover_alt, sort_order = excluded.sort_order,
  is_published = excluded.is_published, kind = excluded.kind;

insert into public.puzzles (id, stage_id, level_number, answer_length, tile_ids, tile_letters, revision, is_published) values
  ('p101', 'daily', 1, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['C', 'O', 'R', 'B', 'E', 'U', 'A', 'D', 'P', 'S']::text[], 1, true),
  ('p102', 'daily', 2, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['B', 'N', 'S', 'W', 'E', 'L', 'O', 'T', 'L', 'A']::text[], 1, true),
  ('p103', 'daily', 3, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['N', 'U', 'H', 'L', 'R', 'T', 'G', 'I', 'E', 'S']::text[], 1, true),
  ('p104', 'daily', 4, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['S', 'N', 'M', 'R', 'K', 'C', 'O', 'A', 'O', 'E']::text[], 1, true),
  ('p105', 'daily', 5, 6, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['R', 'A', 'O', 'E', 'T', 'U', 'G', 'G', 'C', 'P']::text[], 1, true),
  ('p106', 'daily', 6, 8, array['t01', 't02', 't03', 't04', 't05', 't06', 't07', 't08', 't09', 't10']::text[], array['R', 'O', 'P', 'E', 'S', 'N', 'D', 'O', 'L', 'W']::text[], 1, true)
on conflict (id) do update set stage_id = excluded.stage_id, level_number = excluded.level_number,
  answer_length = excluded.answer_length, tile_ids = excluded.tile_ids, tile_letters = excluded.tile_letters,
  is_published = excluded.is_published;

insert into public.puzzle_clues (puzzle_id, clue_order, image_path, alt_text, credit_name, credit_url, license)
select v.puzzle_id, v.clue_order, c.image_path, c.alt_text, c.credit_name, c.credit_url, c.license
from (values
    ('p101', 1, 'food/p007/a.webp'),
    ('p101', 2, 'sports/p014/b.webp'),
    ('p102', 1, 'nature/p003/a.webp'),
    ('p102', 2, 'sports/p013/b.webp'),
    ('p103', 1, 'nature/p001/a.webp'),
    ('p103', 2, 'nature/p004/b.webp'),
    ('p104', 1, 'nature/p004/a.webp'),
    ('p104', 2, 'food/p010/b.webp'),
    ('p105', 1, 'food/p008/a.webp'),
    ('p105', 2, 'food/p007/a.webp'),
    ('p106', 1, 'sports/p015/a.webp'),
    ('p106', 2, 'nature/p002/b.webp')
) as v (puzzle_id, clue_order, image_path)
join public.puzzle_clues c on c.image_path = v.image_path and c.puzzle_id < 'p100'
on conflict (puzzle_id, clue_order) do update set image_path = excluded.image_path, alt_text = excluded.alt_text,
  credit_name = excluded.credit_name, credit_url = excluded.credit_url, license = excluded.license;

insert into private.puzzle_solutions (puzzle_id, answer, accepted_variants, clue_reading, explanation) values
  ('p101', 'CUPBOARD', '{}', 'CUP + BOARD', 'A cupboard was first a board, or shelf, where cups and plates were set out.'),
  ('p102', 'SNOWBALL', '{}', 'SNOW + BALL', 'Snow packs into a ball best when it is slightly wet and just below freezing.'),
  ('p103', 'SUNLIGHT', '{}', 'SUN + LIGHT', 'Sunlight takes about eight minutes to travel from the Sun to Earth.'),
  ('p104', 'MOONCAKE', '{}', 'MOON + CAKE', 'Mooncakes are shared at the Mid-Autumn Festival, when the full moon is at its brightest.'),
  ('p105', 'EGGCUP', '{}', 'EGG + CUP', 'An eggcup holds a boiled egg upright so it can be eaten with a spoon.'),
  ('p106', 'SNOWDROP', '{}', 'SNOW + DROP', 'Snowdrops are among the first flowers of the year, often pushing up through the snow.')
on conflict (puzzle_id) do update set answer = excluded.answer, accepted_variants = excluded.accepted_variants,
  clue_reading = excluded.clue_reading, explanation = excluded.explanation;

commit;

-- Done. You should see "Success. No rows returned". Next: 3_economy.sql.
