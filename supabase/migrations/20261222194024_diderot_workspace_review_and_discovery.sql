-- Only the published storefront is discoverable. Never project private portfolio or drafts.
create function diderot_private.discover_shops(p_search text default '', p_offset integer default 0)
returns table(slug text, name text, bio text, avatar text, categories text[], products int)
language sql stable security definer set search_path='' as $$
 with shops as materialized (
  select s.slug, s.published_at, diderot_private.get_public_creator_shop(s.slug)->'document' as doc
  from public.creator_shops s where s.is_published and s.published_document is not null
 ), cards as (
  select s.*,array(select distinct i->>'category' from jsonb_array_elements(s.doc->'items') i where i->>'category' <> '') tags from shops s where doc is not null
 )
 select c.slug,c.doc->>'name',c.doc->>'bio',c.doc->>'avatar_path',c.tags,jsonb_array_length(c.doc->'items')
 from cards c where strpos(lower(concat_ws(' ',c.doc->>'name',c.doc->>'bio',array_to_string(c.tags,' '))),lower(left(coalesce(p_search,''),100)))>0
 order by c.published_at desc,c.slug limit 25 offset greatest(0,p_offset)
$$;
revoke all on function diderot_private.discover_shops(text,integer) from public;
grant execute on function diderot_private.discover_shops(text,integer) to anon,authenticated;

create table diderot_private.briefing_requests(
 campaign_id uuid primary key references public.campaign_drafts(id) on delete cascade,
 revision integer not null, requested_at timestamptz not null default now()
);
alter table diderot_private.briefing_requests enable row level security;
revoke all on diderot_private.briefing_requests from public,anon,authenticated;

create function diderot_private.request_campaign_review(p_id uuid,p_revision integer)
returns text[] language plpgsql security definer set search_path='' as $$
declare problems text[];
begin
 perform d.id from public.campaign_drafts d join public.organizations o on d.organization_id=o.id
 where d.id=p_id and o.owner_user_id=auth.uid() and d.revision=p_revision and d.status='draft' for update of d;
 if not found then raise exception 'Recarregue a campanha.' using errcode='42501'; end if;
 if exists(select 1 from diderot_private.campaign_publications where campaign_id=p_id) then
  return array['Duplique a campanha publicada para propor novas condições.'];
 end if;
 problems:=diderot_private.campaign_publication_errors(diderot_private.campaign_snapshot(p_id));
 if cardinality(problems)>0 then return problems; end if;
 insert into diderot_private.briefing_requests(campaign_id,revision) values(p_id,p_revision)
 on conflict(campaign_id) do update set revision=excluded.revision,requested_at=now()
 where diderot_private.briefing_requests.revision<>excluded.revision;
 return array[]::text[];
end $$;

create function diderot_private.campaign_review_states(p_ids uuid[])
returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_object_agg(d.id,case when p.state='published' and not diderot_private.campaign_is_open(p.state,p.application_deadline) then 'Encerrada' when p.state='published' then 'Publicada'
 when p.state='closed' then 'Encerrada' when p.state='paused' then 'Pausada'
 when r.revision=d.revision then 'Em análise' else 'Rascunho' end),'{}'::jsonb)
 from public.campaign_drafts d join public.organizations o on o.id=d.organization_id
 left join diderot_private.campaign_publications p on p.campaign_id=d.id
 left join diderot_private.briefing_requests r on r.campaign_id=d.id
 where d.id=any(p_ids) and (o.owner_user_id=auth.uid() or diderot_private.can_manage_campaign_publication())
$$;

create function diderot_private.my_shop_activity()
returns table(item_id uuid, clicks bigint) language sql stable security definer set search_path='' as $$
 select a.item_id,count(*) from diderot_private.affiliate_clicks a
 where a.creator_user_id=auth.uid() and a.clicked_at>=now()-interval '30 days'
 group by a.item_id order by count(*) desc,a.item_id
$$;
revoke all on function diderot_private.request_campaign_review(uuid,integer),diderot_private.campaign_review_states(uuid[]),diderot_private.my_shop_activity() from public,anon;
grant execute on function diderot_private.request_campaign_review(uuid,integer),diderot_private.campaign_review_states(uuid[]),diderot_private.my_shop_activity() to authenticated;

create function public.discover_shops(p_search text default '', p_offset integer default 0) returns table(slug text, name text, bio text, avatar text, categories text[], products int)
language sql stable security invoker set search_path='' as $$
 select * from diderot_private.discover_shops(p_search,p_offset)
$$;
revoke all on function public.discover_shops(text,integer) from public,anon,authenticated;
grant execute on function public.discover_shops(text,integer) to anon,authenticated;

create function public.campaign_review_states(p_ids uuid[]) returns jsonb
language sql stable security invoker set search_path='' as $$
 select diderot_private.campaign_review_states(p_ids)
$$;
revoke all on function public.campaign_review_states(uuid[]) from public,anon,authenticated;
grant execute on function public.campaign_review_states(uuid[]) to authenticated;

create function public.request_campaign_review(p_id uuid,p_revision integer) returns text[]
language sql volatile security invoker set search_path='' as $$
 select diderot_private.request_campaign_review(p_id,p_revision)
$$;
revoke all on function public.request_campaign_review(uuid,integer) from public,anon,authenticated;
grant execute on function public.request_campaign_review(uuid,integer) to authenticated;

create function public.my_shop_activity() returns table(item_id uuid, clicks bigint)
language sql stable security invoker set search_path='' as $$
 select * from diderot_private.my_shop_activity()
$$;
revoke all on function public.my_shop_activity() from public,anon,authenticated;
grant execute on function public.my_shop_activity() to authenticated;
