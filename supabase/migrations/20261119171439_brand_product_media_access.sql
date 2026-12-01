-- Extend the existing guarded lookup to explicitly attached catalog photos.
-- Unlinked uploads and other organizations' photos remain private.
create index brand_products_image_idx on public.brand_products(image_path) where image_path is not null;
create or replace function diderot_private.brand_media_readable(path text)
returns boolean language sql stable security definer set search_path=''
as $$ select auth.uid() is not null and (
 exists(select 1 from public.profile_photos p join public.organizations o on o.id=p.subject_id
  where p.kind='brand' and p.object_path=path and (o.owner_user_id=auth.uid() or exists(select 1 from public.organization_members m where m.organization_id=o.id and m.user_id=auth.uid())))
 or exists(select 1 from public.brand_products p join public.organizations o on o.id=p.organization_id
  where p.image_path=path and (o.owner_user_id=auth.uid() or exists(select 1 from public.organization_members m where m.organization_id=o.id and m.user_id=auth.uid())))
); $$;
revoke all on function diderot_private.brand_media_readable(text) from public,anon,authenticated;
grant execute on function diderot_private.brand_media_readable(text) to authenticated;
