-- CHRISTMAS SALE ADD-ON: START
-- Isolated campaign storage. No writes to products, content_blocks, or regular catalogue.
create table if not exists public.christmas_sales (
  id uuid primary key default gen_random_uuid(),
  slot text not null unique default 'christmas',
  title text not null default '',
  tagline text not null default '',
  starts_at timestamptz,
  ends_at timestamptz,
  banner_url text,
  enabled boolean not null default false,
  discount_percent numeric(5,2) not null default 10 check (discount_percent between 1 and 90),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint christmas_sales_dates_check check (starts_at is null or ends_at is null or ends_at > starts_at)
);

create table if not exists public.christmas_sale_items (
  id uuid primary key default gen_random_uuid(),
  sale_id uuid not null references public.christmas_sales(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  is_custom boolean not null default false,
  name text not null,
  category text not null default 'Christmas Sale',
  description text not null default '',
  price bigint not null check (price > 0),\n  stock integer not null default 0 check (stock >= 0),
  custom_sale_price bigint check (custom_sale_price is null or custom_sale_price > 0),
  discount_percent numeric(5,2) check (discount_percent is null or discount_percent between 1 and 90),
  sizes text[] not null default '{}',
  media jsonb not null default '[]'::jsonb,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint christmas_sale_item_source_check check (
    (is_custom = true and product_id is null) or
    (is_custom = false and product_id is not null)
  ),
  constraint christmas_sale_item_media_check check (jsonb_typeof(media) = 'array' and jsonb_array_length(media) > 0)
);

create index if not exists christmas_sale_items_sale_active_idx on public.christmas_sale_items(sale_id, active);
create index if not exists christmas_sale_items_product_idx on public.christmas_sale_items(product_id);

alter table public.christmas_sales enable row level security;
alter table public.christmas_sale_items enable row level security;

drop policy if exists "Public reads live Christmas sale" on public.christmas_sales;
create policy "Public reads live Christmas sale" on public.christmas_sales
for select to anon, authenticated
using (enabled = true and starts_at is not null and ends_at is not null and now() between starts_at and ends_at);

drop policy if exists "Admins manage Christmas sale" on public.christmas_sales;
create policy "Admins manage Christmas sale" on public.christmas_sales
for all to authenticated
using ((select private.can_admin('content'::text)))
with check ((select private.can_admin('content'::text)));

drop policy if exists "Public reads live Christmas sale items" on public.christmas_sale_items;
create policy "Public reads live Christmas sale items" on public.christmas_sale_items
for select to anon, authenticated
using (
  active = true and exists (
    select 1 from public.christmas_sales s
    where s.id = sale_id and s.enabled = true
      and s.starts_at is not null and s.ends_at is not null
      and now() between s.starts_at and s.ends_at
  )
);

drop policy if exists "Admins manage Christmas sale items" on public.christmas_sale_items;
create policy "Admins manage Christmas sale items" on public.christmas_sale_items
for all to authenticated
using ((select private.can_admin('content'::text)))
with check ((select private.can_admin('content'::text)));

grant select on public.christmas_sales, public.christmas_sale_items to anon, authenticated;
grant insert, update, delete on public.christmas_sales, public.christmas_sale_items to authenticated;
-- CHRISTMAS SALE ADD-ON: END