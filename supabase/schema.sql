-- GOD-SPEED database. Run once in Supabase: SQL Editor > New query > paste > Run.
-- Three levels: admin (whole college), hod (one department), teacher.
create extension if not exists pgcrypto with schema extensions;

create table colleges (
  id uuid primary key default gen_random_uuid(),
  name text not null unique
);
create table departments (
  id uuid primary key default gen_random_uuid(),
  college_id uuid not null references colleges on delete cascade,
  name text not null,
  unique (college_id, name)
);
create table academic_years (
  id uuid primary key default gen_random_uuid(),
  department_id uuid not null references departments on delete cascade,
  name text not null,
  unique (department_id, name)
);
create table profiles (
  id uuid primary key references auth.users on delete cascade,
  college_id uuid not null references colleges,
  department_id uuid references departments,
  username text not null unique,
  full_name text not null,
  designation text not null default '',
  role text not null check (role in ('admin','hod','teacher')),
  check ((role = 'admin') = (department_id is null))
);
create table subjects (
  id uuid primary key,
  department_id uuid not null references departments,
  year_id uuid not null references academic_years on delete cascade,
  code text not null,
  name text not null,
  semester int not null default 1,
  credits int not null default 4,
  type text not null default 'theory' check (type in ('theory','lab')),
  teacher_id uuid references profiles on delete set null
);
-- uploader says who may attach documents: the HOD or the subject's teacher.
create table course_items (
  id uuid primary key,
  department_id uuid not null references departments,
  subject_id uuid not null references subjects on delete cascade,
  position int not null default 0,
  title text not null,
  uploader text not null default 'teacher' check (uploader in ('hod','teacher')),
  kind text not null default ''
);
create table item_files (
  id uuid primary key,
  department_id uuid not null references departments,
  subject_id uuid not null references subjects on delete cascade,
  item_id uuid not null references course_items on delete cascade,
  name text not null,
  path text not null,
  size bigint not null default 0,
  uploaded_by uuid,
  created_at timestamptz not null default now()
);
create table outcomes (
  id uuid primary key,
  department_id uuid not null references departments,
  subject_id uuid not null references subjects on delete cascade,
  code text not null,
  title text not null default '',
  description text not null default '',
  bloom text not null default '',
  po jsonb not null default '{}',
  justification text not null default ''
);
-- One document per academic year: heading, periods, rows (day + class group) and blocks.
create table timetables (
  id uuid primary key,
  department_id uuid not null references departments,
  year_id uuid not null references academic_years on delete cascade,
  data jsonb not null default '{}',
  check (id = year_id)
);
create table attainment (
  id uuid primary key references subjects on delete cascade,
  subject_id uuid not null references subjects on delete cascade,
  department_id uuid not null references departments,
  data jsonb not null default '{}',
  check (id = subject_id)
);

-- Helpers. security definer so the policies don't recurse into profiles.
create function my_role() returns text language sql stable security definer set search_path = public as
  $$ select role from profiles where id = auth.uid() $$;
create function my_college() returns uuid language sql stable security definer set search_path = public as
  $$ select college_id from profiles where id = auth.uid() $$;
create function my_department() returns uuid language sql stable security definer set search_path = public as
  $$ select department_id from profiles where id = auth.uid() $$;
-- The user's own department, or any department of the college for an admin.
create function in_scope(dept uuid) returns boolean language sql stable security definer set search_path = public as
  $$ select dept is not null and (dept = my_department()
       or (my_role() = 'admin' and exists (select 1 from departments d where d.id = dept and d.college_id = my_college()))) $$;
-- Admin, or the HOD of that department.
create function is_head(dept uuid) returns boolean language sql stable security definer set search_path = public as
  $$ select in_scope(dept) and my_role() in ('admin','hod') $$;
create function in_department(uid uuid, dept uuid) returns boolean language sql stable security definer set search_path = public as
  $$ select exists (select 1 from profiles where id = uid and department_id = dept) $$;
create function subject_in(sid uuid, dept uuid) returns boolean language sql stable security definer set search_path = public as
  $$ select exists (select 1 from subjects where id = sid and department_id = dept) $$;
create function year_in(yid uuid, dept uuid) returns boolean language sql stable security definer set search_path = public as
  $$ select exists (select 1 from academic_years where id = yid and department_id = dept) $$;
create function item_in(iid uuid, sid uuid, dept uuid) returns boolean language sql stable security definer set search_path = public as
  $$ select exists (select 1 from course_items where id = iid and subject_id = sid and department_id = dept) $$;
-- Heads see every subject of their department; a teacher sees only the ones they teach.
create function can_read_subject(sid uuid) returns boolean language sql stable security definer set search_path = public as
  $$ select exists (select 1 from subjects s where s.id = sid and in_scope(s.department_id)
       and (is_head(s.department_id) or s.teacher_id = auth.uid())) $$;
-- Department-wide HOD items (course file items 1-3): every teacher of the department can read them
-- in any subject, so the HOD uploads once.
create function shared_item(iid uuid) returns boolean language sql stable security definer set search_path = public as
  $$ select exists (select 1 from course_items i where i.id = iid and i.uploader = 'hod' and i.kind = '' and in_scope(i.department_id)) $$;
-- HOD-only items: admin or HOD write. Teacher items: only the subject's teacher writes.
create function can_write_item(iid uuid) returns boolean language sql stable security definer set search_path = public as
  $$ select exists (select 1 from course_items i join subjects s on s.id = i.subject_id
       where i.id = iid and in_scope(i.department_id)
         and ((i.uploader = 'hod' and is_head(i.department_id)) or (i.uploader = 'teacher' and s.teacher_id = auth.uid()))) $$;

alter table colleges enable row level security;
alter table departments enable row level security;
alter table academic_years enable row level security;
alter table profiles enable row level security;
alter table subjects enable row level security;
alter table course_items enable row level security;
alter table item_files enable row level security;
alter table outcomes enable row level security;
alter table timetables enable row level security;
alter table attainment enable row level security;

-- College names are public: the login screen lists them.
create policy read_colleges on colleges for select using (true);

create policy read_departments on departments for select
  using (college_id = my_college() and (my_role() = 'admin' or id = my_department()));
create policy admin_add_departments on departments for insert
  with check (my_role() = 'admin' and college_id = my_college());
create policy admin_edit_departments on departments for update
  using (my_role() = 'admin' and college_id = my_college()) with check (college_id = my_college());

create policy read_years on academic_years for select using (in_scope(department_id));
create policy head_years on academic_years for all using (is_head(department_id)) with check (is_head(department_id));

-- Logins are created and removed only through the functions below.
create policy read_profiles on profiles for select
  using (college_id = my_college() and (my_role() = 'admin' or department_id = my_department()));

-- Everyone in the department sees the subject list, so teachers can choose theirs.
create policy read_subjects on subjects for select using (in_scope(department_id));
create policy head_add_subjects on subjects for insert with check (
  is_head(department_id) and year_in(year_id, department_id)
  and (teacher_id is null or in_department(teacher_id, department_id)));
create policy edit_subjects on subjects for update using (in_scope(department_id))
  with check (in_scope(department_id) and (teacher_id is null or in_department(teacher_id, department_id)));
create policy head_delete_subjects on subjects for delete using (is_head(department_id));

-- A teacher may only take a free subject or give up their own; nothing else changes.
create function guard_subjects() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or is_head(old.department_id) then return new; end if;
  if (new.id, new.department_id, new.year_id, new.code, new.name, new.semester, new.credits, new.type)
     is distinct from (old.id, old.department_id, old.year_id, old.code, old.name, old.semester, old.credits, old.type) then
    raise exception 'Only the HOD can edit subject details.';
  end if;
  if new.teacher_id is not null and new.teacher_id <> auth.uid() then
    raise exception 'You can only assign a subject to yourself.';
  end if;
  if new.teacher_id is not null and old.teacher_id is not null and old.teacher_id <> auth.uid() then
    raise exception 'Another teacher already has this subject.';
  end if;
  if new.teacher_id is null and old.teacher_id is distinct from auth.uid() then
    raise exception 'You can only release your own subject.';
  end if;
  return new;
end $$;
create trigger guard_subjects before update on subjects for each row execute function guard_subjects();

-- The index itself (add, rename, delete) belongs to the HOD and admin.
create policy read_items on course_items for select using (can_read_subject(subject_id) or shared_item(id));
create policy head_items on course_items for all
  using (is_head(department_id)) with check (is_head(department_id) and subject_in(subject_id, department_id));

create policy read_files on item_files for select using (can_read_subject(subject_id) or shared_item(item_id));
create policy add_files on item_files for insert with check (
  can_write_item(item_id) and item_in(item_id, subject_id, department_id) and uploaded_by = auth.uid());
create policy edit_files on item_files for update using (can_write_item(item_id))
  with check (can_write_item(item_id) and item_in(item_id, subject_id, department_id));
create policy delete_files on item_files for delete using (can_write_item(item_id));

create policy read_outcomes on outcomes for select using (can_read_subject(subject_id));
create policy head_outcomes on outcomes for all
  using (is_head(department_id)) with check (is_head(department_id) and subject_in(subject_id, department_id));

create policy read_timetables on timetables for select using (in_scope(department_id));
create policy head_timetables on timetables for all
  using (is_head(department_id)) with check (is_head(department_id) and year_in(year_id, department_id));

-- Attainment: everyone who can read the subject sees it; only the subject's own teacher edits it.
create policy read_attainment on attainment for select using (can_read_subject(subject_id));
create policy write_attainment on attainment for all
  using (exists (select 1 from subjects s where s.id = subject_id and s.teacher_id = auth.uid()))
  with check (exists (select 1 from subjects s where s.id = subject_id and s.teacher_id = auth.uid())
              and subject_in(subject_id, department_id));

-- People management. Admin: any HOD or teacher of the college. HOD: teachers of their department.
create function can_manage(target uuid) returns boolean language sql stable security definer set search_path = public as
  $$ select exists (select 1 from profiles t where t.id = target and t.id <> auth.uid()
       and ((my_role() = 'admin' and t.college_id = my_college())
         or (my_role() = 'hod' and t.department_id = my_department() and t.role = 'teacher'))) $$;

create function add_member(new_id uuid, new_username text, new_name text, new_designation text, new_role text, new_department uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if my_role() not in ('admin','hod') then raise exception 'Not allowed.'; end if;
  if new_role not in ('admin','hod','teacher') then raise exception 'Choose admin, HOD or teacher.'; end if;
  if new_role = 'admin' then
    if my_role() <> 'admin' then raise exception 'Only an admin can add another admin.'; end if;
    new_department := null;
  else
    if not is_head(new_department) then raise exception 'Not allowed.'; end if;
    if my_role() = 'hod' and new_role <> 'teacher' then raise exception 'Only the admin can add an HOD.'; end if;
  end if;
  if not exists (select 1 from auth.users where id = new_id and email = lower(new_username) || '@godspeed.app') then
    raise exception 'Login not found.';
  end if;
  insert into profiles (id, college_id, department_id, username, full_name, designation, role)
  values (new_id, my_college(), new_department, lower(new_username), new_name, new_designation, new_role);
end $$;

-- An admin's role stays admin; everyone else is HOD or teacher.
create function update_member(target uuid, new_name text, new_designation text, new_role text)
returns void language plpgsql security definer set search_path = public as $$
declare old_role text;
begin
  if not can_manage(target) then raise exception 'Not allowed.'; end if;
  select role into old_role from profiles where id = target;
  if old_role = 'admin' then new_role := 'admin';
  elsif new_role not in ('hod','teacher') or (my_role() = 'hod' and new_role <> 'teacher') then
    raise exception 'Only the admin can change a role.';
  end if;
  update profiles set full_name = new_name, designation = new_designation, role = new_role where id = target;
end $$;

create function remove_member(target uuid) returns void language plpgsql security definer set search_path = public as $$
begin
  if not can_manage(target) then raise exception 'Not allowed.'; end if;
  delete from auth.users where id = target;
end $$;

create function reset_member_password(target uuid, new_password text)
returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  if not can_manage(target) then raise exception 'Not allowed.'; end if;
  if length(new_password) < 8 then raise exception 'Use at least 8 characters.'; end if;
  update auth.users set encrypted_password = crypt(new_password, gen_salt('bf')), updated_at = now() where id = target;
end $$;

revoke execute on function add_member, update_member, remove_member, reset_member_password from public, anon;
grant execute on function add_member, update_member, remove_member, reset_member_password to authenticated;

-- Private file storage. Paths are department/subject/item/file.
insert into storage.buckets (id, name, public, file_size_limit) values ('course-files', 'course-files', false, 20971520);

create function safe_uuid(t text) returns uuid language sql immutable as
  $$ select case when t ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then t::uuid end $$;
create function can_read_path(path text) returns boolean language sql stable security definer set search_path = public as
  $$ select exists (select 1 from subjects s where s.id = safe_uuid(split_part(path, '/', 2))
       and s.department_id::text = split_part(path, '/', 1) and can_read_subject(s.id))
     or shared_item(safe_uuid(split_part(path, '/', 3))) $$;
create function can_write_path(path text) returns boolean language sql stable security definer set search_path = public as
  $$ select can_write_item(safe_uuid(split_part(path, '/', 3)))
       and item_in(safe_uuid(split_part(path, '/', 3)), safe_uuid(split_part(path, '/', 2)), safe_uuid(split_part(path, '/', 1))) $$;

create policy read_objects on storage.objects for select using (bucket_id = 'course-files' and can_read_path(name));
create policy add_objects on storage.objects for insert with check (bucket_id = 'course-files' and can_write_path(name));
create policy edit_objects on storage.objects for update using (bucket_id = 'course-files' and can_write_path(name));
-- Heads can also clear a department's files when they delete a subject or an item.
create policy delete_objects on storage.objects for delete using (
  bucket_id = 'course-files' and (can_write_path(name) or is_head(safe_uuid(split_part(name, '/', 1)))));
