-- Cambio de política: las colecciones publicadas ahora quedan `approved`
-- de inmediato (moderación reactiva basada en reportes, en vez de revisión
-- previa) — ver MarketplaceService.publishCollection, que ahora inserta
-- con status='approved' directamente. La policy "owner insert" ya
-- permitía cualquier status con owner_id propio, así que no necesita
-- cambios acá; el ajuste real es del lado del cliente.
--
-- `reports` solo tenía policies para que cada usuario vea/inserte SUS
-- PROPIOS reportes — ModerationScreen necesita que un admin pueda leer
-- (y, para poder descartar reportes ya atendidos, actualizar) los reportes
-- de CUALQUIER colección, para poder ordenar por cantidad de reportes y
-- decidir qué colecciones revisar.
create policy "admin read all reports"
  on public.reports
  for select
  using (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.is_admin = true
    )
  );

create policy "admin update reports"
  on public.reports
  for update
  using (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.is_admin = true
    )
  )
  with check (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.is_admin = true
    )
  );
