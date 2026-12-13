-- Chilly's Joke Shop | English analytics
-- Running this again rotates the read-only dashboard code.
begin;
create table if not exists chilly_stats.dashboard_access (
  singleton boolean primary key check (singleton),
  code_hash bytea not null
);
alter table chilly_stats.dashboard_access enable row level security;
revoke all on chilly_stats.dashboard_access from public, anon, authenticated;

create or replace function public.chilly_en_report(view_code text, days_back integer)
returns table(day_utc date, metric text, hits bigint)
language plpgsql security definer set search_path = ''
as $report$
begin
  if days_back is null or days_back not in (7, 30, 90)
    or not exists (
      select 1 from chilly_stats.dashboard_access
      where code_hash = sha256(convert_to(view_code, 'UTF8'))
    ) then
    raise exception 'Access denied' using errcode = '42501';
  end if;
  return query
    select d.day_utc, d.metric, d.hits
    from chilly_stats.english_daily d
    where d.day_utc between (current_timestamp at time zone 'UTC')::date - (days_back-1)
      and (current_timestamp at time zone 'UTC')::date
    order by d.day_utc;
end;
$report$;
revoke all on function public.chilly_en_report(text,integer) from public, anon, authenticated;
grant execute on function public.chilly_en_report(text,integer) to anon;
notify pgrst, 'reload schema';
commit;

-- Save the returned dashboard_code in your password manager.
with fresh as materialized (
  select replace(gen_random_uuid()::text || gen_random_uuid()::text,'-','') as code
), rotated as (
  insert into chilly_stats.dashboard_access(singleton,code_hash)
  select true, sha256(convert_to(code,'UTF8')) from fresh
  on conflict(singleton) do update set code_hash=excluded.code_hash
  returning singleton
)
select fresh.code as dashboard_code from fresh cross join rotated;
