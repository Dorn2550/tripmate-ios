-- TripMate: ฐานข้อมูล Supabase
-- วิธีใช้: เปิดโปรเจกต์ใน Supabase > SQL Editor > วางทั้งไฟล์ > Run (รันครั้งเดียวกับโปรเจกต์ใหม่)
-- เงินทุกช่องเก็บเป็นสตางค์ (จำนวนเต็ม)

begin;

create schema if not exists private;

-- ── ตาราง ────────────────────────────────────────────────────────────────

create table public.profiles (
  id         uuid primary key references auth.users (id) on delete cascade,
  name       text not null check (char_length(name) between 1 and 60),
  bio        text not null default '' check (char_length(bio) <= 200),
  color      text not null default '#FF7A00' check (color ~ '^#[0-9A-Fa-f]{6}$'),
  prompt_pay text check (prompt_pay ~ '^(0[0-9]{9}|[0-9]{13})$'),
  banks      jsonb not null default '[]' check (jsonb_typeof(banks) = 'array' and pg_column_size(banks) < 8000),
  prefs      jsonb not null default '{}' check (jsonb_typeof(prefs) = 'object' and pg_column_size(prefs) < 4000)
);

create table public.trips (
  id         uuid primary key default gen_random_uuid(),
  name       text not null check (char_length(name) between 1 and 80),
  dest       text not null check (char_length(dest) between 1 and 120),
  start_date date not null,
  end_date   date not null,
  code       text not null unique,
  created_at timestamptz not null default now(),
  check (end_date between start_date and start_date + 59)
);

create table public.members (
  id      uuid primary key default gen_random_uuid(),
  seq     bigint generated always as identity,
  trip_id uuid not null references public.trips (id) on delete cascade,
  user_id uuid references auth.users (id) on delete set null, -- null = เพื่อนที่ยังไม่มีบัญชี
  name    text not null check (char_length(name) between 1 and 60),
  email   text not null default '',
  color   text not null default '#3A7BD5' check (color ~ '^#[0-9A-Fa-f]{6}$'),
  role    text not null default 'MEMBER' check (role in ('OWNER', 'MEMBER')),
  unique (id, trip_id),
  unique (trip_id, user_id)
);

create table public.activities (
  id      uuid primary key default gen_random_uuid(),
  trip_id uuid not null references public.trips (id) on delete cascade,
  day     int not null check (day between 1 and 60),
  time    text not null check (time ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
  title   text not null check (char_length(title) between 1 and 120),
  place   text not null default '' check (char_length(place) <= 200),
  note    text not null default '' check (char_length(note) <= 500)
);

create table public.bills (
  id         uuid primary key default gen_random_uuid(),
  seq        bigint generated always as identity,
  trip_id    uuid not null references public.trips (id) on delete cascade,
  title      text not null check (char_length(title) between 1 and 120),
  amount     bigint not null check (amount between 1 and 99999999999),
  payer      uuid not null,
  split      uuid[] not null check (cardinality(split) > 0),
  created_at timestamptz not null default now(),
  foreign key (payer, trip_id) references public.members (id, trip_id)
);

create table public.transfers (
  id          uuid primary key default gen_random_uuid(),
  seq         bigint generated always as identity,
  trip_id     uuid not null references public.trips (id) on delete cascade,
  from_member uuid not null,
  to_member   uuid not null check (to_member <> from_member),
  amount      bigint not null check (amount between 1 and 99999999999),
  foreign key (from_member, trip_id) references public.members (id, trip_id),
  foreign key (to_member, trip_id) references public.members (id, trip_id)
);

create table public.hotels (
  id      uuid primary key default gen_random_uuid(),
  seq     bigint generated always as identity,
  trip_id uuid not null references public.trips (id) on delete cascade,
  name    text not null check (char_length(name) between 1 and 120),
  price   bigint not null check (price between 1 and 99999999999)
);

create table public.votes (
  hotel_id  uuid references public.hotels (id) on delete cascade,
  member_id uuid references public.members (id) on delete cascade,
  primary key (hotel_id, member_id)
);

create index on public.members (user_id);
create index on public.activities (trip_id);
create index on public.bills (trip_id);
create index on public.transfers (trip_id);
create index on public.hotels (trip_id);
create index on public.votes (member_id);

-- ── ตัวช่วยเช็กสิทธิ์ (อยู่ใน schema private เรียกผ่าน API ไม่ได้) ─────────────

create function private.is_member(trip uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.members where trip_id = trip and user_id = (select auth.uid()))
$$;

create function private.is_owner(trip uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.members where trip_id = trip and user_id = (select auth.uid()) and role = 'OWNER')
$$;

create function private.new_code() returns text
language plpgsql security definer set search_path = '' as $$
declare
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; -- 32 ตัว ตัด I O 0 1 ที่อ่านสับสน
  bytes bytea;
  result text;
begin
  loop
    bytes := uuid_send(gen_random_uuid()); -- ใช้เฉพาะไบต์ที่สุ่มเต็ม
    select string_agg(substr(alphabet, (get_byte(bytes, i) & 31) + 1, 1), '' order by i) into result
      from unnest(array[0, 1, 2, 3, 4, 5, 10, 11]) as i;
    exit when not exists (select 1 from public.trips t where t.code = result);
  end loop;
  return result;
end $$;

-- คนหารต้องเป็นสมาชิกของทริปเดียวกันและไม่ซ้ำ
create function private.check_split() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.members m where m.trip_id = new.trip_id and m.id = any (new.split)) <> cardinality(new.split) then
    raise exception 'INVALID_SPLIT';
  end if;
  return new;
end $$;
create trigger check_split before insert or update on public.bills
  for each row execute function private.check_split();

-- สมัครสมาชิกแล้วสร้างโปรไฟล์ให้
create function private.on_signup() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, name)
  values (new.id, coalesce(nullif(left(trim(new.raw_user_meta_data ->> 'name'), 60), ''), 'เพื่อนใหม่'));
  return new;
end $$;
create trigger tripmate_on_signup after insert on auth.users
  for each row execute function private.on_signup();

-- เปลี่ยนชื่อโปรไฟล์แล้วชื่อในทุกทริปเปลี่ยนตาม
create function private.on_rename() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.members set name = new.name where user_id = new.id;
  return new;
end $$;
create trigger on_rename after update of name on public.profiles
  for each row when (old.name is distinct from new.name) execute function private.on_rename();

-- ── สิทธิ์: เห็นและแก้ได้เฉพาะทริปที่ตัวเองเป็นสมาชิก ─────────────────────────

alter table public.profiles   enable row level security;
alter table public.trips      enable row level security;
alter table public.members    enable row level security;
alter table public.activities enable row level security;
alter table public.bills      enable row level security;
alter table public.transfers  enable row level security;
alter table public.hotels     enable row level security;
alter table public.votes      enable row level security;

revoke all on public.profiles, public.trips, public.members, public.activities,
  public.bills, public.transfers, public.hotels, public.votes from anon, authenticated;

grant usage on schema public, private to authenticated;
grant select on public.profiles, public.trips, public.members to authenticated;
grant update (name, bio, color, prompt_pay, banks, prefs) on public.profiles to authenticated;
grant update (name, dest, start_date, end_date) on public.trips to authenticated;
grant delete on public.trips to authenticated;
grant insert (id, trip_id, name, color) on public.members to authenticated;
grant select, insert, update, delete on public.activities, public.bills, public.transfers, public.hotels to authenticated;
grant select, insert, delete on public.votes to authenticated;

create policy own_select on public.profiles for select to authenticated using (id = (select auth.uid()));
create policy own_update on public.profiles for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));

create policy member_select on public.trips for select to authenticated using (private.is_member(id));
create policy member_update on public.trips for update to authenticated using (private.is_member(id)) with check (private.is_member(id));
create policy owner_delete on public.trips for delete to authenticated using (private.is_owner(id));

create policy member_select on public.members for select to authenticated using (private.is_member(trip_id));
create policy add_friend on public.members for insert to authenticated
  with check (private.is_member(trip_id) and user_id is null and role = 'MEMBER');

create policy member_all on public.activities for all to authenticated using (private.is_member(trip_id)) with check (private.is_member(trip_id));
create policy member_all on public.bills      for all to authenticated using (private.is_member(trip_id)) with check (private.is_member(trip_id));
create policy member_all on public.transfers  for all to authenticated using (private.is_member(trip_id)) with check (private.is_member(trip_id));
create policy member_all on public.hotels     for all to authenticated using (private.is_member(trip_id)) with check (private.is_member(trip_id));

create policy member_select on public.votes for select to authenticated
  using (exists (select 1 from public.hotels h where h.id = hotel_id and private.is_member(h.trip_id)));
create policy own_insert on public.votes for insert to authenticated
  with check (exists (
    select 1 from public.members m join public.hotels h on h.trip_id = m.trip_id
    where m.id = member_id and h.id = hotel_id and m.user_id = (select auth.uid())));
create policy own_delete on public.votes for delete to authenticated
  using (exists (select 1 from public.members m where m.id = member_id and m.user_id = (select auth.uid())));

-- ── ฟังก์ชันที่แอปเรียก ──────────────────────────────────────────────────────

-- ข้อมูลทั้งหมดของฉันในคำขอเดียว รูปร่างตรงกับ Snapshot ใน Models.swift
create function public.app_snapshot() returns jsonb
language sql stable security invoker set search_path = '' as $$
  select jsonb_build_object(
    'me', (
      select jsonb_build_object('id', p.id, 'name', p.name, 'email', coalesce(auth.jwt() ->> 'email', ''), 'bio', p.bio,
        'color', p.color, 'promptPay', p.prompt_pay, 'banks', p.banks, 'prefs', p.prefs)
      from public.profiles p where p.id = (select auth.uid())),
    'trips', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', t.id, 'name', t.name, 'dest', t.dest, 'start', t.start_date, 'end', t.end_date, 'code', t.code,
        'members', (select jsonb_agg(jsonb_build_object('id', m.id, 'userID', m.user_id, 'name', m.name, 'email', m.email,
            'color', m.color, 'role', m.role) order by m.seq) from public.members m where m.trip_id = t.id),
        'activities', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'day', a.day, 'time', a.time, 'title', a.title,
            'place', a.place, 'note', a.note) order by a.day, a.time, a.id) from public.activities a where a.trip_id = t.id), '[]'),
        'bills', coalesce((select jsonb_agg(jsonb_build_object('id', b.id, 'title', b.title, 'amount', b.amount, 'payer', b.payer,
            'split', b.split) order by b.seq) from public.bills b where b.trip_id = t.id), '[]'),
        'transfers', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'from', x.from_member, 'to', x.to_member,
            'amount', x.amount) order by x.seq) from public.transfers x where x.trip_id = t.id), '[]'),
        'hotels', coalesce((select jsonb_agg(jsonb_build_object('id', h.id, 'name', h.name, 'price', h.price,
            'votes', coalesce((select jsonb_agg(v.member_id) from public.votes v where v.hotel_id = h.id), '[]')) order by h.seq)
            from public.hotels h where h.trip_id = t.id), '[]')
      ) order by t.created_at desc)
      from public.trips t), '[]'))
$$;

create function public.create_trip(p_name text, p_dest text, p_start date, p_end date) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  trip uuid;
begin
  if me is null then raise exception 'NOT_SIGNED_IN'; end if;
  insert into public.trips (name, dest, start_date, end_date, code)
  values (p_name, p_dest, p_start, p_end, private.new_code()) returning id into trip;
  insert into public.members (trip_id, user_id, name, email, role)
  select trip, me, p.name, coalesce(auth.jwt() ->> 'email', ''), 'OWNER' from public.profiles p where p.id = me;
  return trip;
end $$;

-- ดูก่อนเข้าร่วม: ชื่อทริป และรายชื่อที่เพื่อนใส่ไว้แต่ยังไม่มีเจ้าของ
create function public.preview_trip(p_code text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  result jsonb;
begin
  if auth.uid() is null then raise exception 'NOT_SIGNED_IN'; end if;
  select jsonb_build_object('name', t.name, 'dest', t.dest,
    'members', (select count(*) from public.members m where m.trip_id = t.id),
    'joined', exists (select 1 from public.members m where m.trip_id = t.id and m.user_id = auth.uid()),
    'unclaimed', coalesce((select jsonb_agg(jsonb_build_object('id', m.id, 'name', m.name) order by m.seq)
      from public.members m where m.trip_id = t.id and m.user_id is null), '[]'))
  into result from public.trips t where t.code = upper(trim(p_code));
  if result is null then raise exception 'TRIP_NOT_FOUND'; end if;
  return result;
end $$;

-- p_claim = ชื่อที่เพื่อนใส่ไว้ให้ จะได้รับยอดหนี้เดิมต่อ ไม่กลายเป็นคนซ้ำ
create function public.join_trip(p_code text, p_claim uuid default null) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  trip uuid;
  my_name text;
  my_email text := coalesce(auth.jwt() ->> 'email', '');
begin
  if me is null then raise exception 'NOT_SIGNED_IN'; end if;
  select t.id into trip from public.trips t where t.code = upper(trim(p_code));
  if trip is null then raise exception 'TRIP_NOT_FOUND'; end if;
  if exists (select 1 from public.members m where m.trip_id = trip and m.user_id = me) then return trip; end if;
  select p.name into my_name from public.profiles p where p.id = me;
  if p_claim is not null then
    update public.members set user_id = me, name = my_name, email = my_email
      where id = p_claim and trip_id = trip and user_id is null;
    if not found then raise exception 'ALREADY_CLAIMED'; end if;
  else
    insert into public.members (trip_id, user_id, name, email, color) values (trip, me, my_name, my_email, '#D4537E');
  end if;
  return trip;
end $$;

-- App Store บังคับให้ลบบัญชีได้ในแอป
-- ทริปที่มีเพื่อนคนอื่นอยู่จะโอนให้เพื่อน และชื่อเรายังอยู่ในบิลเพื่อให้ยอดไม่เพี้ยน
create function public.delete_account() returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me is null then raise exception 'NOT_SIGNED_IN'; end if;
  delete from public.trips t
    where exists (select 1 from public.members m where m.trip_id = t.id and m.user_id = me)
      and not exists (select 1 from public.members m where m.trip_id = t.id and m.user_id is not null and m.user_id <> me);
  update public.members heir set role = 'OWNER'
    where heir.id in (
      select distinct on (o.trip_id) n.id
      from public.members o join public.members n on n.trip_id = o.trip_id and n.user_id is not null and n.user_id <> me
      where o.user_id = me and o.role = 'OWNER' order by o.trip_id, n.seq);
  update public.members set role = 'MEMBER', email = '', user_id = null where user_id = me;
  delete from auth.users where id = me;
end $$;

-- Postgres ให้ทุกคนเรียกฟังก์ชันได้โดยปริยาย จึงต้องปิดก่อนแล้วเปิดเฉพาะที่ใช้
revoke execute on all functions in schema private from public, anon, authenticated;
grant execute on function private.is_member(uuid), private.is_owner(uuid) to authenticated;
revoke execute on function public.app_snapshot(), public.create_trip(text, text, date, date), public.preview_trip(text),
  public.join_trip(text, uuid), public.delete_account() from public, anon;
grant execute on function public.app_snapshot(), public.create_trip(text, text, date, date), public.preview_trip(text),
  public.join_trip(text, uuid), public.delete_account() to authenticated;

commit;
