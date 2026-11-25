# PUANTOR PRO uchun Supabase sozlash

## Android telefonidan migratsiyani qo‘llash

1. Chrome’da Supabase Dashboard’ga kiring va **PUANTOR-PRO** loyihasini oching.
2. GitHub’da pull request tarmog‘idagi [migratsiya faylini](supabase/migrations/202611250001_company_access.sql) oching. **Raw** yoki nusxalash tugmasi orqali butun SQL matnini oling.
3. Supabase’da **SQL Editor → New query** oynasini oching. Menyu tor bo‘lsa Chrome’da **Desktop site**ni yoqing.
4. SQL matnini qo‘yib, **Run**ni bosing. Migratsiya tranzaksiyada ishlaydi. Agar avvaldan bir xil nomdagi jadvallar bo‘lsa, xatoni yuboring. Mavjud ma’lumotlarni saqlash uchun migratsiyani moslashtirish kerak bo‘ladi.
5. **Authentication → Providers → Email** orqali email orqali ro‘yxatdan o‘tishni sozlang. Sinov akkauntini ro‘yxatdan o‘tkazing va tasdiqlang. **Authentication → Users** sahifasidan uning UUID qiymatini nusxalang.
6. Birinchi firmani va uning egasini Dashboard’dagi SQL Editor’da bir tranzaksiyada yarating. UUID va firma nomini mos qiymatlarga almashtiring.

```sql
with company as (
  insert into public.companies(name) values ('Firma nomi') returning id
)
insert into public.company_members(company_id,user_id,role)
select id,'TASDIQLANGAN-FOYDALANUVCHI-UUID'::uuid,'owner' from company;
```

Akkaunt ochish avtomatik ravishda firma yoki administrator vakolati bermaydi.
Firma egasi platforma egasidan alohida. Platforma OWNER PANEL’i hali yo‘q.
Dastlabki a’zolar Dashboard orqali biriktiriladi. Qabul qilinadigan rollar
`owner`, `admin`, `director`, `timekeeper`, `finance` va `worker`.

## Android va Windows paketini ulash

1. Supabase **Connect** oynasidan **Project URL** va **Publishable key**ni oling.
2. GitHub repozitoriysida **Settings → Secrets and variables → Actions → Variables** orqali `SUPABASE_URL` va `SUPABASE_PUBLISHABLE_KEY` nomli ikkita o‘zgaruvchi yarating.
3. **Actions → Flutter sinov va yig‘ish → Run workflow** orqali yig‘ishni ishga tushiring. Workflow yangi tarmoqda bo‘lsa, pull request uchun keyingi yig‘ilish ham shu o‘zgaruvchilardan foydalanadi.
4. Paketni o‘rnating. Asosiy ekrandagi bulut belgisidan **Server akkaunti**ni oching. Tasdiqlangan email orqali kiring.
5. Firma egasi firma nomi va rolini ko‘rishi kerak. A’zoliksiz akkaunt uchun firma ro‘yxati bo‘sh chiqishi kerak.

Publishable key mijoz ilovasi uchun. `service_role`, `sb_secret_` yoki ma’lumotlar bazasi parolini GitHub Variables’ga ham, ilovaga ham kiritmang.

## Xavfsizlik sinovi

Migratsiya toza Supabase loyihasiga qo‘llangach, SQL Editor’da
[`supabase/tests/company_access.sql`](supabase/tests/company_access.sql) faylini ishga tushiring.
Sinov sun’iy yozuvlar bilan tranzaksiyada ishlaydi va ularni `rollback` qiladi.
Ikki tasdiqlangan sinov akkaunti bilan ilova yoki Data API orqali ham firmalararo o‘qish hamda yozish chegaralarini tekshiring.

Fotosurat kaliti shabloni `firma-uuid/ishchi-uuid/fayl.jpg`, chat fayli kaliti shabloni
`firma-uuid/suhbat-uuid/fayl.pdf`. Ikkala ombor ham yopiq.
Joriy ilova SQLite’ni mahalliy ishlatishda davom etadi. Serverga faqat akkaunt
va firma a’zoligi bo‘yicha murojaat qiladi. Vakolatli firma a’zosi serverdagi ishchilar ro‘yxatini ham ko‘ra oladi. SQLite ma’lumotlarini ko‘chirish
va sinxronizatsiya, ishchi fotosuratlarini yuklash ekrani va chat hali ulanmagan.
