-- `marketplace_cards` solo tenía una política de lectura ("read cards of
-- visible collection"), sin ninguna de escritura: cualquier INSERT del
-- dueño de una colección (MarketplaceService.publishCollection) quedaba
-- rechazado por RLS con 403, aunque el INSERT en marketplace_collections
-- (que sí tiene su política "owner insert") funcionara bien.
--
-- Se agrega también DELETE: marketplace_cards.collection_id tiene
-- `ON DELETE CASCADE` hacia marketplace_collections, y Postgres sigue
-- aplicando RLS durante los deletes en cascada (no los bypassea) — sin esta
-- política, borrar una colección propia con cartas ya insertadas (rollback
-- de _safeDeleteCollection, o un futuro "borrar mi colección publicada")
-- fallaría por la misma razón.
--
-- marketplace_cards no tiene su propia columna owner_id: la pertenencia se
-- verifica indirectamente contra marketplace_collections.owner_id.
create policy "owner insert cards for own collection"
  on public.marketplace_cards
  for insert
  with check (
    exists (
      select 1 from public.marketplace_collections c
      where c.id = marketplace_cards.collection_id
        and c.owner_id = auth.uid()
    )
  );

create policy "owner delete cards for own collection"
  on public.marketplace_cards
  for delete
  using (
    exists (
      select 1 from public.marketplace_collections c
      where c.id = marketplace_cards.collection_id
        and c.owner_id = auth.uid()
    )
  );
