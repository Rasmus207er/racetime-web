-- 1. Spielerprofile (Coins, Garage, Name)
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Driver',
  coins integer not null default 0 check (coins >= 0),
  unlocked_cars jsonb not null default '["starter_01"]'::jsonb,
  selected_car text not null default 'starter_01',
  last_daily_reward_date date,
  updated_at timestamptz not null default now()
);

-- 2. Tägliche Bestzeiten / Leaderboard
create table if not exists public.daily_leaderboards (
  id bigint generated always as identity primary key,
  track_date date not null,
  user_id uuid not null references public.profiles(id) on delete cascade,
  lap_time_ms integer not null check (lap_time_ms > 0),
  car_id text not null,
  created_at timestamptz not null default now(),
  unique (track_date, user_id)
);

-- Indizes für schnelle Tages-Ranglisten
create index if not exists idx_daily_leaderboards_date_time
  on public.daily_leaderboards (track_date, lap_time_ms asc);

-- 3. Automatisches Updated-At-Update
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
before update on public.profiles
for each row
execute function public.set_updated_at();

-- 4. Row Level Security aktivieren
alter table public.profiles enable row level security;
alter table public.daily_leaderboards enable row level security;

-- Profiles: jeder eingeloggte/anonyme Nutzer darf Namen & Stats lesen, aber nur das eigene Profil anlegen/ändern
drop policy if exists "profiles_select_all" on public.profiles;
create policy "profiles_select_all"
on public.profiles for select
using (true);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own"
on public.profiles for insert
with check (auth.uid() = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
on public.profiles for update
using (auth.uid() = id)
with check (auth.uid() = id);

-- Daily Leaderboards: lesen für alle, schreiben/aktualisieren nur für den eigenen User
drop policy if exists "leaderboard_select_all" on public.daily_leaderboards;
create policy "leaderboard_select_all"
on public.daily_leaderboards for select
using (true);

drop policy if exists "leaderboard_insert_own" on public.daily_leaderboards;
create policy "leaderboard_insert_own"
on public.daily_leaderboards for insert
with check (auth.uid() = user_id);

drop policy if exists "leaderboard_update_own" on public.daily_leaderboards;
create policy "leaderboard_update_own"
on public.daily_leaderboards for update
using (auth.uid() = user_id)
with check (auth.uid() = user_id);
