-- Borrar cuenta (ProfileScreen): un usuario autenticado normal no puede
-- hacer DELETE directo sobre auth.users (schema reservado a roles
-- administrativos), así que se expone vía una función SECURITY DEFINER que
-- solo borra la fila del propio auth.uid().
--
-- Antes de crear la función, dos FKs necesitan ajustarse porque tienen
-- ON DELETE NO ACTION (el default) hacia filas que SÍ se borran en cascada
-- al eliminar la cuenta, y bloquearían el DELETE con una violación de
-- integridad referencial:
--
--  - reports.reporter_id -> profiles(id): profiles se borra en cascada
--    desde auth.users. Se cambia a ON DELETE SET NULL (no CASCADE): el
--    reporte en sí es evidencia de moderación sobre la COLECCIÓN
--    reportada, tiene sentido conservarlo con el autor anonimizado en vez
--    de borrarlo solo porque quien reportó cerró su cuenta.
--  - reports.collection_id -> marketplace_collections(id):
--    marketplace_collections.owner_id ya cascadea desde profiles, así que
--    borrar la cuenta de alguien que publicó una colección reportada
--    borraría esa colección — sin este ajuste, esa cascada también
--    fallaría por el mismo motivo. También pasa a ON DELETE SET NULL.
alter table public.reports
  alter column reporter_id drop not null;

alter table public.reports
  drop constraint reports_reporter_id_fkey,
  add constraint reports_reporter_id_fkey
    foreign key (reporter_id) references public.profiles(id) on delete set null;

alter table public.reports
  drop constraint reports_collection_id_fkey,
  add constraint reports_collection_id_fkey
    foreign key (collection_id) references public.marketplace_collections(id) on delete set null;

create or replace function public.delete_own_account()
returns void
language plpgsql
security definer
set search_path = public
as $function$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'No hay sesión activa: no se puede borrar la cuenta.';
  end if;

  -- Borra auth.users directamente: profiles (ON DELETE CASCADE desde
  -- auth.users) y, en cascada desde ahí, downloads/marketplace_collections/
  -- purchases/ratings (todas ON DELETE CASCADE desde profiles) y
  -- blocked_users (ON DELETE CASCADE desde auth.users en ambas columnas)
  -- se limpian solos. reports sobrevive con reporter_id/collection_id en
  -- null en vez de romperse o desaparecer (ver comentario de arriba).
  delete from auth.users where id = v_uid;
end;
$function$;

revoke all on function public.delete_own_account() from public;
grant execute on function public.delete_own_account() to authenticated;
