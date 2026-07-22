-- Los 3 sortBy no-trending del marketplace (mostDownloaded/topRated/newest)
-- siempre filtran por status='approved' Y ordenan por una columna distinta
-- (downloads_count/bayes_score/created_at) + id como desempate (ver
-- MarketplaceService._fetchSortedPage). Los índices de una sola columna que
-- existían (idx_mc_downloads, idx_mc_bayes_score, idx_mc_rating) no incluyen
-- `status`, así que el planner los ignora para esta query: filtra con
-- idx_mc_status_category y hace un Sort aparte en memoria (confirmado con
-- EXPLAIN). Funciona con la tabla vacía, pero no escala igual que
-- idx_downloads_recent, que sí cubre filtro+orden en un solo índice.
--
-- Los índices de abajo replican ese mismo patrón: `status` primero (filtro),
-- después la columna de orden activa DESC, después `id` DESC (el mismo
-- desempate que usa el cursor keyset) — así el índice cubre el
-- WHERE+ORDER BY completo sin un Sort adicional, sin importar cuánto crezca
-- la tabla.
create index if not exists idx_mc_status_downloads
  on public.marketplace_collections(status, downloads_count desc, id desc);

create index if not exists idx_mc_status_bayes
  on public.marketplace_collections(status, bayes_score desc, id desc);

create index if not exists idx_mc_status_created
  on public.marketplace_collections(status, created_at desc, id desc);

-- idx_mc_downloads/idx_mc_bayes_score/idx_mc_rating quedan redundantes: no
-- hay ningún otro camino en el código (verificado: moderation_service.dart
-- solo ordena por created_at, sin filtro de status) que los necesite fuera
-- de las queries de arriba, ya cubiertas por los índices compuestos nuevos.
-- Mantenerlos sería puro overhead de escritura sin beneficio de lectura.
drop index if exists public.idx_mc_downloads;
drop index if exists public.idx_mc_bayes_score;
drop index if exists public.idx_mc_rating;
