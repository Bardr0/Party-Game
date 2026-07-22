-- Soporte para el Edge Function "record_download"
-- (supabase/functions/record_download/index.ts).

-- Prerrequisitos (idempotentes): estas columnas/tabla no formaban parte del
-- esquema original que se había definido antes en esta sesión.
alter table public.marketplace_collections
  add column if not exists downloads_count integer not null default 0;

create table if not exists public.downloads (
  user_id uuid not null references auth.users (id) on delete cascade,
  collection_id uuid not null references public.marketplace_collections (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, collection_id)
);

alter table public.downloads enable row level security;

drop policy if exists "Users can view their own downloads" on public.downloads;
create policy "Users can view their own downloads"
on public.downloads
for select
to authenticated
using (auth.uid() = user_id);

-- Sin policy de insert a propósito: las filas solo se crean vía esta función
-- `security definer`, nunca directo desde el cliente.

-- Hace, en un solo statement (=una sola transacción), lo que pidió el
-- prompt: bloquea la fila de la colección, valida que exista y esté
-- 'approved', inserta en downloads con ON CONFLICT DO NOTHING, y solo si
-- insertó una fila nueva incrementa downloads_count atómicamente.
-- Devuelve: 'recorded' | 'already_downloaded' | 'not_approved' | 'not_found'.
create or replace function public.record_download(p_user_id uuid, p_collection_id uuid)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_status text;
  v_row_count int;
begin
  -- FOR UPDATE: bloquea la fila para que el status no pueda cambiar entre el
  -- chequeo y el insert/update de más abajo (evita una condición de carrera
  -- con, por ejemplo, un moderador rechazando la colección al mismo tiempo).
  select status into v_status
  from public.marketplace_collections
  where id = p_collection_id
  for update;

  if v_status is null then
    return 'not_found';
  end if;

  if v_status <> 'approved' then
    return 'not_approved';
  end if;

  insert into public.downloads (user_id, collection_id)
  values (p_user_id, p_collection_id)
  on conflict (user_id, collection_id) do nothing;

  get diagnostics v_row_count = row_count;

  if v_row_count > 0 then
    update public.marketplace_collections
    set downloads_count = downloads_count + 1
    where id = p_collection_id;
    return 'recorded';
  end if;

  return 'already_downloaded';
end;
$$;

-- Solo el service_role (usado desde la Edge Function) puede llamar esto:
-- ningún cliente autenticado normal debe poder invocarlo directo, porque
-- bypassa la RLS de marketplace_collections/downloads.
revoke execute on function public.record_download(uuid, uuid) from public, anon, authenticated;
grant execute on function public.record_download(uuid, uuid) to service_role;
