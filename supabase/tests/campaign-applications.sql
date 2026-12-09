-- Privileged session. The organization, users, campaigns and applications are rolled back.
begin;
select set_config('test.app_owner',gen_random_uuid()::text,true),
       set_config('test.app_admin',gen_random_uuid()::text,true),
       set_config('test.app_a',gen_random_uuid()::text,true),
       set_config('test.app_b',gen_random_uuid()::text,true),
       set_config('test.app_org',gen_random_uuid()::text,true),
       set_config('test.app_campaign',gen_random_uuid()::text,true),
       set_config('test.app_today',((now() at time zone 'America/Sao_Paulo')::date)::text,true);
insert into auth.users(id,aud,role,email,email_confirmed_at,created_at,updated_at)
select id::uuid,'authenticated','authenticated',id||'@example.invalid',now(),now(),now()
from (values(current_setting('test.app_owner')),(current_setting('test.app_admin')),
  (current_setting('test.app_a')),(current_setting('test.app_b'))) users(id);
insert into public.account_profiles(user_id,account_type,display_name,onboarding_completed) values
  (current_setting('test.app_a')::uuid,'creator','Creator A de teste',true),
  (current_setting('test.app_b')::uuid,'creator','Creator B de teste',true);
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
do $$
begin
  begin
    perform public.submit_campaign_application(current_setting('test.app_campaign')::uuid,'ugc','Apresentação de teste com conteúdo suficiente.','https://example.com/portfolio');
    raise exception 'Non-creator could apply';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.read_campaign_selection(current_setting('test.app_campaign')::uuid);
    raise exception 'Brand owner could read applications';
  exception when insufficient_privilege then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub',current_setting('test.app_a'),true);
do $$
declare
  campaign uuid := current_setting('test.app_campaign')::uuid;
  intro text := 'Apresentação de teste com conteúdo suficiente.';
  id uuid;
begin
  id := public.submit_campaign_application(campaign,'ugc',intro,'https://example.com/portfolio-a');
  if public.submit_campaign_application(campaign,'ugc',intro,'https://example.com/portfolio-a') is distinct from id then
    raise exception 'Retry created another application';
  end if;
  perform set_config('test.app_a_id',id::text,true);
  begin
    perform public.submit_campaign_application(campaign,'ugc',intro||' Alterada.','https://example.com/portfolio-a');
    raise exception 'A duplicate could overwrite a submission';
  exception when unique_violation then null;
  end;
  begin
    perform public.submit_campaign_application(campaign,'influencer',intro,'http://example.com/portfolio-a');
    raise exception 'Insecure portfolio URL was accepted';
  exception when invalid_parameter_value then null;
  end;
  if jsonb_array_length(public.read_my_campaign_applications(campaign))<>1 then
    raise exception 'Creator could not reread application';
  end if;
  begin
    perform public.decide_campaign_application(id,'accepted','Tentativa da creator');
    raise exception 'Creator could decide an application';
  exception when insufficient_privilege then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub',current_setting('test.app_b'),true);
do $$
declare campaign uuid := current_setting('test.app_campaign')::uuid;
begin
  if jsonb_array_length(public.read_my_campaign_applications(campaign))<>0 then raise exception 'Another creator can read application'; end if;
  perform set_config('test.app_b_id',public.submit_campaign_application(campaign,'ugc','Uma segunda apresentação válida de teste.','https://example.com/portfolio-b')::text,true);
end;
$$;
reset role;

update diderot_private.campaign_publications set state='paused' where campaign_id=current_setting('test.app_campaign')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.app_a'),true);
do $$
begin
  begin
    perform public.submit_campaign_application(current_setting('test.app_campaign')::uuid,'influencer','Apresentação para a segunda modalidade do teste.','https://example.com/portfolio-a');
    raise exception 'Paused campaign accepted applications';
  exception when no_data_found then null;
  end;
end;
$$;
reset role;
update diderot_private.campaign_publications set state='published' where campaign_id=current_setting('test.app_campaign')::uuid;

set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.app_a'),true);
select set_config('test.app_other_slot',public.submit_campaign_application(current_setting('test.app_campaign')::uuid,'influencer','Apresentação para a segunda modalidade do teste.','https://example.com/portfolio-a')::text,true);
select set_config('request.jwt.claim.sub',current_setting('test.app_admin'),true);
do $$
declare
  campaign uuid := current_setting('test.app_campaign')::uuid;
  a uuid := current_setting('test.app_a_id')::uuid;
  b uuid := current_setting('test.app_b_id')::uuid;
begin
  if jsonb_array_length(public.read_campaign_selection(campaign,'pending')->'applications')<>3 then
    raise exception 'Operator could not read pending applications';
  end if;
  if public.decide_campaign_application(a,'accepted','Selecionada para teste') is distinct from 'accepted' then
    raise exception 'Decision was not recorded';
  end if;
  if public.decide_campaign_application(a,'accepted','Selecionada para teste') is distinct from 'accepted' then
    raise exception 'Decision retry was not idempotent';
  end if;
  begin
    perform public.decide_campaign_application(b,'accepted','Vaga já ocupada');
    raise exception 'Overbooking was allowed';
  exception when too_many_rows then null;
  end;
  perform public.decide_campaign_application(b,'rejected','Vaga preenchida na homologação');
  perform public.decide_campaign_application(current_setting('test.app_other_slot')::uuid,'accepted','Seleção em modalidade independente');
  if jsonb_array_length(public.read_campaign_selection(campaign,'accepted')->'applications')<>2 then
    raise exception 'Operator could not reread accepted decisions';
  end if;
  begin
    perform public.decide_campaign_application(a,'rejected','Tentar substituir decisão');
    raise exception 'Final decision could be replaced';
  exception when serialization_failure then null;
  end;
end;
$$;
select set_config('request.jwt.claim.sub',current_setting('test.app_b'),true);
do $$
declare campaign uuid := current_setting('test.app_campaign')::uuid;
begin
  if public.read_my_campaign_applications(campaign) #>> '{0,state}' is distinct from 'rejected'
    or public.read_my_campaign_applications(campaign) #>> '{0,decision_reason}' is distinct from 'Vaga preenchida na homologação' then
      raise exception 'Creator could not reread the decision';
  end if;
  begin
    perform public.submit_campaign_application(campaign,'influencer','Apresentação para uma vaga já ocupada.','https://example.com/portfolio-b');
    raise exception 'Full opening accepted a new application';
  exception when too_many_rows then null;
  end;
end;
$$;
reset role;
update diderot_private.campaign_publications set state='closed' where campaign_id=current_setting('test.app_campaign')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.app_b'),true);
do $$
begin
  begin
    perform public.submit_campaign_application(current_setting('test.app_campaign')::uuid,'influencer','Apresentação para a campanha encerrada.','https://example.com/portfolio-b');
    raise exception 'Closed campaign accepted applications';
  exception when no_data_found then null;
  end;
end;
$$;
reset role;
set local role anon;
do $$
begin
  begin
    perform public.read_my_campaign_applications();
    raise exception 'Anonymous can read applications';
  exception when insufficient_privilege then null;
  end;
end;
$$;
reset role;
select 'campaign_applications_passed' as result;
rollback;
