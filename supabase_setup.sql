-- Run all of this in Supabase SQL Editor.
create extension if not exists pgcrypto;
create table if not exists public.students(index_number text primary key check(index_number ~ '^[0-9]{10}$'),full_name text not null,department text not null default 'Business Education',programme text not null default 'BSc Entrepreneurship Education',level text not null default '100',academic_year text not null default '2026/2027',is_active boolean not null default true,created_at timestamptz default now());
create table if not exists public.admin_users(user_id uuid primary key references auth.users(id) on delete cascade);
create table if not exists public.attendance_sessions(id uuid primary key default gen_random_uuid(),session_title text not null,course_code text not null,course_title text not null,level text not null default '100',gps_latitude double precision not null,gps_longitude double precision not null,gps_radius_m integer not null default 100,late_after_minutes integer not null default 15,starts_at timestamptz not null,closes_at timestamptz not null,is_open boolean not null default true,created_at timestamptz default now(),check(closes_at>starts_at));
create table if not exists public.attendance_records(id uuid primary key default gen_random_uuid(),index_number text not null references public.students(index_number),full_name text not null,session_id uuid not null references public.attendance_sessions(id),session_title text not null,course_code text not null,course_title text not null,level text not null,latitude double precision not null,longitude double precision not null,gps_accuracy_m double precision,distance_m double precision not null,selfie_path text not null,status text not null check(status in('Present','Late')),recorded_at timestamptz not null default now(),unique(index_number,session_id));
alter table public.students enable row level security;alter table public.admin_users enable row level security;alter table public.attendance_sessions enable row level security;alter table public.attendance_records enable row level security;
create or replace function public.is_department_admin() returns boolean language sql stable security definer set search_path=public as $$select exists(select 1 from public.admin_users where user_id=auth.uid());$$;
create policy "admin read students" on public.students for select to authenticated using(public.is_department_admin());
create policy "admin manage students" on public.students for all to authenticated using(public.is_department_admin()) with check(public.is_department_admin());
create policy "admin self read" on public.admin_users for select to authenticated using(user_id=auth.uid());
create policy "admin manage sessions" on public.attendance_sessions for all to authenticated using(public.is_department_admin()) with check(public.is_department_admin());
create policy "admin read attendance" on public.attendance_records for select to authenticated using(public.is_department_admin());
create or replace function public.lookup_student(p_index_number text) returns table(index_number text,full_name text,department text,programme text,level text) language sql security definer set search_path=public as $$select s.index_number,s.full_name,s.department,s.programme,s.level from public.students s where s.index_number=p_index_number and s.is_active=true;$$;
grant execute on function public.lookup_student(text) to anon,authenticated;
create or replace function public.get_open_attendance_sessions(p_level text) returns table(id uuid,session_title text,course_code text,starts_at timestamptz,closes_at timestamptz) language sql security definer set search_path=public as $$select a.id,a.session_title,a.course_code,a.starts_at,a.closes_at from public.attendance_sessions a where a.is_open=true and a.level=p_level and now() between a.starts_at and a.closes_at order by a.starts_at desc;$$;
grant execute on function public.get_open_attendance_sessions(text) to anon,authenticated;
create or replace function public.submit_student_attendance(p_index_number text,p_session_id uuid,p_latitude double precision,p_longitude double precision,p_accuracy double precision,p_selfie_path text) returns jsonb language plpgsql security definer set search_path=public,storage as $$
declare s public.students%rowtype; a public.attendance_sessions%rowtype; d double precision; v_status text; v_now timestamptz:=now();
begin
select * into s from public.students where index_number=p_index_number and is_active=true;
if not found then return jsonb_build_object('success',false,'message','Student not found or inactive.'); end if;
select * into a from public.attendance_sessions where id=p_session_id and is_open=true;
if not found or a.level<>s.level or v_now not between a.starts_at and a.closes_at then return jsonb_build_object('success',false,'message','Session is not open or is not assigned to your level.'); end if;
if p_latitude not between -90 and 90 or p_longitude not between -180 and 180 or p_accuracy is null or p_accuracy>100 then return jsonb_build_object('success',false,'message','GPS data is invalid or not accurate enough. Retry location verification.'); end if;
d:=6371000*2*asin(sqrt(power(sin(radians(p_latitude-a.gps_latitude)/2),2)+cos(radians(a.gps_latitude))*cos(radians(p_latitude))*power(sin(radians(p_longitude-a.gps_longitude)/2),2)));
if d>a.gps_radius_m then return jsonb_build_object('success',false,'message','You are outside the permitted attendance location.'); end if;
if p_selfie_path !~ '^[0-9a-fA-F-]{36}\.jpg$' or not exists(select 1 from storage.objects where bucket_id='attendance-selfies' and name=p_selfie_path) then return jsonb_build_object('success',false,'message','Selfie upload was not found.'); end if;
v_status:=case when v_now>a.starts_at+(a.late_after_minutes||' minutes')::interval then 'Late' else 'Present' end;
insert into public.attendance_records(index_number,full_name,session_id,session_title,course_code,course_title,level,latitude,longitude,gps_accuracy_m,distance_m,selfie_path,status,recorded_at) values(s.index_number,s.full_name,a.id,a.session_title,a.course_code,a.course_title,s.level,p_latitude,p_longitude,p_accuracy,d,p_selfie_path,v_status,v_now);
return jsonb_build_object('success',true,'status',v_status,'recorded_at',v_now,'distance_m',round(d::numeric,1));
exception when unique_violation then return jsonb_build_object('success',false,'message','Duplicate attendance: already submitted for this session.');
end;$$;
grant execute on function public.submit_student_attendance(text,uuid,double precision,double precision,double precision,text) to anon,authenticated;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('attendance-selfies','attendance-selfies',false,5242880,array['image/jpeg']) on conflict(id) do update set public=false;
create policy "upload attendance selfies" on storage.objects for insert to anon,authenticated with check(bucket_id='attendance-selfies' and name ~ '^[0-9a-fA-F-]{36}\.jpg$');
create policy "admin read attendance selfies" on storage.objects for select to authenticated using(bucket_id='attendance-selfies' and public.is_department_admin());
