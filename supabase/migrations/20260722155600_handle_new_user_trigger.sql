-- Crea automáticamente una fila en public.profiles cuando se inserta un
-- nuevo usuario en auth.users (signup). El username se toma de la metadata
-- del signUp (data: {'username': ...}, ver lib/screens/auth/register_screen.dart)
-- si vino; si no, se deriva del email. Genera un sufijo aleatorio en caso de
-- colisión de username para que el signup nunca falle por eso.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  desired_username text;
  base_username text;
  candidate_username text;
  attempt int := 0;
  from_metadata boolean;
begin
  desired_username := nullif(trim(new.raw_user_meta_data->>'username'), '');

  if desired_username is not null then
    base_username := lower(regexp_replace(desired_username, '[^a-z0-9_]', '', 'g'));
    from_metadata := true;
  else
    base_username := lower(regexp_replace(split_part(coalesce(new.email, 'user'), '@', 1), '[^a-z0-9]', '', 'g'));
    from_metadata := false;
  end if;

  if base_username = '' then
    base_username := 'user';
    from_metadata := false;
  end if;

  loop
    if from_metadata and attempt = 0 then
      candidate_username := base_username;
    else
      candidate_username := base_username || '_' || substr(md5(random()::text || clock_timestamp()::text), 1, 6);
    end if;

    begin
      insert into public.profiles (id, username, avatar_url, is_premium, premium_expires_at, created_at)
      values (new.id, candidate_username, null, false, null, now());
      exit;
    exception
      when unique_violation then
        attempt := attempt + 1;
        if attempt >= 5 then
          raise exception 'No se pudo generar un username único para % tras % intentos', new.id, attempt;
        end if;
    end;
  end loop;

  return new;
end;
$$;

revoke execute on function public.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;

create trigger on_auth_user_created
  after insert on auth.users
  for each row
  execute function public.handle_new_user();
