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


-- This fixture uses only public shop fields. The unlisted draft must not be returned.
insert into public.creator_shops(id,owner_user_id,slug,document,published_document,is_published,last_request_id,last_payload)
values (gen_random_uuid(),current_setting('test.uat_creator')::uuid,'qa-'||current_setting('test.uat_creator'),'{"name":"Segredo"}',
 '{"name":"Loja de teste","bio":"Curadoria","items":[],"collections":[],"posts":[]}',true,gen_random_uuid(),'{}');
set local role anon;
do $$ begin
 if not exists(select 1 from public.discover_shops('Loja de teste') where slug='qa-'||current_setting('test.uat_creator') and name='Loja de teste') then raise exception 'Published shop missing';end if;
 if has_function_privilege('anon','public.request_campaign_review(uuid,integer)','EXECUTE') then raise exception 'Unexpected grant';end if;
end $$;
reset role;
set local role authenticated;
do $$ declare campaign uuid:=current_setting('test.uat_campaign')::uuid;
begin
 if cardinality(public.request_campaign_review(campaign,1))<>0 then raise exception 'Submission failed';end if;
 if public.campaign_review_states(array[campaign])->>campaign::text is distinct from 'Em análise' then raise exception 'State missing';end if;
 perform set_config('request.jwt.claim.sub',current_setting('test.uat_other'),true);
 if public.campaign_review_states(array[campaign])<>'{}'::jsonb then raise exception 'Visible to stranger';end if;
 begin
 perform public.request_campaign_review(campaign,1);
 raise exception 'Foreign submission accepted';
 exception when insufficient_privilege then null;
 end;
 perform * from public.my_shop_activity();
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.uat_admin'),true);
select public.set_campaign_publication(current_setting('test.uat_campaign')::uuid,0,1,'publish','Publicação fictícia');

do $$ declare c uuid:=current_setting('test.uat_campaign')::uuid;
begin if public.campaign_review_states(array[c])->>c::text is distinct from 'Publicada' then raise exception 'Publication not reflected'; end if; end $$;
rollback;
