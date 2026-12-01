-- Fix the reproduced PL/pgSQL variable/column ambiguity without changing the applied migration.
create or replace function diderot_private.decide_catalog_product(p_product uuid,p_revision integer,p_request uuid,p_action text,p_reason text)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare actor uuid:=auth.uid(); product public.brand_products%rowtype; review public.catalog_product_reviews%rowtype; receipt public.catalog_product_review_events%rowtype; payload jsonb; decision_reason text:=trim(coalesce(p_reason,''));
begin
 -- Lock the explicit grant for the transaction, so concurrent revocation waits for an in-flight decision.
 perform 1 from diderot_private.platform_administrators r join auth.users u on u.id=r.user_id where r.user_id=actor and r.enabled and u.email_confirmed_at is not null for share of r;
 if not found then raise exception 'Catalog reviewer required' using errcode='42501';end if;
 if p_product is null or p_revision is null or p_revision<1 or p_request is null or p_action is null or p_action not in ('approved','rejected','suspended') or char_length(decision_reason) not between 10 and 2000 then raise exception 'Decision and reason required' using errcode='22023';end if;
 select * into product from public.brand_products where id=p_product for update;
 if not found then raise exception 'Product unavailable' using errcode='22023';end if;
 if exists(select 1 from public.organizations where id=product.organization_id and owner_user_id=actor) or exists(select 1 from public.organization_members where organization_id=product.organization_id and user_id=actor) then raise exception 'Reviewer cannot decide own organization' using errcode='42501';end if;
 payload:=jsonb_build_object('revision',p_revision,'action',p_action,'reason',decision_reason);
 select * into receipt from public.catalog_product_review_events where product_id=p_product and request_id=p_request;
 if found then
  if receipt.actor_id is distinct from actor or receipt.request_payload<>payload then raise exception 'Request already used' using errcode='22023';end if;
  return jsonb_build_object('product_id',p_product,'revision',receipt.revision,'status',receipt.action);
 end if;
 select * into review from public.catalog_product_reviews where product_id=p_product for update;
 if not found or review.revision<>p_revision or review.product_revision<>product.revision then raise exception 'Review changed' using errcode='40001';end if;
 if product.status<>'draft' or (p_action in ('approved','rejected') and review.status<>'pending') or (p_action='suspended' and review.status<>'approved') then raise exception 'Invalid decision transition' using errcode='22023';end if;
 update public.catalog_product_reviews set status=p_action,reason=decision_reason,revision=revision+1,updated_at=now() where product_id=p_product returning * into review;
 insert into public.catalog_product_review_events(product_id,organization_id,revision,actor_id,action,reason,request_id,request_payload)
 values(p_product,product.organization_id,review.revision,actor,p_action,decision_reason,p_request,payload);
 return jsonb_build_object('product_id',p_product,'revision',review.revision,'status',review.status);
end; $$;

