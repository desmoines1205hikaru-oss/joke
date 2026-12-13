begin;
create schema if not exists chilly_stats;
revoke all on schema chilly_stats from public, anon, authenticated;
create table if not exists chilly_stats.english_daily (
  day_utc date not null,
  metric text not null check(metric in ('visits','print','reveal','egg','accept','copy','reply','save')),
  hits bigint not null default 1,
  primary key(day_utc,metric)
);
alter table chilly_stats.english_daily enable row level security;
revoke all on chilly_stats.english_daily from public, anon, authenticated;
create or replace function public.chilly_en_hit(metric_name text)
returns void language sql security definer set search_path = ''
as $body$
  insert into chilly_stats.english_daily as daily(day_utc,metric)
  values ((current_timestamp at time zone 'UTC')::date,metric_name)
  on conflict(day_utc,metric) do update set hits=daily.hits+1;
$body$;
revoke all on function public.chilly_en_hit(text) from public, anon, authenticated;
grant execute on function public.chilly_en_hit(text) to anon;
commit;

-- Run this query in the SQL Editor to view the daily totals.
select day_utc,
  coalesce(sum(hits) filter (where metric = 'visits'),0) as page_opens,
  coalesce(sum(hits) filter (where metric = 'print'),0) as prints,
  coalesce(sum(hits) filter (where metric = 'reveal'),0) as reveals,
  coalesce(sum(hits) filter (where metric = 'egg'),0) as surprises,
  coalesce(sum(hits) filter (where metric = 'copy'),0) as copied_links,
  coalesce(sum(hits) filter (where metric = 'accept'),0) as gifts_opened,
  coalesce(sum(hits) filter (where metric = 'reply'),0) as replies_copied,
  coalesce(sum(hits) filter (where metric = 'save'),0) as download_requests
from chilly_stats.english_daily
group by day_utc order by day_utc desc;
