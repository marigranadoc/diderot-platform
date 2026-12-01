begin;
select set_config('test.cr_owner',gen_random_uuid()::text,true),set_config('test.cr_other',gen_random_uuid()::text,true),set_config('test.cr_admin',gen_random_uuid()::text,true),set_config('test.cr_member',gen_random_uuid()::text,true),set_config('test.cr_unconfirmed',gen_random_uuid()::text,true),set_config('test.cr_product',gen_random_uuid()::text,true);
insert into auth.users(id,aud,role,email,email_confirmed_at,raw_user_meta_data,created_at,updated_at)
select current_setting(key)::uuid,'authenticated','authenticated',current_setting(key)||'@example.invalid',case when key<>'test.cr_unconfirmed' then now() end,'{"role":"admin"}',now(),now() from unnest(array['test.cr_owner','test.cr_other','test.cr_admin','test.cr_member','test.cr_unconfirmed']) key;
insert into diderot_private.platform_administrators(user_id) values(current_setting('test.cr_admin')::uuid),(current_setting('test.cr_unconfirmed')::uuid);
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.cr_owner'),true);
insert into public.organizations(name) values('Review fixture brand');
select set_config('test.cr_org',(select id::text from public.organizations where owner_user_id=auth.uid()),true);
select set_config('test.cr_photo',auth.uid()::text||'/brand/'||gen_random_uuid()::text||'.png',true);
insert into storage.objects(bucket_id,name,owner_id,metadata) values('diderot-media',current_setting('test.cr_photo'),auth.uid()::text,'{"mimetype":"image/png"}');
select public.save_brand_product(current_setting('test.cr_product')::uuid,current_setting('test.cr_org')::uuid,0,gen_random_uuid(),'save',jsonb_build_object('name','Produto de revisão','description','Descrição suficiente para revisão','category','Moda','destination_url','https://example.invalid/product','image_path',current_setting('test.cr_photo'),'variants','[]'::jsonb));
select set_config('request.jwt.claim.sub',current_setting('test.cr_admin'),true);
do $$ begin
 if diderot_private.catalog_review_media_readable(current_setting('test.cr_photo')) then raise exception 'Reviewer read unsubmitted photo';end if;
end; $$;
select set_config('request.jwt.claim.sub',current_setting('test.cr_owner'),true);
do $$ declare product uuid:=current_setting('test.cr_product')::uuid; request uuid:=gen_random_uuid(); begin
 if public.can_review_catalog() then raise exception 'Metadata promoted owner';end if;
 begin insert into diderot_private.platform_administrators(user_id) values(auth.uid());raise exception 'Self grant allowed';exception when insufficient_privilege then null;end;
 begin perform public.decide_catalog_product(product,1,gen_random_uuid(),'approved','Valid reason text');raise exception 'Owner decided';exception when insufficient_privilege then null;end;
 perform public.submit_catalog_product(product,1,request);perform public.submit_catalog_product(product,1,request);
 if (select count(*) from public.catalog_product_review_events where product_id=product)<>1 then raise exception 'Submission duplicated';end if;
 begin perform public.submit_catalog_product(product,2,request);raise exception 'Changed receipt accepted';exception when invalid_parameter_value then null;end;
 begin perform public.submit_catalog_product(product,1,gen_random_uuid());raise exception 'Pending resubmitted';exception when invalid_parameter_value then null;end;
 begin update public.catalog_product_reviews set status='approved' where product_id=product;raise exception 'Direct decision allowed';exception when insufficient_privilege then null;end;
end; $$;
reset role;
insert into public.organization_members(organization_id,user_id,role) values(current_setting('test.cr_org')::uuid,current_setting('test.cr_member')::uuid,'member');
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.cr_member'),true);
do $$ begin
 if (select count(*) from public.catalog_product_reviews where product_id=current_setting('test.cr_product')::uuid)<>1 then raise exception 'Member cannot read status';end if;
 begin perform public.submit_catalog_product(current_setting('test.cr_product')::uuid,1,gen_random_uuid());raise exception 'Member submitted';exception when insufficient_privilege then null;end;
end; $$;
select set_config('request.jwt.claim.sub',current_setting('test.cr_other'),true);
do $$ begin
 if exists(select 1 from public.catalog_product_reviews where product_id=current_setting('test.cr_product')::uuid) or exists(select 1 from public.catalog_product_review_events where product_id=current_setting('test.cr_product')::uuid) then raise exception 'Foreign organization read review';end if;
 if diderot_private.catalog_review_media_readable(current_setting('test.cr_photo')) then raise exception 'Foreign photo readable';end if;
 begin perform public.submit_catalog_product(current_setting('test.cr_product')::uuid,1,gen_random_uuid());raise exception 'Foreign submission allowed';exception when insufficient_privilege then null;end;
end; $$;
select set_config('request.jwt.claim.sub',current_setting('test.cr_unconfirmed'),true);
do $$ begin
 if public.can_review_catalog() then raise exception 'Unconfirmed reviewer accepted';end if;
 begin perform public.decide_catalog_product(current_setting('test.cr_product')::uuid,1,gen_random_uuid(),'approved','Valid reason text');raise exception 'Unconfirmed decision accepted';exception when insufficient_privilege then null;end;
end; $$;
select set_config('request.jwt.claim.sub',current_setting('test.cr_admin'),true);
reset role;
insert into public.organization_members(organization_id,user_id,role) values(current_setting('test.cr_org')::uuid,current_setting('test.cr_admin')::uuid,'member');
set local role authenticated;
do $$ begin
 begin perform public.decide_catalog_product(current_setting('test.cr_product')::uuid,1,gen_random_uuid(),'approved','Motivo de aprovação válido');raise exception 'Reviewer decided own organization';exception when insufficient_privilege then null;end;
end; $$;
reset role;
delete from public.organization_members where organization_id=current_setting('test.cr_org')::uuid and user_id=current_setting('test.cr_admin')::uuid;
set local role authenticated;
do $$ declare product uuid:=current_setting('test.cr_product')::uuid; request uuid:=gen_random_uuid(); begin
 if not public.can_review_catalog() then raise exception 'Reviewer missing access';end if;
 if not diderot_private.catalog_review_media_readable(current_setting('test.cr_photo')) then raise exception 'Submitted photo unreadable';end if;
 if exists(select 1 from public.brand_products where id=product) then raise exception 'Reviewer got private product access';end if;
 begin perform public.decide_catalog_product(product,1,gen_random_uuid(),'approved','short');raise exception 'Short reason accepted';exception when invalid_parameter_value then null;end;
 perform public.decide_catalog_product(product,1,request,'rejected','A descrição precisa de ajuste');perform public.decide_catalog_product(product,1,request,'rejected','A descrição precisa de ajuste');
 if (select count(*) from public.catalog_product_review_events where product_id=product)<>2 then raise exception 'Decision duplicated';end if;
 begin perform public.decide_catalog_product(product,1,request,'approved','Alterei a minha decisão');raise exception 'Reused receipt accepted';exception when invalid_parameter_value then null;end;
 begin perform public.decide_catalog_product(product,1,gen_random_uuid(),'approved','Motivo de aprovação válido');raise exception 'Stale decision accepted';exception when serialization_failure then null;end;
end; $$;
select set_config('request.jwt.claim.sub',current_setting('test.cr_owner'),true);
select public.submit_catalog_product(current_setting('test.cr_product')::uuid,1,gen_random_uuid());
select set_config('request.jwt.claim.sub',current_setting('test.cr_admin'),true);
select public.decide_catalog_product(current_setting('test.cr_product')::uuid,3,gen_random_uuid(),'approved','Todos os campos foram revisados');
select public.decide_catalog_product(current_setting('test.cr_product')::uuid,4,gen_random_uuid(),'suspended','Suspensão para revisão adicional');
select set_config('request.jwt.claim.sub',current_setting('test.cr_owner'),true);
select public.submit_catalog_product(current_setting('test.cr_product')::uuid,1,gen_random_uuid());
select public.save_brand_product(current_setting('test.cr_product')::uuid,current_setting('test.cr_org')::uuid,1,gen_random_uuid(),'archive',null);
select set_config('request.jwt.claim.sub',current_setting('test.cr_admin'),true);
do $$ declare product uuid:=current_setting('test.cr_product')::uuid; begin
 if (select status from public.catalog_product_reviews where product_id=product)<>'invalidated' then raise exception 'Archive kept approval';end if;
 if diderot_private.catalog_review_media_readable(current_setting('test.cr_photo')) then raise exception 'Invalidated media still readable';end if;
 begin perform public.decide_catalog_product(product,6,gen_random_uuid(),'approved','Motivo de aprovação válido');raise exception 'Old version approved';exception when serialization_failure then null;end;
 if (select count(*) from public.catalog_product_review_events where product_id=product)<>7 then raise exception 'Missing history';end if;
end; $$;
reset role;
update diderot_private.platform_administrators set enabled=false where user_id=current_setting('test.cr_admin')::uuid;
set local role authenticated;
do $$ begin
 if public.can_review_catalog() then raise exception 'Revoked grant cached';end if;
 if exists(select 1 from public.catalog_product_reviews where product_id=current_setting('test.cr_product')::uuid) then raise exception 'Revoked reviewer reads queue';end if;
 begin perform public.decide_catalog_product(current_setting('test.cr_product')::uuid,7,gen_random_uuid(),'approved','Valid reason text');raise exception 'Revoked reviewer decided';exception when insufficient_privilege then null;end;
end; $$;
reset role;
set local role anon;
do $$ begin
 begin perform public.can_review_catalog();raise exception 'Anonymous role checked capability';exception when insufficient_privilege then null;end;
 begin perform 1 from public.catalog_product_reviews;raise exception 'Anonymous review access';exception when insufficient_privilege then null;end;
end; $$;
reset role;
rollback;
select 'catalog_product_reviews_passed' as result;
