-- Restringe age_rating a los 3 valores válidos. Verificado antes de
-- aplicar: marketplace_collections está vacía, así que no hay filas
-- existentes que puedan violar este CHECK.
alter table public.marketplace_collections
  add constraint marketplace_collections_age_rating_check
  check (age_rating in ('family', 'teen', 'adult'));

-- NOTA sobre índices (punto 3 del pedido): NO se agregan acá a propósito.
-- idx_mc_language ya existe sobre (language), y category_id ya está
-- cubierto por idx_mc_status_category (status, category_id) — más
-- eficiente que un índice separado sobre category_id solo, porque todas
-- las queries del marketplace ya filtran status='approved' junto con
-- category_id. Un índice adicional solo sobre category_id sería
-- redundante (solo agrega overhead de escritura sin mejorar ninguna
-- query real hoy).
