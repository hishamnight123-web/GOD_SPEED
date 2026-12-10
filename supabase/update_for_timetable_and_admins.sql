-- Run this ONLY if you already ran an older schema.sql in your Supabase project.
-- (A fresh project just runs schema.sql.) Safe to run once. SQL Editor > New query > paste > Run.

-- 1. Timetable: one document per academic year, in the layout of the printed sheet.
drop table if exists timetable_cells;
create table if not exists timetables (
  id uuid primary key,
  department_id uuid not null references departments,
  year_id uuid not null references academic_years on delete cascade,
  data jsonb not null default '{}',
  check (id = year_id)
);
alter table timetables enable row level security;
create policy read_timetables on timetables for select using (in_scope(department_id));
create policy head_timetables on timetables for all
  using (is_head(department_id)) with check (is_head(department_id) and year_in(year_id, department_id));

-- 2. Items 1-3 (HOD uploads) are readable by every teacher of the department.
create or replace function shared_item(iid uuid) returns boolean language sql stable security definer set search_path = public as
  $$ select exists (select 1 from course_items i where i.id = iid and i.uploader = 'hod' and i.kind = '' and in_scope(i.department_id)) $$;
drop policy if exists read_items on course_items;
create policy read_items on course_items for select using (can_read_subject(subject_id) or shared_item(id));
drop policy if exists read_files on item_files;
create policy read_files on item_files for select using (can_read_subject(subject_id) or shared_item(item_id));
create or replace function can_read_path(path text) returns boolean language sql stable security definer set search_path = public as
  $$ select exists (select 1 from subjects s where s.id = safe_uuid(split_part(path, '/', 2))
       and s.department_id::text = split_part(path, '/', 1) and can_read_subject(s.id))
     or shared_item(safe_uuid(split_part(path, '/', 3))) $$;

-- 3. More than one admin; only an admin can add one.
create or replace function can_manage(target uuid) returns boolean language sql stable security definer set search_path = public as
  $$ select exists (select 1 from profiles t where t.id = target and t.id <> auth.uid()
       and ((my_role() = 'admin' and t.college_id = my_college())
         or (my_role() = 'hod' and t.department_id = my_department() and t.role = 'teacher'))) $$;

create or replace function add_member(new_id uuid, new_username text, new_name text, new_designation text, new_role text, new_department uuid)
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

create or replace function update_member(target uuid, new_name text, new_designation text, new_role text)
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

drop policy if exists use_attainment on attainment;
-- Attainment: everyone who can read the subject sees it; only the subject's own teacher edits it.
create policy read_attainment on attainment for select using (can_read_subject(subject_id));
create policy write_attainment on attainment for all
  using (exists (select 1 from subjects s where s.id = subject_id and s.teacher_id = auth.uid()))
  with check (exists (select 1 from subjects s where s.id = subject_id and s.teacher_id = auth.uid())
              and subject_in(subject_id, department_id));
