create table diderot_private.campaign_agreements (
  application_id uuid primary key references diderot_private.campaign_applications(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table diderot_private.campaign_agreement_versions (
  application_id uuid not null references diderot_private.campaign_agreements(application_id) on delete cascade,
  version integer not null check (version>0),
  brand_user_id uuid references auth.users(id) on delete set null,
  brand_name text not null,
  brand_signer_name text not null,
  creator_name text not null,
  campaign_title text not null,
  modality text not null check (modality in ('ugc','influencer','hybrid')),
  terms jsonb not null check (jsonb_typeof(terms)='object'),
  issued_by uuid references auth.users(id) on delete set null,
  issued_at timestamptz not null default now(),
  primary key (application_id,version)
);

create table diderot_private.campaign_agreement_acceptances (
  application_id uuid not null,
  version integer not null,
  party text not null check (party in ('creator','brand')),
  actor_id uuid references auth.users(id) on delete set null,
  actor_name text not null,
  accepted_at timestamptz not null default now(),
  primary key (application_id,version,party),
  foreign key (application_id,version)
    references diderot_private.campaign_agreement_versions(application_id,version) on delete cascade
);

create index campaign_agreement_versions_brand_idx on diderot_private.campaign_agreement_versions (brand_user_id,application_id);
create index campaign_agreement_versions_issuer_idx on diderot_private.campaign_agreement_versions (issued_by);
create index campaign_agreement_acceptances_actor_idx on diderot_private.campaign_agreement_acceptances (actor_id);

alter table diderot_private.campaign_agreements enable row level security;
alter table diderot_private.campaign_agreement_versions enable row level security;
alter table diderot_private.campaign_agreement_acceptances enable row level security;
revoke all on diderot_private.campaign_agreements,diderot_private.campaign_agreement_versions,
  diderot_private.campaign_agreement_acceptances from public,anon,authenticated;

create function diderot_private.issue_campaign_agreement(p_id uuid,p_expected_version integer,
  p_conditions text,p_deliverables text,p_schedule text,p_license text)
returns integer language plpgsql security definer set search_path='' as $$
declare
  source record;
  latest diderot_private.campaign_agreement_versions%rowtype;
  actor uuid := auth.uid();
  next_version integer;
  new_terms jsonb := jsonb_build_object('conditions',btrim(p_conditions),'deliverables',btrim(p_deliverables),
    'schedule',btrim(p_schedule),'license',btrim(p_license));
  same_version boolean;
begin
  if not diderot_private.can_manage_campaign_publication() then
    raise exception 'Campaign administration required' using errcode='42501';
  end if;
  if p_expected_version is null or p_expected_version<0 or exists (
    select 1 from jsonb_each_text(new_terms) term where term.value is null or char_length(term.value) not between 3 and 4000
  ) then raise exception 'Agreement sections required' using errcode='22023'; end if;

  select a.creator_user_id,a.creator_name,a.modality,p.snapshot->>'title' as title,
    o.name as brand_name,o.owner_user_id,owner_profile.display_name as owner_name
  into source
  from diderot_private.campaign_applications a
  join diderot_private.campaign_publications p on p.campaign_id=a.campaign_id
  join public.campaign_drafts d on d.id=a.campaign_id
  join public.organizations o on o.id=d.organization_id
  join auth.users owner_identity on owner_identity.id=o.owner_user_id and owner_identity.email_confirmed_at is not null
  join public.account_profiles owner_profile on owner_profile.user_id=o.owner_user_id and owner_profile.account_type='brand'
    and owner_profile.onboarding_completed
  join auth.users creator_identity on creator_identity.id=a.creator_user_id and creator_identity.email_confirmed_at is not null
  where a.id=p_id and a.state='accepted' and a.creator_user_id<>o.owner_user_id
  for share of o;
  if not found then raise exception 'Selected application with two identified parties required' using errcode='P0002'; end if;

  insert into diderot_private.campaign_agreements(application_id) values(p_id) on conflict do nothing;
  -- Issuance and acceptance serialize on the same agreement row.
  perform 1 from diderot_private.campaign_agreements where application_id=p_id for update;
  select * into latest from diderot_private.campaign_agreement_versions
    where application_id=p_id order by version desc limit 1;
  same_version := latest.terms=new_terms and latest.brand_user_id=source.owner_user_id
    and latest.brand_name=source.brand_name and latest.brand_signer_name=source.owner_name;
  if p_expected_version<>coalesce(latest.version,0) then
    if latest.version=p_expected_version+1 and latest.issued_by=actor and same_version then return latest.version; end if;
    raise exception 'Agreement version changed' using errcode='40001';
  end if;
  if same_version then return latest.version; end if;

  next_version := p_expected_version+1;
  insert into diderot_private.campaign_agreement_versions(
    application_id,version,brand_user_id,brand_name,brand_signer_name,creator_name,campaign_title,modality,terms,issued_by
  ) values(p_id,next_version,source.owner_user_id,source.brand_name,source.owner_name,source.creator_name,
    source.title,source.modality,new_terms,actor);
  return next_version;
end;
$$;

create function diderot_private.accept_campaign_agreement(p_id uuid,p_version integer)
returns boolean language plpgsql security definer set search_path='' as $$
declare
  actor uuid := auth.uid();
  creator_id uuid;
  owner_id uuid;
  chosen diderot_private.campaign_agreement_versions%rowtype;
  party_role text;
  party_name text;
begin
  if not exists (select 1 from auth.users where id=actor and email_confirmed_at is not null) then
    raise exception 'Verified party required' using errcode='42501';
  end if;
  -- Lock in the same order as issuance to keep the current brand representative stable.
  select a.creator_user_id,o.owner_user_id into creator_id,owner_id
  from diderot_private.campaign_applications a
  join public.campaign_drafts d on d.id=a.campaign_id join public.organizations o on o.id=d.organization_id
  where a.id=p_id and (a.creator_user_id=actor or o.owner_user_id=actor) for share of o;
  if not found then raise exception 'Agreement participation required' using errcode='42501'; end if;

  perform 1 from diderot_private.campaign_agreements where application_id=p_id for update;
  select * into chosen from diderot_private.campaign_agreement_versions where application_id=p_id and version=p_version;
  if not found then raise exception 'Agreement version unavailable' using errcode='P0002'; end if;
  if actor=creator_id then
    if chosen.brand_user_id is distinct from owner_id then
      raise exception 'Brand representative changed' using errcode='40001';
    end if;
    party_role := 'creator';
    party_name := chosen.creator_name;
  elsif actor=owner_id and actor=chosen.brand_user_id then
    party_role := 'brand';
    party_name := chosen.brand_signer_name;
  else raise exception 'Agreement participation required' using errcode='42501'; end if;
  if exists (select 1 from diderot_private.campaign_agreement_acceptances
    where application_id=p_id and version=p_version and party=party_role and actor_id=actor) then return true; end if;
  if exists (select 1 from diderot_private.campaign_agreement_versions where application_id=p_id and version>p_version) then
    raise exception 'Agreement version changed' using errcode='40001';
  end if;

  insert into diderot_private.campaign_agreement_acceptances(application_id,version,party,actor_id,actor_name)
  values(p_id,p_version,party_role,actor,party_name);
  return true;
end;
$$;

create function diderot_private.read_campaign_agreement(p_id uuid,p_version integer)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
  actor uuid := auth.uid();
  is_admin boolean := diderot_private.can_manage_campaign_publication();
  source record;
  chosen diderot_private.campaign_agreement_versions%rowtype;
  version_history jsonb;
  latest_version integer;
  can_read_all boolean;
  is_participant boolean;
  party_role text;
  acceptances jsonb;
begin
  if not exists (select 1 from auth.users where id=actor and email_confirmed_at is not null) then
    raise exception 'Verified account required' using errcode='42501';
  end if;
  select a.creator_user_id,a.creator_name,a.modality,p.snapshot->>'title' as title,
    o.name as brand_name,o.owner_user_id,owner_profile.display_name as owner_name
  into source
  from diderot_private.campaign_applications a
  join diderot_private.campaign_publications p on p.campaign_id=a.campaign_id
  join public.campaign_drafts d on d.id=a.campaign_id
  join public.organizations o on o.id=d.organization_id
  left join public.account_profiles owner_profile on owner_profile.user_id=o.owner_user_id
  where a.id=p_id and a.state='accepted';
  if not found then return null; end if;

  is_participant := actor in (source.creator_user_id,source.owner_user_id)
    or exists (select 1 from diderot_private.campaign_agreement_versions where application_id=p_id and brand_user_id=actor);
  if not is_admin and not is_participant then return null; end if;
  can_read_all := is_admin or actor in (source.creator_user_id,source.owner_user_id);
  select max(v.version),coalesce(jsonb_agg(jsonb_build_object('version',v.version,'issued_at',v.issued_at,
    'fully_accepted',(select count(*)=2 from diderot_private.campaign_agreement_acceptances r
      where r.application_id=v.application_id and r.version=v.version)) order by v.version desc),'[]'::jsonb)
  into latest_version,version_history
  from diderot_private.campaign_agreement_versions v where v.application_id=p_id and (can_read_all or v.brand_user_id=actor);
  if latest_version is null and not is_admin then return null; end if;

  select * into chosen from diderot_private.campaign_agreement_versions
    where application_id=p_id and version=coalesce(p_version,latest_version) and (can_read_all or brand_user_id=actor);
  if p_version is not null and not found then return null; end if;
  if chosen.brand_user_id=source.owner_user_id then
    if actor=source.creator_user_id then party_role := 'creator';
    elsif actor=chosen.brand_user_id then party_role := 'brand';
    end if;
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('party',r.party,'actor_name',r.actor_name,
    'accepted_at',r.accepted_at) order by r.party),'[]'::jsonb) into acceptances
  from diderot_private.campaign_agreement_acceptances r
  where r.application_id=p_id and r.version=chosen.version;

  return jsonb_build_object('title',coalesce(chosen.campaign_title,source.title),'modality',source.modality,
    'brand_name',coalesce(chosen.brand_name,source.brand_name),'creator_name',coalesce(chosen.creator_name,source.creator_name),
    'brand_signer_name',coalesce(chosen.brand_signer_name,source.owner_name),'brand_representative_changed',
       chosen.version is not null and chosen.brand_user_id is distinct from source.owner_user_id,
    'current_brand_signer_name',case when is_admin then source.owner_name end,'can_issue',is_admin,'party',party_role,'latest_version',latest_version,
    'history',version_history,'version',chosen.version,'issued_at',chosen.issued_at,'terms',chosen.terms,'acceptances',acceptances);
end;
$$;

create function diderot_private.list_my_campaign_agreements(p_offset integer)
returns jsonb language sql stable security definer set search_path='' as $$
  select coalesce(jsonb_agg(to_jsonb(rows) order by rows.issued_at desc,rows.application_id),'[]'::jsonb)
  from (
    select a.id as application_id,v.campaign_title as title,v.brand_name,v.modality,v.version,v.issued_at,
      (select count(*)=2 from diderot_private.campaign_agreement_acceptances r
       where r.application_id=a.id and r.version=v.version) as fully_accepted
    from diderot_private.campaign_agreements g
    join diderot_private.campaign_applications a on a.id=g.application_id
    join public.campaign_drafts d on d.id=a.campaign_id
    join public.organizations o on o.id=d.organization_id
    join lateral (
      select version,campaign_title,brand_name,modality,issued_at from diderot_private.campaign_agreement_versions v
      where v.application_id=g.application_id and auth.uid() in (a.creator_user_id,o.owner_user_id,v.brand_user_id)
      order by version desc limit 1
    ) v on true
    where exists (select 1 from auth.users where id=auth.uid() and email_confirmed_at is not null)
    order by v.issued_at desc,a.id limit 21 offset greatest(coalesce(p_offset,0),0)
  ) rows
$$;

create function public.issue_campaign_agreement(p_id uuid,p_expected_version integer,p_conditions text,p_deliverables text,
  p_schedule text,p_license text) returns integer language sql security invoker set search_path='' as $$
  select diderot_private.issue_campaign_agreement(p_id,p_expected_version,p_conditions,p_deliverables,p_schedule,p_license)
$$;
create function public.accept_campaign_agreement(p_id uuid,p_version integer)
returns boolean language sql security invoker set search_path='' as $$
  select diderot_private.accept_campaign_agreement(p_id,p_version)
$$;
create function public.read_campaign_agreement(p_id uuid,p_version integer default null)
returns jsonb language sql stable security invoker set search_path='' as $$
  select diderot_private.read_campaign_agreement(p_id,p_version)
$$;
create function public.list_my_campaign_agreements(p_offset integer default 0)
returns jsonb language sql stable security invoker set search_path='' as $$
  select diderot_private.list_my_campaign_agreements(p_offset)
$$;

revoke all on function diderot_private.issue_campaign_agreement(uuid,integer,text,text,text,text),
  public.issue_campaign_agreement(uuid,integer,text,text,text,text),
  diderot_private.accept_campaign_agreement(uuid,integer),public.accept_campaign_agreement(uuid,integer),
  diderot_private.read_campaign_agreement(uuid,integer),public.read_campaign_agreement(uuid,integer),
  diderot_private.list_my_campaign_agreements(integer),public.list_my_campaign_agreements(integer) from public,anon,authenticated;
grant execute on function diderot_private.issue_campaign_agreement(uuid,integer,text,text,text,text),
  public.issue_campaign_agreement(uuid,integer,text,text,text,text),
  diderot_private.accept_campaign_agreement(uuid,integer),public.accept_campaign_agreement(uuid,integer),
  diderot_private.read_campaign_agreement(uuid,integer),public.read_campaign_agreement(uuid,integer),
  diderot_private.list_my_campaign_agreements(integer),public.list_my_campaign_agreements(integer) to authenticated;
