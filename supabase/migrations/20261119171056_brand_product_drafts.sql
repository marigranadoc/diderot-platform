-- Private brand catalog foundation. Public catalog/moderation remain separate.
create table public.brand_products (
 id uuid primary key,
 organization_id uuid not null references public.organizations(id) on delete cascade,
 name text not null check(char_length(trim(name)) between 2 and 120),
 description text not null default '' check(char_length(description)<=4000),
 category text not null check(category in ('Moda','Beleza','Casa')),
 sku text not null default '' check(char_length(sku)<=80),
 price_cents integer check(price_cents between 0 and 100000000),
 currency text not null default 'BRL' check(currency='BRL'),
 destination_url text not null default '' check(destination_url='' or (char_length(destination_url)<=2000 and destination_url ~ '^https://[^/?#[:space:]@]+([/?#][^[:space:]]*)?$')),
 image_path text,
 variants text[] not null default '{}' check(cardinality(variants)<=30),
 availability text not null default 'on_request' check(availability in ('available','unavailable','on_request')),
 status text not null default 'draft' check(status in ('draft','archived')),
 revision integer not null default 1 check(revision>0),
 created_by uuid references auth.users(id) on delete set null,
 updated_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index brand_products_org_updated_idx on public.brand_products(organization_id,updated_at desc,id);
create unique index brand_products_org_sku_idx on public.brand_products(organization_id,lower(sku)) where sku<>'';
create table public.brand_product_events (
 product_id uuid not null references public.brand_products(id) on delete cascade,
 organization_id uuid not null references public.organizations(id) on delete cascade,
 revision integer not null,
 actor_id uuid references auth.users(id) on delete set null,
 action text not null check(action in ('created','updated','archived','restored')),
 request_id uuid not null,
 request_payload jsonb not null,
 document jsonb not null,
 created_at timestamptz not null default now(),
 primary key(product_id,revision),
 unique(product_id,request_id)
);
create index brand_product_events_org_idx on public.brand_product_events(organization_id,created_at desc);
alter table public.brand_products enable row level security;
alter table public.brand_product_events enable row level security;
revoke all on public.brand_products,public.brand_product_events from public,anon,authenticated;
grant select on public.brand_products,public.brand_product_events to authenticated;
create policy brand_products_read_linked on public.brand_products for select to authenticated
 using(organization_id in (select id from public.organizations));
create policy brand_product_events_read_linked on public.brand_product_events for select to authenticated
 using(organization_id in (select id from public.organizations));

-- Same guarded private-function pattern as organization/shop mutations. No direct table writes.
create function diderot_private.save_brand_product(p_id uuid,p_organization uuid,p_revision integer,p_request uuid,p_action text,p_document jsonb)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare actor uuid:=auth.uid(); old public.brand_products%rowtype; saved public.brand_products%rowtype;
 receipt public.brand_product_events%rowtype; request_body jsonb; doc jsonb; entry jsonb; key text;
 item_name text; item_description text; item_category text; item_sku text; item_url text; item_image text;
 item_price integer; item_variants text[]:='{}'; item_availability text; next_status text; event_action text;
begin
 if actor is null or not exists(select 1 from auth.users where id=actor and email_confirmed_at is not null) then raise exception 'Confirmed account required' using errcode='42501';end if;
 if p_id is null or p_organization is null or p_request is null or p_revision is null or p_revision<0 or p_action is null or p_action not in ('save','archive','restore') then raise exception 'Invalid request' using errcode='22023';end if;
 if p_document is not null and octet_length(p_document::text)>65536 then raise exception 'Product too large' using errcode='22023';end if;
 perform 1 from public.organizations where id=p_organization and owner_user_id=actor for update;
 if not found then raise exception 'Organization owner required' using errcode='42501';end if;
 select * into old from public.brand_products where id=p_id for update;
 if found and old.organization_id<>p_organization then raise exception 'Product unavailable' using errcode='42501';end if;
 request_body:=jsonb_build_object('organization',p_organization,'revision',p_revision,'action',p_action,'document',p_document);
 select * into receipt from public.brand_product_events where product_id=p_id and request_id=p_request;
 if found then
  if receipt.request_payload<>request_body then raise exception 'Request already used' using errcode='22023';end if;
  return jsonb_build_object('id',p_id,'revision',receipt.revision);
 end if;
 if (old.id is null and p_revision<>0) or (old.id is not null and old.revision<>p_revision) then raise exception 'Product changed in another session' using errcode='40001';end if;
 if p_action='save' then
  if p_document is null or jsonb_typeof(p_document)<>'object' or p_document-array['name','description','category','sku','price_cents','destination_url','image_path','variants','availability']<>'{}'::jsonb then raise exception 'Invalid fields' using errcode='22023';end if;
  foreach key in array array['name','description','category','sku','destination_url','availability'] loop
   if p_document?key and jsonb_typeof(p_document->key)<>'string' then raise exception 'Invalid field type' using errcode='22023';end if;
  end loop;
  item_name:=trim(coalesce(p_document->>'name',''));item_description:=trim(coalesce(p_document->>'description',''));
  item_category:=p_document->>'category';item_sku:=trim(coalesce(p_document->>'sku',''));item_url:=trim(coalesce(p_document->>'destination_url',''));item_image:=p_document->>'image_path';item_availability:=coalesce(p_document->>'availability','on_request');
  if char_length(item_name) not between 2 and 120 or char_length(item_description)>4000 or item_category is null or item_category not in ('Moda','Beleza','Casa') or char_length(item_sku)>80 or char_length(item_url)>2000 or (item_url<>'' and item_url !~ '^https://[^/?#[:space:]@]+([/?#][^[:space:]]*)?$') or item_availability not in ('available','unavailable','on_request') then raise exception 'Invalid product fields' using errcode='22023';end if;
  if p_document?'image_path' and jsonb_typeof(p_document->'image_path') not in ('string','null') then raise exception 'Invalid image' using errcode='22023';end if;
  if item_image is not null then perform diderot_private.check_shop_media(item_image,actor,'brand');end if;
  if p_document->>'price_cents' is not null then
   if jsonb_typeof(p_document->'price_cents')<>'number' or (p_document->>'price_cents')::numeric not between 0 and 100000000 or trunc((p_document->>'price_cents')::numeric)<>(p_document->>'price_cents')::numeric then raise exception 'Invalid price' using errcode='22023';end if;
   item_price:=(p_document->>'price_cents')::integer;
  end if;
  if p_document?'variants' then
   if jsonb_typeof(p_document->'variants')<>'array' or jsonb_array_length(p_document->'variants')>30 then raise exception 'Invalid variants' using errcode='22023';end if;
   for entry in select value from jsonb_array_elements(p_document->'variants') loop
    if jsonb_typeof(entry)<>'string' or char_length(trim(entry#>>'{}')) not between 1 and 80 or lower(trim(entry#>>'{}')) in (select lower(v) from unnest(item_variants) v) then raise exception 'Invalid or duplicate variant' using errcode='22023';end if;
    item_variants:=array_append(item_variants,trim(entry#>>'{}'));
   end loop;
  end if;
  next_status:=coalesce(old.status,'draft');event_action:=case when old.id is null then 'created' else 'updated' end;
 else
  if old.id is null or p_document is not null then raise exception 'Product unavailable' using errcode='22023';end if;
  if (p_action='archive' and old.status<>'draft') or (p_action='restore' and old.status<>'archived') then raise exception 'Invalid transition' using errcode='22023';end if;
  item_name:=old.name;item_description:=old.description;item_category:=old.category;item_sku:=old.sku;item_url:=old.destination_url;item_image:=old.image_path;item_price:=old.price_cents;item_variants:=old.variants;item_availability:=old.availability;
  next_status:=case when p_action='archive' then 'archived' else 'draft' end;event_action:=case when p_action='archive' then 'archived' else 'restored' end;
 end if;
 insert into public.brand_products(id,organization_id,name,description,category,sku,price_cents,destination_url,image_path,variants,availability,status,revision,created_by,updated_by)
 values(p_id,p_organization,item_name,item_description,item_category,item_sku,item_price,item_url,item_image,item_variants,item_availability,next_status,1,actor,actor)
 on conflict(id) do update set name=excluded.name,description=excluded.description,category=excluded.category,sku=excluded.sku,price_cents=excluded.price_cents,destination_url=excluded.destination_url,image_path=excluded.image_path,variants=excluded.variants,availability=excluded.availability,status=excluded.status,revision=brand_products.revision+1,updated_by=actor,updated_at=now()
 returning * into saved;
 doc:=jsonb_build_object('name',saved.name,'description',saved.description,'category',saved.category,'sku',saved.sku,'price_cents',saved.price_cents,'destination_url',saved.destination_url,'image_path',saved.image_path,'variants',saved.variants,'availability',saved.availability,'status',saved.status);
 insert into public.brand_product_events(product_id,organization_id,revision,actor_id,action,request_id,request_payload,document)
 values(saved.id,p_organization,saved.revision,actor,event_action,p_request,request_body,doc);
 return jsonb_build_object('id',saved.id,'revision',saved.revision);
end; $$;
revoke all on function diderot_private.save_brand_product(uuid,uuid,integer,uuid,text,jsonb) from public,anon,authenticated;
grant execute on function diderot_private.save_brand_product(uuid,uuid,integer,uuid,text,jsonb) to authenticated;
create function public.save_brand_product(p_id uuid,p_organization uuid,p_revision integer,p_request uuid,p_action text,p_document jsonb)
returns jsonb language sql security invoker set search_path=''
as $$ select diderot_private.save_brand_product(p_id,p_organization,p_revision,p_request,p_action,p_document); $$;
revoke all on function public.save_brand_product(uuid,uuid,integer,uuid,text,jsonb) from public,anon,authenticated;
grant execute on function public.save_brand_product(uuid,uuid,integer,uuid,text,jsonb) to authenticated;
