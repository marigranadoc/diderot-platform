create table diderot_private.campaign_publications (
  campaign_id uuid primary key references public.campaign_drafts(id) on delete cascade,
  state text not null check (state in ('published','paused','closed')),
  version integer not null check (version > 0),
  draft_revision integer not null check (draft_revision > 0),
  snapshot jsonb not null check (jsonb_typeof(snapshot) = 'object'),
  application_deadline date not null,
  published_at timestamptz not null default now()
);

create index campaign_publications_discovery_idx on diderot_private.campaign_publications
  (published_at desc, campaign_id) where state = 'published';

create table diderot_private.campaign_publication_events (
  campaign_id uuid not null references diderot_private.campaign_publications(campaign_id) on delete cascade,
  version integer not null,
  actor_id uuid references auth.users(id) on delete set null,
  action text not null check (action in ('publish','pause','resume','close')),
  reason text not null check (char_length(reason) between 3 and 500),
  created_at timestamptz not null default now(),
  primary key (campaign_id, version)
);
create index campaign_publication_events_actor_idx on diderot_private.campaign_publication_events(actor_id);

alter table diderot_private.campaign_publications enable row level security;
alter table diderot_private.campaign_publication_events enable row level security;
revoke all on diderot_private.campaign_publications, diderot_private.campaign_publication_events
  from public, anon, authenticated;

create function diderot_private.can_manage_campaign_publication()
returns boolean language sql stable set search_path = '' as $$
  select exists (
    select 1 from diderot_private.platform_administrators a join auth.users u on u.id=a.user_id
    where a.user_id=auth.uid() and a.enabled and a.admin_role='general' and u.email_confirmed_at is not null
  )
$$;

create function diderot_private.campaign_is_open(p_state text,p_deadline date)
returns boolean language sql stable set search_path = '' as $$
  select coalesce(p_state='published' and p_deadline >= (now() at time zone 'America/Sao_Paulo')::date,false)
$$;

create function diderot_private.campaign_snapshot(p_id uuid)
returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'id',d.id,'brand',o.name,'title',d.title,'campaign_type',d.campaign_type,
    'category',d.category,'description',d.description,'objective',d.objective,
    'starts_on',d.starts_on,'ends_on',d.ends_on,'application_deadline',d.application_deadline,
    'slots',coalesce((
      select jsonb_agg(jsonb_build_object(
        'modality',s.modality,'quantity',s.quantity,
        'requirements',coalesce(s.briefing->'requirements','{}'::jsonb),
        'deliverables',coalesce(s.briefing->'deliverables','{}'::jsonb),
        'rights',coalesce(s.briefing->'rights','{}'::jsonb),
        'compensation',coalesce(s.briefing->'compensation','{}'::jsonb)
      ) order by s.modality)
      from public.campaign_draft_slots s where s.campaign_id=d.id
    ),'[]'::jsonb)
  )
  from public.campaign_drafts d join public.organizations o on o.id=d.organization_id
  where d.id=p_id
$$;

create function diderot_private.campaign_publication_errors(p_snapshot jsonb)
returns text[] language plpgsql stable set search_path = '' as $$
declare
  problems text[] := '{}';
  slot jsonb;
  rights jsonb;
  deliverables jsonb;
  terms jsonb;
  label text;
begin
  if nullif(btrim(p_snapshot->>'description'),'') is null then
    problems := array_append(problems,'Informe a descrição da campanha.');
  end if;
  if p_snapshot->>'starts_on' is null or p_snapshot->>'ends_on' is null or p_snapshot->>'application_deadline' is null then
    problems := array_append(problems,'Informe início, fim e prazo de candidatura.');
  elsif not diderot_private.campaign_is_open('published',(p_snapshot->>'application_deadline')::date) then
    problems := array_append(problems,'O prazo de candidatura já terminou.');
  end if;
  if jsonb_array_length(p_snapshot->'slots') = 0 then
    problems := array_append(problems,'Salve ao menos um grupo de vagas.');
  end if;
  for slot in select value from jsonb_array_elements(p_snapshot->'slots') loop
    label := case slot->>'modality' when 'ugc' then 'UGC' when 'influencer' then 'Influencer' else 'Híbrida' end;
    rights := slot->'rights';
    deliverables := slot->'deliverables';
    terms := slot->'compensation';

    if coalesce((deliverables->>'videos')::integer,0)=0 and coalesce((deliverables->>'photos')::integer,0)=0
      and (coalesce((deliverables->>'posting_required')::boolean,false)=false or nullif(btrim(deliverables->>'format'),'') is null) then
      problems := array_append(problems,label||': informe vídeos, fotos ou o formato da publicação exigida.');
    end if;
    if rights->>'organic' is null or rights->>'paid' is null
      or ((rights->'organic'='true'::jsonb or rights->'paid'='true'::jsonb) and (
        nullif(btrim(rights->>'channels'),'') is null or rights->>'duration_months' is null or nullif(btrim(rights->>'territory'),'') is null
      )) then
      problems := array_append(problems,label||': revise os direitos e informe canais, meses e território quando houver uso.');
    end if;
    if terms->>'production_fee_cents' is null and terms->>'publication_fee_cents' is null
      and coalesce((terms->>'commission_basis_points')::integer,0)=0 and nullif(btrim(terms->>'product_benefit'),'') is null then
      problems := array_append(problems,label||': informe remuneração, comissão ou produto previsto.');
    end if;
    if coalesce((terms->>'production_fee_cents')::integer,0)+coalesce((terms->>'publication_fee_cents')::integer,0)>0
      and nullif(btrim(terms->>'payment_terms'),'') is null then
      problems := array_append(problems,label||': informe as condições de pagamento.');
    end if;
    if coalesce((terms->>'commission_basis_points')::integer,0)>0 and nullif(btrim(terms->>'commission_terms'),'') is null then
      problems := array_append(problems,label||': informe as regras da comissão.');
    end if;
  end loop;
  return problems;
end;
$$;

create function diderot_private.read_campaign_admin(p_id uuid,p_offset integer)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  result jsonb;
  draft_snapshot jsonb;
begin
  if not diderot_private.can_manage_campaign_publication() then
    raise exception 'Campaign administration required' using errcode='42501';
  end if;

  if p_id is null then
    select coalesce(jsonb_agg(to_jsonb(rows) order by rows.updated_at desc,rows.id),'[]'::jsonb) into result
    from (
      select d.id,d.title,o.name as brand,coalesce(p.state,'draft') as state,d.updated_at
      from public.campaign_drafts d join public.organizations o on o.id=d.organization_id
      left join diderot_private.campaign_publications p on p.campaign_id=d.id
      order by d.updated_at desc,d.id limit 21 offset greatest(coalesce(p_offset,0),0)
    ) rows;
    return result;
  end if;

  draft_snapshot := diderot_private.campaign_snapshot(p_id);
  if draft_snapshot is null then return null; end if;
  select jsonb_build_object(
    'snapshot',coalesce(p.snapshot,draft_snapshot),'state',coalesce(p.state,'draft'),
    'draft_revision',d.revision,'version',coalesce(p.version,0),'published_revision',p.draft_revision,
    'errors',case when p.campaign_id is null then to_jsonb(diderot_private.campaign_publication_errors(draft_snapshot)) else '[]'::jsonb end
  ) into result
  from public.campaign_drafts d left join diderot_private.campaign_publications p on p.campaign_id=d.id
  where d.id=p_id;
  return result;
end;
$$;

create function diderot_private.set_campaign_publication(
  p_id uuid,p_version integer,p_draft_revision integer,p_action text,p_reason text
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  draft public.campaign_drafts%rowtype;
  publication diderot_private.campaign_publications%rowtype;
  draft_snapshot jsonb;
  next_state text;
begin
  if not diderot_private.can_manage_campaign_publication() then
    raise exception 'Campaign administration required' using errcode='42501';
  end if;
  if p_reason is null or char_length(btrim(p_reason)) not between 3 and 500 then
    raise exception 'Publication reason required' using errcode='22023';
  end if;

  select * into draft from public.campaign_drafts where id=p_id for update;
  if not found then raise exception 'Campaign not found' using errcode='22023'; end if;
  select * into publication from diderot_private.campaign_publications where campaign_id=p_id for update;
  if coalesce(publication.version,0) is distinct from p_version then
    raise exception 'Publication version changed' using errcode='40001';
  end if;

  if p_action='publish' and publication.campaign_id is null then
    if draft.revision is distinct from p_draft_revision then
      raise exception 'Draft version changed' using errcode='40001';
    end if;
    draft_snapshot := diderot_private.campaign_snapshot(p_id);
    if cardinality(diderot_private.campaign_publication_errors(draft_snapshot))>0 then
      raise exception 'Incomplete campaign' using errcode='22023';
    end if;
    insert into diderot_private.campaign_publications(campaign_id,state,version,draft_revision,snapshot,application_deadline)
      values(p_id,'published',1,draft.revision,draft_snapshot,draft.application_deadline) returning * into publication;
  else
    next_state := case
      when p_action='pause' and publication.state='published' then 'paused'
      when p_action='resume' and publication.state='paused' and diderot_private.campaign_is_open('published',publication.application_deadline) then 'published'
      when p_action='close' and publication.state in ('published','paused') then 'closed'
    end;
    if next_state is null then raise exception 'Invalid campaign transition' using errcode='22023'; end if;
    update diderot_private.campaign_publications set state=next_state,version=version+1
      where campaign_id=p_id returning * into publication;
  end if;

  insert into diderot_private.campaign_publication_events(campaign_id,version,actor_id,action,reason)
    values(p_id,publication.version,auth.uid(),p_action,btrim(p_reason));
  return jsonb_build_object('id',p_id,'state',publication.state,'version',publication.version);
end;
$$;

create function diderot_private.read_live_campaigns(p_id uuid,p_offset integer)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  result jsonb;
begin
  if p_id is not null then
    select p.snapshot||jsonb_build_object(
      'state',case when p.state='published' and not diderot_private.campaign_is_open(p.state,p.application_deadline) then 'closed' else p.state end,
      'accepting_applications',diderot_private.campaign_is_open(p.state,p.application_deadline)
    ) into result
    from diderot_private.campaign_publications p where p.campaign_id=p_id;
    return result;
  end if;

  select coalesce(jsonb_agg(rows.card order by rows.published_at desc,rows.campaign_id),'[]'::jsonb) into result
  from (
    select p.campaign_id,p.published_at,jsonb_build_object(
      'id',p.campaign_id,'title',p.snapshot->'title','brand',p.snapshot->'brand',
      'category',p.snapshot->'category','campaign_type',p.snapshot->'campaign_type',
      'application_deadline',p.application_deadline,
      'quantity',(select sum((slot->>'quantity')::integer) from jsonb_array_elements(p.snapshot->'slots') slot)
    ) as card
    from diderot_private.campaign_publications p
    where p.state='published' and diderot_private.campaign_is_open(p.state,p.application_deadline)
    order by p.published_at desc,p.campaign_id limit 21 offset greatest(coalesce(p_offset,0),0)
  ) rows;
  return result;
end;
$$;

create function public.read_campaign_admin(p_id uuid default null,p_offset integer default 0)
returns jsonb language sql stable security invoker set search_path = '' as $$
  select diderot_private.read_campaign_admin(p_id,p_offset)
$$;
create function public.set_campaign_publication(p_id uuid,p_version integer,p_draft_revision integer,p_action text,p_reason text)
returns jsonb language sql volatile security invoker set search_path = '' as $$
  select diderot_private.set_campaign_publication(p_id,p_version,p_draft_revision,p_action,p_reason)
$$;
create function public.read_live_campaigns(p_id uuid default null,p_offset integer default 0)
returns jsonb language sql stable security invoker set search_path = '' as $$
  select diderot_private.read_live_campaigns(p_id,p_offset)
$$;

revoke all on function diderot_private.can_manage_campaign_publication(),
  diderot_private.campaign_is_open(text,date),diderot_private.campaign_snapshot(uuid),
  diderot_private.campaign_publication_errors(jsonb) from public, anon, authenticated;
revoke all on function diderot_private.read_campaign_admin(uuid,integer),public.read_campaign_admin(uuid,integer),
  diderot_private.set_campaign_publication(uuid,integer,integer,text,text),public.set_campaign_publication(uuid,integer,integer,text,text),
  diderot_private.read_live_campaigns(uuid,integer),public.read_live_campaigns(uuid,integer)
  from public, anon, authenticated;
grant execute on function diderot_private.read_campaign_admin(uuid,integer),public.read_campaign_admin(uuid,integer),
  diderot_private.set_campaign_publication(uuid,integer,integer,text,text),public.set_campaign_publication(uuid,integer,integer,text,text)
  to authenticated;
grant execute on function diderot_private.read_live_campaigns(uuid,integer),public.read_live_campaigns(uuid,integer)
  to anon, authenticated;
