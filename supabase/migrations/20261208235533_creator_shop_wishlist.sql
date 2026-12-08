create table public.creator_shop_favorites (
  user_id uuid not null references auth.users(id) on delete cascade,
  shop_slug text not null check (shop_slug ~ '^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$'),
  item_id uuid not null,
  created_at timestamptz not null default now(),
  primary key (user_id, shop_slug, item_id)
);

alter table public.creator_shop_favorites enable row level security;
revoke all on public.creator_shop_favorites from public, anon, authenticated;
grant select, insert, delete on public.creator_shop_favorites to authenticated;

create policy creator_shop_favorites_read_own on public.creator_shop_favorites
  for select to authenticated using ((select auth.uid()) = user_id);

create policy creator_shop_favorites_insert_public_item on public.creator_shop_favorites
  for insert to authenticated with check (
    (select auth.uid()) = user_id and exists (
      select 1
      from jsonb_array_elements(public.get_public_creator_shop(shop_slug) #> '{document,items}') as item
      where item->>'id' = item_id::text and item->>'source_slug' is null
    )
  );

create policy creator_shop_favorites_delete_own on public.creator_shop_favorites
  for delete to authenticated using ((select auth.uid()) = user_id);

-- Resolve only through the same public projection used by a visitor.
-- An unpublished shop, a hidden item or a withdrawn brand offer has no live details.
create function public.get_creator_shop_favorites()
returns jsonb language sql stable security invoker set search_path = '' as $$
  with favorites as materialized (
    select shop_slug, item_id, created_at
    from public.creator_shop_favorites
    where user_id = (select auth.uid())
  ), shops as materialized (
    select shop_slug, public.get_public_creator_shop(shop_slug) #> '{document,items}' as items
    from (select distinct shop_slug from favorites) as addresses
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'shop_slug', f.shop_slug, 'item_id', f.item_id, 'name', item.value->>'name',
    'brand', item.value->>'brand', 'price_cents', item.value->'price_cents'
  ) order by f.created_at desc, f.shop_slug, f.item_id), '[]'::jsonb)
  from favorites f join shops s using (shop_slug)
  left join lateral (
    select value
    from jsonb_array_elements(s.items)
    where value->>'id' = f.item_id::text and value->>'source_slug' is null
    limit 1
  ) item on true
$$;

create function public.import_guest_favorites(p_user_id uuid, p_keys text[])
returns integer language plpgsql security invoker set search_path = '' as $$
declare
  actor uuid := (select auth.uid());
  accepted_catalog integer;
  accepted_shop integer;
begin
  if actor is null or actor is distinct from p_user_id then
    raise exception 'The active account changed' using errcode = '42501';
  end if;
  if p_keys is null or cardinality(p_keys) > 500 then
    raise exception 'Invalid favorite batch' using errcode = '22023';
  end if;

  with eligible as materialized (
    select distinct p.slug
    from unnest(p_keys) as refs(key)
    join public.products p on p.slug = refs.key
    join public.collections c on c.slug = p.collection
    where p.published and c.published
  ), inserted as (
    insert into public.favorites (user_id, product_slug)
    select actor, slug from eligible
    on conflict do nothing
  )
  select count(*) into accepted_catalog from eligible;

  with refs as materialized (
    select distinct split_part(key, ':', 2) as shop_slug, split_part(key, ':', 3) as item_id
    from unnest(p_keys) as batch(key)
    where key ~ '^shop:[a-z0-9][a-z0-9-]{1,48}[a-z0-9]:[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$'
  ), shops as materialized (
    select shop_slug, public.get_public_creator_shop(shop_slug) #> '{document,items}' as items
    from (select distinct shop_slug from refs) as addresses
  ), eligible as materialized (
    select r.shop_slug, r.item_id::uuid as item_id
    from refs r join shops s using (shop_slug)
    where exists (
      select 1 from jsonb_array_elements(s.items) as item
      where item->>'id' = r.item_id and item->>'source_slug' is null
    )
  ), inserted as (
    insert into public.creator_shop_favorites (user_id, shop_slug, item_id)
    select actor, shop_slug, item_id from eligible
    on conflict do nothing
  )
  select count(*) into accepted_shop from eligible;

  return accepted_catalog + accepted_shop;
end;
$$;

revoke all on function public.get_creator_shop_favorites() from public, anon, authenticated;
revoke all on function public.import_guest_favorites(uuid, text[]) from public, anon, authenticated;
grant execute on function public.get_creator_shop_favorites() to authenticated;
grant execute on function public.import_guest_favorites(uuid, text[]) to authenticated;
