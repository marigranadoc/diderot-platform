create table diderot_private.campaign_applications (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references diderot_private.campaign_publications(campaign_id) on delete cascade,
  creator_user_id uuid not null references auth.users(id) on delete cascade,
  modality text not null check (modality in ('ugc','influencer','hybrid')),
  creator_name text not null,
  introduction text not null check (char_length(introduction) between 20 and 2000),
  portfolio_url text not null,
  state text not null default 'pending' check (state in ('pending','accepted','rejected')),
  created_at timestamptz not null default now(),
  decided_at timestamptz,
  decided_by uuid references auth.users(id) on delete set null,
  decision_reason text,
  unique (campaign_id,modality,creator_user_id),
  check ((state='pending' and decided_at is null and decided_by is null and decision_reason is null)
    or (state in ('accepted','rejected') and decided_at is not null and decision_reason is not null
      and char_length(decision_reason) between 3 and 500))
);

create index campaign_applications_creator_idx on diderot_private.campaign_applications (creator_user_id,created_at desc,id);
create index campaign_applications_queue_idx on diderot_private.campaign_applications (campaign_id,created_at desc,id);
create index campaign_applications_accepted_idx on diderot_private.campaign_applications (campaign_id,modality) where state='accepted';
create index campaign_applications_decided_by_idx on diderot_private.campaign_applications (decided_by);

alter table diderot_private.campaign_applications enable row level security;
revoke all on diderot_private.campaign_applications from public, anon, authenticated;

create function diderot_private.submit_campaign_application(p_id uuid,p_modality text,p_intro text,p_portfolio text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := auth.uid();
  applicant_name text;
  publication diderot_private.campaign_publications%rowtype;
  previous diderot_private.campaign_applications%rowtype;
  slot_quantity integer;
  inserted_id uuid;
  intro text := btrim(p_intro);
  portfolio text := btrim(p_portfolio);
begin
  select a.display_name into applicant_name from public.account_profiles a join auth.users u on u.id=a.user_id
  where a.user_id=actor and a.account_type='creator' and a.onboarding_completed and u.email_confirmed_at is not null;
  if not found then raise exception 'Confirmed creator profile required' using errcode='42501'; end if;
  if intro is null or char_length(intro) not between 20 and 2000
    or not diderot_private.valid_campaign_reference(portfolio)
    or portfolio ~ '[[:cntrl:]]' or position(chr(92) in portfolio)>0 then
    raise exception 'Invalid application fields' using errcode='22023';
  end if;

  -- Publication transitions and selection lock the same row before changing availability.
  select * into publication from diderot_private.campaign_publications where campaign_id=p_id for update;
  if not found then raise exception 'Campaign unavailable' using errcode='P0002'; end if;

  select * into previous from diderot_private.campaign_applications
  where campaign_id=p_id and modality=p_modality and creator_user_id=actor;
  if found then
    if previous.introduction=intro and previous.portfolio_url=portfolio then return previous.id; end if;
    raise exception 'Application already exists' using errcode='23505';
  end if;

  if not diderot_private.campaign_is_open(publication.state,publication.application_deadline) then
    raise exception 'Campaign is not accepting applications' using errcode='P0002';
  end if;
  select (slot->>'quantity')::integer into slot_quantity
  from jsonb_array_elements(publication.snapshot->'slots') slot where slot->>'modality'=p_modality;
  if slot_quantity is null then raise exception 'Unknown opening' using errcode='22023'; end if;
  if (select count(*) from diderot_private.campaign_applications
    where campaign_id=p_id and modality=p_modality and state='accepted')>=slot_quantity then
    raise exception 'Opening is full' using errcode='P0003';
  end if;

  insert into diderot_private.campaign_applications(campaign_id,creator_user_id,modality,creator_name,introduction,portfolio_url)
  values(p_id,actor,p_modality,applicant_name,intro,portfolio) returning id into inserted_id;
  return inserted_id;
end;
$$;

create function diderot_private.read_my_campaign_applications(p_id uuid,p_offset integer)
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(to_jsonb(rows) order by rows.created_at desc,rows.id),'[]'::jsonb)
  from (
    select a.id,a.campaign_id,p.snapshot->>'title' as title,p.snapshot->>'brand' as brand,
      a.modality,a.state,a.created_at,a.decided_at,a.decision_reason
    from diderot_private.campaign_applications a join diderot_private.campaign_publications p using(campaign_id)
    where a.creator_user_id=auth.uid() and (p_id is null or a.campaign_id=p_id)
    order by a.created_at desc,a.id limit 21 offset greatest(coalesce(p_offset,0),0)
  ) rows
$$;

create function diderot_private.read_campaign_selection(p_id uuid,p_state text,p_offset integer)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  result jsonb;
begin
  if not diderot_private.can_manage_campaign_publication() then
    raise exception 'Campaign administration required' using errcode='42501';
  end if;
  if p_state is null or p_state not in ('all','pending','accepted','rejected') then
    raise exception 'Unknown application state' using errcode='22023';
  end if;

  select jsonb_build_object(
    'title',p.snapshot->>'title','brand',p.snapshot->>'brand',
    'slots',coalesce((
      select jsonb_agg(jsonb_build_object(
        'modality',s.slot->>'modality','quantity',s.slot->'quantity','accepted',
        (select count(*) from diderot_private.campaign_applications a
         where a.campaign_id=p_id and a.modality=s.slot->>'modality' and a.state='accepted')
      ) order by s.slot->>'modality')
      from jsonb_array_elements(p.snapshot->'slots') s(slot)
    ),'[]'::jsonb),
    'applications',(
      select coalesce(jsonb_agg(to_jsonb(rows) order by rows.created_at desc,rows.id),'[]'::jsonb)
      from (
        select a.id,a.creator_name,a.modality,a.introduction,a.portfolio_url,a.state,a.created_at,a.decided_at,a.decision_reason
        from diderot_private.campaign_applications a
        where a.campaign_id=p_id and (p_state='all' or a.state=p_state)
        order by a.created_at desc,a.id limit 21 offset greatest(coalesce(p_offset,0),0)
      ) rows
    )
  ) into result
  from diderot_private.campaign_publications p where p.campaign_id=p_id;
  return result;
end;
$$;

create function diderot_private.decide_campaign_application(p_application_id uuid,p_state text,p_reason text)
returns text language plpgsql security definer set search_path = '' as $$
declare
  target diderot_private.campaign_applications%rowtype;
  publication diderot_private.campaign_publications%rowtype;
  slot_quantity integer;
  reason text := btrim(p_reason);
begin
  if not diderot_private.can_manage_campaign_publication() then
    raise exception 'Campaign administration required' using errcode='42501';
  end if;
  if p_state is null or p_state not in ('accepted','rejected') or reason is null or char_length(reason) not between 3 and 500 then
    raise exception 'Invalid decision' using errcode='22023';
  end if;

  select * into target from diderot_private.campaign_applications where id=p_application_id;
  if not found then raise exception 'Application not found' using errcode='P0002'; end if;
  select * into publication from diderot_private.campaign_publications where campaign_id=target.campaign_id for update;
  if not found then raise exception 'Campaign unavailable' using errcode='P0002'; end if;
  select * into target from diderot_private.campaign_applications where id=p_application_id for update;
  if not found then raise exception 'Application not found' using errcode='P0002'; end if;

  if target.state<>'pending' then
    if target.state=p_state and target.decision_reason=reason and target.decided_by=auth.uid() then return target.state; end if;
    raise exception 'Application already decided' using errcode='40001';
  end if;

  if p_state='accepted' then
    select (slot->>'quantity')::integer into slot_quantity
    from jsonb_array_elements(publication.snapshot->'slots') slot where slot->>'modality'=target.modality;
    if slot_quantity is null or (select count(*) from diderot_private.campaign_applications
      where campaign_id=target.campaign_id and modality=target.modality and state='accepted')>=slot_quantity then
      raise exception 'Opening is full' using errcode='P0003';
    end if;
  end if;

  update diderot_private.campaign_applications
  set state=p_state,decided_at=now(),decided_by=auth.uid(),decision_reason=reason
  where id=p_application_id;
  return p_state;
end;
$$;

create function public.submit_campaign_application(p_id uuid,p_modality text,p_intro text,p_portfolio text)
returns uuid language sql volatile security invoker set search_path = '' as $$
  select diderot_private.submit_campaign_application(p_id,p_modality,p_intro,p_portfolio)
$$;
create function public.read_my_campaign_applications(p_id uuid default null,p_offset integer default 0)
returns jsonb language sql stable security invoker set search_path = '' as $$
  select diderot_private.read_my_campaign_applications(p_id,p_offset)
$$;
create function public.read_campaign_selection(p_id uuid,p_state text default 'all',p_offset integer default 0)
returns jsonb language sql stable security invoker set search_path = '' as $$
  select diderot_private.read_campaign_selection(p_id,p_state,p_offset)
$$;
create function public.decide_campaign_application(p_application_id uuid,p_state text,p_reason text)
returns text language sql volatile security invoker set search_path = '' as $$
  select diderot_private.decide_campaign_application(p_application_id,p_state,p_reason)
$$;

revoke all on function diderot_private.submit_campaign_application(uuid,text,text,text),public.submit_campaign_application(uuid,text,text,text),
  diderot_private.read_my_campaign_applications(uuid,integer),public.read_my_campaign_applications(uuid,integer),
  diderot_private.read_campaign_selection(uuid,text,integer),public.read_campaign_selection(uuid,text,integer),
  diderot_private.decide_campaign_application(uuid,text,text),public.decide_campaign_application(uuid,text,text)
  from public, anon, authenticated;
grant execute on function diderot_private.submit_campaign_application(uuid,text,text,text),public.submit_campaign_application(uuid,text,text,text),
  diderot_private.read_my_campaign_applications(uuid,integer),public.read_my_campaign_applications(uuid,integer),
  diderot_private.read_campaign_selection(uuid,text,integer),public.read_campaign_selection(uuid,text,integer),
  diderot_private.decide_campaign_application(uuid,text,text),public.decide_campaign_application(uuid,text,text)
  to authenticated;
