create table diderot_private.affiliate_clicks (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.creator_shops(id) on delete cascade,
  creator_user_id uuid not null references auth.users(id) on delete cascade,
  item_id uuid not null,
  clicked_at timestamptz not null default now()
);

alter table diderot_private.affiliate_clicks enable row level security;
revoke all on diderot_private.affiliate_clicks from public, anon, authenticated;
create index affiliate_clicks_shop_item_idx on diderot_private.affiliate_clicks (shop_id, item_id, clicked_at);
create index affiliate_clicks_creator_idx on diderot_private.affiliate_clicks (creator_user_id);

create function diderot_private.record_affiliate_click(p_shop_slug text, p_item_id uuid)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare
  shop_id uuid;
  creator_id uuid;
  destination text;
  host_name text;
  port_number text;
begin
  if p_item_id is null or p_shop_slug is null or p_shop_slug !~ '^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$' then
    return null;
  end if;

  select shop.id, shop.owner_user_id into shop_id, creator_id
  from public.creator_shops shop
  where shop.slug = p_shop_slug and shop.is_published
  for share;
  if not found then return null; end if;

  select item->>'url' into destination
  from jsonb_array_elements(diderot_private.get_public_creator_shop(p_shop_slug) #> '{document,items}') as item
  where item->>'id' = p_item_id::text
    and item->'is_affiliate' = 'true'::jsonb
    and item->>'source_slug' is null
    and item->>'brand_product_id' is null
  limit 1;

  if not diderot_private.valid_campaign_reference(destination)
    or destination ~ '[[:cntrl:]]' or position(chr(92) in destination) > 0 then
    return null;
  end if;

  -- Accept HTTPS retail domains and reject ambiguous authorities and local addresses.
  host_name := lower(substring(destination from '^https://([^:/?#]+)'));
  port_number := substring(destination from '^https://[^:/?#]+:([0-9]+)');
  if host_name is null
    or host_name !~ '^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]([a-z0-9-]{0,61}[a-z0-9])?$'
    or char_length(host_name) > 253
    or host_name ~ '\.(local|localhost|invalid|test)$'
    or (port_number is not null and port_number::integer not between 1 and 65535)
    or destination ~* '^https://((www\.)?shopdiderot\.com|diderot-platform[^./:]*\.vercel\.app)(:[0-9]+)?/ir(/|[?#]|$)' then
    return null;
  end if;

  insert into diderot_private.affiliate_clicks (shop_id, creator_user_id, item_id)
  values (shop_id, creator_id, p_item_id);

  return destination;
end;
$$;

create function public.record_affiliate_click(p_shop_slug text, p_item_id uuid)
returns text language sql volatile security invoker set search_path = '' as $$
  select diderot_private.record_affiliate_click(p_shop_slug, p_item_id)
$$;

revoke all on function diderot_private.record_affiliate_click(text, uuid) from public, anon, authenticated;
revoke all on function public.record_affiliate_click(text, uuid) from public, anon, authenticated;
grant execute on function diderot_private.record_affiliate_click(text, uuid) to anon, authenticated;
grant execute on function public.record_affiliate_click(text, uuid) to anon, authenticated;
