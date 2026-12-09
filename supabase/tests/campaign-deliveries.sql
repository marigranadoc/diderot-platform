-- Privileged session. All test data, including simulated Storage metadata, are rolled back.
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
  (current_setting('test.app_b')::uuid,'creator','Creator B de teste',true),
  (current_setting('test.app_owner')::uuid,'brand','Representante de teste',true);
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
select public.issue_campaign_agreement(current_setting('test.agreement_a')::uuid,0,
  'Condições fictícias','Entregáveis fictícios','Cronograma fictício','Licença fictícia');
select set_config('request.jwt.claim.sub',current_setting('test.app_a'),true);
do $$
begin
  if public.read_campaign_deliveries(current_setting('test.agreement_a')::uuid) is not null then
    raise exception 'Delivery visible before agreement acceptance';
  end if;
end $$;
select public.accept_campaign_agreement(current_setting('test.agreement_a')::uuid,1);
select set_config('request.jwt.claim.sub',current_setting('test.app_owner'),true);
select public.accept_campaign_agreement(current_setting('test.agreement_a')::uuid,1);
select set_config('request.jwt.claim.sub',current_setting('test.app_a'),true);

do $$
declare id uuid := current_setting('test.agreement_a')::uuid;
begin
  begin
    perform public.reserve_campaign_delivery(id,0,'publico.html','text/html',10,'');
    raise exception 'Forbidden file type reserved';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.reserve_campaign_delivery(id,0,'vídeo.mp4','video/mp4',52428801,'');
    raise exception 'Oversized file reserved';
  exception when invalid_parameter_value then null;
  end;
end $$;

do $$
declare
  application uuid := current_setting('test.agreement_a')::uuid;
  reservation jsonb;
begin
  reservation := public.reserve_campaign_delivery(application,0,'teste.pdf','application/pdf',10,'');
  if not public.cancel_campaign_delivery((reservation->>'id')::uuid) then
    raise exception 'Empty reservation could not be removed';
  end if;
  begin
    reservation := public.reserve_campaign_delivery(application,0,'teste.pdf','application/pdf',10,'');
    insert into storage.objects(bucket_id,name,metadata) values
      ('campaign-deliveries',reservation->>'path','{"size":7,"mimetype":"application/pdf"}');
    begin
      perform public.finish_campaign_delivery((reservation->>'id')::uuid);
      raise exception 'Incomplete object was finalized';
    exception when too_many_rows then null;
    end;
    if not diderot_private.can_remove_invalid_campaign_delivery(reservation->>'path') then
      raise exception 'Creator cannot remove an invalid object using the Storage API';
    end if;
    raise exception using errcode='P8001',message='Roll back simulated storage metadata';
  exception when sqlstate 'P8001' then null;
  end;
end $$;

select set_config('test.delivery_first',public.reserve_campaign_delivery(current_setting('test.agreement_a')::uuid,
  0,'teste.pdf','application/pdf',10,'Versão fictícia de teste')::text,true);
do $$
declare
  id uuid := current_setting('test.agreement_a')::uuid;
  reservation jsonb := current_setting('test.delivery_first')::jsonb;
begin
  if public.reserve_campaign_delivery(id,0,'teste.pdf','application/pdf',10,'Versão fictícia de teste')<>reservation then
    raise exception 'Same file reservation did not resume';
  end if;
  begin
    perform public.finish_campaign_delivery((reservation->>'id')::uuid);
    raise exception 'File absence was treated as final';
  exception when too_many_rows then null;
  end;
  begin
    perform public.reserve_campaign_delivery(id,0,'outro.pdf','application/pdf',12,'');
    raise exception 'Pending file was silently replaced';
  exception when unique_violation then null;
  end;
  begin
    insert into storage.objects(bucket_id,name,metadata) values ('campaign-deliveries','unreserved/file.pdf','{"size":10,"mimetype":"application/pdf"}');
    raise exception 'Unreserved upload was allowed';
  exception when insufficient_privilege then null;
  end;
end $$;

insert into storage.objects(bucket_id,name,metadata) values
  ('campaign-deliveries',current_setting('test.delivery_first')::jsonb->>'path','{"size":10,"mimetype":"application/pdf"}');
select set_config('request.jwt.claim.sub',current_setting('test.app_owner'),true);
do $$
begin
  if exists(select 1 from storage.objects where bucket_id='campaign-deliveries' and name=current_setting('test.delivery_first')::jsonb->>'path')
    or public.read_campaign_deliveries(current_setting('test.agreement_a')::uuid)->'pending' is distinct from 'null'::jsonb then
    raise exception 'Reviewer saw unfinished upload';
  end if;
end $$;

select set_config('request.jwt.claim.sub',current_setting('test.app_a'),true);
do $$
declare id uuid := (current_setting('test.delivery_first')::jsonb->>'id')::uuid;
begin
  if public.finish_campaign_delivery(id)<>1 or public.finish_campaign_delivery(id)<>1 then
    raise exception 'Version did not finalize idempotently';
  end if;
  begin
    perform public.review_campaign_delivery(id,gen_random_uuid(),'approve','Creator tentou aprovar');
    raise exception 'Creator approved own delivery';
  exception when insufficient_privilege then null;
  end;
  if diderot_private.can_remove_invalid_campaign_delivery(current_setting('test.delivery_first')::jsonb->>'path') then
    raise exception 'Finalized file could be deleted';
  end if;
end $$;

select set_config('request.jwt.claim.sub',current_setting('test.app_b'),true);
do $$
begin
  if public.read_campaign_deliveries(current_setting('test.agreement_a')::uuid) is not null
    or exists(select 1 from storage.objects where bucket_id='campaign-deliveries' and name=current_setting('test.delivery_first')::jsonb->>'path') then
    raise exception 'Another account opened the delivery';
  end if;
end $$;

select set_config('request.jwt.claim.sub',current_setting('test.app_owner'),true);
do $$
declare
  id uuid := (current_setting('test.delivery_first')::jsonb->>'id')::uuid;
  request_id uuid := gen_random_uuid();
begin
  if not exists(select 1 from storage.objects where bucket_id='campaign-deliveries' and name=current_setting('test.delivery_first')::jsonb->>'path') then
    raise exception 'Brand could not open a finalized file';
  end if;
  if public.review_campaign_delivery(id,request_id,'comment','Comentário da marca para o teste')<>'submitted'
    or public.review_campaign_delivery(id,request_id,'comment','Comentário da marca para o teste')<>'submitted' then
    raise exception 'Brand feedback failed or retry was not idempotent';
  end if;
end $$;

select set_config('request.jwt.claim.sub',current_setting('test.app_admin'),true);
select public.review_campaign_delivery((current_setting('test.delivery_first')::jsonb->>'id')::uuid,gen_random_uuid(),
  'request_revision','Ajuste fictício registrado pela administração');

select set_config('request.jwt.claim.sub',current_setting('test.app_a'),true);
select set_config('test.delivery_second',public.reserve_campaign_delivery(current_setting('test.agreement_a')::uuid,
  1,'revisao.pdf','application/pdf',12,'Segunda entrega para teste')::text,true);
insert into storage.objects(bucket_id,name,metadata) values
  ('campaign-deliveries',current_setting('test.delivery_second')::jsonb->>'path','{"size":12,"mimetype":"application/pdf"}');
select public.finish_campaign_delivery((current_setting('test.delivery_second')::jsonb->>'id')::uuid);

select set_config('request.jwt.claim.sub',current_setting('test.app_owner'),true);
do $$
declare id uuid := (current_setting('test.delivery_second')::jsonb->>'id')::uuid;
begin
  begin
    perform public.review_campaign_delivery((current_setting('test.delivery_first')::jsonb->>'id')::uuid,
      gen_random_uuid(),'approve','Tentativa de aprovar versão anterior');
    raise exception 'Historical delivery could be approved';
  exception when serialization_failure then null;
  end;
  if public.review_campaign_delivery(id,gen_random_uuid(),'approve','Aprovação fictícia da versão atual')<>'approved' then
    raise exception 'Brand could not approve current version';
  end if;
end $$;

select set_config('request.jwt.claim.sub',current_setting('test.app_a'),true);
do $$
declare data jsonb := public.read_campaign_deliveries(current_setting('test.agreement_a')::uuid);
begin
  if data->>'latest_state' is distinct from 'approved'
    or data->'versions'->0->>'version' is distinct from '2'
    or data->'versions'->1->>'state' is distinct from 'revision_requested'
    or jsonb_array_length(data->'versions'->1->'feedback')<>2
    or data->'versions'->0->>'agreement_version' is distinct from '1' then
    raise exception 'Delivery history, original file or agreement version changed';
  end if;
  begin
    perform public.reserve_campaign_delivery(current_setting('test.agreement_a')::uuid,2,'extra.pdf','application/pdf',10,'');
    raise exception 'Approved delivery allowed another upload';
  exception when serialization_failure then null;
  end;
end $$;
set local role anon;
select set_config('request.jwt.claim.sub','',true);
do $$
begin
  if exists(select 1 from storage.objects where bucket_id='campaign-deliveries' and name=current_setting('test.delivery_first')::jsonb->>'path') then
    raise exception 'Anonymous storage disclosure';
  end if;
end $$;
reset role;
select 'campaign_deliveries_passed' as result;
rollback;
