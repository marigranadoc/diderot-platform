-- Use a privileged test session. All rows are isolated and rolled back.
begin;
select set_config('test.wish_a',gen_random_uuid()::text,true),
       set_config('test.wish_b',gen_random_uuid()::text,true),
       set_config('test.wish_shop','wishlist-test-'||substr(gen_random_uuid()::text,1,8),true),
       set_config('test.wish_item',gen_random_uuid()::text,true),
       set_config('test.wish_missing',gen_random_uuid()::text,true);
insert into auth.users (id,aud,role,email,email_confirmed_at,created_at,updated_at)
select setting::uuid,'authenticated','authenticated',setting||'@example.invalid',now(),now(),now()
from (values (current_setting('test.wish_a')), (current_setting('test.wish_b'))) users(setting);
insert into public.creator_shops
  (id,owner_user_id,slug,document,published_document,is_published,published_at,last_request_id,last_payload)
values (
  gen_random_uuid(),current_setting('test.wish_b')::uuid,current_setting('test.wish_shop'),'{}',
  jsonb_build_object('items',jsonb_build_array(jsonb_build_object(
    'id',current_setting('test.wish_item'),'name','Produto fictício','brand','Marca fictícia','price_cents',1000
  )),'posts','[]'::jsonb,'collections','[]'::jsonb),true,now(),gen_random_uuid(),'{}'
);

set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.wish_a'),true);
do $$
declare
  actor uuid := auth.uid();
  first_count integer;
  retry_count integer;
  shop text := current_setting('test.wish_shop');
  item uuid := current_setting('test.wish_item')::uuid;
  missing uuid := current_setting('test.wish_missing')::uuid;
  favorite_key text := 'shop:'||shop||':'||item;
  keys text[] := array['bolsa-oliva',favorite_key,favorite_key,'shop:'||shop||':'||missing];
begin
  insert into public.creator_shop_favorites(user_id,shop_slug,item_id) values (actor,shop,item);
  if public.get_creator_shop_favorites() #>> '{0,name}' is distinct from 'Produto fictício' then
    raise exception 'Published item could not be read';
  end if;
  first_count := public.import_guest_favorites(actor,keys);
  retry_count := public.import_guest_favorites(actor,keys);
  if first_count <> 2 or retry_count <> 2
     or (select count(*) from public.creator_shop_favorites) <> 1
     or (select count(*) from public.favorites) <> 1 then
    raise exception 'Import mismatch: first %, retry %, shop %, catalog %',first_count,retry_count,(select count(*) from public.creator_shop_favorites),(select count(*) from public.favorites);
  end if;
  begin
    insert into public.creator_shop_favorites(user_id,shop_slug,item_id) values (actor,shop,missing);
    raise exception 'Missing item was saved';
  exception when insufficient_privilege then null;
  end;
end
$$;

select set_config('request.jwt.claim.sub',current_setting('test.wish_b'),true);
do $$
declare
  other uuid := current_setting('test.wish_a')::uuid;
begin
  if public.get_creator_shop_favorites() <> '[]'::jsonb
    or exists (select 1 from public.creator_shop_favorites) then
    raise exception 'Favorite leaked across accounts';
  end if;
  delete from public.creator_shop_favorites where user_id=other;
  if found then raise exception 'Another account could delete the favorite'; end if;
  begin
    perform public.import_guest_favorites(other,array['bolsa-oliva']);
    raise exception 'Import accepted another owner';
  exception when insufficient_privilege then null;
  end;
end
$$;

reset role;
update public.creator_shops set is_published=false where slug=current_setting('test.wish_shop');
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.wish_a'),true);
do $$
begin
  if jsonb_array_length(public.get_creator_shop_favorites()) <> 1
    or public.get_creator_shop_favorites() #>> '{0,name}' is not null then
    raise exception 'Withdrawal did not hide item details while preserving the favorite';
  end if;
  delete from public.creator_shop_favorites where user_id=auth.uid();
  if not found then raise exception 'Unavailable item could not be removed'; end if;
end
$$;

reset role;
set local role anon;
do $$
begin
  begin
    perform public.get_creator_shop_favorites();
    raise exception 'Anonymous user can list account favorites';
  exception when insufficient_privilege then null;
  end;
end
$$;
reset role;
select 'creator_shop_wishlist_passed' as result;
rollback;
