insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('campaign-deliveries','campaign-deliveries',false,52428800,
  array['video/mp4','video/quicktime','image/jpeg','image/png','image/webp','application/pdf','application/zip']);

create table diderot_private.campaign_deliveries (
  id uuid primary key,
  application_id uuid not null,
  agreement_version integer not null,
  version integer check (version>0),
  creator_user_id uuid not null references auth.users(id) on delete cascade,
  file_path text not null unique,
  file_name text not null check (char_length(file_name) between 1 and 180),
  mime_type text not null,
  byte_size int not null check (byte_size between 1 and 52428800),
  note text not null check (char_length(note)<=2000),
  state text not null default 'uploading' check (state in ('uploading','submitted','revision_requested','approved')),
  reserved_at timestamptz not null default now(),
  submitted_at timestamptz,
  unique (application_id,version),
  foreign key (application_id,agreement_version)
    references diderot_private.campaign_agreement_versions(application_id,version) on delete cascade,
  check ((state='uploading' and version is null and submitted_at is null)
      or (state<>'uploading' and version is not null and submitted_at is not null))
);
create unique index campaign_delivery_reservation_idx on diderot_private.campaign_deliveries(application_id) where state='uploading';
create index campaign_deliveries_creator_idx on diderot_private.campaign_deliveries(creator_user_id);
create index campaign_deliveries_terms_idx on diderot_private.campaign_deliveries(application_id,agreement_version);

create table diderot_private.campaign_delivery_feedback (
  delivery_id uuid not null references diderot_private.campaign_deliveries(id) on delete cascade,
  request_id uuid not null,
  action text not null check (action in ('comment','request_revision','approve')),
  message text not null check (char_length(message) between 3 and 2000),
  actor_user_id uuid references auth.users(id) on delete set null,
  actor_name text not null,
  actor_role text not null check (actor_role in ('brand','operator')),
  created_at timestamptz not null default now(),
  primary key (delivery_id,request_id)
);
create index campaign_delivery_feedback_actor_idx on diderot_private.campaign_delivery_feedback(actor_user_id);
alter table diderot_private.campaign_deliveries enable row level security;
alter table diderot_private.campaign_delivery_feedback enable row level security;
revoke all on diderot_private.campaign_deliveries,diderot_private.campaign_delivery_feedback from public,anon,authenticated;

create function diderot_private.campaign_delivery_access(p_id uuid)
returns table (role text,title text,brand text,agreement_version integer)
language sql stable security definer set search_path='' as $$
  select case when a.creator_user_id=auth.uid() then 'creator'
    when o.owner_user_id=auth.uid() then 'brand'
    when diderot_private.can_manage_campaign_publication() then 'operator' end,
    version.campaign_title,version.brand_name,
    (select max(v.version) from diderot_private.campaign_agreement_versions v where v.application_id=g.application_id
      and v.brand_user_id=o.owner_user_id
      and (select count(*) from diderot_private.campaign_agreement_acceptances r
        where r.application_id=v.application_id and r.version=v.version)=2)
  from diderot_private.campaign_agreements g
  join diderot_private.campaign_applications a on a.id=g.application_id and a.state='accepted'
  join public.campaign_drafts d on d.id=a.campaign_id
  join public.organizations o on o.id=d.organization_id
  join lateral (
    select v.campaign_title,v.brand_name from diderot_private.campaign_agreement_versions v
    where v.application_id=g.application_id and (select count(*) from diderot_private.campaign_agreement_acceptances r
      where r.application_id=v.application_id and r.version=v.version)=2
    order by v.version desc limit 1
  ) version on true
  where g.application_id=p_id
    and exists(select 1 from auth.users u where u.id=auth.uid() and u.email_confirmed_at is not null)
    and (auth.uid() in (a.creator_user_id,o.owner_user_id) or diderot_private.can_manage_campaign_publication())
$$;

create function diderot_private.campaign_delivery_object_ready(item diderot_private.campaign_deliveries)
returns boolean language sql stable security definer set search_path='' as $$
  select exists(select 1 from storage.objects o where o.bucket_id='campaign-deliveries' and o.name=item.file_path
    and o.metadata->>'size'=item.byte_size::text and o.metadata->>'mimetype'=item.mime_type)
$$;

create function diderot_private.can_upload_campaign_delivery(p_path text)
returns boolean language plpgsql security definer set search_path='' as $$
declare
  item diderot_private.campaign_deliveries%rowtype;
begin
  select * into item from diderot_private.campaign_deliveries
  where file_path=p_path and state='uploading' and creator_user_id=auth.uid() for share;
  if not found then return false; end if;
  return exists(select 1 from diderot_private.campaign_delivery_access(item.application_id) a
    where a.role='creator' and a.agreement_version is not null);
end;
$$;

create function diderot_private.can_read_campaign_delivery(p_path text)
returns boolean language sql stable security definer set search_path='' as $$
  select exists(select 1 from diderot_private.campaign_deliveries v
    join lateral diderot_private.campaign_delivery_access(v.application_id) permission on true
    where v.file_path=p_path and v.version is not null)
$$;

create function diderot_private.can_remove_invalid_campaign_delivery(p_path text)
returns boolean language sql stable security definer set search_path='' as $$
  select exists(select 1 from diderot_private.campaign_deliveries d
    where d.file_path=p_path and d.state='uploading' and d.creator_user_id=auth.uid()
      and exists(select 1 from auth.users u where u.id=auth.uid() and u.email_confirmed_at is not null)
      and not diderot_private.campaign_delivery_object_ready(d))
$$;

create policy campaign_delivery_upload on storage.objects for insert to authenticated
  with check (bucket_id='campaign-deliveries' and diderot_private.can_upload_campaign_delivery(name));
create policy campaign_delivery_download on storage.objects for select to authenticated
  using (bucket_id='campaign-deliveries' and (diderot_private.can_read_campaign_delivery(name) or diderot_private.can_remove_invalid_campaign_delivery(name)));
create policy campaign_delivery_remove_invalid on storage.objects for delete to authenticated
  using (bucket_id='campaign-deliveries' and diderot_private.can_remove_invalid_campaign_delivery(name));

create function diderot_private.reserve_campaign_delivery(p_id uuid,p_expected_latest integer,p_name text,p_mime text,p_size integer,p_note text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  actor record;
  latest diderot_private.campaign_deliveries%rowtype;
  item diderot_private.campaign_deliveries%rowtype;
  new_id uuid := gen_random_uuid();
  extension text;
  filename text := btrim(p_name);
  note_text text := coalesce(btrim(p_note),'');
begin
  extension := case p_mime when 'video/mp4' then 'mp4' when 'video/quicktime' then 'mov'
    when 'image/jpeg' then 'jpg' when 'image/png' then 'png' when 'image/webp' then 'webp'
    when 'application/pdf' then 'pdf' when 'application/zip' then 'zip' end;
  if extension is null or p_size is null or p_size not between 1 and 52428800 or filename is null
    or char_length(filename) not between 1 and 180 or filename ~ '[[:cntrl:]/]' or position(chr(92) in filename)>0
    or (right(lower(filename),length(extension)+1)<>'.'||extension and not(p_mime='image/jpeg' and right(lower(filename),5)='.jpeg'))
    or char_length(note_text)>2000 or p_expected_latest is null or p_expected_latest<0 then
    raise exception 'Invalid file or delivery fields' using errcode='22023';
  end if;
  select * into actor from diderot_private.campaign_delivery_access(p_id);
  if not found or actor.role<>'creator' then raise exception 'Creator participation required' using errcode='42501'; end if;
  perform 1 from diderot_private.campaign_agreements where application_id=p_id for update;
  select * into actor from diderot_private.campaign_delivery_access(p_id);
  if actor.agreement_version is null then raise exception 'Current agreement not accepted' using errcode='P0002'; end if;

  select * into latest from diderot_private.campaign_deliveries where application_id=p_id and version is not null order by version desc limit 1;
  if p_expected_latest<>coalesce(latest.version,0) or (latest.version is not null and latest.state<>'revision_requested') then
    raise exception 'Delivery state changed' using errcode='40001';
  end if;

  select * into item from diderot_private.campaign_deliveries where application_id=p_id and state='uploading';
  if found then
    if item.file_name<>filename or item.mime_type<>p_mime or item.byte_size<>p_size or item.note<>note_text then
      raise exception 'Another file is already reserved' using errcode='23505';
    end if;
  else
    insert into diderot_private.campaign_deliveries(id,application_id,agreement_version,creator_user_id,file_path,file_name,mime_type,byte_size,note)
    values(new_id,p_id,actor.agreement_version,auth.uid(),p_id||'/'||new_id||'/arquivo.'||extension,filename,p_mime,p_size,note_text)
    returning * into item;
  end if;
  return jsonb_build_object('id',item.id,'path',item.file_path,'uploaded',diderot_private.campaign_delivery_object_ready(item));
end;
$$;

create function diderot_private.finish_campaign_delivery(p_delivery_id uuid)
returns integer language plpgsql security definer set search_path='' as $$
declare
  item diderot_private.campaign_deliveries%rowtype;
  actor record;
  latest diderot_private.campaign_deliveries%rowtype;
  next_version integer;
begin
  select * into item from diderot_private.campaign_deliveries where id=p_delivery_id and creator_user_id=auth.uid();
  if not found then raise exception 'Upload participation required' using errcode='42501'; end if;
  perform 1 from diderot_private.campaign_agreements where application_id=item.application_id for update;
  select * into item from diderot_private.campaign_deliveries where id=p_delivery_id for update;
  if not found then raise exception 'Delivery unavailable' using errcode='P0002'; end if;

  select * into actor from diderot_private.campaign_delivery_access(item.application_id);
  if not found or actor.role<>'creator' then raise exception 'Creator participation required' using errcode='42501'; end if;
  if item.version is not null then return item.version; end if;
  if actor.agreement_version is null then raise exception 'Current agreement not accepted' using errcode='P0002'; end if;
  if not diderot_private.campaign_delivery_object_ready(item) then
    raise exception 'File upload incomplete' using errcode='P0003';
  end if;

  select * into latest from diderot_private.campaign_deliveries where application_id=item.application_id and version is not null order by version desc limit 1;
  if latest.version is not null and latest.state<>'revision_requested' then
    raise exception 'Delivery state changed' using errcode='40001';
  end if;
  next_version := coalesce(latest.version,0)+1;
  update diderot_private.campaign_deliveries set state='submitted',version=next_version,submitted_at=now() where id=p_delivery_id;
  return next_version;
end;
$$;

create function diderot_private.cancel_campaign_delivery(p_delivery_id uuid)
returns boolean language plpgsql security definer set search_path='' as $$
declare
  item diderot_private.campaign_deliveries%rowtype;
  was_uploaded boolean;
begin
  select * into item from diderot_private.campaign_deliveries where id=p_delivery_id and creator_user_id=auth.uid();
  if not found then return true; end if;
  if not exists(select 1 from auth.users u where u.id=auth.uid() and u.email_confirmed_at is not null) then
    raise exception 'Verified account required' using errcode='42501';
  end if;
  perform 1 from diderot_private.campaign_agreements where application_id=item.application_id for update;
  select * into item from diderot_private.campaign_deliveries where id=p_delivery_id for update;
  if not found then return true; end if;
  if item.state<>'uploading' then raise exception 'Delivery already sent' using errcode='40001'; end if;
  select exists(select 1 from storage.objects o where o.bucket_id='campaign-deliveries' and o.name=item.file_path) into was_uploaded;
  if was_uploaded then raise exception 'File already uploaded' using errcode='23505'; end if;
  delete from diderot_private.campaign_deliveries where id=p_delivery_id;
  return true;
end;
$$;

create function diderot_private.review_campaign_delivery(p_delivery_id uuid,p_request_id uuid,p_action text,p_message text)
returns text language plpgsql security definer set search_path='' as $$
declare
  item diderot_private.campaign_deliveries%rowtype;
  actor record;
  recorded diderot_private.campaign_delivery_feedback%rowtype;
  message_text text := btrim(p_message);
  reviewer_name text;
  result text;
begin
  if p_request_id is null or p_action is null or p_action not in ('comment','request_revision','approve')
    or message_text is null or char_length(message_text) not between 3 and 2000 then
    raise exception 'Invalid feedback' using errcode='22023';
  end if;
  select * into item from diderot_private.campaign_deliveries where id=p_delivery_id and version is not null;
  if not found then raise exception 'Delivery unavailable' using errcode='P0002'; end if;
  select * into actor from diderot_private.campaign_delivery_access(item.application_id);
  if not found or actor.role not in ('brand','operator') then
    raise exception 'Review permission required' using errcode='42501';
  end if;
  perform 1 from diderot_private.campaign_agreements where application_id=item.application_id for update;
  select * into item from diderot_private.campaign_deliveries where id=p_delivery_id;
  if not found then raise exception 'Delivery unavailable' using errcode='P0002'; end if;
  select * into actor from diderot_private.campaign_delivery_access(item.application_id);
  if not found or actor.role not in ('brand','operator') then
    raise exception 'Review permission required' using errcode='42501';
  end if;

  select * into recorded from diderot_private.campaign_delivery_feedback where delivery_id=p_delivery_id and request_id=p_request_id;
  if found then
    if recorded.action=p_action and recorded.message=message_text and recorded.actor_user_id=auth.uid() then return item.state; end if;
    raise exception 'Review retry does not match' using errcode='40001';
  end if;
  result := item.state;
  if p_action<>'comment' then
    if item.state<>'submitted' or exists(select 1 from diderot_private.campaign_deliveries v
      where v.application_id=item.application_id and v.version>item.version) then
      raise exception 'Delivery decision changed' using errcode='40001';
    end if;
    result := case when p_action='approve' then 'approved' else 'revision_requested' end;
    update diderot_private.campaign_deliveries set state=result where id=p_delivery_id;
  end if;

  select display_name into reviewer_name from public.account_profiles where user_id=auth.uid();
  insert into diderot_private.campaign_delivery_feedback(delivery_id,request_id,action,message,actor_user_id,actor_name,actor_role)
  values(p_delivery_id,p_request_id,p_action,message_text,auth.uid(),
    coalesce(reviewer_name,case actor.role when 'brand' then 'Responsável da marca' else 'Administração Diderot' end),actor.role);
  return result;
end;
$$;

create function diderot_private.read_campaign_deliveries(p_id uuid,p_offset integer)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
  actor record;
  latest diderot_private.campaign_deliveries%rowtype;
  pending jsonb;
  versions jsonb;
begin
  select * into actor from diderot_private.campaign_delivery_access(p_id);
  if not found then return null; end if;

  select * into latest from diderot_private.campaign_deliveries where application_id=p_id and version is not null order by version desc limit 1;
  if actor.role='creator' then
    select jsonb_build_object('id',d.id,'file_name',d.file_name,'mime_type',d.mime_type,'byte_size',d.byte_size,'note',d.note,
      'agreement_version',d.agreement_version,'file_path',d.file_path,'uploaded',diderot_private.campaign_delivery_object_ready(d),
      'stored',exists(select 1 from storage.objects o where o.bucket_id='campaign-deliveries' and o.name=d.file_path))
    into pending from diderot_private.campaign_deliveries d where d.application_id=p_id and d.state='uploading';
  end if;

  select coalesce(jsonb_agg(to_jsonb(rows) order by rows.version desc),'[]'::jsonb) into versions from (
    select d.id,d.version,d.agreement_version,d.file_path,d.file_name,d.mime_type,d.byte_size,d.note,d.state,d.submitted_at,
      (select coalesce(jsonb_agg(jsonb_build_object('id',r.request_id,'action',r.action,'message',r.message,'actor_name',r.actor_name,
        'actor_role',r.actor_role,'created_at',r.created_at) order by r.created_at,r.request_id),'[]'::jsonb)
       from diderot_private.campaign_delivery_feedback r where r.delivery_id=d.id) as feedback
    from diderot_private.campaign_deliveries d where d.application_id=p_id and d.version is not null
    order by d.version desc limit 11 offset greatest(coalesce(p_offset,0),0)
  ) rows;

  return jsonb_build_object('title',actor.title,'brand',actor.brand,'role',actor.role,
    'agreement_version',actor.agreement_version,'latest_version',coalesce(latest.version,0),
    'latest_state',latest.state,'pending',pending,'versions',versions);
end;
$$;

create function public.reserve_campaign_delivery(p_id uuid,p_expected_latest integer,p_name text,p_mime text,p_size integer,p_note text)
returns jsonb language sql security invoker set search_path='' as $$
  select diderot_private.reserve_campaign_delivery(p_id,p_expected_latest,p_name,p_mime,p_size,p_note)
$$;
create function public.finish_campaign_delivery(p_delivery_id uuid)
returns integer language sql security invoker set search_path='' as $$
  select diderot_private.finish_campaign_delivery(p_delivery_id)
$$;
create function public.cancel_campaign_delivery(p_delivery_id uuid)
returns boolean language sql security invoker set search_path='' as $$
  select diderot_private.cancel_campaign_delivery(p_delivery_id)
$$;
create function public.review_campaign_delivery(p_delivery_id uuid,p_request_id uuid,p_action text,p_message text)
returns text language sql security invoker set search_path='' as $$
  select diderot_private.review_campaign_delivery(p_delivery_id,p_request_id,p_action,p_message)
$$;
create function public.read_campaign_deliveries(p_id uuid,p_offset integer default 0)
returns jsonb language sql stable security invoker set search_path='' as $$
  select diderot_private.read_campaign_deliveries(p_id,p_offset)
$$;

revoke all on function diderot_private.campaign_delivery_access(uuid),
  diderot_private.campaign_delivery_object_ready(diderot_private.campaign_deliveries) from public,anon,authenticated;
revoke all on function diderot_private.can_upload_campaign_delivery(text),diderot_private.can_read_campaign_delivery(text),diderot_private.can_remove_invalid_campaign_delivery(text),
  diderot_private.reserve_campaign_delivery(uuid,integer,text,text,integer,text),public.reserve_campaign_delivery(uuid,integer,text,text,integer,text),
  diderot_private.finish_campaign_delivery(uuid),public.finish_campaign_delivery(uuid),
  diderot_private.cancel_campaign_delivery(uuid),public.cancel_campaign_delivery(uuid),
  diderot_private.review_campaign_delivery(uuid,uuid,text,text),public.review_campaign_delivery(uuid,uuid,text,text),
  diderot_private.read_campaign_deliveries(uuid,integer),public.read_campaign_deliveries(uuid,integer) from public,anon,authenticated;
grant execute on function diderot_private.can_upload_campaign_delivery(text),diderot_private.can_read_campaign_delivery(text),diderot_private.can_remove_invalid_campaign_delivery(text),
  diderot_private.reserve_campaign_delivery(uuid,integer,text,text,integer,text),public.reserve_campaign_delivery(uuid,integer,text,text,integer,text),
  diderot_private.finish_campaign_delivery(uuid),public.finish_campaign_delivery(uuid),
  diderot_private.cancel_campaign_delivery(uuid),public.cancel_campaign_delivery(uuid),
  diderot_private.review_campaign_delivery(uuid,uuid,text,text),public.review_campaign_delivery(uuid,uuid,text,text),
  diderot_private.read_campaign_deliveries(uuid,integer),public.read_campaign_deliveries(uuid,integer) to authenticated;
