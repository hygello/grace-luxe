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
  price bigint not null check (price > 0),
  stock integer not null default 0 check (stock >= 0),
  custom_sale_price bigint check (custom_sale_price is null or (custom_sale_price > 0 and custom_sale_price < price)),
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
create unique index if not exists christmas_sale_items_unique_product_per_sale_idx on public.christmas_sale_items(sale_id,product_id) where product_id is not null;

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

-- CHRISTMAS SALE ADD-ON: START
-- Keep the existing checkout signature, order creation, promo, shipping, tax and payment handoff.
CREATE OR REPLACE FUNCTION public.place_order(p_name text, p_phone text, p_state text, p_address text, p_note text, p_items jsonb, p_promo_code text DEFAULT NULL::text, p_session_id uuid DEFAULT NULL::uuid, p_email text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare item jsonb; prod public.products%rowtype; qty integer; sz text; clr text; idx integer; v jsonb; available integer; unit_price bigint; result_items jsonb:='[]'::jsonb; subtotal bigint:=0; total_amount bigint:=0; order_code text; new_order public.orders%rowtype; zone public.shipping_zones%rowtype; promo public.promo_codes%rowtype; shipping bigint:=0; discount bigint:=0; tax bigint:=0; tax_cfg jsonb:='{}'::jsonb; rate numeric:=0;
 -- CHRISTMAS SALE ADD-ON: START
 sale_cfg jsonb:='{}'::jsonb; sale_start timestamptz; sale_end timestamptz; sale_pct numeric:=0; sale_row public.christmas_sale_items%rowtype; sale_id uuid; sale_custom boolean:=false;
 -- CHRISTMAS SALE ADD-ON: END
begin
 if length(trim(coalesce(p_name,'')))<2 or length(regexp_replace(coalesce(p_phone,''),'[^0-9]','','g'))<10 or length(trim(coalesce(p_state,'')))=0 or length(trim(coalesce(p_address,'')))<5 or jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then raise exception 'Please provide valid customer and order details.'; end if;
 if nullif(trim(coalesce(p_email,'')),'') is not null and trim(p_email)!~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$' then raise exception 'Please enter a valid email address.'; end if;
 for item in select value from jsonb_array_elements(p_items) loop
  qty:=(item->>'qty')::integer; sz:=coalesce(item->>'size',''); clr:=coalesce(item->>'color',''); sale_pct:=0;
  if qty<1 then raise exception 'Quantity must be at least one.'; end if;
  sale_custom:=coalesce(item->>'christmas_sale_custom','false')='true';
  if sale_custom then
    select i.* into sale_row
      from public.christmas_sale_items i
      join public.christmas_sales s on s.id=i.sale_id
     where i.id=(item->>'id')::uuid and i.is_custom=true and i.active=true
       and s.enabled=true and s.starts_at is not null and s.ends_at is not null
       and now() between s.starts_at and s.ends_at
     for update of i;
    if not found then raise exception 'This Christmas sale item is no longer available.'; end if;
    if qty>sale_row.stock then raise exception 'Not enough stock for %.',sale_row.name; end if;
    if cardinality(sale_row.sizes)>0 and not (sz=any(sale_row.sizes)) then raise exception 'The selected size for % is unavailable.',sale_row.name; end if;
    unit_price:=coalesce(sale_row.custom_sale_price,round(sale_row.price*(100-coalesce(sale_row.discount_percent,(select discount_percent from public.christmas_sales where id=sale_row.sale_id)))/100.0)::bigint);
    update public.christmas_sale_items set stock=stock-qty,updated_at=now() where id=sale_row.id;
    subtotal:=subtotal+unit_price*qty;
    result_items:=result_items||jsonb_build_array(jsonb_build_object('id',sale_row.id,'name',sale_row.name,'size',sz,'color',clr,'qty',qty,'price',unit_price,'sku',null,'christmas_sale',true,'christmas_sale_custom',true));
  else
    select * into prod from public.products where id=(item->>'id')::uuid and active=true for update;
    if not found then raise exception 'A selected product is no longer available.'; end if;
    if qty<prod.moq then raise exception 'Minimum order for % is %.',prod.name,prod.moq; end if;
    unit_price:=coalesce(prod.sale_price,prod.price);
    if jsonb_typeof(prod.variants)='array' and jsonb_array_length(prod.variants)>0 then
      v:=null; idx:=null;
      for idx in 0..jsonb_array_length(prod.variants)-1 loop
        v:=prod.variants->idx;
        if coalesce(v->>'size','')=sz and lower(coalesce(v->>'color',''))=lower(clr) then exit; end if;
        v:=null;
      end loop;
      if v is null then raise exception 'The selected size or colour for % is unavailable.',prod.name; end if;
      available:=coalesce((v->>'stock')::integer,0);
      if qty>available then raise exception 'Not enough stock for % in size %.',prod.name,sz; end if;
      if nullif(v->>'price','') is not null then unit_price:=(v->>'price')::bigint; end if;
      if nullif(v->>'sale_price','') is not null then unit_price:=(v->>'sale_price')::bigint; end if;
      prod.variants:=jsonb_set(prod.variants,array[idx::text,'stock'],to_jsonb(available-qty),false);
      update public.products set variants=prod.variants,stock=greatest(0,stock-qty) where id=prod.id;
    else
      if qty>prod.stock then raise exception 'Not enough stock for %.',prod.name; end if;
      update public.products set stock=stock-qty where id=prod.id;
    end if;
    sale_pct:=0;
    if coalesce(item->>'christmas_sale','false')='true' then
      select i,s.id into sale_row,sale_id
        from public.christmas_sale_items i
        join public.christmas_sales s on s.id=i.sale_id
       where i.product_id=prod.id and i.is_custom=false and i.active=true
         and s.enabled=true and s.starts_at is not null and s.ends_at is not null
         and now() between s.starts_at and s.ends_at
       order by s.created_at desc limit 1 for update of i;
      if not found then raise exception 'This product is not included in the active Christmas sale.'; end if;
      sale_pct:=coalesce(sale_row.discount_percent,(select discount_percent from public.christmas_sales where id=sale_id));
      if sale_pct<=0 or sale_pct>=100 then raise exception 'The Christmas sale discount is not configured correctly.'; end if;
      unit_price:=round(unit_price*(100-sale_pct)/100.0)::bigint;
    end if;
    subtotal:=subtotal+unit_price*qty;
    result_items:=result_items||jsonb_build_array(jsonb_build_object('id',prod.id,'name',prod.name,'size',sz,'color',clr,'qty',qty,'price',unit_price,'sku',prod.sku,'christmas_sale',coalesce(item->>'christmas_sale','false')='true','sale_percent',sale_pct));
  end if;
 end loop;
    if v is null then raise exception 'The selected size or colour for % is unavailable.',prod.name; end if;
    available:=coalesce((v->>'stock')::integer,0);
    if qty>available then raise exception 'Not enough stock for % in size %.',prod.name,sz; end if;
    if nullif(v->>'price','') is not null then unit_price:=(v->>'price')::bigint; end if;
    if nullif(v->>'sale_price','') is not null then unit_price:=(v->>'sale_price')::bigint; end if;
    prod.variants:=jsonb_set(prod.variants,array[idx::text,'stock'],to_jsonb(available-qty),false);
    update public.products set variants=prod.variants,stock=greatest(0,stock-qty) where id=prod.id;
  else
    if qty>prod.stock then raise exception 'Not enough stock for %.',prod.name; end if;
    update public.products set stock=stock-qty where id=prod.id;
  end if;
  -- CHRISTMAS SALE ADD-ON: START
  if coalesce(item->>'christmas_sale','false')='true' then
    select body::jsonb into sale_cfg from public.content_blocks where key='christmas_sale' and active=true;
    if not found or coalesce((sale_cfg->>'enabled')::boolean,false) is not true then
      raise exception 'The Christmas sale is no longer active. Please refresh your bag.';
    end if;
    sale_start:=nullif(sale_cfg->>'start_at','')::timestamptz;
    sale_end:=nullif(sale_cfg->>'end_at','')::timestamptz;
    sale_pct:=coalesce((sale_cfg->>'discount_percent')::numeric,0);
    if sale_start is null or sale_end is null or sale_end<=sale_start or now()<sale_start or now()>sale_end then
      raise exception 'The Christmas sale period has ended or has not started. Please refresh your bag.';
    end if;
    if sale_pct<=0 or sale_pct>=100 then
      raise exception 'The Christmas sale discount is not configured correctly.';
    end if;
    if not (coalesce(sale_cfg->'product_ids','[]'::jsonb) ? prod.id::text) then
      raise exception 'This product is not included in the Christmas sale.';
    end if;
    unit_price:=round(unit_price*(100-sale_pct)/100.0)::bigint;
  end if;
  -- CHRISTMAS SALE ADD-ON: END
  subtotal:=subtotal+unit_price*qty;
  result_items:=result_items||jsonb_build_array(jsonb_build_object('id',prod.id,'name',prod.name,'size',sz,'color',clr,'qty',qty,'price',unit_price,'sku',prod.sku,'christmas_sale',coalesce(item->>'christmas_sale','false')='true','sale_percent',sale_pct));
 end loop;
 select * into zone from public.shipping_zones where active=true and p_state=any(states) order by created_at desc limit 1;
 if found then shipping:=zone.fee; if zone.free_shipping_threshold is not null and subtotal>=zone.free_shipping_threshold then shipping:=0; end if; end if;
 if nullif(trim(coalesce(p_promo_code,'')),'') is not null then
  select * into promo from public.promo_codes where upper(code)=upper(trim(p_promo_code)) and active=true for update;
  if not found then raise exception 'That promo code is not valid.'; end if;
  if promo.starts_at is not null and now()<promo.starts_at then raise exception 'That promo code is not active yet.'; end if;
  if promo.expires_at is not null and now()>promo.expires_at then raise exception 'That promo code has expired.'; end if;
  if promo.usage_limit is not null and promo.usage_count>=promo.usage_limit then raise exception 'That promo code has reached its usage limit.'; end if;
  if subtotal<promo.min_order then raise exception 'Your order does not meet the minimum for this promo code.'; end if;
  if promo.discount_type='percentage' then discount:=least(subtotal,round(subtotal*promo.discount_value/100.0));
  elsif promo.discount_type='fixed' then discount:=least(subtotal,promo.discount_value);
  elsif promo.discount_type='free_shipping' then shipping:=0; end if;
  update public.promo_codes set usage_count=usage_count+1 where id=promo.id;
 end if;
 select coalesce(value,'{}'::jsonb) into tax_cfg from public.store_settings where key='tax_rules';
 if coalesce((tax_cfg->>'enabled')::boolean,false) then rate:=greatest(0,least(30,coalesce((tax_cfg->>'rate')::numeric,0)));tax:=round(greatest(0,subtotal-discount+shipping)*rate/100.0);end if;
 total_amount:=greatest(0,subtotal-discount+shipping+tax);
 order_code:='GL-'||upper(substr(encode(extensions.gen_random_bytes(5),'hex'),1,8));
 insert into public.orders(code,customer_name,customer_email,phone,state,address,note,items,total,status,shipping_fee,discount_amount,promo_code,tax_amount)
 values(order_code,trim(p_name),nullif(trim(coalesce(p_email,'')),''),trim(p_phone),trim(p_state),trim(p_address),coalesce(p_note,''),result_items,total_amount,'awaiting_payment',shipping,discount,nullif(trim(coalesce(p_promo_code,'')),''),tax) returning * into new_order;
 if p_session_id is not null then update public.abandoned_carts set customer_name=trim(p_name),phone=trim(p_phone),email=nullif(trim(coalesce(p_email,'')),''),converted_order_id=new_order.id,last_seen_at=now() where session_id=p_session_id; end if;
 return jsonb_build_object('id',new_order.id,'code',new_order.code,'items',new_order.items,'total',new_order.total,'status',new_order.status,'shipping_fee',shipping,'discount_amount',discount,'tax_amount',tax);
end $function$
;
-- CHRISTMAS SALE ADD-ON: END


-- CHRISTMAS SALE ADD-ON: START
-- Restore sale-only inventory through the existing paid-order cancellation workflow.
CREATE OR REPLACE FUNCTION public.admin_cancel_paid_order(p_id uuid, p_reason text, p_amount bigint)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare o public.orders%rowtype; it jsonb; idx integer; v jsonb; arr jsonb;
begin
 if auth.uid() is null or not private.can_admin('orders') then raise exception 'Not authorised'; end if;
 select * into o from public.orders where id=p_id for update;
 if not found then raise exception 'Order not found'; end if;
 if o.status<>'paid' then raise exception 'Only paid orders can use this cancellation flow.'; end if;
 if o.fulfillment_status in ('shipped','delivered') then raise exception 'This order has shipped. Use the return/refund workflow instead.'; end if;
 for it in select value from jsonb_array_elements(o.items) loop
  if coalesce(it->>'christmas_sale_custom','false')='true' then
   update public.christmas_sale_items set stock=stock+(it->>'qty')::integer,updated_at=now()
    where id=(it->>'id')::uuid and is_custom=true;
   continue;
  end if;
  select variants into arr from public.products where id=(it->>'id')::uuid for update;
  if arr is not null and jsonb_typeof(arr)='array' and jsonb_array_length(arr)>0 then
   for idx in 0..jsonb_array_length(arr)-1 loop
    v:=arr->idx;
    if coalesce(v->>'size','')=coalesce(it->>'size','') and lower(coalesce(v->>'color',''))=lower(coalesce(it->>'color','')) then
      arr:=jsonb_set(arr,array[idx::text,'stock'],to_jsonb(coalesce((v->>'stock')::integer,0)+(it->>'qty')::integer),false);exit;
    end if;
   end loop;
   update public.products set variants=arr,stock=stock+(it->>'qty')::integer where id=(it->>'id')::uuid;
  else
   update public.products set stock=stock+(it->>'qty')::integer where id=(it->>'id')::uuid;
  end if;
 end loop;
 update public.orders set status='cancelled',refund_status='requested',refund_amount=greatest(0,p_amount) where id=p_id;
 insert into public.order_returns(order_id,kind,status,reason,amount) values(p_id,'refund','requested',coalesce(p_reason,''),greatest(0,p_amount));
 return true;
end $function$
;
-- CHRISTMAS SALE ADD-ON: END
