# PUANTOR PRO

**PLUS QO‘YISH BIZDAN, ISHLASH SIZDAN!**

PUANTOR PRO — qurilish firmalari, obyektlar va brigadalarda ishchilar yo‘qlamasi, oylik tabel va ish haqi loyihasini yuritish uchun Flutter ilovasi. Android va Windows x64 uchun **0.1.7 sinov versiyasi** mavjud. Oflayn amallar SQLite’da saqlanadi. Supabase akkaunti alohida sozlanadi.

## Yuklab olish va o‘rnatish

GitHub hisobingizga kirib, [Actions](https://github.com/ruzimamatovrasidbek-rgb/PUANTOR-PRO/actions/workflows/build.yml) bo‘limidagi muvaffaqiyatli **Flutter sinov va yig‘ish** natijasini oching. Sahifa oxiridagi **Artifacts** bo‘limidan kerakli ZIP arxivini oling.

| Paket | Artifacts nomi | Foydalanish |
|---|---|---|
| Android APK | `PUANTOR-PRO-Android` | ZIP’ni oching va `app-release.apk` faylini bosing. Android so‘rasa, APK’ni ochgan ilovaga o‘rnatish ruxsatini bering. |
| Android AAB | `PUANTOR-PRO-Android-AAB` | Tarqatish uchun Android App Bundle. Telefonda sinash uchun APK’ni tanlang. |
| Windows x64 | `PUANTOR-PRO-Windows-x64` | Arxivdagi barcha fayllarni bitta papkaga chiqaring va `puantor_pro.exe`ni oching. |

**Yangilashdan oldin.** Sinov APK’lari turli debug kalitlari bilan imzolanishi mumkin. Android yangilash uchun bir xil ilova identifikatori va mos imzoni talab qiladi. Eski ilovani o‘chirish uning mahalliy SQLite ma’lumotlarini ham o‘chiradi. Kerakli yozuvlaringiz bo‘lsa, eski ilovani o‘rnatilgan holda qoldiring. Imzolash tartibi va paket identifikatorlari [yig‘ish yo‘riqnomasida](BUILD_GUIDE_UZ.md) berilgan.

## Kundalik foydalanish

1. **Tuzilma** bo‘limida firma, obyekt va brigada yarating.
2. **Ishchilar → Ishchi qo‘shish** orqali ism, brigada, telefon va lavozimni kiriting. Kartochkani bosib tahrirlash mumkin. Ro‘yxat 50 tadan sahifalanadi va ismning boshidan qidiradi.
3. Sanani tanlab **+ Bor** yoki **− Yo‘q**ni bosing. **Boshqa holat** menyusida yarim kun (Y), ruxsat (İ), kasallik (R), dam olish (T), ta’til (Yİ), bayram (B), kechikish (G) va mesai (M) belgilari bor. Tanlangan belgini qayta tanlash uni olib tashlaydi.
4. **Oylik tabel** ishchining kunlik yozuvlarini ko‘rsatadi. **Yig‘ma tabel**da oyni tanlang va firma, obyekt yoki brigada bo‘yicha filtrlang. Kunlarni yon tomonga surganingizda ismlar chapda qoladi. Nuqta kiritilmagan kunni bildiradi. Filtr ishchining joriy brigadasiga asoslanadi.
5. **Boshqaruv** tanlangan kun uchun yo‘qlama sonlarini hamda firma, obyekt va brigadalar sonini ko‘rsatadi.

Til menyusida o‘zbekcha, turkcha, ruscha va inglizcha interfeyslar mavjud. Ilova qayta ishga tushganda til o‘zbekchaga qaytadi. Server akkaunti ekrani hozircha o‘zbekcha.

### Hisobot, QR va ish haqi

- **Hisobot.** Yig‘ma tabeldagi yuklab olish tugmasidan **Excel (.xlsx)**, **CSV** yoki **A4 PDF**ni tanlang. Faylga joriy filtrga mos barcha ishchilar kiradi. Android ulashish oynasini, Windows fayl saqlash oynasini ochadi.
- **QR.** Ishchi qatoridagi QR belgisi kodni ko‘rsatadi. Android’da kamera orqali uni skanerlash ishchi kartochkasini ochadi. Kod faqat uni yaratgan qurilmada ishlaydi. Yangilanganda avvalgi kod bekor qilinadi.
- **Ish haqi.** **Oylik tabel → Ish haqi** orqali kunlik stavka, valyuta, ustama, avans va ushlanmalarni kiriting. **+** bir kun, **Y** yarim kun hisoblanadi. Mesai summasi qo‘lda kiritiladi. Hisob loyihasi ishchi va oy bo‘yicha SQLite’da saqlanadi. Valyuta almashganda summalar qayta kiritiladi.

## Supabase ulanishi

Supabase sozlangan paketda **Server akkaunti** orqali email bilan ro‘yxatdan o‘tish, kirish, firma a’zoligi va ruxsat berilgan firma ishchilari ro‘yxatini ko‘rish mumkin. Firma a’zoligi serverda boshqariladi.

1. Supabase Dashboard’da [SQL migratsiyasini](supabase/migrations/202611250001_company_access.sql) SQL Editor orqali qo‘llang.
2. Email autentifikatsiyasini sozlang va dastlabki firma egasini biriktiring.
3. GitHub’da **Settings → Secrets and variables → Actions → Variables** orqali `SUPABASE_URL` va `SUPABASE_PUBLISHABLE_KEY` qiymatlarini belgilang.
4. GitHub Actions’da yangi paket yig‘ing va server akkauntini sinang.

Batafsil qadamlar va firmalararo kirishni tekshirish uchun [Supabase yo‘riqnomasini](SUPABASE_SETUP_UZ.md) oching. Serverning maxfiy kalitlari va baza paroli APK yoki Windows paketiga kiritilmaydi. Sinov versiyasida SQLite va server yozuvlari alohida yuritiladi. Serverga ulanish uchun loyiha sozlamalari va migratsiya qo‘llangan bo‘lishi kerak.

## Dasturchilar uchun

CI’da **Flutter 3.32.8** va Android uchun **JDK 17** ishlatiladi. Linux’da SQLite FFI testlari uchun `libsqlite3-dev`, Windows yig‘ilishi uchun Visual Studio’ning C++ desktop komponentlari kerak.

```sh
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

```sh
flutter build apk --release
flutter build appbundle --release
# Windows kompyuterida
flutter build windows --release
```

- [`lib/`](lib/) — Flutter ekranlari, SQLite, hisobot, QR va ish haqi hisobi.
- [`test/`](test/) — Flutter testlari, jumladan SQLite migratsiyasi, ish haqi, QR, 10 001 ishchi yozuvi va hisobotlar.
- [`supabase/`](supabase/) — PostgreSQL migratsiyalari va ruxsat sinovlari.
- [`.github/workflows/`](.github/workflows/) — avtomatik test, paketlash va Android imzolash jarayonlari.

## Versiya chegaralari

0.1.7 sinov versiyasida smenalar, mesai soatlari, to‘lovlar tarixi, QR orqali kirish-chiqish, PDF ID karta, qurilmalararo sinxronizatsiya, chat, qo‘ng‘iroqlar, obunalar, Web va iOS hali mavjud emas. Mahalliy bazani ilova darajasida shifrlash, zaxiralash va tiklash ham keyingi ishlarga kiradi. Shu sabab sinov davomida sun’iy ma’lumotlardan foydalaning.

## Qo‘shimcha hujjatlar

- [APK, AAB va Windows paketlari hamda doimiy Android imzosi](BUILD_GUIDE_UZ.md)
- [Supabase, firma vakolatlari va yopiq Storage](SUPABASE_SETUP_UZ.md)
