-- Permite que el dueño de una colección de marketplace la borre por
-- completo (ver MarketplaceService.deleteCollection). `marketplace_collections`
-- ya tenía una policy "owner delete own", pero las tablas hijas con
-- ON DELETE CASCADE necesitan su PROPIA policy de escritura para que el
-- cascade no falle por RLS al llegar a filas de OTROS usuarios (downloads/
-- ratings de gente que descargó/calificó la colección, no solo las del
-- dueño) — mismo motivo por el que `marketplace_cards` necesitó sus
-- policies de owner en 20260724153756.
--
-- `reports.collection_id` es ON DELETE SET NULL (no CASCADE) a propósito,
-- para preservar evidencia de moderación aunque se borre la colección
-- reportada. Esa acción la ejecuta Postgres como un UPDATE interno, así que
-- necesita una policy de UPDATE (no DELETE) que permita poner
-- `collection_id` en null desde una colección propia — con un `with check`
-- que solo lo deja poner en null, nunca reasignarlo a otra cosa.
create policy "owner delete downloads for own collection"
  on public.downloads
  for delete
  using (
    exists (
      select 1 from public.marketplace_collections c
      where c.id = downloads.collection_id and c.owner_id = auth.uid()
    )
  );

create policy "owner delete ratings for own collection"
  on public.ratings
  for delete
  using (
    exists (
      select 1 from public.marketplace_collections c
      where c.id = ratings.collection_id and c.owner_id = auth.uid()
    )
  );

create policy "owner nullify reports of own collection"
  on public.reports
  for update
  using (
    exists (
      select 1 from public.marketplace_collections c
      where c.id = reports.collection_id and c.owner_id = auth.uid()
    )
  )
  with check (collection_id is null);
