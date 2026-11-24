# Android va Windows paketlarini yig‘ish

## Sinov paketlari

Android telefonda Chrome orqali GitHub repozitoriysining **Actions** bo‘limini oching.
**Flutter sinov va yig‘ish** jarayonining muvaffaqiyatli natijasidan **Artifacts** bo‘limiga o‘ting.
Android sinov APK’si `PUANTOR-PRO-Android` ZIP fayli ichida.
AAB Google Play uchun, Android telefoniga bevosita o‘rnatish uchun APK ishlatiladi.

Windows arxivini bitta papkaga to‘liq chiqaring va `puantor_pro.exe`ni oching.
Unga Windows nashriyot sertifikati bilan imzo qo‘yilmagan.

## Doimiy Android imzosi

1. Android uchun nashriyot imzo kalitini tashkilot nazoratidagi vosita bilan yarating.
   Kalit fayli va parollarni tashkilotning maxfiy omborida zaxiralang.
2. GitHub repozitoriysida **Settings → Environments** orqali `android-release`
   muhitini oching. Imkon bo‘lsa, unga faqat `main` tarmog‘idan foydalanishga ruxsat bering.
3. Muhitga `PUANTOR_KEYSTORE_BASE64`, `PUANTOR_KEYSTORE_PASSWORD`,
   `PUANTOR_KEY_ALIAS` va `PUANTOR_KEY_PASSWORD` sirlarini kiriting.
   Birinchisi keystore faylining Base64 ko‘rinishi. Base64 shifrlash hisoblanmaydi.
4. Workflow `main` tarmog‘iga o‘tgach, **Actions → Android distributivini imzolash →
   Run workflow** orqali uni ishga tushiring. APK va AAB arxivini **Artifacts**dan oling.

`com.puantorpro.app` distributivi telefonda `uz.puantor.puantor_pro` sinov
ilovasidan alohida o‘rnatiladi. Android ularning SQLite bazalarini alohida
saqlaydi. Eski sinov ilovasida kerakli yozuvlar bo‘lsa, uni o‘chirmang.
Korporativ distributivga yangilanishlar bir xil Android ilova ID va mos imzoni talab qiladi.
