-- Fix public catalogue visibility: drive read access by status (what the app
-- actually manages) instead of the legacy is_active flag. Every active product
-- had is_active = false, so guests saw an empty catalogue, no images and
-- could not add to cart or place orders.

drop policy if exists products_public_read on public.products;
create policy products_public_read on public.products
for select to anon, authenticated
using (status = 'active'::public.product_status or is_admin());

drop policy if exists variants_public_read on public.product_variants;
create policy variants_public_read on public.product_variants
for select to anon, authenticated
using (
  (status = 'active'::public.product_status and exists (
    select 1 from public.products p
    where p.id = product_variants.product_id
      and p.status = 'active'::public.product_status
  )) or is_admin()
);

drop policy if exists images_public_read on public.product_images;
create policy images_public_read on public.product_images
for select to anon, authenticated
using (
  (exists (
    select 1 from public.products p
    where p.id = product_images.product_id
      and p.status = 'active'::public.product_status
  )) or is_admin()
);
