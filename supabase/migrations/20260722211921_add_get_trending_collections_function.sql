-- Filtro de "Tendencia": colecciones aprobadas ordenadas por descargas de
-- los últimos N días, contadas sobre la tabla existente "downloads" (sin
-- tabla de eventos nueva).
--
-- SECURITY DEFINER es obligatorio acá, no opcional: las políticas RLS de
-- "downloads" solo dejan leer las descargas del propio usuario
-- ("user_id = auth.uid()"), así que una función SECURITY INVOKER solo vería
-- las descargas del caller (0 filas para anon, y subconteo para cualquier
-- usuario autenticado) en vez del conteo global que necesita este ranking.
-- Mismo patrón ya usado en get_profile_usernames/record_download.
create index if not exists idx_downloads_recent on public.downloads(downloaded_at, collection_id);

create or replace function public.get_trending_collections(
  days_back int default 7,
  page_limit int default 20,
  page_offset int default 0
)
returns table (
  id uuid,
  name text,
  cover_image_url text,
  downloads_count integer,
  rating_avg numeric,
  bayes_score numeric,
  language text,
  category_id integer,
  age_rating text,
  recent_downloads bigint
)
language sql
stable
security definer
set search_path = public
as $function$
  select
    mc.id,
    mc.name,
    mc.cover_image_url,
    mc.downloads_count,
    mc.rating_avg,
    mc.bayes_score,
    mc.language,
    mc.category_id,
    mc.age_rating,
    d.recent_downloads
  from marketplace_collections mc
  join (
    select collection_id, count(*) as recent_downloads
    from downloads
    where downloaded_at >= now() - (days_back || ' days')::interval
    group by collection_id
  ) d on d.collection_id = mc.id
  where mc.status = 'approved'
  order by d.recent_downloads desc
  limit page_limit offset page_offset;
$function$;

-- Join interno (no left join): una colección aprobada sin descargas
-- recientes simplemente no es "tendencia" — no tiene sentido devolverla acá
-- con recent_downloads = 0 ocupando espacio de paginación.
revoke all on function public.get_trending_collections(int, int, int) from public;
grant execute on function public.get_trending_collections(int, int, int) to anon, authenticated;
