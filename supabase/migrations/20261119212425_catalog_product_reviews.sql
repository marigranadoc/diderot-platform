-- Explicit catalog-review capability, not an account preference or editable JWT metadata.
-- No real user is granted this capability by this migration.
create table diderot_private.platform_administrators (
 user_id uuid primary key references auth.users(id) on delete cascade,
 admin_role text not null default 'catalog_reviewer' check(admin_role in ('general','catalog_reviewer')),
 enabled boolean not null default true,
 granted_at timestamptz not null default now()
);
alter table diderot_private.platform_administrators enable row level security;
revoke all on diderot_private.platform_administrators from public,anon,authenticated;

create table diderot_private.administrator_grant_events (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null,
 operation text not null,
 previous_grant jsonb,
 next_grant jsonb,
 changed_at timestamptz not null default now()
);
alter table diderot_private.administrator_grant_events enable row level security;
revoke all on diderot_private.administrator_grant_events from public,anon,authenticated;
create function diderot_private.audit_administrator_grant()
returns trigger language plpgsql security definer set search_path=''
as $$ begin
 insert into diderot_private.administrator_grant_events(user_id,operation,previous_grant,next_grant)
 values(coalesce(new.user_id,old.user_id),tg_op,case when tg_op<>'INSERT' then to_jsonb(old) end,case when tg_op<>'DELETE' then to_jsonb(new) end);
 return coalesce(new,old);
end; $$;
revoke all on function diderot_private.audit_administrator_grant() from public,anon,authenticated;
create trigger administrator_grants_audit after insert or update or delete on diderot_private.platform_administrators for each row execute function diderot_private.audit_administrator_grant();

create function diderot_private.can_review_catalog()
returns boolean language sql stable security definer set search_path=''
as $$ select exists(select 1 from diderot_private.platform_administrators r join auth.users u on u.id=r.user_id where r.user_id=auth.uid() and r.enabled and u.email_confirmed_at is not null); $$;
revoke all on function diderot_private.can_review_catalog() from public,anon,authenticated;
grant execute on function diderot_private.can_review_catalog() to authenticated;
create function public.can_review_catalog()
returns boolean language sql stable security invoker set search_path=''
as $$ select diderot_private.can_review_catalog(); $$;
revoke all on function public.can_review_catalog() from public,anon,authenticated;
grant execute on function public.can_review_catalog() to authenticated;

create table public.catalog_product_reviews (
 product_id uuid primary key references public.brand_products(id) on delete cascade,
 organization_id uuid not null references public.organizations(id) on delete cascade,
 organization_name text not null,
 product_revision integer not null check(product_revision>0),
 revision integer not null check(revision>0),
 status text not null check(status in ('pending','approved','rejected','suspended','invalidated')),
 reason text not null default '' check(char_length(reason)<=2000),
 snapshot jsonb not null,
 submitted_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index catalog_product_reviews_queue_idx on public.catalog_product_reviews(status,submitted_at,product_id);
create index catalog_product_reviews_org_idx on public.catalog_product_reviews(organization_id);
create table public.catalog_product_review_events (
 id uuid primary key default gen_random_uuid(),
 product_id uuid not null references public.brand_products(id) on delete cascade,
 organization_id uuid not null references public.organizations(id) on delete cascade,
 revision integer not null,
 actor_id uuid references auth.users(id) on delete set null,
 action text not null check(action in ('submitted','approved','rejected','suspended','invalidated')),
 reason text not null default '' check(char_length(reason)<=2000),
 request_id uuid,
 request_payload jsonb,
 created_at timestamptz not null default now(),
 unique(product_id,revision),unique(product_id,request_id)
);
create index catalog_product_review_events_org_idx on public.catalog_product_review_events(organization_id);
alter table public.catalog_product_reviews enable row level security;
alter table public.catalog_product_review_events enable row level security;
revoke all on public.catalog_product_reviews,public.catalog_product_review_events from public,anon,authenticated;
grant select on public.catalog_product_reviews,public.catalog_product_review_events to authenticated;
create policy catalog_product_reviews_read on public.catalog_product_reviews for select to authenticated
 using((select diderot_private.can_review_catalog()) or organization_id in (select id from public.organizations));
create policy catalog_product_review_events_read on public.catalog_product_review_events for select to authenticated
 using((select diderot_private.can_review_catalog()) or organization_id in (select id from public.organizations));

create function diderot_private.submit_catalog_product(p_product uuid,p_product_revision integer,p_request uuid)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare actor uuid:=auth.uid(); product public.brand_products%rowtype; review public.catalog_product_reviews%rowtype; receipt public.catalog_product_review_events%rowtype; payload jsonb; doc jsonb; org_name text;
begin
 if actor is null or not exists(select 1 from auth.users where id=actor and email_confirmed_at is not null) then raise exception 'Confirmed account required' using errcode='42501';end if;
 if p_product is null or p_product_revision is null or p_product_revision<1 or p_request is null then raise exception 'Invalid request' using errcode='22023';end if;
 select * into product from public.brand_products where id=p_product for update;
 if not found then raise exception 'Product unavailable' using errcode='42501';end if;
 select name into org_name from public.organizations where id=product.organization_id and owner_user_id=actor;
 if not found then raise exception 'Organization owner required' using errcode='42501';end if;
 payload:=jsonb_build_object('product_revision',p_product_revision,'action','submit');
 select * into receipt from public.catalog_product_review_events where product_id=p_product and request_id=p_request;
 if found then
  if receipt.actor_id is distinct from actor or receipt.request_payload<>payload then raise exception 'Request already used' using errcode='22023';end if;
  return jsonb_build_object('product_id',p_product,'revision',receipt.revision,'status','pending');
 end if;
 if product.revision<>p_product_revision then raise exception 'Product changed' using errcode='40001';end if;
 if product.status<>'draft' or product.image_path is null or product.destination_url='' or char_length(trim(product.description))<10 then raise exception 'Complete photo, link and description before review' using errcode='22023';end if;
 perform diderot_private.check_shop_media(product.image_path,actor,'brand');
 select * into review from public.catalog_product_reviews where product_id=p_product for update;
 if review.status in ('pending','approved') then raise exception 'Product already submitted' using errcode='22023';end if;
 doc:=jsonb_build_object('name',product.name,'description',product.description,'category',product.category,'price_cents',product.price_cents,'currency',product.currency,'destination_url',product.destination_url,'image_path',product.image_path,'variants',product.variants,'availability',product.availability);
 insert into public.catalog_product_reviews(product_id,organization_id,organization_name,product_revision,revision,status,snapshot)
 values(p_product,product.organization_id,org_name,product.revision,1,'pending',doc)
 on conflict(product_id) do update set organization_name=excluded.organization_name,product_revision=excluded.product_revision,revision=catalog_product_reviews.revision+1,status='pending',reason='',snapshot=excluded.snapshot,submitted_at=now(),updated_at=now()
 returning * into review;
 insert into public.catalog_product_review_events(product_id,organization_id,revision,actor_id,action,request_id,request_payload)
 values(p_product,product.organization_id,review.revision,actor,'submitted',p_request,payload);
 return jsonb_build_object('product_id',p_product,'revision',review.revision,'status',review.status);
end; $$;

create function diderot_private.decide_catalog_product(p_product uuid,p_revision integer,p_request uuid,p_action text,p_reason text)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare actor uuid:=auth.uid(); product public.brand_products%rowtype; review public.catalog_product_reviews%rowtype; receipt public.catalog_product_review_events%rowtype; payload jsonb; reason text:=trim(coalesce(p_reason,''));
begin
 -- Lock the explicit grant for the transaction, so concurrent revocation waits for an in-flight decision.
 perform 1 from diderot_private.platform_administrators r join auth.users u on u.id=r.user_id where r.user_id=actor and r.enabled and u.email_confirmed_at is not null for share of r;
 if not found then raise exception 'Catalog reviewer required' using errcode='42501';end if;
 if p_product is null or p_revision is null or p_revision<1 or p_request is null or p_action is null or p_action not in ('approved','rejected','suspended') or char_length(reason) not between 10 and 2000 then raise exception 'Decision and reason required' using errcode='22023';end if;
 select * into product from public.brand_products where id=p_product for update;
 if not found then raise exception 'Product unavailable' using errcode='22023';end if;
 if exists(select 1 from public.organizations where id=product.organization_id and owner_user_id=actor) or exists(select 1 from public.organization_members where organization_id=product.organization_id and user_id=actor) then raise exception 'Reviewer cannot decide own organization' using errcode='42501';end if;
 payload:=jsonb_build_object('revision',p_revision,'action',p_action,'reason',reason);
 select * into receipt from public.catalog_product_review_events where product_id=p_product and request_id=p_request;
 if found then
  if receipt.actor_id is distinct from actor or receipt.request_payload<>payload then raise exception 'Request already used' using errcode='22023';end if;
  return jsonb_build_object('product_id',p_product,'revision',receipt.revision,'status',receipt.action);
 end if;
 select * into review from public.catalog_product_reviews where product_id=p_product for update;
 if not found or review.revision<>p_revision or review.product_revision<>product.revision then raise exception 'Review changed' using errcode='40001';end if;
 if product.status<>'draft' or (p_action in ('approved','rejected') and review.status<>'pending') or (p_action='suspended' and review.status<>'approved') then raise exception 'Invalid decision transition' using errcode='22023';end if;
 update public.catalog_product_reviews set status=p_action,reason=reason,revision=revision+1,updated_at=now() where product_id=p_product returning * into review;
 insert into public.catalog_product_review_events(product_id,organization_id,revision,actor_id,action,reason,request_id,request_payload)
 values(p_product,product.organization_id,review.revision,actor,p_action,reason,p_request,payload);
 return jsonb_build_object('product_id',p_product,'revision',review.revision,'status',review.status);
end; $$;

-- A later edit/archive cannot carry approval from an older product version.
create function diderot_private.invalidate_catalog_product_review()
returns trigger language plpgsql security definer set search_path=''
as $$ declare review public.catalog_product_reviews%rowtype;
begin
 update public.catalog_product_reviews set status='invalidated',reason='O produto foi alterado. Envie a versão atual para revisão.',revision=revision+1,updated_at=now()
 where product_id=new.id and status<>'invalidated' returning * into review;
 if found then insert into public.catalog_product_review_events(product_id,organization_id,revision,actor_id,action,reason)
 values(new.id,new.organization_id,review.revision,auth.uid(),'invalidated',review.reason);end if;
 return new;
end; $$;
revoke all on function diderot_private.invalidate_catalog_product_review() from public,anon,authenticated;
create trigger brand_product_review_invalidate after update on public.brand_products for each row when(old.revision is distinct from new.revision or old.status is distinct from new.status) execute function diderot_private.invalidate_catalog_product_review();

revoke all on function diderot_private.submit_catalog_product(uuid,integer,uuid),diderot_private.decide_catalog_product(uuid,integer,uuid,text,text) from public,anon,authenticated;
grant execute on function diderot_private.submit_catalog_product(uuid,integer,uuid),diderot_private.decide_catalog_product(uuid,integer,uuid,text,text) to authenticated;
create function public.submit_catalog_product(p_product uuid,p_product_revision integer,p_request uuid)
returns jsonb language sql security invoker set search_path=''
as $$ select diderot_private.submit_catalog_product(p_product,p_product_revision,p_request); $$;
create function public.decide_catalog_product(p_product uuid,p_revision integer,p_request uuid,p_action text,p_reason text)
returns jsonb language sql security invoker set search_path=''
as $$ select diderot_private.decide_catalog_product(p_product,p_revision,p_request,p_action,p_reason); $$;
revoke all on function public.submit_catalog_product(uuid,integer,uuid),public.decide_catalog_product(uuid,integer,uuid,text,text) from public,anon,authenticated;
grant execute on function public.submit_catalog_product(uuid,integer,uuid),public.decide_catalog_product(uuid,integer,uuid,text,text) to authenticated;

-- Admin can read only a currently attached photo in a deliberately submitted version.
create function diderot_private.catalog_review_media_readable(path text)
returns boolean language sql stable security definer set search_path=''
as $$ select diderot_private.can_review_catalog() and exists(select 1 from public.catalog_product_reviews r join public.brand_products p on p.id=r.product_id where r.status<>'invalidated' and r.product_revision=p.revision and r.snapshot->>'image_path'=path and p.image_path=path); $$;
revoke all on function diderot_private.catalog_review_media_readable(text) from public,anon,authenticated;
grant execute on function diderot_private.catalog_review_media_readable(text) to authenticated;
create policy catalog_review_media_read on storage.objects for select to authenticated
 using(bucket_id='diderot-media' and diderot_private.catalog_review_media_readable(name));
