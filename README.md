# PUANTOR PRO

**PLUS QO‘YISH BIZDAN, ISHLASH SIZDAN!**

Android va Windows uchun Flutter dasturining birinchi versiyasi.

## Ish tartibi

1. **Tuzilma** bo‘limida firma, uning obyekti va obyektning brigadasini yarating.
2. **Ishchilar** bo‘limida ishchi qo‘shing. Ismi, brigadasi, telefon raqami va lavozimini kartochkada tahrirlash mumkin.
3. Sanani tanlab, ishchi uchun **+ Bor** yoki **− Yo‘q** tugmasini bosing. Belgini qayta bosish uni o‘chiradi. **Boshqa holat** menyusida yarim kun, ruxsat, kasallik, dam olish, ta’til, bayram, kechikish va mesai belgilari bor. Mesai belgisi hozircha soat yoki ish haqini hisoblamaydi.
4. **Oylik tabel** tugmasi ishchining kunma-kun belgilarini ko‘rsatadi. Nuqta belgi kiritilmagan kunni bildiradi.
5. **Yig‘ma tabel** bo‘limida oyni tanlang. **Filtrlar** orqali firma, obyekt va brigadani belgilang. Kunlarni yon tomonga surganingizda ishchi ismlari chapda qoladi. Oxirgi ustunlarda har bir holat va belgilanmagan kunlar alohida sanaladi.
6. **Boshqaruv** bo‘limida ishchilar va tuzilma sonlari hamda Ishchilar sahifasida tanlangan kunning yo‘qlama jamlanmasi ko‘rsatiladi.
7. Yuqori o‘ngdagi til menyusidan o‘zbek, turk, rus yoki ingliz tilini tanlang.

Ma’lumotlar qurilmada SQLite bazasiga saqlanadi. Ishchilar ro‘yxati 50 tadan sahifalanadi va ism boshidan qidiriladi. Interfeys tili har ishga tushganda o‘zbekchaga qaytadi.

Yig‘ma tabel yonidagi yuklab olish belgisidan **Excel**, **CSV** yoki **PDF**ni tanlang. Hisobotga joriy filtrga mos barcha ishchilar kiradi. Android ulashish oynasini, Windows fayl saqlash oynasini ochadi.

Ishchi qatoridagi **QR** belgisi mahalliy identifikatorni ko‘rsatadi. Android’da yuqoridagi skaner orqali kodni o‘qib ishchi kartochkasini oching. Kodni yangilash eskisini bekor qiladi. QR faqat uni yaratgan qurilma bazasida ishlaydi.

**Oylik tabel → Ish haqi** orqali ishchi va oy uchun kunlik stavka, tanlangan valyuta, mesai va ustamalar summasi, avans hamda ushlanmalarni kiriting. Hisobda + to‘liq kun, Y yarim kun. Valyutani almashtirganda summalar qayta kiritiladi. Loyiha SQLite’da saqlanadi.

## Android telefonga o‘rnatish

GitHub’da **Actions → Flutter sinov va yig‘ish** bo‘limidan muvaffaqiyatli ishga tushirishni oching. **Artifacts → PUANTOR-PRO-Android** faylini yuklab oling, ZIP arxivini oching va ichidagi APK’ni ishga tushiring. Telefon so‘rasa, o‘rnatish uchun Chrome yoki fayl boshqaruvchisiga ruxsat bering. Sinov APK’si Android debug kaliti bilan imzolanadi. Alohida yig‘ishlarning kalitlari farq qilishi mumkin.

Windows uchun **PUANTOR-PRO-Windows-x64** arxivini yuklab oling. Barcha fayllarni bitta papkaga chiqarib, **puantor_pro.exe** faylini oching.

## Kodni tekshirish va yig‘ish

Flutter 3.32.8 ishlatiladi.

```sh
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter build apk --release
```

Windows’da Visual Studio C++ qurilmalar to‘plami bilan `flutter build windows --release` buyrug‘ini bajaring.

## Keyingi versiyalar

- Mesai soatlari, batafsil avans va to‘lovlar, soatlik hamda oylik stavkalar.
- Oylik tabeldan boshqa hisobotlar.
- Administrator, direktor, puantor va buxgalter akkauntlari.
- Supabase, onlayn ishlash, qurilmalararo sinxronizatsiya va ziddiyatlarni hal qilish.
- Baza shifrlanishi, audit, zaxira nusxasi va tiklash.
- Ishlab chiqarish kaliti bilan imzolash va Android hamda Windows qurilmalaridagi yuklama sinovi.

Hozircha sinov ma’lumotlaridan foydalaning. Mahalliy bazaga ilova darajasidagi shifrlash yoki foydalanuvchi ruxsatlari kiritilmagan.
