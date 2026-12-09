-- Privileged session. The test organization, users, agreements and acceptances are rolled back.
begin;
select set_config('test.app_owner',gen_random_uuid()::text,true),
       set_config('test.app_admin',gen_random_uuid()::text,true),
       set_config('test.app_a',gen_random_uuid()::text,true),
       set_config('test.app_b',gen_random_uuid()::text,true),
       set_config('test.app_new_brand',gen_random_uuid()::text,true),
       set_config('test.app_org',gen_random_uuid()::text,true),
       set_config('test.app_campaign',gen_random_uuid()::text,true),
       set_config('test.app_today',((now() at time zone 'America/Sao_Paulo')::date)::text,true);
insert into auth.users(id,aud,role,email,email_confirmed_at,created_at,updated_at)
select id::uuid,'authenticated','authenticated',id||'@example.invalid',now(),now(),now()
from (values(current_setting('test.app_owner')),(current_setting('test.app_admin')),
  (current_setting('test.app_a')),(current_setting('test.app_b')),(current_setting('test.app_new_brand'))) users(id);
insert into public.account_profiles(user_id,account_type,display_name,onboarding_completed) values
  (current_setting('test.app_a')::uuid,'creator','Creator A de teste',true),
  (current_setting('test.app_b')::uuid,'creator','Creator B de teste',true),
  (current_setting('test.app_owner')::uuid,'brand','Representante de teste',true),
  (current_setting('test.app_new_brand')::uuid,'brand','Nova responsável de teste',true);
insert into diderot_private.platform_administrators(user_id,admin_role) values(current_setting('test.app_admin')::uuid,'general');
select set_config('request.jwt.claim.sub',current_setting('test.app_owner'),true);
insert into public.organizations(id,owner_user_id,name)
  values(current_setting('test.app_org')::uuid,current_setting('test.app_owner')::uuid,'Marca fictícia');
insert into public.campaign_drafts (id,organization_id,title,campaign_type,description,last_request_id,last_payload)
  values(current_setting('test.app_campaign')::uuid,current_setting('test.app_org')::uuid,'Seleção de teste','hybrid','Briefing de teste',gen_random_uuid(),'{}');
insert into diderot_private.campaign_publications(campaign_id,state,version,draft_revision,snapshot,application_deadline)
  values(current_setting('test.app_campaign')::uuid,'published',1,1,
  '{"title":"Seleção de teste","brand":"Marca fictícia","slots":[{"modality":"ugc","quantity":1},{"modality":"influencer","quantity":1}]}',
  current_setting('test.app_today')::date+2);

set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.app_a'),true);
select set_config('test.agreement_a',public.submit_campaign_application(current_setting('test.app_campaign')::uuid,
  'ugc','Apresentação da creator A para este teste.','https://example.com/portfolio-a')::text,true);
select set_config('request.jwt.claim.sub',current_setting('test.app_b'),true);
select set_config('test.agreement_b',public.submit_campaign_application(current_setting('test.app_campaign')::uuid,
  'influencer','Apresentação da creator B para este teste.','https://example.com/portfolio-b')::text,true);

select set_config('request.jwt.claim.sub',current_setting('test.app_admin'),true);
select public.decide_campaign_application(current_setting('test.agreement_a')::uuid,'accepted','Seleção sintética');
select public.decide_campaign_application(current_setting('test.agreement_b')::uuid,'rejected','Recusa sintética');
do $$
declare
  id uuid := current_setting('test.agreement_a')::uuid;
begin
  if public.read_campaign_agreement(id)->>'creator_name'<>'Creator A de teste' then
    raise exception 'Admin could not identify selected creator';
  end if;
  begin
    perform public.issue_campaign_agreement(current_setting('test.agreement_b')::uuid,0,'Condição 1','Entrega 1','Cronograma 1','Licença 1');
    raise exception 'Rejected application got an agreement';
  exception when no_data_found then null;
  end;
  begin
    perform public.issue_campaign_agreement(id,0,'Condição 1','Entrega 1','Cronograma 1',null);
    raise exception 'Agreement could omit license';
  exception when invalid_parameter_value then null;
  end;
  if public.issue_campaign_agreement(id,0,'Condição 1','Entrega 1','Cronograma 1','Licença 1')<>1
    or public.issue_campaign_agreement(id,0,'Condição 1','Entrega 1','Cronograma 1','Licença 1')<>1 then
    raise exception 'First version or idempotent retry failed';
  end if;
  begin
    perform public.accept_campaign_agreement(id,1);
    raise exception 'Admin accepted on behalf of a participant';
  exception when insufficient_privilege then null;
  end;
end $$;

select set_config('request.jwt.claim.sub',current_setting('test.app_b'),true);
do $$
declare id uuid := current_setting('test.agreement_a')::uuid;
begin
  if public.read_campaign_agreement(id) is not null or public.list_my_campaign_agreements()<>'[]'::jsonb then
    raise exception 'Different creator saw the agreement';
  end if;
  begin
    perform public.accept_campaign_agreement(id,1);
    raise exception 'Different creator accepted';
  exception when insufficient_privilege then null;
  end;
  begin
    perform 1 from diderot_private.campaign_agreement_versions;
    raise exception 'Direct read of private versions';
  exception when insufficient_privilege then null;
  end;
end $$;

select set_config('request.jwt.claim.sub',current_setting('test.app_a'),true);
do $$
declare id uuid := current_setting('test.agreement_a')::uuid;
begin
  begin
    perform public.issue_campaign_agreement(id,1,'Alteração indevida','Entrega 1','Cronograma 1','Licença 1');
    raise exception 'Participant rewrote terms';
  exception when insufficient_privilege then null;
  end;
  if not public.accept_campaign_agreement(id,1) or not public.accept_campaign_agreement(id,1) then
    raise exception 'Creator acceptance failed or could not be retried';
  end if;
  if jsonb_array_length(public.read_campaign_agreement(id)->'acceptances')<>1 then
    raise exception 'Creator acceptance duplicated';
  end if;
  begin
    update diderot_private.campaign_agreement_acceptances set actor_name='Alterado' where application_id=id;
    raise exception 'Direct rewrite of private history';
  exception when insufficient_privilege then null;
  end;
end $$;

select set_config('request.jwt.claim.sub',current_setting('test.app_owner'),true);
do $$
declare id uuid := current_setting('test.agreement_a')::uuid;
begin
  if public.read_campaign_agreement(id)->>'party'<>'brand' or not public.accept_campaign_agreement(id,1)
     or jsonb_array_length(public.list_my_campaign_agreements())<>1 then
    raise exception 'Identified brand could not read or accept';
  end if;
end $$;

select set_config('request.jwt.claim.sub',current_setting('test.app_admin'),true);
do $$
declare id uuid := current_setting('test.agreement_a')::uuid;
begin
  if public.issue_campaign_agreement(id,1,'Condição 1','Entrega 1','Cronograma 1','Licença 2')<>2 then
    raise exception 'License change did not produce a new version';
  end if;
  begin
    perform public.issue_campaign_agreement(id,1,'Condição concorrente','Entrega 1','Cronograma 1','Licença 3');
    raise exception 'Stale publication overwrote a version';
  exception when serialization_failure then null;
  end;
  if public.issue_campaign_agreement(id,2,'Condição 1','Entrega 1','Cronograma 2','Licença 2')<>3 then
    raise exception 'Schedule change did not produce a new version';
  end if;
end $$;

select set_config('request.jwt.claim.sub',current_setting('test.app_a'),true);
do $$
declare
  id uuid := current_setting('test.agreement_a')::uuid;
  current_version jsonb := public.read_campaign_agreement(id);
  previous_version jsonb := public.read_campaign_agreement(id,1);
begin
  if jsonb_array_length(current_version->'acceptances')<>0 or current_version->>'version'<>'3'
    or jsonb_array_length(previous_version->'acceptances')<>2 or previous_version->'terms'->>'license'<>'Licença 1' then
    raise exception 'History changed or new version inherited acceptance';
  end if;
  begin
    perform public.accept_campaign_agreement(id,2);
    raise exception 'Unaccepted superseded version could still be accepted';
  exception when serialization_failure then null;
  end;
  if not public.accept_campaign_agreement(id,3) then raise exception 'Creator could not accept current version'; end if;
end $$;

select set_config('request.jwt.claim.sub',current_setting('test.app_owner'),true);
do $$
declare id uuid := current_setting('test.agreement_a')::uuid;
begin
  if not public.accept_campaign_agreement(id,3) then raise exception 'Brand could not accept current version'; end if;
  if public.list_my_campaign_agreements()->0->>'fully_accepted' is distinct from 'true' then
    raise exception 'Both sides did not complete the current version';
  end if;
end $$;

reset role;
update public.organizations set owner_user_id=current_setting('test.app_new_brand')::uuid
where id=current_setting('test.app_org')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.app_admin'),true);
do $$
declare id uuid := current_setting('test.agreement_a')::uuid;
begin
  if public.issue_campaign_agreement(id,3,'Condição 1','Entrega 1','Cronograma 2','Licença 2')<>4 then
    raise exception 'New owner was not identified in a new version';
  end if;
end $$;
select set_config('request.jwt.claim.sub',current_setting('test.app_owner'),true);
do $$
declare id uuid := current_setting('test.agreement_a')::uuid;
begin
  if public.read_campaign_agreement(id,4) is not null
    or public.read_campaign_agreement(id,3)->>'brand_signer_name' is distinct from 'Representante de teste' then
    raise exception 'Former owner lost history or gained access to another version';
  end if;
  begin
    perform public.accept_campaign_agreement(id,4);
    raise exception 'Former owner accepted a new version';
  exception when insufficient_privilege then null;
  end;
end $$;
select set_config('request.jwt.claim.sub',current_setting('test.app_new_brand'),true);
do $$
declare id uuid := current_setting('test.agreement_a')::uuid;
begin
  if public.read_campaign_agreement(id)->>'brand_signer_name' is distinct from 'Nova responsável de teste'
    or not public.accept_campaign_agreement(id,4) then raise exception 'Current owner could not accept'; end if;
end $$;

set local role anon;
select set_config('request.jwt.claim.sub','',true);
do $$
begin
  begin
    perform public.read_campaign_agreement(current_setting('test.agreement_a')::uuid);
    raise exception 'Anonymous agreement disclosure';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
select 'campaign_agreements_passed' as result;
rollback;
