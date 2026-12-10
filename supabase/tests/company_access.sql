begin;
insert into auth.users(id) values ('00000000-0000-4000-8000-000000000001'),('00000000-0000-4000-8000-000000000002');
insert into public.companies values ('10000000-0000-4000-8000-000000000001','Sinov A'),('10000000-0000-4000-8000-000000000002','Sinov B');
insert into public.company_members values
 ('10000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001','admin'),
 ('10000000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000002','owner');
insert into public.sites values
 ('10000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002','Obyekt B');
insert into public.conversations values ('10000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000001','Yopiq suhbat');
insert into public.sites values
 ('10000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','Obyekt A');
insert into public.crews values
 ('10000000-0000-4000-8000-000000000001','50000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','Brigada A'),
 ('10000000-0000-4000-8000-000000000002','50000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002','Brigada B');
insert into public.employees values
 ('10000000-0000-4000-8000-000000000001','60000000-0000-4000-8000-000000000001','50000000-0000-4000-8000-000000000001','Sinov A'),
 ('10000000-0000-4000-8000-000000000002','60000000-0000-4000-8000-000000000002','50000000-0000-4000-8000-000000000002','Sinov B');
insert into public.payroll values
 ('10000000-0000-4000-8000-000000000001','60000000-0000-4000-8000-000000000001','2026-11-01','UZS',100);
insert into storage.objects(bucket_id,name) values
 ('puantor-employee-photos','10000000-0000-4000-8000-000000000002/60000000-0000-4000-8000-000000000002/test.jpg');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $$
begin
 if (select count(*) from public.companies) <> 1 or exists (select 1 from public.companies where name = 'Sinov B')
 then raise exception 'Firma izolyatsiyasi ishlamadi'; end if;
 if exists (select 1 from public.payroll) then raise exception 'Admin maoshni o‘qiy oldi'; end if;
 if (select count(*) from public.employees) <> 1 then raise exception 'Ishchilar firmalar bo‘yicha ajratilmadi'; end if;
 if exists (select 1 from storage.objects where bucket_id = 'puantor-employee-photos') then
  raise exception 'Boshqa firmaning rasmi o‘qildi';
 end if;
 insert into storage.objects(bucket_id,name) values
 ('puantor-employee-photos','10000000-0000-4000-8000-000000000001/60000000-0000-4000-8000-000000000001/test.jpg');
 begin
  insert into storage.objects(bucket_id,name) values
  ('puantor-employee-photos','10000000-0000-4000-8000-000000000002/60000000-0000-4000-8000-000000000002/other.jpg');
  raise exception 'Boshqa firma omboriga yozish mumkin';
 exception when insufficient_privilege then null;
 end;
 if exists (select 1 from public.conversations) then raise exception 'Chat a’zoligi ishlamadi'; end if;
 insert into public.sites(company_id,name) values ('10000000-0000-4000-8000-000000000001','Obyekt A');
 begin
  insert into public.sites(company_id,name) values ('10000000-0000-4000-8000-000000000002','Ruxsatsiz');
  raise exception 'Boshqa firmaga yozish mumkin';
 exception when insufficient_privilege then null;
 end;
 begin
  insert into public.crews(company_id,site_id,name)
  values ('10000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000002','Ruxsatsiz');
  raise exception 'Firmalararo bog‘lanish mumkin';
 exception when foreign_key_violation then null;
 end;
 begin
  insert into public.company_members values ('10000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001','owner');
  raise exception 'Vakolatni o‘zgartirish mumkin';
 exception when insufficient_privilege then null;
 end;
 begin
  insert into public.messages(company_id,conversation_id,id,body)
  values ('10000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000001',
   '40000000-0000-4000-8000-000000000001','Ruxsatsiz');
  raise exception 'Chatga a’zo bo‘lmasdan yozish mumkin';
 exception when insufficient_privilege then null;
 end;
end $$;
reset role;
insert into public.conversation_members values
 ('10000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001');
set local role authenticated;
do $$
begin
 if (select count(*) from public.conversations) <> 1 then
  raise exception 'Chat a’zosi suhbatni o‘qiy olmadi';
 end if;
 insert into public.messages(company_id,conversation_id,id,body)
 values ('10000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000001',
  '40000000-0000-4000-8000-000000000001','Sinov');
 if (select sender_id from public.messages) is distinct from auth.uid() then
  raise exception 'Yuboruvchi noto‘g‘ri aniqlandi';
 end if;
 begin
  insert into public.messages(company_id,conversation_id,id,sender_id,body)
  values ('10000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000001',
   '40000000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000002','Sinov');
  raise exception 'Yuboruvchini almashtirish mumkin';
 exception when insufficient_privilege then null;
 end;
end $$;
reset role;
set local role anon;
do $$
begin
 begin
  perform 1 from public.companies;
  raise exception 'Anon rol firmalarni o‘qiy oldi';
 exception when insufficient_privilege then null;
 end;
end $$;
rollback;
