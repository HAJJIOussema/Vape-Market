-- Deleting a category that has child categories: detach the children
-- (set their parent to null) instead of failing.

alter table public.categories
  drop constraint if exists categories_parent_id_fkey,
  add constraint categories_parent_id_fkey
    foreign key (parent_id) references public.categories(id) on delete set null;
