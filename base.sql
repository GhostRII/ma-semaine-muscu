-- À coller une fois dans Supabase : SQL Editor > New query > Run
create table if not exists public.semaines (
  id uuid primary key,
  data jsonb not null,
  maj timestamptz not null default now()
);
-- Aucun accès direct : personne ne peut lister les semaines des autres
alter table public.semaines enable row level security;
revoke all on public.semaines from anon, authenticated;

-- Lire une semaine : il faut connaître son identifiant secret (dans le lien perso)
create or replace function public.lire_semaine(p uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select data from public.semaines where id = p
$$;

-- Enregistrer : taille limitée, et une version plus ancienne n'écrase jamais une plus récente
create or replace function public.ecrire_semaine(p uuid, d jsonb) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if jsonb_typeof(d->'t') is distinct from 'number'
     or jsonb_typeof(d->'days') is distinct from 'array'
     or length(d::text) > 60000 then
    raise exception 'semaine invalide';
  end if;
  insert into public.semaines as s (id, data) values (p, d)
  on conflict (id) do update set data = excluded.data, maj = now()
  where (s.data->>'t')::numeric <= (excluded.data->>'t')::numeric;
end $$;

revoke all on function public.lire_semaine(uuid), public.ecrire_semaine(uuid, jsonb) from public;
grant execute on function public.lire_semaine(uuid), public.ecrire_semaine(uuid, jsonb) to anon, authenticated;
