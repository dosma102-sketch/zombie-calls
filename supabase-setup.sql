-- Zombie Calls: monthly ranking table for the public website.
-- Paste all of this into Supabase > SQL Editor and press Run.

create table if not exists public.scores (
  player_id  uuid not null,
  month      text not null check (month ~ '^[0-9]{4}-[0-9]{2}$'),
  name       text not null check (char_length(name) between 1 and 12),
  score      integer not null check (score >= 0 and score < 100000000),
  wave       integer not null default 1 check (wave >= 0 and wave < 100000),
  hero       integer not null default 0 check (hero >= 0 and hero < 50),
  updated_at timestamptz not null default now(),
  primary key (player_id, month)
);

-- Everyone can read the ranking. Nobody can write to the table directly.
-- Let the website's key read the table (needed when new tables are not exposed automatically).
grant select on public.scores to anon, authenticated;

alter table public.scores enable row level security;
drop policy if exists "anyone can read the ranking" on public.scores;
create policy "anyone can read the ranking" on public.scores for select to anon, authenticated using (true);

-- The game posts scores only through this function, which keeps each player's best score per month.
create or replace function public.submit_score(p_player uuid, p_name text, p_month text, p_score integer, p_wave integer, p_hero integer)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.scores (player_id, month, name, score, wave, hero)
  values (p_player, p_month, left(coalesce(nullif(trim(p_name), ''), 'PLAYER'), 12), p_score, p_wave, p_hero)
  on conflict (player_id, month) do update set
    name       = excluded.name,
    wave       = case when excluded.score > scores.score then excluded.wave else scores.wave end,
    hero       = case when excluded.score > scores.score then excluded.hero else scores.hero end,
    score      = greatest(scores.score, excluded.score),
    updated_at = now();
end;
$$;

revoke all on function public.submit_score(uuid, text, text, integer, integer, integer) from public;
grant execute on function public.submit_score(uuid, text, text, integer, integer, integer) to anon, authenticated;
