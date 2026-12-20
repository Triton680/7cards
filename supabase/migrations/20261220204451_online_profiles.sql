-- 7CARDS : profil en ligne complet (réglages, avatar, historique synchronisés)
-- + création du profil pour les comptes Google (nom depuis les métadonnées OAuth)

alter table public.profiles
  add column if not exists data jsonb not null default '{}'::jsonb;

-- Le client peut créer son propre profil s'il n'existe pas encore
-- (le trigger ci-dessous le crée normalement à l'inscription).
drop policy if exists "chacun crée son profil" on public.profiles;
create policy "chacun crée son profil" on public.profiles
  for insert with check (auth.uid() = id);

-- Pseudo initial : inscription email (name), Google (name/full_name), sinon partie avant @ de l'email
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles(id, name)
  values (new.id, coalesce(
    left(new.raw_user_meta_data->>'name', 14),
    left(new.raw_user_meta_data->>'full_name', 14),
    left(split_part(new.email, '@', 1), 14),
    'Joueur'))
  on conflict (id) do nothing;
  return new;
end $$;
