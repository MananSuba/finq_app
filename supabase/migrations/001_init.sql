-- FinQ App — Full Supabase Schema Migration
-- Run this in Supabase → SQL Editor

-- Enable UUID extension
create extension if not exists "uuid-ossp";
create extension if not exists "pg_cron";
create extension if not exists "pg_net";

-- ─────────────────────────────────────────────────────────────
-- PROFILES
-- ─────────────────────────────────────────────────────────────
create table if not exists public.profiles (
  id            uuid references auth.users(id) on delete cascade primary key,
  phone         text,
  display_name  text,
  wa_number     text,
  wa_linked     boolean default false,
  fcm_token     text,
  plan          text default 'free' check (plan in ('free','pro','enterprise')),
  alert_limit   int default 5,
  created_at    timestamptz default now(),
  updated_at    timestamptz default now()
);

-- ─────────────────────────────────────────────────────────────
-- WATCHLIST
-- ─────────────────────────────────────────────────────────────
create table if not exists public.watchlist (
  id          uuid default uuid_generate_v4() primary key,
  user_id     uuid references public.profiles(id) on delete cascade not null,
  symbol      text not null,
  exchange    text not null,
  company     text,
  logo_url    text,
  added_at    timestamptz default now(),
  unique(user_id, symbol, exchange)
);

-- ─────────────────────────────────────────────────────────────
-- ALERT RULES
-- ─────────────────────────────────────────────────────────────
create table if not exists public.alert_rules (
  id            uuid default uuid_generate_v4() primary key,
  user_id       uuid references public.profiles(id) on delete cascade not null,
  symbol        text not null,
  exchange      text not null,
  alert_type    text not null check (alert_type in (
                  'price_above','price_below',
                  '52wk_high','52wk_low',
                  'volume_spike','percent_change',
                  'dividend','results','board_meeting',
                  'bulk_deal','insider_trade'
                )),
  threshold     numeric,
  is_active     boolean default true,
  notify_wa     boolean default true,
  notify_push   boolean default true,
  cooldown_min  int default 60,
  last_fired_at timestamptz,
  created_at    timestamptz default now()
);

-- ─────────────────────────────────────────────────────────────
-- ALERTS SENT
-- ─────────────────────────────────────────────────────────────
create table if not exists public.alerts_sent (
  id          uuid default uuid_generate_v4() primary key,
  user_id     uuid references public.profiles(id) on delete cascade not null,
  rule_id     uuid references public.alert_rules(id) on delete set null,
  symbol      text not null,
  exchange    text not null,
  alert_type  text not null,
  price       numeric,
  message     text not null,
  channel     text check (channel in ('whatsapp','push','both')),
  status      text default 'sent' check (status in ('sent','failed','pending')),
  sent_at     timestamptz default now()
);

-- ─────────────────────────────────────────────────────────────
-- CORPORATE EVENTS
-- ─────────────────────────────────────────────────────────────
create table if not exists public.corp_events (
  id          uuid default uuid_generate_v4() primary key,
  symbol      text not null,
  exchange    text not null,
  event_type  text not null,
  event_date  date,
  detail      jsonb,
  source      text,
  fetched_at  timestamptz default now(),
  unique(symbol, exchange, event_type, event_date)
);

-- ─────────────────────────────────────────────────────────────
-- PRICE CACHE
-- ─────────────────────────────────────────────────────────────
create table if not exists public.price_cache (
  symbol        text not null,
  exchange      text not null,
  last_price    numeric,
  open          numeric,
  high          numeric,
  low           numeric,
  close_prev    numeric,
  change_pct    numeric,
  volume        bigint,
  wk52_high     numeric,
  wk52_low      numeric,
  updated_at    timestamptz default now(),
  primary key (symbol, exchange)
);

-- ─────────────────────────────────────────────────────────────
-- INDEXES
-- ─────────────────────────────────────────────────────────────
create index if not exists idx_watchlist_user     on public.watchlist(user_id);
create index if not exists idx_alert_rules_user   on public.alert_rules(user_id, is_active);
create index if not exists idx_alert_rules_symbol on public.alert_rules(symbol, exchange);
create index if not exists idx_alerts_sent_user   on public.alerts_sent(user_id, sent_at desc);
create index if not exists idx_price_cache_time   on public.price_cache(updated_at);
create index if not exists idx_corp_events_symbol on public.corp_events(symbol, exchange);

-- ─────────────────────────────────────────────────────────────
-- TRIGGERS: auto-update timestamps
-- ─────────────────────────────────────────────────────────────
create or replace function update_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger trg_profiles_updated
  before update on public.profiles
  for each row execute procedure update_updated_at();

-- ─────────────────────────────────────────────────────────────
-- TRIGGERS: auto-create profile on signup
-- ─────────────────────────────────────────────────────────────
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer as $$
begin
  insert into public.profiles (id, phone)
  values (new.id, new.phone)
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- ─────────────────────────────────────────────────────────────
-- ROW LEVEL SECURITY
-- ─────────────────────────────────────────────────────────────
alter table public.profiles    enable row level security;
alter table public.watchlist   enable row level security;
alter table public.alert_rules enable row level security;
alter table public.alerts_sent enable row level security;
alter table public.corp_events enable row level security;
alter table public.price_cache enable row level security;

-- Profiles
create policy "users_own_profile_select" on public.profiles for select using (auth.uid() = id);
create policy "users_own_profile_update" on public.profiles for update using (auth.uid() = id);

-- Watchlist
create policy "users_own_watchlist" on public.watchlist for all
  using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Alert rules
create policy "users_own_alert_rules" on public.alert_rules for all
  using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Alerts sent
create policy "users_own_alerts_sent" on public.alerts_sent for select
  using (auth.uid() = user_id);

-- Corp events & price cache: all authenticated users can read
create policy "auth_read_corp_events" on public.corp_events for select to authenticated using (true);
create policy "auth_read_price_cache" on public.price_cache for select to authenticated using (true);

-- ─────────────────────────────────────────────────────────────
-- SCHEDULE: pg_cron job (run after enabling pg_cron extension)
-- Replace YOUR_EDGE_FN_URL and YOUR_ANON_KEY with real values
-- ─────────────────────────────────────────────────────────────
-- Runs every 5 minutes on weekdays 9:15am–3:30pm IST (3:45–10:00 UTC)
/*
select cron.schedule(
  'finq-market-scanner',
  '*/5 3-10 * * 1-5',
  $$
    select net.http_post(
      url := 'https://YOUR_PROJECT.supabase.co/functions/v1/market-scanner',
      headers := '{"Authorization": "Bearer YOUR_ANON_KEY", "Content-Type": "application/json"}'::jsonb,
      body := '{}'::jsonb
    );
  $$
);
*/
