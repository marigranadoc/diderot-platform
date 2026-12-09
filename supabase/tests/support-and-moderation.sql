-- Run in a privileged session. Synthetic identities and cases are rolled back.
begin;
select set_config('test.support_user',gen_random_uuid()::text,true),
       set_config('test.support_other',gen_random_uuid()::text,true),
       set_config('test.support_operator',gen_random_uuid()::text,true);
insert into auth.users(id,aud,role,email,email_confirmed_at,created_at,updated_at)
select id::uuid,'authenticated','authenticated',id||'@example.invalid',now(),now(),now()
from (values(current_setting('test.support_user')),(current_setting('test.support_other')),
             (current_setting('test.support_operator'))) as users(id);
insert into diderot_private.platform_administrators(user_id,admin_role)
values(current_setting('test.support_operator')::uuid,'general');

set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.support_user'),true);
do $$
declare
  request_id uuid := gen_random_uuid();
  case_id uuid;
begin
  begin
    perform public.open_support_case(gen_random_uuid(),'report','Denúncia fictícia','Uma denúncia sem referência.');
    raise exception 'A report must have a reference';
  exception when invalid_parameter_value then null;
  end;
  case_id:=public.open_support_case(request_id,'report','Denúncia fictícia','Caso fictício de homologação.','/loja/exemplo');
  perform set_config('test.support_case',case_id::text,true);
  if public.open_support_case(request_id,'report','Denúncia fictícia','Caso fictício de homologação.','/loja/exemplo')<>case_id
     or jsonb_array_length(public.read_support_cases())<>1 then
    raise exception 'Support submission is not idempotent';
  end if;
  if (public.read_support_cases(false,case_id)->>'state') is distinct from 'open' then
    raise exception 'Requester cannot read the opened case';
  end if;
  begin
    perform public.decide_support_case(case_id,0,gen_random_uuid(),'review','Motivo de teste');
    raise exception 'Requester can change the case';
  exception when insufficient_privilege then null;
  end;
  begin
    perform 1 from diderot_private.support_cases;
    raise exception 'Requester has raw table access';
  exception when insufficient_privilege then null;
  end;
  for i in 1..9 loop
    perform public.open_support_case(gen_random_uuid(),'support','Dúvida fictícia','Caso fictício de homologação.');
  end loop;
  begin
    perform public.open_support_case(gen_random_uuid(),'support','Dúvida fictícia','Caso fictício de homologação.');
    raise exception 'Support rate limit did not apply';
  exception when sqlstate 'P0003' then null;
  end;
end $$;

select set_config('request.jwt.claim.sub',current_setting('test.support_other'),true);
do $$
begin
  if public.read_support_cases(false,current_setting('test.support_case')::uuid) is not null
    or jsonb_array_length(public.read_support_cases())<>0 then
    raise exception 'Unrelated account saw the case';
  end if;
  begin
    perform public.read_support_cases(true);
    raise exception 'Unrelated account entered queue';
  exception when insufficient_privilege then null;
  end;
end $$;

select set_config('request.jwt.claim.sub',current_setting('test.support_operator'),true);
do $$
declare
  case_id uuid := current_setting('test.support_case')::uuid;
  review_id uuid := gen_random_uuid();
  result jsonb;
begin
  if jsonb_array_length(public.read_support_cases(true,null,0,'open'))<1 then
    raise exception 'Operator cannot list cases';
  end if;
  if public.decide_support_case(case_id,0,review_id,'review','Motivo interno de triagem')<>1 or
     public.decide_support_case(case_id,0,review_id,'review','Motivo interno de triagem')<>1 then
    raise exception 'Operator retry lost the recorded decision';
  end if;
  begin
    perform public.decide_support_case(case_id,0,gen_random_uuid(),'resolved','Motivo interno','Resposta de teste');
    raise exception 'Stale revision changed the case';
  exception when serialization_failure then null;
  end;
  begin
    perform public.decide_support_case(case_id,1,gen_random_uuid(),'resolved','Motivo interno');
    raise exception 'Case closed without a reply';
  exception when invalid_parameter_value then null;
  end;
  if public.decide_support_case(case_id,1,gen_random_uuid(),'resolved','Motivo interno de conclusão','Resposta de teste')<>2 then
    raise exception 'Operator could not resolve the case';
  end if;
  result:=public.read_support_cases(true,case_id);
  if (result->>'state') is distinct from 'resolved'
    or jsonb_array_length(result->'history')<>2
    or (result->'history'->1->>'note') is distinct from 'Motivo interno de conclusão'
    or (result->'history'->1->>'actor_id') is distinct from current_setting('test.support_operator') then
    raise exception 'Support audit trail incomplete';
  end if;
  begin
    perform public.decide_support_case(case_id,2,gen_random_uuid(),'dismissed','Motivo interno','Resposta de teste');
    raise exception 'Operator overwrote closed case';
  exception when invalid_parameter_value then null;
  end;
end $$;

select set_config('request.jwt.claim.sub',current_setting('test.support_user'),true);
do $$
declare result jsonb := public.read_support_cases(false,current_setting('test.support_case')::uuid);
begin
  if (result->>'state') is distinct from 'resolved'
    or (result->'history'->1->>'reply') is distinct from 'Resposta de teste'
    or (result->'history'->0) ?| array['note','actor_id']
    or (result->'history'->1) ?| array['note','actor_id'] then
    raise exception 'Requester history missing or includes private information';
  end if;
end $$;

set local role anon;
select set_config('request.jwt.claim.sub','',true);
do $$
begin
  begin
    perform public.read_support_cases();
    raise exception 'Anonymous account could read support cases';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
select 'support_and_moderation_passed' as result;
rollback;
