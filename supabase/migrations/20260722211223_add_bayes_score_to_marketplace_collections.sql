-- Agrega bayes_score (score bayesiano IMDB-style) a marketplace_collections
-- y extiende recalc_rating() para calcularlo en cada INSERT/UPDATE/DELETE
-- de ratings, junto con rating_count/rating_avg que ya actualizaba.
--
-- Formula: (rating_count * rating_avg + C * m) / (rating_count + C)
--   C = 10 (constante de confianza)
--   m = avg(rating_avg) de todas las colecciones con rating_count > 0
--       (0 si ninguna colección tiene ratings todavía)
--
-- numeric(4,3) alcanza para 0.000–9.999: de sobra para un score derivado de
-- ratings 1-5 (rating_avg mismo es numeric(3,2), máx 9.99).
alter table public.marketplace_collections
  add column if not exists bayes_score numeric(4,3) not null default 0;

create or replace function public.recalc_rating()
returns trigger
language plpgsql
as $function$
declare
  m numeric;
begin
  -- Promedio global de rating_avg sobre colecciones ya puntuadas. Se calcula
  -- ANTES del update de abajo, así que para la colección que está cambiando
  -- en este mismo trigger todavía se ve su rating_avg viejo (pre-update) acá
  -- adentro — ver punto 3 de la respuesta sobre este trade-off.
  select coalesce(avg(rating_avg), 0) into m
  from marketplace_collections
  where rating_count > 0;

  update marketplace_collections c
  set rating_count = sub.cnt,
      rating_avg = sub.avg,
      bayes_score = (sub.cnt * sub.avg + 10 * m) / (sub.cnt + 10)
  from (select collection_id, count(*) cnt, avg(score) avg
        from ratings where collection_id = coalesce(new.collection_id, old.collection_id)
        group by collection_id) sub
  where c.id = sub.collection_id;
  return null;
end; $function$;

create index if not exists idx_mc_bayes_score on public.marketplace_collections(bayes_score desc);
