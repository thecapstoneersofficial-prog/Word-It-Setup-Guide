// Installs the Word'It database in PGlite (real Postgres, in Node) on top of a
// minimal stand-in for Supabase (supabase_stub.sql), the way README.md Step 2
// describes it, and checks that:
//   - 2_levels.sql and 3_economy.sql refuse to run too early and change nothing
//   - running 1 to 3 again adds no duplicate rows and keeps the players' progress
//   - 4_verify_install.sql reports the missing pictures, then passes once the
//     pictures in storage/game-images.zip are in the bucket
//   - every check in 5_security_tests.sql passes, and it leaves nothing behind
// Exits with an error when anything fails. Used by .github/workflows/security-tests.yml.
//   cd tests && npm install && npm test
import { PGlite } from '@electric-sql/pglite';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, '..');
const read = (rel) => readFileSync(join(root, rel), 'utf8');

// 2_levels.sql with the EDIT HERE line filled in, as a buyer does in Step 2.
const EDIT_LINE = "project_url text := 'https://YOUR-PROJECT-REF.supabase.co';";
const TEST_URL = 'https://abcdefghijklmnopqrst.supabase.co';
const levels = (url) => {
  const sql = read('sql/2_levels.sql');
  if (!sql.includes(EDIT_LINE)) throw new Error('sql/2_levels.sql: the EDIT HERE line has changed; update tests/run.mjs');
  return url ? sql.replace(EDIT_LINE, `project_url text := '${url}';`) : sql;
};

let failed = 0;
let passed = 0;
const check = (ok, text, detail = '') => {
  if (ok) passed++; else failed++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${text}${ok || !detail ? '' : `  (${detail})`}`);
};

const db = await PGlite.create();

// Runs a file that must succeed; returns the rows of its last result.
async function run(name, sql) {
  try {
    const results = await db.exec(sql);
    console.log(`OK    ${name}`);
    return results.filter((r) => r.rows && r.rows.length).pop()?.rows ?? [];
  } catch (e) {
    console.error(`FAIL  ${name}: ${e.message}`);
    await db.close();
    process.exit(1);
  }
}

// The number of rows in every table, as one line, to see whether anything changed.
async function snapshot() {
  const { rows } = await db.query(`
    select string_agg(format('%s.%s=%s', table_schema, table_name,
             (xpath('/row/c/text()', query_to_xml(format('select count(*) as c from %I.%I', table_schema, table_name),
                                                  false, true, '')))[1]::text), ' ' order by table_schema, table_name) as t
      from information_schema.tables
     where table_schema in ('public', 'private', 'storage') and table_type = 'BASE TABLE'`);
  return rows[0].t ?? '';
}

// Runs a file that must stop with the given message and leave the database as it was.
async function refuses(name, sql, message) {
  const before = await snapshot();
  let error = '';
  try {
    await db.exec(sql);
  } catch (e) {
    error = e.message;
  }
  await db.exec('rollback'); // close the failed transaction
  const unchanged = (await snapshot()) === before;
  check(error.includes(message) && unchanged, `${name} stops with "${message}..." and changes nothing`,
    error ? (unchanged ? error : 'it changed data') : 'it ran');
}

// The file names in a zip file (read from its central directory).
function zipNames(file) {
  const buf = readFileSync(file);
  let end = -1;
  for (let i = buf.length - 22; i >= Math.max(0, buf.length - 65557); i--) {
    if (buf.readUInt32LE(i) === 0x06054b50) { end = i; break; }
  }
  if (end < 0) throw new Error(`${file} is not a zip file`);
  const names = [];
  let p = buf.readUInt32LE(end + 16);
  for (let k = buf.readUInt16LE(end + 10); k > 0; k--) {
    if (buf.readUInt32LE(p) !== 0x02014b50) throw new Error(`${file}: damaged zip directory`);
    const nameLength = buf.readUInt16LE(p + 28);
    names.push(buf.toString('utf8', p + 46, p + 46 + nameLength));
    p += 46 + nameLength + buf.readUInt16LE(p + 30) + buf.readUInt16LE(p + 32);
  }
  return names;
}

// ------------------------------------------------------------ install (README.md, Step 2)
await run('tests/supabase_stub.sql', readFileSync(join(here, 'supabase_stub.sql'), 'utf8'));
await run('sql/1_schema.sql', read('sql/1_schema.sql'));
await refuses('sql/3_economy.sql run before 2_levels.sql', read('sql/3_economy.sql'), 'Run 2_levels.sql first');
await refuses('sql/2_levels.sql with the EDIT HERE line not filled in', levels(null), 'Put your Project URL in the EDIT HERE line first');
await run('sql/2_levels.sql (Project URL filled in)', levels(TEST_URL));
await run('sql/3_economy.sql', read('sql/3_economy.sql'));

// ------------------------------------------------------------ 4_verify_install.sql before the pictures
let verify = await run('sql/4_verify_install.sql (pictures not uploaded yet)', read('sql/4_verify_install.sql'));
const pictures = verify.find((r) => r.n === 13);
check(pictures?.status === 'TODO', '4_verify_install.sql reports that the pictures are not uploaded yet', pictures?.status);
let wrong = verify.filter((r) => r.n !== 13 && r.status !== 'PASS' && r.status !== 'INFO');
check(verify.length === 15 && wrong.length === 0, '4_verify_install.sql: rows 1 to 12 pass after Step 2',
  wrong.map((r) => `${r.n} ${r.status}: ${r.detail}`).join('; ') || `${verify.length} rows`);

// ------------------------------------------------------------ running the files again
const PLAYER = '00000000-0000-4000-8000-000000000001';
await db.exec(`
  insert into auth.users (id, aud, role) values ('${PLAYER}', 'authenticated', 'authenticated');
  select public.game_start_session('${PLAYER}');
  select public.game_submit_guess('${PLAYER}', p.id, s.answer, gen_random_uuid())
    from public.puzzles p join private.puzzle_solutions s on s.puzzle_id = p.id
   where p.level_number = 1 and p.stage_id = (select id from public.stages where kind = 'stage' order by sort_order limit 1);`);
const player = async () => (await db.query(`
  select (select count(*) from public.player_progress where player_id = $1 and solved_at is not null)::int as solved,
         (select coins from public.player_inventory where player_id = $1) as coins`, [PLAYER])).rows[0];
const before = await snapshot();
const was = await player();
await run('sql/1_schema.sql (again)', read('sql/1_schema.sql'));
await run('sql/2_levels.sql (again)', levels(TEST_URL));
await run('sql/3_economy.sql (again)', read('sql/3_economy.sql'));
check((await snapshot()) === before, 'Running 1 to 3 again adds no duplicate rows');
const now = await player();
check(was.solved === 1 && now.solved === 1 && now.coins === was.coins, 'Running 1 to 3 again keeps the players\' progress and coins',
  `before ${JSON.stringify(was)}, after ${JSON.stringify(now)}`);
await db.exec(`delete from auth.users where id = '${PLAYER}';`);

// ------------------------------------------------------------ the pictures (README.md, Step 3)
const zipped = zipNames(join(root, 'storage', 'game-images.zip')).filter((name) => !name.endsWith('/'));
if (!zipped.every((name) => /^[a-z0-9][a-z0-9_./-]*\.webp$/.test(name))) throw new Error('storage/game-images.zip: unexpected file name');
await db.exec(`insert into storage.objects (bucket_id, name) values ${zipped.map((name) => `('game-images', '${name}')`).join(', ')};`);
verify = await run(`sql/4_verify_install.sql (the ${zipped.length} pictures of storage/game-images.zip uploaded)`, read('sql/4_verify_install.sql'));
for (const r of verify) console.log(`        ${String(r.n).padStart(2)}  ${r.status.padEnd(4)}  ${r.check_name}: ${r.detail}`);
wrong = verify.filter((r) => r.status !== 'PASS' && r.status !== 'INFO');
check(verify.length === 15 && wrong.length === 0, '4_verify_install.sql: every check passes once the pictures are uploaded',
  wrong.map((r) => `${r.n} ${r.status}: ${r.detail}`).join('; ') || `${verify.length} rows`);

// ------------------------------------------------------------ 5_security_tests.sql (README.md, Step 8)
const results = await run('sql/5_security_tests.sql', read('sql/5_security_tests.sql'));
for (const r of results) check(r.status === 'PASS', `${String(r.n).padStart(2)}  ${r.area.padEnd(10)}  ${r.check_name}`, r.detail);
check(results.length > 0, `5_security_tests.sql returned ${results.length} checks`);
const left = (await db.query(`select (select count(*) from auth.users)::int as users,
  (select count(*) from public.player_inventory)::int as wallets, (select count(*) from private.coin_ledger)::int as ledger`)).rows[0];
check(left.users === 0 && left.wallets === 0 && left.ledger === 0, '5_security_tests.sql leaves no test player behind', JSON.stringify(left));

await db.close();
console.log(`\n${passed} of ${passed + failed} checks passed.`);
if (failed > 0) process.exitCode = 1;
