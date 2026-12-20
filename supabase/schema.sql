-- 7CARDS : à coller dans Supabase > SQL Editor > Run
-- Profils, file d'attente de matchmaking, salons, et ping anti-pause.

create table if not exists public.profiles (
  id uuid primary key references auth.users on delete cascade,
  name text not null,
  elo int not null default 1000,
  games int not null default 0,
  wins int not null default 0,
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
create policy "profils lisibles par tous" on public.profiles for select using (true);
create policy "chacun modifie son profil" on public.profiles for update using (auth.uid() = id) with check (auth.uid() = id);
create policy "chacun crée son profil" on public.profiles for insert with check (auth.uid() = id);

-- Crée le profil automatiquement à l'inscription (le pseudo vient du formulaire)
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
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

create table if not exists public.queue (
  user_id uuid primary key references auth.users on delete cascade,
  elo int not null,
  joined_at timestamptz not null default now()
);
create table if not exists public.rooms (
  code text primary key,
  host uuid not null references auth.users,
  guest uuid not null references auth.users,
  created_at timestamptz not null default now()
);
alter table public.queue enable row level security;   -- aucune policy : accès uniquement via les fonctions ci-dessous
alter table public.rooms enable row level security;
create policy "voir sa salle" on public.rooms for select using (auth.uid() in (host, guest));

-- Matchmaking : écart d'Elo toléré = 100 + 10 points par seconde d'attente
create or replace function public.find_match(p_elo int)
returns table(room_code text, room_host uuid, room_guest uuid)
language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  opp record;
  rc text;
begin
  if me is null then raise exception 'non connecté'; end if;
  delete from public.queue where joined_at < now() - interval '60 seconds';
  delete from public.rooms where created_at < now() - interval '10 minutes';

  return query select r.code, r.host, r.guest from public.rooms r
    where me in (r.host, r.guest) and r.created_at > now() - interval '2 minutes'
    order by r.created_at desc limit 1;
  if found then return; end if;

  insert into public.queue(user_id, elo) values (me, p_elo)
    on conflict (user_id) do update set elo = excluded.elo;

  select q.user_id, q.elo into opp from public.queue q
    where q.user_id <> me
      and abs(q.elo - p_elo) <= 100 + extract(epoch from now() - q.joined_at) * 10
    order by q.joined_at limit 1 for update skip locked;
  if not found then return; end if;

  rc := upper(substr(md5(random()::text || clock_timestamp()::text), 1, 6));
  insert into public.rooms(code, host, guest) values (rc, opp.user_id, me);
  delete from public.queue where user_id in (me, opp.user_id);
  return query select rc, opp.user_id, me;
end $$;

create or replace function public.leave_queue() returns void
language sql security definer set search_path = public as $$
  delete from public.queue where user_id = auth.uid();
$$;

revoke execute on function public.find_match(int) from public, anon;
revoke execute on function public.leave_queue() from public, anon;
grant execute on function public.find_match(int) to authenticated;
grant execute on function public.leave_queue() to authenticated;

-- Ping anti-pause : écrit une ligne, appelable sans compte
create table if not exists public.keepalive (
  id int primary key default 1 check (id = 1),
  last_ping timestamptz not null default now()
);
alter table public.keepalive enable row level security;
create or replace function public.keepalive_ping() returns timestamptz
language sql security definer set search_path = public as $$
  insert into public.keepalive(id, last_ping) values (1, now())
  on conflict (id) do update set last_ping = now()
  returning last_ping;
$$;
grant execute on function public.keepalive_ping() to anon, authenticated;
