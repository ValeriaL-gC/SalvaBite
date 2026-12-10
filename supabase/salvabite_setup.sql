-- SalvaBite · Ejecutar una sola vez en Supabase SQL Editor
-- Crea el esquema inicial y sus políticas RLS. No usa claves privadas.

create type public.user_role as enum ('customer', 'business');
create type public.offer_status as enum ('available', 'sold_out', 'expired');
create type public.reservation_status as enum ('pending', 'cancelled', 'collected');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null check (char_length(trim(full_name)) between 2 and 80),
  role public.user_role not null default 'customer',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.businesses (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null unique references public.profiles(id) on delete cascade,
  name text not null check (char_length(trim(name)) between 2 and 100),
  address text,
  phone text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.offers (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  title text not null check (char_length(trim(title)) between 3 and 120),
  description text,
  original_price numeric(10, 2) not null check (original_price > 0),
  discounted_price numeric(10, 2) not null check (discounted_price > 0 and discounted_price < original_price),
  quantity_available integer not null default 1 check (quantity_available >= 0),
  pickup_start timestamptz not null,
  pickup_end timestamptz not null check (pickup_end > pickup_start),
  status public.offer_status not null default 'available',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.reservations (
  id uuid primary key default gen_random_uuid(),
  offer_id uuid not null references public.offers(id) on delete restrict,
  customer_id uuid not null references public.profiles(id) on delete cascade,
  quantity integer not null default 1 check (quantity > 0),
  status public.reservation_status not null default 'pending',
  created_at timestamptz not null default now(),
  unique (offer_id, customer_id)
);

create index offers_business_id_idx on public.offers (business_id);
create index offers_discovery_idx on public.offers (status, pickup_end);
create index reservations_customer_id_idx on public.reservations (customer_id);
create index reservations_offer_id_idx on public.reservations (offer_id);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger profiles_set_updated_at before update on public.profiles
for each row execute procedure public.set_updated_at();
create trigger businesses_set_updated_at before update on public.businesses
for each row execute procedure public.set_updated_at();
create trigger offers_set_updated_at before update on public.offers
for each row execute procedure public.set_updated_at();

-- El rol se toma solamente al crear la cuenta. Las políticas posteriores consultan
-- profiles.role, no user_metadata (que un usuario puede modificar).
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, full_name, role)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''), 'Usuario SalvaBite'),
    case when new.raw_user_meta_data ->> 'role' = 'business'
      then 'business'::public.user_role
      else 'customer'::public.user_role
    end
  );
  return new;
end;
$$;

create trigger on_auth_user_created
after insert on auth.users
for each row execute procedure public.handle_new_user();

revoke execute on function public.handle_new_user() from public, anon, authenticated;

create or replace function public.prevent_profile_role_change()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.role <> old.role then
    raise exception 'El rol de usuario no se puede modificar';
  end if;
  return new;
end;
$$;

create trigger profiles_prevent_role_change
before update on public.profiles
for each row execute procedure public.prevent_profile_role_change();

alter table public.profiles enable row level security;
alter table public.businesses enable row level security;
alter table public.offers enable row level security;
alter table public.reservations enable row level security;

grant usage on schema public to anon, authenticated;
grant select on public.offers, public.businesses to anon, authenticated;
grant select, insert, update on public.profiles, public.businesses, public.offers, public.reservations to authenticated;

create policy "users can read their profile" on public.profiles
for select to authenticated using ((select auth.uid()) = id);

create policy "users can update their profile" on public.profiles
for update to authenticated using ((select auth.uid()) = id)
with check ((select auth.uid()) = id);

create policy "public can view active businesses" on public.businesses
for select to anon, authenticated using (is_active = true);

create policy "business owners can view their business" on public.businesses
for select to authenticated using (owner_id = (select auth.uid()));

create policy "business users can create their business" on public.businesses
for insert to authenticated with check (
  owner_id = (select auth.uid())
  and exists (select 1 from public.profiles where id = (select auth.uid()) and role = 'business')
);

create policy "business owners can update their business" on public.businesses
for update to authenticated using (owner_id = (select auth.uid()))
with check (owner_id = (select auth.uid()));

create policy "public can view available offers" on public.offers
for select to anon, authenticated using (status = 'available' and pickup_end > now());

create policy "business owners can view all own offers" on public.offers
for select to authenticated using (exists (select 1 from public.businesses where id = business_id and owner_id = (select auth.uid())));

create policy "business owners can create offers" on public.offers
for insert to authenticated with check (exists (select 1 from public.businesses where id = business_id and owner_id = (select auth.uid())));

create policy "business owners can update own offers" on public.offers
for update to authenticated using (exists (select 1 from public.businesses where id = business_id and owner_id = (select auth.uid())))
with check (exists (select 1 from public.businesses where id = business_id and owner_id = (select auth.uid())));

create policy "customers can view own reservations" on public.reservations
for select to authenticated using (customer_id = (select auth.uid()));

create policy "business owners can view reservations for own offers" on public.reservations
for select to authenticated using (exists (select 1 from public.offers join public.businesses on businesses.id = offers.business_id where offers.id = offer_id and businesses.owner_id = (select auth.uid())));

create policy "customers can create reservations" on public.reservations
for insert to authenticated with check (
  customer_id = (select auth.uid())
  and exists (select 1 from public.profiles where id = (select auth.uid()) and role = 'customer')
  and exists (select 1 from public.offers where id = offer_id and status = 'available' and pickup_end > now())
);

create policy "customers can cancel own reservations" on public.reservations
for update to authenticated using (customer_id = (select auth.uid()) and status = 'pending')
with check (customer_id = (select auth.uid()) and status = 'cancelled');
