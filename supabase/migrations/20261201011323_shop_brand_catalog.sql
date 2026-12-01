-- Compatible shop hierarchy and owned catalog photo overrides. No customer rows are rewritten.
create or replace function diderot_private.check_shop_document(doc jsonb,actor uuid,complete boolean)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare item jsonb; section jsonb; post jsonb; entry jsonb; ids text[]:=array[]::text[]; post_ids text[]:=array[]::text[]; section_ids text[]:=array[]::text[]; navigation_ids text[]:=array[]::text[]; normalized_collections jsonb:='[]'; navigation jsonb;
 normalized_items jsonb:='[]'; clean jsonb; product public.products%rowtype; brand_product public.published_brand_products%rowtype; id_value text; key text; refs jsonb; reference text;
begin
 if jsonb_typeof(doc) is distinct from 'object' or octet_length(doc::text)>1048576 then raise exception 'Invalid shop document' using errcode='22023';end if;
 if not(doc?'sections') then doc:=doc||'{"sections":[{"id":"00000000-0000-4000-8000-000000000001","title":"Minhas escolhas","visible":true}]}'::jsonb;end if;
 perform diderot_private.check_campaign_fields(doc-array['sections','items','collections','posts','social_links'],array['name','bio'],array[]::text[],'{}');
 if char_length(trim(coalesce(doc->>'name',''))) not between 2 and 80 then raise exception 'Shop name required' using errcode='22023';end if;
 foreach key in array array['items','collections','posts','social_links'] loop
  if jsonb_typeof(doc->key) is distinct from 'array' then raise exception 'Invalid shop lists' using errcode='22023';end if;
 end loop;
 if jsonb_array_length(doc->'items')>200 or jsonb_array_length(doc->'collections')>50 or jsonb_array_length(doc->'posts')>100 or jsonb_array_length(doc->'social_links')>10 then raise exception 'Shop list limit exceeded' using errcode='22023';end if;
 if jsonb_typeof(doc->'sections') is distinct from 'array' then raise exception 'Invalid shop sections' using errcode='22023';end if;
 if jsonb_array_length(doc->'sections') not between 1 and 20 then raise exception 'Section limit exceeded' using errcode='22023';end if;
 for navigation in select * from jsonb_array_elements(doc->'sections') loop
  perform diderot_private.check_campaign_fields(navigation,array['id','title'],array['visible'],'{}');
  id_value:=navigation->>'id';
  if id_value is null or id_value !~ '^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$' or id_value=any(navigation_ids) or char_length(trim(coalesce(navigation->>'title',''))) not between 2 and 100 then raise exception 'Invalid shop section' using errcode='22023';end if;
  navigation_ids:=array_append(navigation_ids,id_value);
 end loop;
 for entry in select * from jsonb_array_elements(doc->'social_links') loop
  perform diderot_private.check_campaign_fields(entry,array['label','url'],array[]::text[],'{}');
  if char_length(trim(coalesce(entry->>'label',''))) not between 2 and 40 or (coalesce(entry->>'url','')<>'' and not diderot_private.valid_campaign_reference(entry->>'url')) then raise exception 'Invalid social link' using errcode='22023';end if;
 end loop;
 for item in select * from jsonb_array_elements(doc->'items') loop
  perform diderot_private.check_campaign_fields(item-array['source_slug','image_path','price_cents','brand_product_id','brand_product_revision'],array['id','name','brand','description','url','category'],array['visible','is_affiliate'],'{}');
  id_value:=item->>'id';
  if id_value is null or id_value !~ '^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$' or id_value=any(ids) then raise exception 'Invalid or duplicate product ID' using errcode='22023';end if;
  ids:=array_append(ids,id_value);
  foreach key in array array['source_slug','image_path'] loop
   if item?key and jsonb_typeof(item->key) not in ('string','null') then raise exception 'Invalid product reference' using errcode='22023';end if;
  end loop;
  if item->>'brand_product_id' is not null then
   if item->>'source_slug' is not null then raise exception 'Conflicting catalog references' using errcode='22023';end if;
   select * into brand_product from public.published_brand_products where product_id::text=item->>'brand_product_id' for share;
   if not found then raise exception 'Catalog product unavailable; remove it before saving' using errcode='22023';end if;
   item:=item||jsonb_build_object('brand_product_revision',brand_product.product_revision,'name',brand_product.name,'brand',brand_product.brand,'price_cents',brand_product.price_cents,'category',brand_product.category,'url',brand_product.destination_url,'image_path',brand_product.image_path,'is_affiliate',false);
  elsif item->>'source_slug' is not null then
   select p.* into product from public.products p join public.collections c on c.slug=p.collection where p.slug=item->>'source_slug' and p.published and c.published;
   if not found then raise exception 'Catalog product unavailable' using errcode='22023';end if;
   perform diderot_private.check_shop_media(item->>'image_path',actor,'shop');
   item:=item||jsonb_build_object('name',product.name,'brand',product.brand,'price_cents',round(product.price*100)::integer,'category',product.category,'url','','image_path',item->>'image_path','is_affiliate',false);
  else
   if char_length(trim(coalesce(item->>'name',''))) not between 2 and 120 then raise exception 'Product name required' using errcode='22023';end if;
   if coalesce(item->>'url','')<>'' and not diderot_private.valid_campaign_reference(item->>'url') then raise exception 'Invalid product URL' using errcode='22023';end if;
   if item?'price_cents' and jsonb_typeof(item->'price_cents')<>'null' and (jsonb_typeof(item->'price_cents')<>'number' or (item->>'price_cents')!~ '^[0-9]+$' or (item->>'price_cents')::numeric>100000000) then raise exception 'Invalid product price' using errcode='22023';end if;
   perform diderot_private.check_shop_media(item->>'image_path',actor,'shop');
   if complete and coalesce((item->>'visible')::boolean,true) and (not diderot_private.valid_campaign_reference(item->>'url') or item->>'image_path' is null) then raise exception 'Visible products need an image and HTTPS destination' using errcode='22023';end if;
  end if;
  normalized_items:=normalized_items||jsonb_build_array(item);
 end loop;
 for post in select * from jsonb_array_elements(doc->'posts') loop
  perform diderot_private.check_campaign_fields(post-array['image_path','item_ids'],array['id','title','caption'],array['visible'],'{}');
  id_value:=post->>'id';
  if id_value is null or id_value !~ '^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$' or id_value=any(post_ids) or char_length(trim(coalesce(post->>'title',''))) not between 2 and 120 then raise exception 'Invalid post' using errcode='22023';end if;
  post_ids:=array_append(post_ids,id_value);
  if jsonb_typeof(post->'image_path') not in ('string','null') then raise exception 'Invalid post image' using errcode='22023';end if;
  perform diderot_private.check_shop_media(post->>'image_path',actor,'shop');
  if complete and coalesce((post->>'visible')::boolean,true) and post->>'image_path' is null then raise exception 'Visible posts need an image' using errcode='22023';end if;
  if jsonb_typeof(post->'item_ids') is distinct from 'array' or jsonb_array_length(post->'item_ids')>200 then raise exception 'Invalid post products' using errcode='22023';end if;
  if (select count(distinct x) from jsonb_array_elements(post->'item_ids') x)<>jsonb_array_length(post->'item_ids') then raise exception 'Duplicate post product' using errcode='22023';end if;
  for entry in select * from jsonb_array_elements(post->'item_ids') loop
   if jsonb_typeof(entry)<>'string' or not((entry#>>'{}')=any(ids)) then raise exception 'Post product belongs to another shop or is missing' using errcode='22023';end if;
  end loop;
 end loop;
 for section in select * from jsonb_array_elements(doc->'collections') loop
  section:=jsonb_build_object('section_id',navigation_ids[1],'archived',false)||section;
  perform diderot_private.check_campaign_fields(section-array['item_ids','post_ids'],array['id','title','description','layout','section_id'],array['visible','archived'],'{}');
  if section->>'section_id' is null or not((section->>'section_id')=any(navigation_ids)) then raise exception 'Collection section is missing or belongs to another shop' using errcode='22023';end if;
  id_value:=section->>'id';
  if id_value is null or id_value !~ '^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$' or id_value=any(section_ids) or char_length(trim(coalesce(section->>'title',''))) not between 2 and 100 or coalesce(section->>'layout','') not in ('shelves','editorial','square_posts','vertical_posts','horizontal_posts') then raise exception 'Invalid section' using errcode='22023';end if;
  section_ids:=array_append(section_ids,id_value);
  foreach key in array array['item_ids','post_ids'] loop
   refs:=section->key;
   if jsonb_typeof(refs) is distinct from 'array' or jsonb_array_length(refs)>200 then raise exception 'Invalid section contents' using errcode='22023';end if;
   if (select count(distinct x) from jsonb_array_elements(refs) x)<>jsonb_array_length(refs) then raise exception 'Duplicate section content' using errcode='22023';end if;
   for entry in select * from jsonb_array_elements(refs) loop
    reference:=entry#>>'{}';
    if jsonb_typeof(entry)<>'string' or not(reference=any(case when key='item_ids' then ids else post_ids end)) then raise exception 'Section content belongs to another shop or is missing' using errcode='22023';end if;
   end loop;
  end loop;
  normalized_collections:=normalized_collections||jsonb_build_array(section);
 end loop;
 clean:=jsonb_set(jsonb_set(doc,'{items}',normalized_items),'{collections}',normalized_collections);
 if complete and not exists(select 1 from jsonb_array_elements(clean->'items') x where coalesce((x->>'visible')::boolean,true)) and not exists(select 1 from jsonb_array_elements(clean->'posts') x where coalesce((x->>'visible')::boolean,true)) then raise exception 'Add at least one visible product or post' using errcode='22023';end if;
 return clean;
end; $$;


-- Filter withdrawn canonical products on every public read, including references.
create or replace function diderot_private.get_public_creator_shop(p_slug text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare shop public.creator_shops%rowtype; doc jsonb; items jsonb; ids text[];
begin
 select * into shop from public.creator_shops where slug=p_slug and is_published;
 if not found then return null;end if;
 doc:=shop.published_document;
 select coalesce(jsonb_agg(x),'[]'::jsonb) into items from jsonb_array_elements(doc->'items') x
 where x->>'brand_product_id' is null or exists(select 1 from public.published_brand_products p where p.product_id::text=x->>'brand_product_id' and p.product_revision::text=x->>'brand_product_revision');
 select coalesce(array_agg(x->>'id'),array[]::text[]) into ids from jsonb_array_elements(items) x;
 doc:=jsonb_set(doc,'{items}',items);
 doc:=jsonb_set(doc,'{posts}',(select coalesce(jsonb_agg(jsonb_set(x,'{item_ids}',(select coalesce(jsonb_agg(v),'[]'::jsonb) from jsonb_array_elements(x->'item_ids') v where (v#>>'{}')=any(ids)))),'[]'::jsonb) from jsonb_array_elements(doc->'posts') x));
 doc:=jsonb_set(doc,'{collections}',(select coalesce(jsonb_agg(jsonb_set(x,'{item_ids}',(select coalesce(jsonb_agg(v),'[]'::jsonb) from jsonb_array_elements(x->'item_ids') v where (v#>>'{}')=any(ids)))),'[]'::jsonb) from jsonb_array_elements(doc->'collections') x));
 return jsonb_build_object('slug',shop.slug,'document',doc,'published_at',shop.published_at);
end; $$;

-- A shop snapshot must not keep a withdrawn brand image publicly readable.
create or replace function diderot_private.shop_media_public(path text)
returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.creator_shop_public_media m join public.creator_shops s on s.id=m.shop_id
 where m.object_path=path and s.is_published and
 (path !~ '/brand/' or exists(select 1 from public.published_brand_products p where p.image_path=path)))
$$;
