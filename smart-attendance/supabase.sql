create table if not exists students(index_no text primary key, name text not null,
 programme text not null default 'BSc Entrepreneurship Education',
 department text not null default 'Business Education', level int not null default 100);
create table if not exists sessions(code text primary key, title text not null, open boolean not null default true,
 lat float8, lng float8, created_at timestamptz default now());
create table if not exists attendance(id bigint generated always as identity primary key,
 code text references sessions on delete cascade, index_no text references students,
 photo text, distance int, at timestamptz default now(), unique(code,index_no));
alter table students enable row level security;
alter table sessions enable row level security;
alter table attendance enable row level security;
grant all on students, sessions, attendance to service_role;
insert into students(index_no,name) select (5263600000+n)::text, x from unnest(array[
'Adowaa Sarkodie Vincential','Amankwaa Alice','Ameah Lawrencia Antwiwaa','Kyei Philip','Oduro Anastasia','Opoku Suzzy','Darko Rebecca Kwakyewaa','Eshun Gloria','Opoku Kelvin Acheampong','Joyce Nyarko','Harriet Aboagyewaa','Adusei Evelyn','Danso Vanessa Yeboah','Boateng Francis','Agyemang Love','Robert Alale','Harun Khairiya','Boatemaa Sandra','Osei Bonsu Vivian','Sarfo Agyemang Emmanuel','Annim Beatrice','Adjei Tweneboah Yaw','Mina Agyiewaa Asamoah','Alhassan Napari','Janet Appiah'
]) with ordinality as t(x,n) on conflict do nothing;
