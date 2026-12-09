-- Privileged connection. The isolated users, shop and events are rolled back.
begin;
select set_config('test.affiliate_owner', gen_random_uuid()::text, true),
       set_config('test.affiliate_shop_id', gen_random_uuid()::text, true),
       set_config('test.affiliate_shop', 'affiliate-test-'||substr(gen_random_uuid()::text,1,8), true),
       set_config('test.affiliate_item', gen_random_uuid()::text, true),
       set_config('test.affiliate_regular', gen_random_uuid()::text, true),
       set_config('test.affiliate_invalid', gen_random_uuid()::text, true);

insert into auth.users(id,aud,role,email,email_confirmed_at,created_at,updated_at)
values (current_setting('test.affiliate_owner')::uuid,'authenticated','authenticated',
        current_setting('test.affiliate_owner')||'@example.invalid',now(),now(),now());

insert into public.creator_shops
  (id,owner_user_id,slug,document,published_document,is_published,published_at,last_request_id,last_payload)
values (
  current_setting('test.affiliate_shop_id')::uuid, current_setting('test.affiliate_owner')::uuid,
  current_setting('test.affiliate_shop'), '{}',
  jsonb_build_object('items',jsonb_build_array(
    jsonb_build_object('id',current_setting('test.affiliate_item'),'is_affiliate',true,'url','https://www.shopdiderot.com/produto/bolsa-oliva?ref=teste'),
    jsonb_build_object('id',current_setting('test.affiliate_regular'),'is_affiliate',false,'url','https://www.shopdiderot.com/produto/vaso-organico'),
    jsonb_build_object('id',current_setting('test.affiliate_invalid'),'is_affiliate',true,'url','https://www.shopdiderot.com:99999/produto/teste')
  ),'posts','[]'::jsonb,'collections','[]'::jsonb),true,now(),gen_random_uuid(),'{}'
);

set local role anon;
do $$
declare
  slug text := current_setting('test.affiliate_shop');
  item uuid := current_setting('test.affiliate_item')::uuid;
begin
  if public.record_affiliate_click(slug,item) is distinct from 'https://www.shopdiderot.com/produto/bolsa-oliva?ref=teste' then
    raise exception 'Published affiliate destination did not resolve';
  end if;
  if public.record_affiliate_click(slug,current_setting('test.affiliate_regular')::uuid) is not null
    or public.record_affiliate_click(slug,current_setting('test.affiliate_invalid')::uuid) is not null
    or public.record_affiliate_click(slug,gen_random_uuid()) is not null
    or public.record_affiliate_click('affiliate-shop-not-found',item) is not null then
    raise exception 'Noneligible item returned a redirect';
  end if;
  begin
    perform * from diderot_private.affiliate_clicks;
    raise exception 'Anonymous can read tracking rows directly';
  exception when insufficient_privilege then null;
  end;
end;
$$;
reset role;

do $$
begin
  if (select count(*) from diderot_private.affiliate_clicks where shop_id=current_setting('test.affiliate_shop_id')::uuid) <> 1
    or not exists (
      select 1 from diderot_private.affiliate_clicks
      where shop_id=current_setting('test.affiliate_shop_id')::uuid
        and creator_user_id=current_setting('test.affiliate_owner')::uuid
        and item_id=current_setting('test.affiliate_item')::uuid
    ) then raise exception 'Click attribution or count did not match'; end if;
end;
$$;

update public.creator_shops set is_published=false where id=current_setting('test.affiliate_shop_id')::uuid;
set local role authenticated;
do $$
begin
  if public.record_affiliate_click(current_setting('test.affiliate_shop'),current_setting('test.affiliate_item')::uuid) is not null then
    raise exception 'Unpublished shop returned a redirect';
  end if;
  begin
    insert into diderot_private.affiliate_clicks (shop_id,creator_user_id,item_id)
    values (current_setting('test.affiliate_shop_id')::uuid,current_setting('test.affiliate_owner')::uuid,current_setting('test.affiliate_item')::uuid);
    raise exception 'Signed-in user can forge a tracking row';
  exception when insufficient_privilege then null;
  end;
end;
$$;
reset role;
select 'affiliate_clicks_passed' as result;
rollback;
