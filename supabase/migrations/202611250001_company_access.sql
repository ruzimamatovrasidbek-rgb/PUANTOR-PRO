begin;
create schema if not exists puantor_private;
revoke all on schema puantor_private from public;
grant usage on schema puantor_private to authenticated;

create table public.companies (
 id uuid primary key default gen_random_uuid(),
 name text not null check (length(trim(name)) between 1 and 120)
);
create table public.company_members (
 company_id uuid not null references public.companies(id),
 user_id uuid not null references auth.users(id),
 role text not null check (role in ('owner','admin','director','timekeeper','finance','worker')),
 primary key (company_id,user_id)
);
create index company_members_user_idx on public.company_members(user_id,company_id);
create table public.sites (
 company_id uuid not null references public.companies(id),
 id uuid not null default gen_random_uuid(),
 name text not null check (length(trim(name)) between 1 and 120),
 primary key (company_id,id)
);
create table public.crews (
 company_id uuid not null,
 id uuid not null default gen_random_uuid(),
 site_id uuid not null,
 name text not null check (length(trim(name)) between 1 and 120),
 primary key (company_id,id),
 foreign key (company_id,site_id) references public.sites(company_id,id)
);
create table public.employees (
 company_id uuid not null,
 id uuid not null default gen_random_uuid(),
 crew_id uuid not null,
 name text not null check (length(trim(name)) between 1 and 120),
 primary key (company_id,id),
 foreign key (company_id,crew_id) references public.crews(company_id,id)
);
create table public.attendance (
 company_id uuid not null,
 employee_id uuid not null,
 work_day date not null,
 status text not null check (status in ('present','absent','halfDay','permitted','sick','rest','leave','holiday','late','overtime')),
 primary key (company_id,employee_id,work_day),
 foreign key (company_id,employee_id) references public.employees(company_id,id)
);
create index attendance_company_day_idx on public.attendance(company_id,work_day);
create table public.payroll (
 company_id uuid not null,
 employee_id uuid not null,
 month date not null check (extract(day from month) = 1),
 currency text not null check (currency ~ '^[A-Z]{3}$'),
 amount_minor bigint not null check (amount_minor >= 0),
 primary key (company_id,employee_id,month,currency),
 foreign key (company_id,employee_id) references public.employees(company_id,id)
);
create table public.advances (
 company_id uuid not null,
 id uuid not null default gen_random_uuid(),
 employee_id uuid not null,
 paid_on date not null,
 currency text not null check (currency ~ '^[A-Z]{3}$'),
 amount_minor bigint not null check (amount_minor > 0),
 primary key (company_id,id),
 foreign key (company_id,employee_id) references public.employees(company_id,id)
);
create table public.company_entitlements (
 company_id uuid primary key references public.companies(id),
 plan text not null check (plan in ('free','offline_premium','business','enterprise')),
 expires_at timestamptz
);
create table public.conversations (
 company_id uuid not null references public.companies(id),
 id uuid not null default gen_random_uuid(),
 title text not null check (length(trim(title)) between 1 and 120),
 primary key (company_id,id)
);
create table public.conversation_members (
 company_id uuid not null,
 conversation_id uuid not null,
 user_id uuid not null,
 primary key (company_id,conversation_id,user_id),
 foreign key (company_id,conversation_id) references public.conversations(company_id,id),
 foreign key (company_id,user_id) references public.company_members(company_id,user_id) on delete cascade
);
create table public.messages (
 company_id uuid not null,
 conversation_id uuid not null,
 id uuid not null,
 sender_id uuid not null default auth.uid() references auth.users(id),
 body text not null check (length(trim(body)) between 1 and 4000),
 created_at timestamptz not null default now(),
 primary key (company_id,conversation_id,id),
 foreign key (company_id,conversation_id) references public.conversations(company_id,id)
);
create index messages_chat_time_idx on public.messages(company_id,conversation_id,created_at,id);

create function puantor_private.has_role(target uuid, allowed text[])
returns boolean language sql stable security definer set search_path = ''
as $$
 select exists(select 1 from public.company_members m
 where m.company_id = target and m.user_id = (select auth.uid())
 and m.role = any(allowed))
$$;
create function puantor_private.in_chat(target uuid, chat uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
 select exists(select 1 from public.conversation_members m
 where m.company_id = target and m.conversation_id = chat
 and m.user_id = (select auth.uid()))
$$;
revoke all on function puantor_private.has_role(uuid,text[]) from public, anon, authenticated;
revoke all on function puantor_private.in_chat(uuid,uuid) from public, anon, authenticated;
grant execute on function puantor_private.has_role(uuid,text[]) to authenticated;
grant execute on function puantor_private.in_chat(uuid,uuid) to authenticated;

do $$
declare t text;
begin
 foreach t in array array['companies','company_members','sites','crews','employees','attendance','payroll','advances','company_entitlements','conversations','conversation_members','messages'] loop
  execute format('alter table public.%I enable row level security',t);
  execute format('revoke all on public.%I from public, anon, authenticated',t);
  execute format('grant select on public.%I to authenticated',t);
 end loop;
 foreach t in array array['sites','crews','employees','attendance'] loop
  execute format('create policy staff_read on public.%I for select to authenticated using (puantor_private.has_role(company_id,array[''owner'',''admin'',''director'',''timekeeper'',''finance'']))',t);
  execute format('grant insert, update on public.%I to authenticated',t);
  execute format('create policy staff_insert on public.%I for insert to authenticated with check (puantor_private.has_role(company_id,%L::text[]))',t,
   case when t = 'attendance' then '{owner,admin,timekeeper}' else '{owner,admin}' end);
  execute format('create policy staff_update on public.%I for update to authenticated using (puantor_private.has_role(company_id,%L::text[])) with check (puantor_private.has_role(company_id,%L::text[]))',t,
   case when t = 'attendance' then '{owner,admin,timekeeper}' else '{owner,admin}' end,
   case when t = 'attendance' then '{owner,admin,timekeeper}' else '{owner,admin}' end);
 end loop;
 foreach t in array array['payroll','advances','company_entitlements'] loop
  execute format('create policy finance_read on public.%I for select to authenticated using (puantor_private.has_role(company_id,array[''owner'',''director'',''finance'']))',t);
 end loop;
end $$;
-- Identity and parent tenant columns are not writable through the Data API.
revoke update on public.sites, public.crews, public.employees, public.attendance from authenticated;
grant update(name) on public.sites to authenticated;
grant update(name,site_id) on public.crews to authenticated;
grant update(name,crew_id) on public.employees to authenticated;
grant update(status) on public.attendance to authenticated;
create policy company_read on public.companies for select to authenticated using
 (puantor_private.has_role(id,array['owner','admin','director','timekeeper','finance','worker']));
create policy membership_read on public.company_members for select to authenticated using (user_id = (select auth.uid()));
create policy chat_read on public.conversations for select to authenticated using (puantor_private.in_chat(company_id,id));
create policy chat_members_read on public.conversation_members for select to authenticated using (user_id = (select auth.uid()));
create policy msg_read on public.messages for select to authenticated using (puantor_private.in_chat(company_id,conversation_id));
grant insert(company_id,conversation_id,id,body) on public.messages to authenticated;
create policy msg_insert on public.messages for insert to authenticated with check
 (sender_id = (select auth.uid()) and puantor_private.in_chat(company_id,conversation_id));

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('puantor-employee-photos','puantor-employee-photos',false,5242880,array['image/jpeg','image/png','image/webp']),
 ('puantor-chat-files','puantor-chat-files',false,10485760,array['image/jpeg','image/png','application/pdf']);

create policy puantor_photo_read on storage.objects for select to authenticated using (
 bucket_id = 'puantor-employee-photos'
 and exists (select 1 from public.employees e
 where e.company_id::text = (storage.foldername(storage.objects.name))[1]
   and e.id::text = (storage.foldername(storage.objects.name))[2])
);
create policy puantor_photo_insert on storage.objects for insert to authenticated with check (
 bucket_id = 'puantor-employee-photos'
 and exists (select 1 from public.employees e
 where e.company_id::text = (storage.foldername(storage.objects.name))[1]
   and e.id::text = (storage.foldername(storage.objects.name))[2]
   and puantor_private.has_role(e.company_id,array['owner','admin']))
);
create policy puantor_chat_file_read on storage.objects for select to authenticated using (
 bucket_id = 'puantor-chat-files'
 and exists (select 1 from public.conversations c
 where c.company_id::text = (storage.foldername(storage.objects.name))[1]
   and c.id::text = (storage.foldername(storage.objects.name))[2])
);
create policy puantor_chat_file_insert on storage.objects for insert to authenticated with check (
 bucket_id = 'puantor-chat-files'
 and exists (select 1 from public.conversations c
 where c.company_id::text = (storage.foldername(storage.objects.name))[1]
   and c.id::text = (storage.foldername(storage.objects.name))[2])
);
commit;
