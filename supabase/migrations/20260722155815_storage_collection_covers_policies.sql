-- Policies de Storage para el bucket "collection-covers" (portadas de
-- colecciones publicadas al marketplace, ver lib/services/marketplace_service.dart):
-- lectura pública, escritura/borrado solo del propio dueño (path
-- "{user_id}/{archivo}", primer segmento debe ser el auth.uid() del que sube).

-- Idempotente: si el bucket ya existe (creado antes a mano en el dashboard),
-- esto no hace nada.
insert into storage.buckets (id, name, public)
values ('collection-covers', 'collection-covers', true)
on conflict (id) do nothing;

create policy "Public read access for collection-covers"
on storage.objects
for select
to public
using (bucket_id = 'collection-covers');

create policy "Users can upload their own collection cover"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'collection-covers'
  and (storage.foldername(name))[1] = auth.uid()::text
);

create policy "Users can delete their own collection cover"
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'collection-covers'
  and (storage.foldername(name))[1] = auth.uid()::text
);
