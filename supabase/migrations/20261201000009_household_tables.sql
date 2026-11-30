-- household-sync: tables, indexes and cascades (sync-backend, design D4).
-- One household per account. Everything cascades from the household, and the
-- household from auth.users, so deleting either removes it all. Clients never
-- write these tables directly: the hs_* functions do (20261201000010).

create table public.hs_households (
  id           uuid primary key default gen_random_uuid(),
  owner        uuid not null unique references auth.users (id) on delete cascade,
  -- Counters kept by the functions in the same transaction as the change, so
  -- the limits (D11) are checked without scanning.
  record_bytes bigint not null default 0,
  record_count integer not null default 0,
  file_bytes   bigint not null default 0,
  file_count   integer not null default 0,
  -- The highest seq hs_purge() removed: a device behind it fetches the whole
  -- household again (D7, D13).
  purged_seq   bigint not null default 0,
  created_at   timestamptz not null default now()
);

create table public.hs_devices (
  household_id uuid not null references public.hs_households (id) on delete cascade,
  -- The device's own sync id (UUID v4), never a media-server device id.
  id           uuid not null,
  name         text not null check (char_length(name) between 1 and 60),
  kind         text not null check (kind in ('tv', 'phone', 'linux', 'server')),
  app_version  text not null default '' check (char_length(app_version) <= 40),
  last_seen    timestamptz not null default now(),
  created_at   timestamptz not null default now(),
  primary key (household_id, id)
);

-- One row per synced item; data null is a deletion marker (D5, D13).
create table public.hs_records (
  household_id uuid not null references public.hs_households (id) on delete cascade,
  kind         text not null check (kind ~ '^[a-z_]{1,30}$'),
  key          text not null check (char_length(key) between 1 and 300),
  data         jsonb,
  -- The backend's clock, clamped to now() + 60 s (D6), and the device that
  -- made the change; together they order changes the same on every device.
  changed_at   timestamptz not null,
  changed_by   uuid not null,
  -- When the item was first made: the older channel keeps a shared number (D9).
  created_at   timestamptz not null default now(),
  seq          bigint not null,
  -- pg_column_size(data), for the limits.
  size         integer not null default 0,
  primary key (household_id, kind, key)
);
create index hs_records_seq_idx on public.hs_records (household_id, seq);
create index hs_records_markers_idx on public.hs_records (changed_at) where data is null;

-- The household's latest seq. Realtime sends its updates, and each one only
-- makes devices pull (D7). Rows are updated, never deleted.
create table public.hs_heads (
  household_id uuid primary key references public.hs_households (id) on delete cascade,
  seq          bigint not null default 0,
  at           timestamptz not null default now()
);

-- Stored files (D12), content-addressed: the object is
-- household-files/<household_id>/<sha256>. A row is made when an upload is
-- granted (pending until household-gc sees the object), so the file limits
-- count uploads under way too.
create table public.hs_files (
  household_id uuid not null references public.hs_households (id) on delete cascade,
  sha256       text not null check (sha256 ~ '^[0-9a-f]{64}$'),
  size         integer not null check (size between 1 and 5242880),
  stored       boolean not null default false,
  created_at   timestamptz not null default now(),
  primary key (household_id, sha256)
);

-- One sequence for every household: seq only has to grow within each one,
-- and the advisory lock in hs_push makes seq order commit order.
create sequence public.hs_seq;
