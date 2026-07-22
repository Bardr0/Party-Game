-- Extiende get_trending_collections para que el filtro "Tendencia" del
-- marketplace pueda combinarse con idioma/categoría/edad y con la exclusión
-- de autores bloqueados, igual que los otros tres criterios de orden
-- (más descargado, mejor puntuado, nuevas). También agrega owner_id,
-- description y created_at al resultado: sin esas columnas no se puede
-- construir un MarketplaceListing completo (Dart necesita el owner_id para
-- resolver el username del autor y para el filtro de bloqueados, y
-- description/created_at porque el modelo ya los requiere para el resto de
-- los criterios de orden).
--
-- DROP + CREATE (no CREATE OR REPLACE): postgres no permite reemplazar una
-- función cambiando su RETURNS TABLE in-place.
drop function if exists public.get_trending_collections(int, int, int);

create function public.get_trending_collections(
  days_back int default 7,
  page_limit int default 20,
  page_offset int default 0,
  p_language text default null,
  p_category_id int default null,
  p_age_rating text default null,
  p_exclude_owner_ids uuid[] default null
)
returns table (
  id uuid,
  name text,
  description text,
  owner_id uuid,
  cover_image_url text,
  downloads_count integer,
  rating_avg numeric,
  bayes_score numeric,
  language text,
  category_id integer,
  age_rating text,
  created_at timestamptz,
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
    mc.description,
    mc.owner_id,
    mc.cover_image_url,
    mc.downloads_count,
    mc.rating_avg,
    mc.bayes_score,
    mc.language,
    mc.category_id,
    mc.age_rating,
    mc.created_at,
    d.recent_downloads
  from marketplace_collections mc
  join (
    select collection_id, count(*) as recent_downloads
    from downloads
    where downloaded_at >= now() - (days_back || ' days')::interval
    group by collection_id
  ) d on d.collection_id = mc.id
  -- status = 'approved' nunca se quita, combinado con cualquier otro filtro.
  where mc.status = 'approved'
    and (p_language is null or mc.language = p_language)
    and (p_category_id is null or mc.category_id = p_category_id)
    and (p_age_rating is null or mc.age_rating = p_age_rating)
    and (p_exclude_owner_ids is null or mc.owner_id <> all(p_exclude_owner_ids))
  -- id desc como desempate: mismo criterio de estabilidad que el resto de
  -- los sortBy, aunque acá no se use para el cursor (ver MarketplacePageToken
  -- de offset en el cliente) sino solo para que el orden sea determinístico
  -- entre filas con el mismo recent_downloads.
  order by d.recent_downloads desc, mc.id desc
  limit page_limit offset page_offset;
$function$;

revoke all on function public.get_trending_collections(int, int, int, text, int, text, uuid[]) from public;
grant execute on function public.get_trending_collections(int, int, int, text, int, text, uuid[]) to anon, authenticated;
