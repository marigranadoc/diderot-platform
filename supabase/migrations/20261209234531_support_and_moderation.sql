create table diderot_private.support_cases (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid references auth.users(id) on delete set null,
  request_id uuid not null,
  kind text not null check (kind in ('support','report')),
  subject text not null check (char_length(subject) between 5 and 120),
  message text not null check (char_length(message) between 10 and 4000),
  context text check (char_length(context) between 1 and 300),
  state text not null default 'open' check (state in ('open','review','resolved','dismissed')),
  revision integer not null default 0 check (revision >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (requester_id,request_id),
  check (kind <> 'report' or context is not null)
);
create index support_cases_requester_created_idx on diderot_private.support_cases(requester_id,created_at desc);
create index support_cases_state_updated_idx on diderot_private.support_cases(state,updated_at desc,id);

create table diderot_private.support_case_events (
  case_id uuid not null references diderot_private.support_cases(id) on delete cascade,
  revision integer not null check (revision > 0),
  request_id uuid not null,
  actor_id uuid references auth.users(id) on delete set null,
  state text not null check (state in ('review','resolved','dismissed')),
  note text not null check (char_length(note) between 3 and 2000),
  reply text check (char_length(reply) between 3 and 2000),
  created_at timestamptz not null default now(),
  primary key (case_id,revision),
  unique (case_id,request_id),
  check (state = 'review' or reply is not null)
);
create index support_case_events_actor_idx on diderot_private.support_case_events(actor_id);

alter table diderot_private.support_cases enable row level security;
alter table diderot_private.support_case_events enable row level security;
revoke all on diderot_private.support_cases,diderot_private.support_case_events from public,anon,authenticated;

create function diderot_private.can_handle_support_cases()
returns boolean language sql stable security invoker set search_path='' as $$
  select exists (
    select 1 from diderot_private.platform_administrators
    where user_id=auth.uid() and enabled and admin_role='general'
  );
$$;

create function diderot_private.open_support_case(
  p_request_id uuid,p_kind text,p_subject text,p_message text,p_context text
) returns uuid language plpgsql security definer set search_path='' as $$
declare
  requester uuid := auth.uid();
  subject_text text := btrim(p_subject);
  message_text text := btrim(p_message);
  context_text text := nullif(btrim(p_context),'');
  prior diderot_private.support_cases%rowtype;
  case_id uuid;
begin
  if requester is null then raise exception 'Account required' using errcode='42501'; end if;
  if p_request_id is null or coalesce(p_kind,'') not in ('support','report')
    or coalesce(char_length(subject_text),0) not between 5 and 120
    or coalesce(char_length(message_text),0) not between 10 and 4000
    or coalesce(char_length(context_text),0)>300 or (p_kind='report' and context_text is null) then
    raise exception 'Invalid support case' using errcode='22023';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('diderot_support:'||requester::text,0));
  select * into prior from diderot_private.support_cases
    where requester_id=requester and request_id=p_request_id;
  if found then
    if row(prior.kind,prior.subject,prior.message,prior.context)
      is distinct from row(p_kind,subject_text,message_text,context_text) then
      raise exception 'Request already used' using errcode='40001';
    end if;
    return prior.id;
  end if;

  if (select count(*) from diderot_private.support_cases
      where requester_id=requester and created_at>=now()-interval '1 hour')>=10 then
    raise exception 'Support submission limit reached' using errcode='P0003';
  end if;

  insert into diderot_private.support_cases(requester_id,request_id,kind,subject,message,context)
  values(requester,p_request_id,p_kind,subject_text,message_text,context_text)
  returning id into case_id;
  return case_id;
end;
$$;

create function diderot_private.read_support_cases(
  p_operator boolean,p_id uuid,p_offset integer,p_state text
) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
  requester uuid := auth.uid();
  result jsonb;
begin
  if requester is null or (p_operator is true and not diderot_private.can_handle_support_cases()) then
    raise exception 'Support access denied' using errcode='42501';
  end if;

  if p_offset not between 0 and 100000 or p_offset is null
    or (p_state is not null and p_state not in ('open','review','resolved','dismissed')) then
    raise exception 'Invalid support filters' using errcode='22023';
  end if;

  if p_id is not null then
    select jsonb_build_object(
      'id',c.id,'kind',c.kind,'subject',c.subject,'message',c.message,'context',c.context,
      'state',c.state,'revision',c.revision,'updated_at',c.updated_at,'created_at',c.created_at,
      'history',coalesce((
        select jsonb_agg(jsonb_build_object(
          'revision',e.revision,'state',e.state,'reply',e.reply,'created_at',e.created_at
        ) || case when p_operator is true then jsonb_build_object('note',e.note,'actor_id',e.actor_id)
              else '{}'::jsonb end order by e.revision)
        from diderot_private.support_case_events e where e.case_id=c.id
      ),'[]'::jsonb))
    into result from diderot_private.support_cases c
    where c.id=p_id and (p_operator is true or c.requester_id=requester);
    return result;
  end if;

  select coalesce(jsonb_agg(to_jsonb(row_data) order by row_data.updated_at desc,row_data.id),'[]'::jsonb)
  into result from (
    select c.id,c.subject,c.kind,c.state,c.updated_at
    from diderot_private.support_cases c
    where (p_operator is true or c.requester_id=requester)
      and (p_state is null or p_state=c.state)
    order by c.updated_at desc,c.id offset p_offset limit 21
  ) row_data;
  return result;
end;
$$;

create function diderot_private.decide_support_case(
  p_id uuid,p_expected_revision integer,p_request_id uuid,p_state text,p_note text,p_reply text
) returns integer language plpgsql security definer set search_path='' as $$
declare
  operator_id uuid := auth.uid();
  support_case diderot_private.support_cases%rowtype;
  prior diderot_private.support_case_events%rowtype;
  note_text text := btrim(p_note);
  reply_text text := nullif(btrim(p_reply),'');
  next_revision integer;
begin
  if operator_id is null or not diderot_private.can_handle_support_cases() then
    raise exception 'Support operator required' using errcode='42501';
  end if;
  if p_request_id is null or p_expected_revision is null or p_expected_revision<0
    or coalesce(p_state,'') not in ('review','resolved','dismissed')
    or coalesce(char_length(note_text),0) not between 3 and 2000
    or (reply_text is not null and char_length(reply_text) not between 3 and 2000)
    or (p_state<>'review' and reply_text is null) then
    raise exception 'Invalid support decision' using errcode='22023';
  end if;

  select * into support_case from diderot_private.support_cases where id=p_id for update;
  if not found then raise exception 'Support case unavailable' using errcode='P0002'; end if;

  select * into prior from diderot_private.support_case_events where case_id=p_id and request_id=p_request_id;
  if found then
    if row(prior.actor_id,prior.revision-1,prior.state,prior.note,prior.reply)
      is distinct from row(operator_id,p_expected_revision,p_state,note_text,reply_text) then
      raise exception 'Request already used' using errcode='40001';
    end if;
    return prior.revision;
  end if;
  if support_case.revision<>p_expected_revision then
    raise exception 'Support case changed' using errcode='40001';
  end if;
  if not ((support_case.state='open' and p_state='review')
       or (support_case.state='review' and p_state in ('resolved','dismissed'))) then
    raise exception 'Invalid support state transition' using errcode='22023';
  end if;

  next_revision := support_case.revision+1;
  insert into diderot_private.support_case_events(case_id,revision,request_id,actor_id,state,note,reply)
  values(p_id,next_revision,p_request_id,operator_id,p_state,note_text,reply_text);
  update diderot_private.support_cases set state=p_state,revision=next_revision,updated_at=clock_timestamp() where id=p_id;
  return next_revision;
end;
$$;

create function public.open_support_case(p_request_id uuid,p_kind text,p_subject text,p_message text,p_context text default null)
returns uuid language sql security invoker set search_path='' as $$
  select diderot_private.open_support_case(p_request_id,p_kind,p_subject,p_message,p_context);
$$;
create function public.read_support_cases(p_operator boolean default false,p_id uuid default null,p_offset integer default 0,p_state text default null)
returns jsonb language sql stable security invoker set search_path='' as $$
  select diderot_private.read_support_cases(p_operator,p_id,p_offset,p_state);
$$;
create function public.decide_support_case(p_id uuid,p_expected_revision integer,p_request_id uuid,p_state text,p_note text,p_reply text default null)
returns integer language sql security invoker set search_path='' as $$
  select diderot_private.decide_support_case(p_id,p_expected_revision,p_request_id,p_state,p_note,p_reply);
$$;

revoke all on function diderot_private.can_handle_support_cases() from public,anon,authenticated;
revoke all on function
  diderot_private.open_support_case(uuid,text,text,text,text),public.open_support_case(uuid,text,text,text,text),
  diderot_private.read_support_cases(boolean,uuid,integer,text),public.read_support_cases(boolean,uuid,integer,text),
  diderot_private.decide_support_case(uuid,integer,uuid,text,text,text),public.decide_support_case(uuid,integer,uuid,text,text,text)
from public,anon,authenticated;
grant execute on function
  diderot_private.open_support_case(uuid,text,text,text,text),public.open_support_case(uuid,text,text,text,text),
  diderot_private.read_support_cases(boolean,uuid,integer,text),public.read_support_cases(boolean,uuid,integer,text),
  diderot_private.decide_support_case(uuid,integer,uuid,text,text,text),public.decide_support_case(uuid,integer,uuid,text,text,text)
to authenticated;
