-- CHRISTMAS SALE ADD-ON: START
-- Consolidate SELECT access into one policy per table while keeping admin writes explicit.
drop policy if exists "Public reads live Christmas sale" on public.christmas_sales;
drop policy if exists "Admins manage Christmas sale" on public.christmas_sales;
create policy "Read scheduled Christmas sales or admin" on public.christmas_sales
for select to anon, authenticated
using (
  (enabled = true and starts_at is not null and ends_at is not null and ends_at > now())
  or (select private.can_admin('content'::text))
);
create policy "Admins insert Christmas sale" on public.christmas_sales
for insert to authenticated with check ((select private.can_admin('content'::text)));
create policy "Admins update Christmas sale" on public.christmas_sales
for update to authenticated using ((select private.can_admin('content'::text)))
with check ((select private.can_admin('content'::text)));
create policy "Admins delete Christmas sale" on public.christmas_sales
for delete to authenticated using ((select private.can_admin('content'::text)));

drop policy if exists "Public reads live Christmas sale items" on public.christmas_sale_items;
drop policy if exists "Admins manage Christmas sale items" on public.christmas_sale_items;
create policy "Read active Christmas sale items or admin" on public.christmas_sale_items
for select to anon, authenticated
using (
  (active = true and exists (
    select 1 from public.christmas_sales s
    where s.id = sale_id and s.enabled = true
      and s.starts_at is not null and s.ends_at is not null
      and now() between s.starts_at and s.ends_at
  ))
  or (select private.can_admin('content'::text))
);
create policy "Admins insert Christmas sale items" on public.christmas_sale_items
for insert to authenticated with check ((select private.can_admin('content'::text)));
create policy "Admins update Christmas sale items" on public.christmas_sale_items
for update to authenticated using ((select private.can_admin('content'::text)))
with check ((select private.can_admin('content'::text)));
create policy "Admins delete Christmas sale items" on public.christmas_sale_items
for delete to authenticated using ((select private.can_admin('content'::text)));
-- CHRISTMAS SALE ADD-ON: END
