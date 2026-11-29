-- Make deleting a brand or a category actually work: cascade to its products
-- (and products already cascade to their variants, photos and stock).

alter table public.products
  drop constraint if exists products_category_id_fkey,
  add constraint products_category_id_fkey
    foreign key (category_id) references public.categories(id) on delete cascade;

alter table public.products
  drop constraint if exists products_brand_id_fkey,
  add constraint products_brand_id_fkey
    foreign key (brand_id) references public.brands(id) on delete cascade;
