-- Run AFTER schema.sql.
-- 1. Supabase > Authentication > Users > Add user:
--      email: admin@godspeed.app   password: (choose a strong one)   tick "Auto Confirm User"
-- 2. Edit the college name below if needed, then run this in the SQL Editor.
-- You then log in to the app with username "admin", create departments, and add each HOD.
with college as (
  insert into colleges (name) values ('Government Polytechnic College, Palakkad')
  on conflict (name) do update set name = excluded.name returning id
)
insert into profiles (id, college_id, department_id, username, full_name, designation, role)
select u.id, college.id, null, 'admin', 'College Admin', 'Administrator', 'admin'
from auth.users u, college where u.email = 'admin@godspeed.app';
