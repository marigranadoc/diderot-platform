-- Run after the MVP-011 migration. Use a privileged session and roll back all fixtures.
-- Storage metadata is simulated. No file is uploaded and no funds are transferred.
begin;
select set_config('test.uat_owner',gen_random_uuid()::text,true),
       set_config('test.uat_admin',gen_random_uuid()::text,true),
       set_config('test.uat_creator',gen_random_uuid()::text,true),
       set_config('test.uat_other',gen_random_uuid()::text,true),
       set_config('test.uat_org',gen_random_uuid()::text,true),
       set_config('test.uat_campaign',gen_random_uuid()::text,true),
       set_config('test.uat_today',((now() at time zone 'America/Sao_Paulo')::date)::text,true);

insert into auth.users(id,aud,role,email,email_confirmed_at,created_at,updated_at)
select id::uuid,'authenticated','authenticated',id||'@example.invalid',now(),now(),now()
from (values(current_setting('test.uat_owner')),(current_setting('test.uat_admin')),
  (current_setting('test.uat_creator')),(current_setting('test.uat_other'))) as users(id);
insert into public.account_profiles(user_id,account_type,display_name,onboarding_completed)
values (current_setting('test.uat_owner')::uuid,'brand','Marca de teste',true),
       (current_setting('test.uat_creator')::uuid,'creator','Creator de teste',true),
       (current_setting('test.uat_other')::uuid,'creator','Outra creator de teste',true);
insert into diderot_private.platform_administrators(user_id,admin_role)
values(current_setting('test.uat_admin')::uuid,'general');

select set_config('request.jwt.claim.sub',current_setting('test.uat_owner'),true);
insert into public.organizations(id,owner_user_id,name)
values(current_setting('test.uat_org')::uuid,current_setting('test.uat_owner')::uuid,'Marca fictícia MVP-012');
insert into public.campaign_drafts(
  id,organization_id,title,campaign_type,description,category,starts_on,ends_on,application_deadline,last_request_id,last_payload,briefing
) values(
  current_setting('test.uat_campaign')::uuid,current_setting('test.uat_org')::uuid,'Campanha fictícia MVP-012','ugc',
  'Briefing fictício para homologação','Beleza',current_setting('test.uat_today')::date+2,current_setting('test.uat_today')::date+15,
  current_setting('test.uat_today')::date+1,gen_random_uuid(),'{}','{}'
);
insert into public.campaign_draft_slots(campaign_id,modality,quantity,budget_per_creator_cents,briefing)
values(current_setting('test.uat_campaign')::uuid,'ugc',1,50000,
  '{"requirements":{"languages":"Português"},"deliverables":{"videos":2},"rights":{"organic":true,"paid":false,"channels":"Instagram","duration_months":3,"territory":"Brasil"},"compensation":{"production_fee_cents":30000,"payment_terms":"30 dias após aprovação"}}');

set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.uat_admin'),true);
select public.set_campaign_publication(current_setting('test.uat_campaign')::uuid,0,1,'publish','Publicação fictícia');

select set_config('request.jwt.claim.sub',current_setting('test.uat_creator'),true);
do $$
begin
  if public.read_live_campaigns(current_setting('test.uat_campaign')::uuid)->>'title' is distinct from 'Campanha fictícia MVP-012' then
    raise exception 'Creator did not see the newly published campaign';
  end if;
end $$;
select set_config('test.uat_application',public.submit_campaign_application(current_setting('test.uat_campaign')::uuid,
  'ugc','Apresentação fictícia para homologar a campanha.','https://example.com/portfolio-mvp012')::text,true);

select set_config('request.jwt.claim.sub',current_setting('test.uat_admin'),true);
select public.decide_campaign_application(current_setting('test.uat_application')::uuid,'accepted','Seleção fictícia');
select public.issue_campaign_agreement(current_setting('test.uat_application')::uuid,0,
  'Condições fictícias','Entregáveis fictícios','Cronograma fictício','Licença fictícia');
select set_config('request.jwt.claim.sub',current_setting('test.uat_owner'),true);
select public.accept_campaign_agreement(current_setting('test.uat_application')::uuid,1);
select set_config('request.jwt.claim.sub',current_setting('test.uat_creator'),true);
select public.accept_campaign_agreement(current_setting('test.uat_application')::uuid,1);
select set_config('test.uat_delivery',public.reserve_campaign_delivery(current_setting('test.uat_application')::uuid,
  0,'homologacao-mvp012.pdf','application/pdf',10,'Entrega fictícia')::text,true);
insert into storage.objects(bucket_id,name,metadata)
values ('campaign-deliveries',current_setting('test.uat_delivery')::jsonb->>'path','{"size":10,"mimetype":"application/pdf"}');
select public.finish_campaign_delivery((current_setting('test.uat_delivery')::jsonb->>'id')::uuid);

select set_config('request.jwt.claim.sub',current_setting('test.uat_owner'),true);
select public.review_campaign_delivery((current_setting('test.uat_delivery')::jsonb->>'id')::uuid,
  gen_random_uuid(),'approve','Aprovação fictícia');
select set_config('request.jwt.claim.sub',current_setting('test.uat_admin'),true);
select public.record_manual_campaign_payment(current_setting('test.uat_application')::uuid,0,gen_random_uuid(),
  30000,'BRL','paid','Confirmação fictícia','Comprovante fictício','FICTICIO-MVP-012',current_setting('test.uat_today')::date);

select set_config('request.jwt.claim.sub',current_setting('test.uat_creator'),true);
do $$
declare payment jsonb := public.read_manual_campaign_payment(current_setting('test.uat_application')::uuid);
begin
  if payment->>'state' is distinct from 'paid' or payment->>'amount_minor' is distinct from '30000'
     or (payment->'history'->0) ?| array['evidence_source','evidence_reference','reason','actor_name'] then
    raise exception 'Creator did not receive the status or saw private evidence';
  end if;
end $$;
select set_config('test.uat_case',public.open_support_case(gen_random_uuid(),'support','Atendimento fictício MVP-012',
  'Consulta fictícia para homologar o acompanhamento do pagamento.',
  '/conta/contratacoes/'||current_setting('test.uat_application')||'/pagamento')::text,true);

select set_config('request.jwt.claim.sub',current_setting('test.uat_admin'),true);
select public.decide_support_case(current_setting('test.uat_case')::uuid,0,gen_random_uuid(),'review','Triagem fictícia');
select public.decide_support_case(current_setting('test.uat_case')::uuid,1,gen_random_uuid(),'resolved','Motivo fictício',
  'Registro fictício conferido.');
select set_config('request.jwt.claim.sub',current_setting('test.uat_creator'),true);
do $$
declare ticket jsonb := public.read_support_cases(false,current_setting('test.uat_case')::uuid);
begin
  if ticket->>'state' is distinct from 'resolved'
     or ticket->'history'->1->>'reply' is distinct from 'Registro fictício conferido.'
     or exists(select 1 from jsonb_array_elements(ticket->'history') event where event ?| array['note','actor_id']) then
    raise exception 'Creator did not receive the support answer or saw private details';
  end if;
end $$;

select set_config('request.jwt.claim.sub',current_setting('test.uat_other'),true);
do $$
begin
  if public.read_campaign_deliveries(current_setting('test.uat_application')::uuid) is not null
     or public.read_manual_campaign_payment(current_setting('test.uat_application')::uuid) is not null
     or public.read_support_cases(false,current_setting('test.uat_case')::uuid) is not null then
    raise exception 'Unrelated account accessed private campaign data';
  end if;
end $$;

reset role;
select 'mvp_012_campaign_lifecycle_passed' as result;
rollback;
