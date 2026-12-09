create table diderot_private.campaign_payment_events (
  delivery_id uuid not null references diderot_private.campaign_deliveries(id) on delete cascade,
  version integer not null check(version>0),
  request_id uuid not null,
  amount_minor integer not null check(amount_minor>0),
  currency text not null check(currency in ('BRL','USD')),
  state text not null check(state in ('pending','processing','failed','paid','cancelled')),
  reason text not null check(char_length(reason) between 3 and 1000),
  evidence_source text check(char_length(evidence_source) between 3 and 120),
  evidence_reference text check(char_length(evidence_reference) between 4 and 200),
  confirmed_on date,
  actor_user_id uuid references auth.users(id) on delete set null,
  actor_name text not null,
  created_at timestamptz not null default now(),
  primary key(delivery_id,version),
  unique(delivery_id,request_id),
  check((state='paid' and evidence_source is not null and evidence_reference is not null and confirmed_on is not null)
     or (state<>'paid' and evidence_source is null and evidence_reference is null and confirmed_on is null))
);
create index campaign_payment_events_actor_idx on diderot_private.campaign_payment_events(actor_user_id);
alter table diderot_private.campaign_payment_events enable row level security;
revoke all on diderot_private.campaign_payment_events from public,anon,authenticated;

create function diderot_private.campaign_payment_access(p_id uuid)
returns table (delivery_id uuid,delivery_version integer,agreement_version integer,role text,title text,brand text)
language sql stable security definer set search_path='' as $$
  select d.id,d.version,d.agreement_version,permission.role,permission.title,permission.brand
  from diderot_private.campaign_delivery_access(p_id) permission
  join diderot_private.campaign_deliveries d on d.application_id=p_id and d.state='approved'
  order by d.version desc limit 1
$$;

create function diderot_private.record_manual_campaign_payment(p_id uuid,p_expected_version integer,p_request_id uuid,
  p_amount_minor integer,p_currency text,p_state text,p_reason text,p_evidence_source text,p_evidence_reference text,p_confirmed_on date)
returns integer language plpgsql security definer set search_path='' as $$
declare
  access record;
  latest diderot_private.campaign_payment_events%rowtype;
  recorded diderot_private.campaign_payment_events%rowtype;
  reviewer text;
  saved_version integer;
  reason_text text := btrim(p_reason);
  source_text text := nullif(btrim(p_evidence_source),'');
  reference_text text := nullif(btrim(p_evidence_reference),'');
begin
  select * into access from diderot_private.campaign_payment_access(p_id);
  if not found or access.role<>'operator' then
    raise exception 'Payment operator and approved delivery required' using errcode='42501';
  end if;

  if p_request_id is null or p_expected_version is null or p_expected_version<0
    or p_amount_minor is null or p_amount_minor<=0 or p_currency is null or p_currency not in ('BRL','USD')
    or p_state is null or p_state not in ('pending','processing','failed','paid','cancelled')
    or reason_text is null or char_length(reason_text) not between 3 and 1000 then
    raise exception 'Invalid payment record' using errcode='22023';
  end if;
  if p_state='paid' then
    if source_text is null or reference_text is null or p_confirmed_on is null
      or char_length(source_text) not between 3 and 120 or char_length(reference_text) not between 4 and 200
      or p_confirmed_on>(now() at time zone 'America/Sao_Paulo')::date or not isfinite(p_confirmed_on) then
      raise exception 'Verified external payment evidence required' using errcode='P0003';
    end if;
  elsif source_text is not null or reference_text is not null or p_confirmed_on is not null then
    raise exception 'Evidence must belong to a paid record' using errcode='22023';
  end if;

  -- An approved delivery has one payment history. Serialize writers on the delivery row.
  perform 1 from diderot_private.campaign_deliveries where id=access.delivery_id and state='approved' for update;
  if not found then raise exception 'Delivery changed' using errcode='40001'; end if;
  select * into access from diderot_private.campaign_payment_access(p_id);
  if not found or access.role<>'operator' then raise exception 'Payment operator required' using errcode='42501'; end if;
  select * into recorded from diderot_private.campaign_payment_events
    where delivery_id=access.delivery_id and request_id=p_request_id;
  if found then
    if recorded.actor_user_id=auth.uid() and recorded.version-1=p_expected_version
      and row(recorded.amount_minor,recorded.currency,recorded.state,recorded.reason,recorded.evidence_source,
        recorded.evidence_reference,recorded.confirmed_on) is not distinct from
        row(p_amount_minor,p_currency,p_state,reason_text,source_text,reference_text,p_confirmed_on)
      then return recorded.version; end if;
    raise exception 'Payment retry does not match' using errcode='40001';
  end if;

  select * into latest from diderot_private.campaign_payment_events where delivery_id=access.delivery_id order by version desc limit 1;
  if coalesce(latest.version,0)<>p_expected_version then
    raise exception 'Stale payment revision' using errcode='40001';
  end if;
  if latest.state in ('paid','cancelled') or
      (latest.version is null and p_state not in ('pending','paid')) then
    raise exception 'Invalid payment state transition' using errcode='P0002';
  end if;
  if row(latest.amount_minor,latest.currency,latest.state) is not distinct from row(p_amount_minor,p_currency,p_state) then
    raise exception 'No payment change' using errcode='22023';
  end if;

  select display_name into reviewer from public.account_profiles where user_id=auth.uid();
  saved_version := p_expected_version+1;
  insert into diderot_private.campaign_payment_events(delivery_id,version,request_id,amount_minor,currency,state,reason,
    evidence_source,evidence_reference,confirmed_on,actor_user_id,actor_name)
  values(access.delivery_id,saved_version,p_request_id,p_amount_minor,p_currency,p_state,reason_text,
    source_text,reference_text,p_confirmed_on,auth.uid(),coalesce(reviewer,'Operação Diderot'));
  return saved_version;
end;
$$;

create function diderot_private.read_manual_campaign_payment(p_id uuid,p_offset integer)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
  access record;
  latest diderot_private.campaign_payment_events%rowtype;
  history jsonb;
begin
  select * into access from diderot_private.campaign_payment_access(p_id);
  if not found then return null; end if;
  select * into latest from diderot_private.campaign_payment_events where delivery_id=access.delivery_id order by version desc limit 1;

  select coalesce(jsonb_agg(jsonb_build_object('version',e.version,'amount_minor',e.amount_minor,'currency',e.currency,
    'state',e.state,'created_at',e.created_at,'confirmed_on',e.confirmed_on) ||
    case when access.role='operator' then jsonb_build_object('reason',e.reason,'evidence_source',e.evidence_source,
      'evidence_reference',e.evidence_reference,'actor_name',e.actor_name) else '{}'::jsonb end order by e.version desc),'[]'::jsonb)
  into history from (
    select * from diderot_private.campaign_payment_events where delivery_id=access.delivery_id
    order by version desc limit 11 offset greatest(coalesce(p_offset,0),0)
  ) e;

  return jsonb_build_object('title',access.title,'brand',access.brand,'delivery_version',access.delivery_version,
    'agreement_version',access.agreement_version,'role',access.role,'version',coalesce(latest.version,0),
    'amount_minor',latest.amount_minor,'currency',latest.currency,'state',latest.state,'confirmed_on',latest.confirmed_on,'history',history);
end;
$$;

create function public.record_manual_campaign_payment(p_id uuid,p_expected_version integer,p_request_id uuid,
  p_amount_minor integer,p_currency text,p_state text,p_reason text,p_evidence_source text default null,p_evidence_reference text default null,p_confirmed_on date default null)
returns integer language sql security invoker set search_path='' as $$
  select diderot_private.record_manual_campaign_payment(p_id,p_expected_version,p_request_id,p_amount_minor,p_currency,
    p_state,p_reason,p_evidence_source,p_evidence_reference,p_confirmed_on)
$$;
create function public.read_manual_campaign_payment(p_id uuid,p_offset integer default 0)
returns jsonb language sql stable security invoker set search_path='' as $$
  select diderot_private.read_manual_campaign_payment(p_id,p_offset)
$$;

revoke all on function diderot_private.campaign_payment_access(uuid) from public,anon,authenticated;
revoke all on function diderot_private.record_manual_campaign_payment(uuid,integer,uuid,integer,text,text,text,text,text,date),
  public.record_manual_campaign_payment(uuid,integer,uuid,integer,text,text,text,text,text,date),
  diderot_private.read_manual_campaign_payment(uuid,integer),public.read_manual_campaign_payment(uuid,integer) from public,anon,authenticated;
grant execute on function diderot_private.record_manual_campaign_payment(uuid,integer,uuid,integer,text,text,text,text,text,date),
  public.record_manual_campaign_payment(uuid,integer,uuid,integer,text,text,text,text,text,date),
  diderot_private.read_manual_campaign_payment(uuid,integer),public.read_manual_campaign_payment(uuid,integer) to authenticated;
