create or replace function public.preserve_unlock_all()
returns trigger language plpgsql as $$
begin
  if coalesce(old.data->>'unlockAll','') = 'true' then
    new.data := coalesce(new.data,'{}'::jsonb) || '{"unlockAll":true}'::jsonb;
  end if;
  return new;
end $$;
drop trigger if exists profiles_preserve_unlock_all on public.profiles;
create trigger profiles_preserve_unlock_all
  before update on public.profiles
  for each row execute function public.preserve_unlock_all();
