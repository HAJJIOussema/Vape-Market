-- Allow deleting a product/variant even when audit movements exist: the
-- movement rows are removed with the variant (order history keeps its
-- snapshots in order_items, so nothing is lost for accounting).

alter table public.inventory_movements
  drop constraint if exists inventory_movements_variant_id_fkey,
  add constraint inventory_movements_variant_id_fkey
    foreign key (variant_id) references public.product_variants(id) on delete cascade;
