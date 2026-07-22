-- "Bloquear autor": el bloqueado deja de ver colecciones de ese autor en
-- MarketplaceScreen (filtrado en la propia query, no client-side, para no
-- romper el invariante de la paginación por cursor). Ver
-- lib/services/block_service.dart.
create table if not exists public.blocked_users (
  blocker_id uuid not null references auth.users (id) on delete cascade,
  blocked_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

alter table public.blocked_users enable row level security;

drop policy if exists "own blocks crud" on public.blocked_users;
create policy "own blocks crud"
on public.blocked_users
for all
to authenticated
using (blocker_id = auth.uid())
with check (blocker_id = auth.uid());
