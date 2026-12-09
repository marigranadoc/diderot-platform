-- Privileged connection. All fixtures and audit events are rolled back.
begin;
select set_config('test.camp_owner',gen_random_uuid()::text,true),
       set_config('test.camp_admin',gen_random_uuid()::text,true),
       set_config('test.camp_reviewer',gen_random_uuid()::text,true),
       set_config('test.camp_org',gen_random_uuid()::text,true),
       set_config('test.camp_id',gen_random_uuid()::text,true),
       set_config('test.camp_incomplete',gen_random_uuid()::text,true),
       set_config('test.camp_today',((now() at time zone 'America/Sao_Paulo')::date)::text,true);
insert into auth.users(id,aud,role,email,email_confirmed_at,created_at,updated_at)
select id::uuid,'authenticated','authenticated',id||'@example.invalid',now(),now(),now()
from (values(current_setting('test.camp_owner')),(current_setting('test.camp_admin')),(current_setting('test.camp_reviewer'))) users(id);
insert into diderot_private.platform_administrators(user_id,admin_role)
values(current_setting('test.camp_admin')::uuid,'general'),(current_setting('test.camp_reviewer')::uuid,'catalog_reviewer');
select set_config('request.jwt.claim.sub',current_setting('test.camp_owner'),true);
insert into public.organizations(id,owner_user_id,name,description)
values(current_setting('test.camp_org')::uuid,current_setting('test.camp_owner')::uuid,'Marca de teste','Ficha privada da organização');
insert into public.campaign_drafts (
  id,organization_id,title,campaign_type,description,category,starts_on,ends_on,application_deadline,last_request_id,last_payload,briefing
) values (
  current_setting('test.camp_id')::uuid,current_setting('test.camp_org')::uuid,'Campanha de teste','ugc',
  'Briefing visível','Beleza',current_setting('test.camp_today')::date+2,current_setting('test.camp_today')::date+15,
  current_setting('test.camp_today')::date+1,gen_random_uuid(),'{}','{"restrictions":"Privado","references":["https://example.com/ref"]}'
),(
  current_setting('test.camp_incomplete')::uuid,current_setting('test.camp_org')::uuid,'Incompleta','ugc',
  'Briefing sem vagas','',null,null,null,gen_random_uuid(),'{}','{}'
);
insert into public.campaign_draft_slots(campaign_id,modality,quantity,budget_per_creator_cents,briefing)
values(current_setting('test.camp_id')::uuid,'ugc',2,50000,
  '{"requirements":{"languages":"Português"},"deliverables":{"videos":2},"rights":{"organic":true,"paid":false,"channels":"Instagram","duration_months":3,"territory":"Brasil"},"compensation":{"production_fee_cents":30000,"payment_terms":"30 dias após aprovação"}}');

set local role anon;
do $$
begin
  if public.read_live_campaigns(current_setting('test.camp_id')::uuid) is not null then
    raise exception 'Draft exposed';
  end if;
  begin
    perform public.read_campaign_admin();
    raise exception 'Anonymous read admin list';
  exception when insufficient_privilege then null;
  end;
end;
$$;
reset role;

set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.camp_owner'),true);
do $$
begin
  begin
    perform public.set_campaign_publication(current_setting('test.camp_id')::uuid,0,1,'publish','Tentativa da marca');
    raise exception 'Brand owner could publish';
  exception when insufficient_privilege then null;
  end;
end;
$$;
select set_config('request.jwt.claim.sub',current_setting('test.camp_reviewer'),true);
do $$
begin
  begin
    perform public.read_campaign_admin();
    raise exception 'Catalog reviewer could read campaigns';
  exception when insufficient_privilege then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub',current_setting('test.camp_admin'),true);
do $$
declare
  id uuid := current_setting('test.camp_id')::uuid;
  incomplete uuid := current_setting('test.camp_incomplete')::uuid;
begin
  if jsonb_array_length(public.read_campaign_admin(incomplete)->'errors') < 2 then
    raise exception 'Incomplete draft has no validation feedback';
  end if;
  begin
    perform public.set_campaign_publication(incomplete,0,1,'publish','Incompleta');
    raise exception 'Incomplete draft could publish';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.set_campaign_publication(id,0,0,'publish','Versão antiga');
    raise exception 'Stale draft could publish';
  exception when serialization_failure then null;
  end;
  if public.set_campaign_publication(id,0,1,'publish','Publicação de teste')->>'state' is distinct from 'published' then
    raise exception 'Publish returned wrong state';
  end if;
end;
$$;
reset role;
update public.campaign_drafts set title='Título alterado no rascunho',revision=2 where id=current_setting('test.camp_id')::uuid;

set local role anon;
do $$
declare
  id uuid := current_setting('test.camp_id')::uuid;
  campaign jsonb := public.read_live_campaigns(id);
begin
  if campaign->>'title' is distinct from 'Campanha de teste'
    or campaign->>'brand' is distinct from 'Marca de teste'
    or campaign#>>'{slots,0,compensation,production_fee_cents}' is distinct from '30000'
    or campaign#>>'{slots,0,rights,territory}' is distinct from 'Brasil'
    or campaign#>>'{slots,0,quantity}' is distinct from '2'
    or campaign->'accepting_applications' is distinct from 'true'::jsonb
    or campaign::text like '%Privado%' or campaign::text like '%Ficha privada%'
    or campaign::text like '%50000%' or campaign::text like '%example.com/ref%' then
    raise exception 'Invalid projection %',campaign;
  end if;
  if not exists(select 1 from jsonb_array_elements(public.read_live_campaigns()) r where r->>'id'=id::text) then
    raise exception 'Published campaign missing from discovery';
  end if;
end;
$$;
reset role;

set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.camp_admin'),true);
do $$
declare
  id uuid := current_setting('test.camp_id')::uuid;
begin
  perform public.set_campaign_publication(id,1,2,'pause','Pausa de teste');
  if public.read_live_campaigns(id)->'accepting_applications' is distinct from 'false'::jsonb
    or exists(select 1 from jsonb_array_elements(public.read_live_campaigns()) r where r->>'id'=id::text) then
    raise exception 'Paused campaign still accepting or listed';
  end if;
  begin
    perform public.set_campaign_publication(id,1,2,'resume','Ação desatualizada');
    raise exception 'Stale admin transition accepted';
  exception when serialization_failure then null;
  end;
  perform public.set_campaign_publication(id,2,2,'resume','Retomada de teste');
  if public.read_live_campaigns(id)->'accepting_applications' is distinct from 'true'::jsonb then
    raise exception 'Resume did not reopen campaign';
  end if;
  perform public.set_campaign_publication(id,3,2,'close','Encerramento de teste');
  if public.read_live_campaigns(id)->>'state' is distinct from 'closed'
    or public.read_live_campaigns(id)->'accepting_applications' is distinct from 'false'::jsonb then
    raise exception 'Closed campaign still accepting';
  end if;
  begin
    perform public.set_campaign_publication(id,4,2,'resume','Encerramento definitivo');
    raise exception 'Closed campaign reopened';
  exception when invalid_parameter_value then null;
  end;
end;
$$;
reset role;
do $$
begin
  if (select count(*) from diderot_private.campaign_publication_events where campaign_id=current_setting('test.camp_id')::uuid) <> 4 then
    raise exception 'Missing or duplicate audit records';
  end if;
end;
$$;

update diderot_private.campaign_publications set state='published',application_deadline=current_setting('test.camp_today')::date-1
where campaign_id=current_setting('test.camp_id')::uuid;
set local role anon;
do $$
declare id uuid := current_setting('test.camp_id')::uuid;
begin
  if public.read_live_campaigns(id)->>'state' is distinct from 'closed'
    or public.read_live_campaigns(id)->'accepting_applications' is distinct from 'false'::jsonb
    or exists(select 1 from jsonb_array_elements(public.read_live_campaigns()) r where r->>'id'=id::text) then
      raise exception 'Expired campaign still accepting or listed';
  end if;
end;
$$;
reset role;
select 'campaign_publication_passed' as result;
rollback;
