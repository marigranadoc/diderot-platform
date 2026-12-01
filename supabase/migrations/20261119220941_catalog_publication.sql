-- Public data is a projection, never the private brand document or review history.
create table public.catalog_publications (
 product_id uuid primary key references public.brand_products(id),
 organization_id uuid not null references public.organizations(id),
 review_revision integer not null,
 revision integer not null check(revision>0),
 status text not null check(status in ('published','withdrawn')),
 reason text not null,
 updated_at timestamptz not null default now()
);
create table public.catalog_publication_events (
 id uuid primary key default gen_random_uuid(),
 product_id uuid not null references public.brand_products(id),
 organization_id uuid not null references public.organizations(id),
 revision integer not null,
 actor_id uuid references auth.users(id),
 action text not null check(action in ('published','withdrawn')),
 reason text not null,
 request_id uuid,
 request_payload jsonb,
 created_at timestamptz not null default now(),
 unique(product_id,revision),unique(product_id,request_id)
);
create table public.published_brand_products (
 product_id uuid primary key references public.brand_products(id),
 brand text not null,
 product_revision integer not null,
 review_revision integer not null,
 name text not null,description text not null,category text not null,
 price_cents integer,currency text not null,
 destination_url text not null,image_path text not null,
 variants text[] not null,availability text not null,
 published_at timestamptz not null default now()
);
alter table public.catalog_publications enable row level security;
alter table public.catalog_publication_events enable row level security;
alter table public.published_brand_products enable row level security;
revoke all on public.catalog_publications,public.catalog_publication_events,public.published_brand_products from anon,authenticated;
grant select on public.catalog_publications,public.catalog_publication_events to authenticated;
grant select on public.published_brand_products to anon,authenticated;
create policy publication_read on public.catalog_publications for select to authenticated using (
 diderot_private.can_review_catalog() or exists(select 1 from public.organizations o where o.id=organization_id)
);
create policy publication_event_read on public.catalog_publication_events for select to authenticated using (
 diderot_private.can_review_catalog() or exists(select 1 from public.organizations o where o.id=organization_id)
);
create policy published_catalog_read on public.published_brand_products for select to anon,authenticated using(true);

create function diderot_private.valid_catalog_destination(value text)
returns boolean language sql immutable set search_path='' as $$
 select coalesce(value ~ '^https://([a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}(:443)?([/?#][^[:space:]]*)?$'
 and lower(substring(value from '^https://([^/:?#]+)')) !~ '(^|\.)(localhost|invalid|test|example|example\.com|example\.org|example\.net)$',false)
$$;
revoke all on function diderot_private.valid_catalog_destination(text) from public;

create function diderot_private.set_catalog_publication(p_product uuid,p_review_revision integer,p_revision integer,p_request uuid,p_action text,p_reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); product public.brand_products%rowtype; review public.catalog_product_reviews%rowtype;
 state public.catalog_publications%rowtype; receipt public.catalog_publication_events%rowtype;
 payload jsonb; decision_reason text:=trim(coalesce(p_reason,'')); next_revision integer;
begin
 perform 1 from diderot_private.platform_administrators r join auth.users u on u.id=r.user_id
 where r.user_id=actor and r.enabled and u.email_confirmed_at is not null for share of r;
 if not found then raise exception 'Catalog reviewer required' using errcode='42501';end if;
 if p_product is null or p_review_revision is null or p_revision is null or p_revision<0 or p_request is null or p_action is null or p_action not in ('published','withdrawn') or char_length(decision_reason) not between 10 and 2000 then raise exception 'Publication and reason required' using errcode='22023';end if;
 select * into product from public.brand_products where id=p_product for update;
 if not found then raise exception 'Product unavailable' using errcode='22023';end if;
 if p_action='published' and (exists(select 1 from public.organizations where id=product.organization_id and owner_user_id=actor) or exists(select 1 from public.organization_members where organization_id=product.organization_id and user_id=actor)) then raise exception 'Reviewer cannot publish own organization' using errcode='42501';end if;
 payload:=jsonb_build_object('review_revision',p_review_revision,'revision',p_revision,'action',p_action,'reason',decision_reason);
 select * into receipt from public.catalog_publication_events where product_id=p_product and request_id=p_request;
 if found then
  if receipt.actor_id is distinct from actor or receipt.request_payload<>payload then raise exception 'Request already used' using errcode='22023';end if;
  return jsonb_build_object('product_id',p_product,'revision',receipt.revision,'status',receipt.action);
 end if;
 select * into state from public.catalog_publications where product_id=p_product for update;
 if coalesce(state.revision,0)<>p_revision then raise exception 'Publication changed' using errcode='40001';end if;
 select * into review from public.catalog_product_reviews where product_id=p_product for update;
 if not found or review.revision<>p_review_revision then raise exception 'Review changed' using errcode='40001';end if;
 if p_action='published' then
  if review.status<>'approved' or review.product_revision<>product.revision or product.status<>'draft' or state.status='published' then raise exception 'Current approval required' using errcode='22023';end if;
  if not diderot_private.valid_catalog_destination(product.destination_url) or product.image_path is null then raise exception 'Public image and commercial HTTPS destination required' using errcode='22023';end if;
  perform diderot_private.check_shop_media(product.image_path,product.created_by,'brand');
  insert into public.published_brand_products(product_id,brand,product_revision,review_revision,name,description,category,price_cents,currency,destination_url,image_path,variants,availability)
  values(product.id,review.organization_name,product.revision,review.revision,product.name,product.description,product.category,product.price_cents,product.currency,product.destination_url,product.image_path,product.variants,product.availability);
 else
  if state.status is distinct from 'published' then raise exception 'Product is not published' using errcode='22023';end if;
  delete from public.published_brand_products where product_id=p_product;
 end if;
 next_revision:=p_revision+1;
 insert into public.catalog_publications(product_id,organization_id,review_revision,revision,status,reason)
 values(p_product,product.organization_id,review.revision,next_revision,p_action,decision_reason)
 on conflict(product_id) do update set review_revision=excluded.review_revision,revision=excluded.revision,status=excluded.status,reason=excluded.reason,updated_at=now();
 insert into public.catalog_publication_events(product_id,organization_id,revision,actor_id,action,reason,request_id,request_payload)
 values(p_product,product.organization_id,next_revision,actor,p_action,decision_reason,p_request,payload);
 return jsonb_build_object('product_id',p_product,'revision',next_revision,'status',p_action);
end; $$;
create function public.set_catalog_publication(p_product uuid,p_review_revision integer,p_revision integer,p_request uuid,p_action text,p_reason text)
returns jsonb language sql security invoker set search_path='' as $$select diderot_private.set_catalog_publication(p_product,p_review_revision,p_revision,p_request,p_action,p_reason)$$;
revoke all on function public.set_catalog_publication(uuid,integer,integer,uuid,text,text),diderot_private.set_catalog_publication(uuid,integer,integer,uuid,text,text) from public,anon;
grant execute on function public.set_catalog_publication(uuid,integer,integer,uuid,text,text),diderot_private.set_catalog_publication(uuid,integer,integer,uuid,text,text) to authenticated;

-- Editing, archiving or suspending invalidates publication in the same transaction.
create function diderot_private.withdraw_changed_catalog_review()
returns trigger language plpgsql security definer set search_path='' as $$
declare state public.catalog_publications%rowtype;
begin
 if new.status='approved' and new.revision=old.revision then return new;end if;
 delete from public.published_brand_products where product_id=new.product_id;
 update public.catalog_publications set status='withdrawn',revision=revision+1,reason='Retirado automaticamente: a revisão aprovada foi alterada.',updated_at=now()
 where product_id=new.product_id and status='published' returning * into state;
 if found then
  insert into public.catalog_publication_events(product_id,organization_id,revision,actor_id,action,reason)
  values(state.product_id,state.organization_id,state.revision,auth.uid(),'withdrawn',state.reason);
 end if;
 return new;
end; $$;
revoke all on function diderot_private.withdraw_changed_catalog_review() from public,anon,authenticated;
create trigger withdraw_changed_catalog_review after update on public.catalog_product_reviews for each row execute function diderot_private.withdraw_changed_catalog_review();

create function diderot_private.published_catalog_media_readable(path text)
returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.published_brand_products where image_path=path)
$$;
revoke all on function diderot_private.published_catalog_media_readable(text) from public;
grant execute on function diderot_private.published_catalog_media_readable(text) to anon,authenticated;
create policy published_catalog_media_select on storage.objects for select to anon,authenticated using(bucket_id='diderot-media' and diderot_private.published_catalog_media_readable(name));
create index published_brand_products_order on public.published_brand_products(published_at,product_id);
create index published_brand_products_media on public.published_brand_products(image_path);
create index catalog_publications_org on public.catalog_publications(organization_id);
create index catalog_publication_events_org on public.catalog_publication_events(organization_id);
