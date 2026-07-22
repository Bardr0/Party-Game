-- Resuelve usernames de autores para tarjetas públicas (marketplace), sin
-- tocar la RLS de profiles (que sigue restringida a "solo mi propia fila" —
-- is_premium/is_admin/premium_expires_at nunca se exponen acá, solo id+username).
create or replace function public.get_profile_usernames(p_ids uuid[])
returns table (id uuid, username text)
language sql
security definer
set search_path = public
stable
as $$
  select p.id, p.username
  from public.profiles p
  where p.id = any(p_ids);
$$;

-- A diferencia de record_download, esta SÍ debe poder llamarla cualquiera
-- (incluso sin sesión), porque el marketplace es navegable sin loguearse.
grant execute on function public.get_profile_usernames(uuid[]) to anon, authenticated;
