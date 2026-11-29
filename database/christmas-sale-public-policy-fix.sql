-- CHRISTMAS SALE ADD-ON: START
-- Keep anonymous SELECT policies free of private admin-helper calls.
drop policy if exists "Read scheduled Christmas sales or admin" on public.christmas_sales;
drop policy if exists "Read active Christmas sale items or admin" on public.christmas_sale_items;
create policy "Public reads scheduled Christmas sale" on public.christmas_sales
for select to anon
using (enabled = true and starts_at is not null and ends_at is not null and ends_at > now());
create policy "Authenticated reads Christmas sale" on public.christmas_sales
for select to authenticated
using (
  (enabled = true and starts_at is not null and ends_at is not null and ends_at > now())
  or (select private.can_admin('content'::text))
);
create policy "Public reads active Christmas sale items" on public.christmas_sale_items
for select to anon
using (
  active = true and exists (
    select 1 from public.christmas_sales s
    where s.id = sale_id and s.enabled = true
      and s.starts_at is not null and s.ends_at is not null
      and now() between s.starts_at and s.ends_at
  )
);
create policy "Authenticated reads Christmas sale items" on public.christmas_sale_items
for select to authenticated
using (
  (active = true and exists (
    select 1 from public.christmas_sales s
    where s.id = sale_id and s.enabled = true
      and s.starts_at is not null and s.ends_at is not null
      and now() between s.starts_at and s.ends_at
  ))
  or (select private.can_admin('content'::text))
);
-- CHRISTMAS SALE ADD-ON: END
