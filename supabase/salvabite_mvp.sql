-- SalvaBite MVP: ofertas, Storage y reservas atómicas
alter table public.offers
  add column category text not null default 'Otros' check (char_length(trim(category)) between 2 and 50),
  add column image_url text;
alter table public.reservations add column pickup_code text unique;
alter table public.reservations drop constraint reservations_offer_id_customer_id_key;
create unique index one_pending_reservation_per_offer_customer on public.reservations (offer_id, customer_id) where status = 'pending';

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('offer-images', 'offer-images', true, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update set public = true;

create policy "public can view offer images" on storage.objects for select to anon, authenticated using (bucket_id = 'offer-images');
create policy "businesses can upload own offer images" on storage.objects for insert to authenticated with check (bucket_id = 'offer-images' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "businesses can update own offer images" on storage.objects for update to authenticated using (bucket_id = 'offer-images' and (storage.foldername(name))[1] = (select auth.uid())::text) with check (bucket_id = 'offer-images' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "businesses can delete own offer images" on storage.objects for delete to authenticated using (bucket_id = 'offer-images' and (storage.foldername(name))[1] = (select auth.uid())::text);

revoke insert, update on public.reservations from authenticated;

create or replace function public.create_reservation(p_offer_id uuid, p_quantity integer)
returns table(reservation_id uuid, pickup_code text)
language plpgsql security definer set search_path = public
as $$
declare v_offer public.offers%rowtype; v_code text; v_reservation_id uuid;
begin
  if (select auth.uid()) is null then raise exception 'Debes iniciar sesión'; end if;
  if p_quantity is null or p_quantity < 1 then raise exception 'Cantidad inválida'; end if;
  if not exists (select 1 from public.profiles where id = (select auth.uid()) and role = 'customer') then raise exception 'Solo los clientes pueden reservar'; end if;
  select * into v_offer from public.offers where id = p_offer_id for update;
  if not found or v_offer.status <> 'available' or v_offer.pickup_end <= now() then raise exception 'Esta oferta ya no está disponible'; end if;
  if v_offer.quantity_available < p_quantity then raise exception 'No hay unidades suficientes'; end if;
  if exists (select 1 from public.reservations where offer_id = p_offer_id and customer_id = (select auth.uid()) and status = 'pending') then raise exception 'Ya tienes una reserva pendiente para esta oferta'; end if;
  v_code := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
  insert into public.reservations (offer_id, customer_id, quantity, pickup_code) values (p_offer_id, (select auth.uid()), p_quantity, v_code) returning id into v_reservation_id;
  update public.offers set quantity_available = quantity_available - p_quantity, status = case when quantity_available - p_quantity = 0 then 'sold_out'::public.offer_status else status end where id = p_offer_id;
  return query select v_reservation_id, v_code;
end;
$$;

create or replace function public.cancel_reservation(p_reservation_id uuid)
returns void language plpgsql security definer set search_path = public
as $$
declare v_reservation public.reservations%rowtype;
begin
  select * into v_reservation from public.reservations where id = p_reservation_id for update;
  if not found or v_reservation.customer_id <> (select auth.uid()) or v_reservation.status <> 'pending' then raise exception 'No puedes cancelar esta reserva'; end if;
  update public.reservations set status = 'cancelled' where id = p_reservation_id;
  update public.offers set quantity_available = quantity_available + v_reservation.quantity, status = case when pickup_end > now() then 'available'::public.offer_status else status end where id = v_reservation.offer_id;
end;
$$;

create or replace function public.confirm_pickup(p_pickup_code text)
returns uuid language plpgsql security definer set search_path = public
as $$
declare v_reservation_id uuid;
begin
  select r.id into v_reservation_id from public.reservations r join public.offers o on o.id = r.offer_id join public.businesses b on b.id = o.business_id where r.pickup_code = upper(trim(p_pickup_code)) and r.status = 'pending' and b.owner_id = (select auth.uid()) for update of r;
  if v_reservation_id is null then raise exception 'Código inválido o reserva no pendiente'; end if;
  update public.reservations set status = 'collected' where id = v_reservation_id;
  return v_reservation_id;
end;
$$;

revoke execute on function public.create_reservation(uuid, integer) from public, anon;
revoke execute on function public.cancel_reservation(uuid) from public, anon;
revoke execute on function public.confirm_pickup(text) from public, anon;
grant execute on function public.create_reservation(uuid, integer), public.cancel_reservation(uuid), public.confirm_pickup(text) to authenticated;

alter publication supabase_realtime add table public.offers;
