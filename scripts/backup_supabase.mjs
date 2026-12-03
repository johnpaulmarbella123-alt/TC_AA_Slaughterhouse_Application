#!/usr/bin/env node
/**
 * Automated local backup script for TC "AA" Slaughterhouse Supabase database.
 * Uses `supabase db query --linked` (zero external dependencies, no Docker or pg_dump required).
 *
 * Usage:
 *   node scripts/backup_supabase.mjs
 *
 * Outputs a timestamped backup folder inside `backups/supabase_backup_YYYYMMDD_HHMMSS/`:
 *   - schema_public.sql       (tables, constraints, indexes, functions/RPCs, triggers, RLS policies)
 *   - data_public.sql         (INSERT statements for all public tables)
 *   - tables/<name>.json      (raw JSON export per public table)
 *   - auth_users.json         (auth.users account metadata snapshot)
 *   - storage_inventory.json  (storage buckets & object paths)
 *   - backup_summary.json     (timestamp, row counts, verification stats)
 */

import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const WORKSPACE_ROOT = path.resolve(__dirname, '..');
const BACKUPS_ROOT = path.join(WORKSPACE_ROOT, 'backups');

function runSql(sql) {
  const cleanSql = sql.replace(/\s+/g, ' ').trim();
  const isWin = process.platform === 'win32';
  const npmSupabaseJs = isWin
    ? path.join(process.env.APPDATA || '', 'npm', 'node_modules', 'supabase', 'dist', 'supabase.js')
    : '';
  const useNodeDirect = isWin && npmSupabaseJs && fs.existsSync(npmSupabaseJs);

  const out = execFileSync(
    useNodeDirect ? process.execPath : isWin ? 'cmd.exe' : 'supabase',
    useNodeDirect
      ? [npmSupabaseJs, 'db', 'query', '--linked', cleanSql]
      : isWin
        ? ['/c', 'supabase', 'db', 'query', '--linked', cleanSql]
        : ['db', 'query', '--linked', cleanSql],
    {
      cwd: WORKSPACE_ROOT,
      encoding: 'utf8',
      maxBuffer: 100 * 1024 * 1024, // 100MB buffer
      stdio: ['ignore', 'pipe', 'pipe'],
    }
  );

  const start = out.indexOf('{');
  const end = out.lastIndexOf('}');
  if (start === -1 || end === -1 || end < start) {
    throw new Error(`Could not parse JSON from supabase db query output:\n${out.slice(0, 500)}`);
  }
  const payload = JSON.parse(out.slice(start, end + 1));
  return payload.rows ?? [];
}

function sqlLiteral(val, udtName) {
  if (val === null || val === undefined) return 'NULL';
  if (typeof val === 'boolean') return val ? 'TRUE' : 'FALSE';
  if (typeof val === 'number') return String(val);
  if (Array.isArray(val) && udtName && udtName.startsWith('_')) {
    if (val.length === 0) return "'{}'";
    const items = val.map((item) => {
      if (item === null || item === undefined) return 'NULL';
      const s = String(item).replace(/\\/g, '\\\\').replace(/"/g, '\\"');
      return `"${s}"`;
    });
    const arrStr = `{${items.join(',')}}`;
    return `'${arrStr.replace(/'/g, "''")}'`;
  }
  if (typeof val === 'object') {
    const j = JSON.stringify(val).replace(/'/g, "''");
    const cast = udtName === 'jsonb' ? '::jsonb' : udtName === 'json' ? '::json' : '';
    return `'${j}'${cast}`;
  }
  return `'${String(val).replace(/'/g, "''")}'`;
}

function exportSchema() {
  const parts = [
    '-- =============================================================================',
    '-- TC AA Slaughterhouse - Supabase Public Schema Backup',
    `-- Generated: ${new Date().toISOString()}`,
    '-- =============================================================================',
    '',
  ];

  // 1. Tables & columns
  const colsRows = runSql(`
    SELECT
      c.table_name,
      c.column_name,
      c.ordinal_position,
      c.data_type,
      c.udt_name,
      c.is_nullable,
      c.column_default,
      c.character_maximum_length
    FROM information_schema.columns c
    JOIN information_schema.tables t
      ON t.table_schema = c.table_schema AND t.table_name = c.table_name
    WHERE c.table_schema = 'public' AND t.table_type = 'BASE TABLE'
    ORDER BY c.table_name, c.ordinal_position;
  `);

  const tableCols = {};
  for (const r of colsRows) {
    if (!tableCols[r.table_name]) tableCols[r.table_name] = [];
    tableCols[r.table_name].push(r);
  }

  // Constraints (PK, UNIQUE, FK, CHECK)
  const constraints = runSql(`
    SELECT
      conrelid::regclass::text AS table_name,
      conname,
      contype,
      pg_get_constraintdef(oid) AS condef
    FROM pg_constraint
    WHERE connamespace = 'public'::regnamespace
    ORDER BY conrelid::regclass::text, contype, conname;
  `);

  const constraintsByTable = {};
  for (const c of constraints) {
    const tname = c.table_name.replace(/^public\./, '').replace(/^"|"$/g, '');
    if (!constraintsByTable[tname]) constraintsByTable[tname] = [];
    constraintsByTable[tname].push(c);
  }

  parts.push('-- --- TABLES ---');
  for (const tname of Object.keys(tableCols).sort()) {
    const cols = tableCols[tname];
    const colDefs = cols.map((c) => {
      let dtype = c.data_type;
      if (dtype === 'ARRAY') {
        dtype = `${c.udt_name.replace(/^_/, '')}[]`;
      } else if (dtype === 'USER-DEFINED') {
        dtype = c.udt_name;
      } else if (dtype === 'character varying' && c.character_maximum_length) {
        dtype = `varchar(${c.character_maximum_length})`;
      }
      let line = `    "${c.column_name}" ${dtype}`;
      if (c.column_default) line += ` DEFAULT ${c.column_default}`;
      if (c.is_nullable === 'NO') line += ' NOT NULL';
      return line;
    });

    for (const con of constraintsByTable[tname] ?? []) {
      if (con.contype === 'p' || con.contype === 'u' || con.contype === 'c') {
        colDefs.push(`    CONSTRAINT "${con.conname}" ${con.condef}`);
      }
    }

    parts.push(`CREATE TABLE IF NOT EXISTS public."${tname}" (\n${colDefs.join(',\n')}\n);\n`);
  }

  // Foreign keys
  parts.push('-- --- FOREIGN KEYS ---');
  for (const tname of Object.keys(constraintsByTable).sort()) {
    for (const con of constraintsByTable[tname]) {
      if (con.contype === 'f') {
        parts.push(`ALTER TABLE public."${tname}" ADD CONSTRAINT "${con.conname}" ${con.condef};`);
      }
    }
  }
  parts.push('');

  // 2. Indexes
  const indexes = runSql(`
    SELECT tablename, indexname, indexdef
    FROM pg_indexes
    WHERE schemaname = 'public'
    ORDER BY tablename, indexname;
  `);
  parts.push('-- --- INDEXES ---');
  for (const idx of indexes) {
    parts.push(`${idx.indexdef};`);
  }
  parts.push('');

  // 3. Functions / RPCs
  const funcs = runSql(`
    SELECT p.proname, pg_get_functiondef(p.oid) AS funcdef
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.prokind IN ('f', 'p')
    ORDER BY p.proname;
  `);
  parts.push('-- --- FUNCTIONS & RPCS ---');
  for (const f of funcs) {
    parts.push(`${f.funcdef.replace(/;+\s*$/, '')};\n`);
  }

  // 4. Triggers
  const triggers = runSql(`
    SELECT t.tgname, pg_get_triggerdef(t.oid) AS trigdef
    FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND NOT t.tgisinternal
    ORDER BY c.relname, t.tgname;
  `);
  parts.push('-- --- TRIGGERS ---');
  for (const tr of triggers) {
    parts.push(`${tr.trigdef.replace(/;+\s*$/, '')};`);
  }
  parts.push('');

  // 5. RLS enabled flags & Policies
  const rlsTables = runSql(`
    SELECT relname
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND c.relkind = 'r' AND c.relrowsecurity = true
    ORDER BY relname;
  `);
  parts.push('-- --- ROW LEVEL SECURITY ---');
  for (const r of rlsTables) {
    parts.push(`ALTER TABLE public."${r.relname}" ENABLE ROW LEVEL SECURITY;`);
  }
  parts.push('');

  const policies = runSql(`
    SELECT tablename, policyname, permissive, roles, cmd, qual, with_check
    FROM pg_policies
    WHERE schemaname = 'public'
    ORDER BY tablename, policyname;
  `);
  for (const pol of policies) {
    const perm = pol.permissive === 'PERMISSIVE' ? 'PERMISSIVE' : 'RESTRICTIVE';
    const rolesStr = Array.isArray(pol.roles)
      ? pol.roles.join(', ')
      : String(pol.roles).replace(/^\{|\}$/g, '');
    let stmt = `CREATE POLICY "${pol.policyname}" ON public."${pol.tablename}" AS ${perm} FOR ${pol.cmd} TO ${rolesStr}`;
    if (pol.qual) stmt += ` USING (${pol.qual})`;
    if (pol.with_check) stmt += ` WITH CHECK (${pol.with_check})`;
    parts.push(`${stmt};`);
  }
  parts.push('');

  return { schemaSql: parts.join('\n'), tableCols };
}

function main() {
  const now = new Date();
  const pad = (n) => String(n).padStart(2, '0');
  const stamp = `${now.getFullYear()}${pad(now.getMonth() + 1)}${pad(now.getDate())}_${pad(now.getHours())}${pad(now.getMinutes())}${pad(now.getSeconds())}`;
  const outDir = path.join(BACKUPS_ROOT, `supabase_backup_${stamp}`);
  const tablesDir = path.join(outDir, 'tables');
  fs.mkdirSync(tablesDir, { recursive: true });

  console.log(`Starting Supabase backup into: ${outDir}`);

  // 1. Schema
  console.log('  [1/4] Exporting public schema (tables, constraints, indexes, RPCs, triggers, RLS)...');
  const { schemaSql, tableCols } = exportSchema();
  fs.writeFileSync(path.join(outDir, 'schema_public.sql'), schemaSql, 'utf8');

  // 2. Data
  const tableNames = Object.keys(tableCols).sort();
  console.log(`  [2/4] Exporting data for ${tableNames.length} public tables...`);
  const dataSqlLines = [
    '-- =============================================================================',
    '-- TC AA Slaughterhouse - Supabase Public Data Backup',
    `-- Generated: ${now.toISOString()}`,
    '-- =============================================================================',
    'BEGIN;',
    "SET session_replication_role = 'replica';",
    '',
  ];

  const rowCounts = {};
  for (const tname of tableNames) {
    const cols = tableCols[tname];
    const rows = runSql(`SELECT * FROM public."${tname}";`);
    rowCounts[tname] = rows.length;
    fs.writeFileSync(
      path.join(tablesDir, `${tname}.json`),
      JSON.stringify(rows, null, 2),
      'utf8'
    );
    console.log(`        - ${tname}: ${rows.length} rows`);

    if (rows.length > 0) {
      const colNames = cols.map((c) => c.column_name);
      const colUdts = Object.fromEntries(cols.map((c) => [c.column_name, c.udt_name]));
      const colsQuoted = colNames.map((cn) => `"${cn}"`).join(', ');
      dataSqlLines.push(`-- Table: public.${tname} (${rows.length} rows)`);
      for (const row of rows) {
        const vals = colNames.map((cn) => sqlLiteral(row[cn], colUdts[cn])).join(', ');
        dataSqlLines.push(
          `INSERT INTO public."${tname}" (${colsQuoted}) VALUES (${vals}) ON CONFLICT DO NOTHING;`
        );
      }
      dataSqlLines.push('');
    }
  }

  dataSqlLines.push("SET session_replication_role = 'origin';");
  dataSqlLines.push('COMMIT;');
  fs.writeFileSync(path.join(outDir, 'data_public.sql'), dataSqlLines.join('\n'), 'utf8');

  // 3. auth.users metadata
  console.log('  [3/4] Exporting auth.users account metadata snapshot...');
  let authUsers = [];
  try {
    authUsers = runSql(`
      SELECT id, email, phone, role, raw_user_meta_data, raw_app_meta_data,
             email_confirmed_at, last_sign_in_at, created_at, updated_at
      FROM auth.users
      ORDER BY created_at;
    `);
  } catch (e) {
    authUsers = [{ error: String(e) }];
  }
  fs.writeFileSync(path.join(outDir, 'auth_users.json'), JSON.stringify(authUsers, null, 2), 'utf8');

  // 4. Storage buckets & objects inventory
  console.log('  [4/4] Exporting storage buckets & objects inventory...');
  let buckets = [];
  let objects = [];
  try {
    buckets = runSql('SELECT id, name, public, created_at FROM storage.buckets ORDER BY name;');
    objects = runSql(`
      SELECT id, bucket_id, name, owner, created_at, updated_at, metadata
      FROM storage.objects
      ORDER BY bucket_id, created_at;
    `);
  } catch (e) {
    buckets = [{ error: String(e) }];
  }
  fs.writeFileSync(
    path.join(outDir, 'storage_inventory.json'),
    JSON.stringify({ buckets, objects }, null, 2),
    'utf8'
  );

  const totalPublicRows = Object.values(rowCounts).reduce((a, b) => a + b, 0);
  const summary = {
    created_at: now.toISOString(),
    project_ref: 'jacgcceaxblwgdxaeaqk',
    backup_dir: outDir,
    public_tables_count: tableNames.length,
    total_public_rows: totalPublicRows,
    row_counts: rowCounts,
    auth_users_count: Array.isArray(authUsers) ? authUsers.length : 0,
    storage_buckets_count: Array.isArray(buckets) ? buckets.length : 0,
    storage_objects_count: Array.isArray(objects) ? objects.length : 0,
  };
  fs.writeFileSync(path.join(outDir, 'backup_summary.json'), JSON.stringify(summary, null, 2), 'utf8');

  console.log('\nBackup completed successfully!');
  console.log(`  Folder: ${outDir}`);
  console.log(`  Public tables: ${summary.public_tables_count} (${summary.total_public_rows} total rows)`);
  console.log(`  Auth users: ${summary.auth_users_count}`);
  console.log(`  Storage objects: ${summary.storage_objects_count}`);
}

main();
