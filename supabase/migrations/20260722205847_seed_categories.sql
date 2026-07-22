-- Categorías por defecto del marketplace (Fase 6). Idempotente vía
-- ON CONFLICT (slug): puede correrse más de una vez sin duplicar filas.
insert into public.categories (slug, label) values
  ('fiesta_bebida', 'Fiesta y bebida'),
  ('reto', 'Retos'),
  ('pregunta_votacion', 'Preguntas y votación'),
  ('romantico_parejas', 'Romántico y parejas'),
  ('humor', 'Humor'),
  ('confesiones', 'Confesiones'),
  ('entre_jugadores', 'Entre jugadores')
on conflict (slug) do nothing;
