-- Columna usada por la herramienta interna de moderación
-- (lib/screens/admin/moderation_screen.dart) para restringir el acceso.
-- Sin punto de entrada visible en la navegación normal de la app; se activa
-- manualmente por fila para cuentas de administrador.
alter table public.profiles
  add column if not exists is_admin boolean not null default false;
