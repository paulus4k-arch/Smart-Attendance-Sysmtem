-- USTED SMART ATTENDANCE — BSc Entrepreneurship Education, Level 100
-- Run the entire script in Supabase Dashboard > SQL Editor.
-- Safe to re-run for the seeded roster. Never put a Supabase secret/service_role key in the website.

create extension if not exists pgcrypto;

create table if not exists public.attendance_students (
  id uuid primary key default gen_random_uuid(),
  index_number text not null unique,
  full_name text not null,
  department text not null default 'Business Education',
  programme text not null default 'BSc Entrepreneurship Education',
  level text not null default '100',
  created_at timestamptz not null default now()
);

create table if not exists public.attendance_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.attendance_sessions (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  venue_name text not null,
  latitude double precision not null,
  longitude double precision not null,
  radius_m integer not null default 150 check (radius_m between 20 and 2000),
  is_open boolean not null default true,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  closed_at timestamptz
);

create table if not exists public.attendance_records (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.attendance_students(id),
  session_id uuid not null references public.attendance_sessions(id),
  latitude double precision not null,
  longitude double precision not null,
  accuracy_m double precision not null,
  distance_m double precision not null,
  selfie_path text,
  submitted_at timestamptz not null default now(),
  unique(student_id, session_id)
);

create index if not exists attendance_records_session_idx
  on public.attendance_records(session_id);
create index if not exists attendance_records_student_idx
  on public.attendance_records(student_id);

-- Seed only the 25 supplied Level 100 Entrepreneurship Education students.
insert into public.attendance_students(index_number, full_name, department, programme, level)
values
('5263600001','Adowaa Sarkodie Vincential','Business Education','BSc Entrepreneurship Education','100'),
('5263600002','Amankwaa Alice','Business Education','BSc Entrepreneurship Education','100'),
('5263600003','Ameah Lawrencia Antwiwaa','Business Education','BSc Entrepreneurship Education','100'),
('5263600004','Kyei Philip','Business Education','BSc Entrepreneurship Education','100'),
('5263600005','Oduro Anastasia','Business Education','BSc Entrepreneurship Education','100'),
('5263600006','Opoku Suzzy','Business Education','BSc Entrepreneurship Education','100'),
('5263600007','Darko Rebecca Kwakyewaa','Business Education','BSc Entrepreneurship Education','100'),
('5263600008','Eshun Gloria','Business Education','BSc Entrepreneurship Education','100'),
('5263600009','Opoku Kelvin Acheampong','Business Education','BSc Entrepreneurship Education','100'),
('5263600010','Joyce Nyarko','Business Education','BSc Entrepreneurship Education','100'),
('5263600011','Harriet Aboagyewaa','Business Education','BSc Entrepreneurship Education','100'),
('5263600012','Adusei Evelyn','Business Education','BSc Entrepreneurship Education','100'),
('5263600013','Danso Vanessa Yeboah','Business Education','BSc Entrepreneurship Education','100'),
('5263600014','Boateng Francis','Business Education','BSc Entrepreneurship Education','100'),
('5263600015','Agyemang Love','Business Education','BSc Entrepreneurship Education','100'),
('5263600016','Robert Alale','Business Education','BSc Entrepreneurship Education','100'),
('5263600017','Harun Khairiya','Business Education','BSc Entrepreneurship Education','100'),
('5263600018','Boatemaa Sandra','Business Education','BSc Entrepreneurship Education','100'),
('5263600019','Osei Bonsu Vivian','Business Education','BSc Entrepreneurship Education','100'),
('5263600020','Sarfo Agyemang Emmanuel','Business Education','BSc Entrepreneurship Education','100'),
('5263600021','Annim Beatrice','Business Education','BSc Entrepreneurship Education','100'),
('5263600022','Adjei Tweneboah Yaw','Business Education','BSc Entrepreneurship Education','100'),
('5263600023','Mina Agyiewaa Asamoah','Business Education','BSc Entrepreneurship Education','100'),
('5263600024','Alhassan Napari','Business Education','BSc Entrepreneurship Education','100'),
('5263600025','Janet Appiah','Business Education','BSc Entrepreneurship Education','100')
on conflict(index_number) do update set
  full_name=excluded.full_name, department=excluded.department,
  programme=excluded.programme, level=excluded.level;

create or replace function public.is_attendance_admin()
returns boolean language sql stable security definer
set search_path=public
as $$
  select exists(select 1 from public.attendance_admins a where a.user_id=auth.uid());
$$;

alter table public.attendance_students enable row level security;
alter table public.attendance_admins enable row level security;
alter table public.attendance_sessions enable row level security;
alter table public.attendance_records enable row level security;

drop policy if exists "admin reads attendance roster" on public.attendance_students;
create policy "admin reads attendance roster" on public.attendance_students
for select to authenticated using (public.is_attendance_admin());

drop policy if exists "admin reads own admin row" on public.attendance_admins;
create policy "admin reads own admin row" on public.attendance_admins
for select to authenticated using (user_id=auth.uid());

drop policy if exists "admin manages sessions" on public.attendance_sessions;
create policy "admin manages sessions" on public.attendance_sessions
for all to authenticated using (public.is_attendance_admin())
with check (public.is_attendance_admin());

drop policy if exists "admin reads attendance records" on public.attendance_records;
create policy "admin reads attendance records" on public.attendance_records
for select to authenticated using (public.is_attendance_admin());

grant usage on schema public to anon, authenticated;
grant select on public.attendance_students, public.attendance_sessions to anon, authenticated;
grant select, insert, update, delete on public.attendance_sessions to authenticated;
grant select on public.attendance_records to authenticated;
grant select on public.attendance_admins to authenticated;

-- Student lookup exposes only the row matching the index number entered.
create or replace function public.lookup_attendance_student(p_index text)
returns table(index_number text, full_name text, department text, programme text, level text)
language sql security definer set search_path=public
as $$
  select s.index_number, s.full_name, s.department, s.programme, s.level
  from public.attendance_students s
  where s.index_number=p_index
  limit 1;
$$;
grant execute on function public.lookup_attendance_student(text) to anon, authenticated;

create or replace function public.get_open_attendance_session()
returns table(id uuid, title text, venue_name text, latitude double precision,
              longitude double precision, radius_m integer)
language sql security definer set search_path=public
as $$
  select a.id, a.title, a.venue_name, a.latitude, a.longitude, a.radius_m
  from public.attendance_sessions a
  where a.is_open=true order by a.created_at desc limit 1;
$$;
grant execute on function public.get_open_attendance_session() to anon, authenticated;

-- Server-side geofence check and duplicate prevention.
create or replace function public.submit_student_attendance(
  p_index text, p_session uuid, p_lat double precision, p_lng double precision, p_accuracy double precision
)
returns table(record_id uuid, distance_m double precision)
language plpgsql security definer set search_path=public
as $$
declare
  v_student uuid;
  v_session public.attendance_sessions%rowtype;
  v_distance double precision;
  v_record uuid;
begin
  select id into v_student from public.attendance_students where index_number=p_index;
  if v_student is null then raise exception 'Student index number not found.'; end if;

  select * into v_session from public.attendance_sessions
    where id=p_session and is_open=true;
  if not found then raise exception 'This attendance session is closed.'; end if;

  if p_lat is null or p_lng is null or p_accuracy is null then
    raise exception 'Location permission is required.';
  end if;
  if p_accuracy > 150 then raise exception 'Location accuracy is too low. Move to an open area and try again.'; end if;

  v_distance := 6371000 * 2 * asin(sqrt(
    power(sin(radians(p_lat-v_session.latitude)/2),2) +
    cos(radians(v_session.latitude))*cos(radians(p_lat))*
    power(sin(radians(p_lng-v_session.longitude)/2),2)
  ));

  if v_distance > v_session.radius_m then
    raise exception 'You are outside the attendance location radius. Distance: % metres.', round(v_distance);
  end if;

  insert into public.attendance_records(student_id,session_id,latitude,longitude,accuracy_m,distance_m)
  values(v_student,p_session,p_lat,p_lng,p_accuracy,v_distance)
  on conflict(student_id,session_id) do nothing
  returning id into v_record;

  if v_record is null then
    -- Permit a retry only when the attendance row exists but the selfie upload did not finish.
    select id into v_record from public.attendance_records
      where student_id=v_student and session_id=p_session and selfie_path is null;
    if v_record is null then
      raise exception 'Attendance has already been recorded for this session.';
    end if;
  end if;
  return query select v_record, v_distance;
end;
$$;
grant execute on function public.submit_student_attendance(text,uuid,double precision,double precision,double precision) to anon, authenticated;

-- A selfie can be uploaded only after an attendance record exists for that student/session path.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('attendance-selfies','attendance-selfies',false,5242880,array['image/jpeg'])
on conflict(id) do update set public=false, file_size_limit=5242880, allowed_mime_types=array['image/jpeg'];

create or replace function public.can_upload_attendance_selfie(p_session text,p_index text)
returns boolean language sql stable security definer set search_path=public
as $$
  select exists (
    select 1 from public.attendance_records r
    join public.attendance_students s on s.id=r.student_id
    where r.session_id::text=p_session
      and s.index_number=p_index
      and r.selfie_path is null
  );
$$;
grant execute on function public.can_upload_attendance_selfie(text,text) to anon, authenticated;

drop policy if exists "student uploads selfie after attendance" on storage.objects;
create policy "student uploads selfie after attendance"
on storage.objects for insert to anon, authenticated
with check (
  bucket_id='attendance-selfies'
  and array_length(storage.foldername(name),1)=2
  and public.can_upload_attendance_selfie((storage.foldername(name))[1],(storage.foldername(name))[2])
);

drop policy if exists "admin views attendance selfies" on storage.objects;
create policy "admin views attendance selfies"
on storage.objects for select to authenticated
using (bucket_id='attendance-selfies' and public.is_attendance_admin());

create or replace function public.attach_attendance_selfie(p_index text,p_session uuid,p_path text)
returns boolean language plpgsql security definer set search_path=public
as $$
declare v_student uuid;
begin
  select id into v_student from public.attendance_students where index_number=p_index;
  if v_student is null then raise exception 'Student not found.'; end if;
  if p_path <> p_session::text || '/' || p_index || '/selfie.jpg' then
    raise exception 'Invalid selfie path.';
  end if;
  update public.attendance_records
    set selfie_path=p_path
    where student_id=v_student and session_id=p_session and selfie_path is null;
  if not found then raise exception 'Attendance record not found or selfie already attached.'; end if;
  return true;
end;
$$;
grant execute on function public.attach_attendance_selfie(text,uuid,text) to anon, authenticated;

-- Admin setup:
-- 1. Create an administrator account in Authentication > Users > Add user.
-- 2. Copy that user's UUID and email.
-- 3. Run:
-- insert into public.attendance_admins(user_id,email)
-- values ('PASTE-AUTH-USER-UUID-HERE','YOUR-ADMIN-EMAIL-HERE')
-- on conflict(user_id) do nothing;
