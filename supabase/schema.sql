-- CallProgress schema. Run once in Supabase → SQL Editor.
-- Each row stores one record as JSON; row-level security ensures a user
-- can only ever see and change their own data.

create table if not exists public.call_records (
  user_id    uuid not null default auth.uid() references auth.users (id) on delete cascade,
  id         text not null,
  called_at  timestamptz not null,
  data       jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, id)
);

create table if not exists public.goals (
  user_id    uuid not null default auth.uid() references auth.users (id) on delete cascade,
  id         text not null,
  data       jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, id)
);

create index if not exists call_records_user_time on public.call_records (user_id, called_at);

alter table public.call_records enable row level security;
alter table public.goals enable row level security;

drop policy if exists "own call records" on public.call_records;
create policy "own call records" on public.call_records
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

drop policy if exists "own goals" on public.goals;
create policy "own goals" on public.goals
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- Newer Supabase projects don't expose new tables to the API automatically.
-- Signed-in users get table access here; row-level security above still
-- limits every query to the user's own rows. Anonymous visitors get nothing.
grant usage on schema public to authenticated;
grant select, insert, update, delete on public.call_records to authenticated;
grant select, insert, update, delete on public.goals to authenticated;
revoke all on public.call_records from anon;
revoke all on public.goals from anon;
