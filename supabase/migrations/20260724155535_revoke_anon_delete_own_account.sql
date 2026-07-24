-- Supabase otorga EXECUTE a anon/authenticated/service_role por defecto en
-- funciones nuevas del schema public (ALTER DEFAULT PRIVILEGES a nivel de
-- proyecto), así que `revoke all ... from public` de la migración anterior
-- no alcanzó para sacarle el permiso a `anon` (es un grant nombrado, no el
-- pseudo-rol PUBLIC). La función ya se protege sola revisando `auth.uid()`
-- internamente, pero no tiene sentido que un usuario no autenticado pueda
-- siquiera intentar invocarla — se saca el permiso explícitamente.
revoke execute on function public.delete_own_account() from anon;
