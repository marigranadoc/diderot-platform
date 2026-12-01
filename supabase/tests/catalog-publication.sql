begin;
select set_config('test.cp_owner',gen_random_uuid()::text,true),set_config('test.cp_other',gen_random_uuid()::text,true),set_config('test.cp_admin',gen_random_uuid()::text,true),set_config('test.cp_product',gen_random_uuid()::text,true);
insert into auth.users(id,aud,role,email,email_confirmed_at,raw_user_meta_data,created_at,updated_at)
select current_setting(key)::uuid,'authenticated','authenticated',current_setting(key)||'@example.invalid',now(),'{"role":"admin"}',now(),now() from unnest(array['test.cp_owner','test.cp_other','test.cp_admin']) key;
insert into diderot_private.platform_administrators(user_id) values(current_setting('test.cp_admin')::uuid);
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.cp_owner'),true);
insert into public.organizations(name) values('Publication rollback fixture');
select set_config('test.cp_org',(select id::text from public.organizations where owner_user_id=auth.uid()),true);
select set_config('test.cp_photo',auth.uid()::text||'/brand/'||gen_random_uuid()::text||'.png',true);
insert into storage.objects(bucket_id,name,owner_id,metadata) values('diderot-media',current_setting('test.cp_photo'),auth.uid()::text,'{"mimetype":"image/png"}');
select public.save_brand_product(current_setting('test.cp_product')::uuid,current_setting('test.cp_org')::uuid,0,gen_random_uuid(),'save',jsonb_build_object('name','Publicação revertida','description','Descrição suficiente para revisão','category','Moda','destination_url','https://example.invalid/product','image_path',current_setting('test.cp_photo'),'variants','[]'::jsonb));
select public.submit_catalog_product(current_setting('test.cp_product')::uuid,1,gen_random_uuid());
do $$ begin
 begin perform public.set_catalog_publication(current_setting('test.cp_product')::uuid,1,0,gen_random_uuid(),'published','Tentativa sem autorização');raise exception 'Owner published';exception when insufficient_privilege then null;end;
end; $$;
select set_config('request.jwt.claim.sub',current_setting('test.cp_admin'),true);
do $$ begin
 begin perform public.set_catalog_publication(current_setting('test.cp_product')::uuid,1,0,gen_random_uuid(),'published','Tentativa antes da aprovação');raise exception 'Pending published';exception when invalid_parameter_value then null;end;
end; $$;
select public.decide_catalog_product(current_setting('test.cp_product')::uuid,1,gen_random_uuid(),'approved','Aprovação isolada com rollback');
do $$ begin
 begin perform public.set_catalog_publication(current_setting('test.cp_product')::uuid,2,0,gen_random_uuid(),'published','Destino reservado não pode publicar');raise exception 'Reserved destination published';exception when invalid_parameter_value then null;end;
end; $$;
-- All records and the public projection below disappear at ROLLBACK.
select set_config('request.jwt.claim.sub',current_setting('test.cp_owner'),true);
select public.save_brand_product(current_setting('test.cp_product')::uuid,current_setting('test.cp_org')::uuid,1,gen_random_uuid(),'save',jsonb_build_object('name','Publicação revertida','description','Descrição suficiente para revisão','category','Moda','destination_url','https://www.shopdiderot.com/','image_path',current_setting('test.cp_photo'),'variants','[]'::jsonb));
select public.submit_catalog_product(current_setting('test.cp_product')::uuid,2,gen_random_uuid());
select set_config('request.jwt.claim.sub',current_setting('test.cp_admin'),true);
select public.decide_catalog_product(current_setting('test.cp_product')::uuid,4,gen_random_uuid(),'approved','Aprovação isolada com rollback');
do $$ declare product uuid:=current_setting('test.cp_product')::uuid; request uuid:=gen_random_uuid(); begin
 begin perform public.set_catalog_publication(product,2,0,gen_random_uuid(),'published','Revisão antiga não pode publicar');raise exception 'Stale review published';exception when serialization_failure then null;end;
 begin perform public.set_catalog_publication(product,5,0,gen_random_uuid(),'published','short');raise exception 'Reason not validated';exception when invalid_parameter_value then null;end;
 perform public.set_catalog_publication(product,5,0,request,'published','Publicação isolada com rollback');
 perform public.set_catalog_publication(product,5,0,request,'published','Publicação isolada com rollback');
 if (select count(*) from public.catalog_publication_events where product_id=product)<>1 then raise exception 'Retry duplicated publication';end if;
 begin perform public.set_catalog_publication(product,5,0,request,'withdrawn','Mudança indevida do mesmo recibo');raise exception 'Receipt changed';exception when invalid_parameter_value then null;end;
 begin delete from public.published_brand_products where product_id=product;raise exception 'Direct public mutation allowed';exception when insufficient_privilege then null;end;
end; $$;
select set_config('request.jwt.claim.sub',current_setting('test.cp_other'),true);
do $$ begin
 if exists(select 1 from public.catalog_publications where product_id=current_setting('test.cp_product')::uuid) or exists(select 1 from public.catalog_publication_events where product_id=current_setting('test.cp_product')::uuid) then raise exception 'Private publication history leaked';end if;
end; $$;
reset role;
set local role anon;
do $$ begin
 if not exists(select 1 from public.published_brand_products where product_id=current_setting('test.cp_product')::uuid and name='Publicação revertida') then raise exception 'Public projection missing';end if;
 if not diderot_private.published_catalog_media_readable(current_setting('test.cp_photo')) then raise exception 'Published photo missing';end if;
 begin perform public.set_catalog_publication(current_setting('test.cp_product')::uuid,5,1,gen_random_uuid(),'withdrawn','Anonymous withdrawal attempt');raise exception 'Anonymous mutation allowed';exception when insufficient_privilege then null;end;
end; $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.cp_admin'),true);
select public.set_catalog_publication(current_setting('test.cp_product')::uuid,5,1,gen_random_uuid(),'withdrawn','Retirada manual com motivo registrado');
do $$ begin
 if exists(select 1 from public.published_brand_products where product_id=current_setting('test.cp_product')::uuid) or diderot_private.published_catalog_media_readable(current_setting('test.cp_photo')) then raise exception 'Manual withdrawal left public projection';end if;
end; $$;
select public.set_catalog_publication(current_setting('test.cp_product')::uuid,5,2,gen_random_uuid(),'published','Republicação da mesma versão aprovada');
select public.decide_catalog_product(current_setting('test.cp_product')::uuid,5,gen_random_uuid(),'suspended','Suspensão precisa retirar a oferta');
do $$ begin
 if exists(select 1 from public.published_brand_products where product_id=current_setting('test.cp_product')::uuid) then raise exception 'Suspension left public projection';end if;
 if (select revision from public.catalog_publications where product_id=current_setting('test.cp_product')::uuid)<>4 then raise exception 'Withdrawal history missing';end if;
end; $$;
select set_config('request.jwt.claim.sub',current_setting('test.cp_owner'),true);
select public.submit_catalog_product(current_setting('test.cp_product')::uuid,2,gen_random_uuid());
select set_config('request.jwt.claim.sub',current_setting('test.cp_admin'),true);
select public.decide_catalog_product(current_setting('test.cp_product')::uuid,7,gen_random_uuid(),'approved','Nova aprovação após suspensão');
select public.set_catalog_publication(current_setting('test.cp_product')::uuid,8,4,gen_random_uuid(),'published','Publicação após nova aprovação');
select set_config('request.jwt.claim.sub',current_setting('test.cp_owner'),true);
select public.save_brand_product(current_setting('test.cp_product')::uuid,current_setting('test.cp_org')::uuid,2,gen_random_uuid(),'archive',null);
do $$ begin
 if exists(select 1 from public.published_brand_products where product_id=current_setting('test.cp_product')::uuid) then raise exception 'Archive left public projection';end if;
 if (select count(*) from public.catalog_publication_events where product_id=current_setting('test.cp_product')::uuid)<>6 then raise exception 'Publication history incomplete';end if;
end; $$;
reset role;
rollback;
select 'catalog_publication_passed' as result;
