# Vazifa: "Sotti" Telegram botini shu Windows noutbukda 24/7 ishlaydigan qilish

## Kontekst
- Bu papka: foto otchyot sanovchi Telegram bot (Python, aiogram 3, SQLite). Telegram'da nomi **Sotti**, @checking_photo_bot.
- Bot avval VPS'da ishlagan, VPS butunlay o'chirildi. Endi shu noutbuk server bo'ladi.
- Papka `C:\telegram_bot` da bo'lishi kerak (Desktop/OneDrive emas: bot SYSTEM nomidan ishlaydi).
- Papkada `.env` (bot tokeni) va `data.db` (23.10.2026 holatidagi baza) bor. Ular GitHub'da yo'q, ularni hech qayerga yuklama, commit qilma, token qiymatini ekranga chiqarma.
- Batafsil: `README.md` ("Windows noutbukda ishlatish" bo'limi).

## Tayyor skriptlar
| Fayl | Vazifasi |
|------|----------|
| `ORNATISH.bat` | Admin huquqi so'raydi va `deploy\windows\install-task.ps1` ni ishga tushiradi |
| `deploy\windows\install-task.ps1` | Python (3.10–3.13) topadi yoki 3.12 o'rnatadi → `venv` + `requirements.txt` → Task Scheduler'da `TelegramPhotoBot` vazifasi (SYSTEM, kompyuter yoqilganda) → zaryadda uxlash va qopqoq yopilganda uxlashni o'chiradi → botni ishga tushirib `bot.log` dan "Bot ishga tushdi" ni kutadi. Hammasi `install.log` ga yoziladi |
| `deploy\windows\run.bat` | Vazifa shuni chaqiradi: `venv\Scripts\python.exe bot.py`, yiqilsa 10 s da qayta ishga tushiradi |
| `HOLAT.bat` / `TOXTATISH.bat` | Holat + log / to'xtatish |

## Qadamlar
1. Papka `C:\telegram_bot` da ekanini, ichida `.env` va `data.db` borligini tekshir.
2. Admin PowerShell'da ishga tushir:
   `powershell -NoProfile -ExecutionPolicy Bypass -File C:\telegram_bot\deploy\windows\install-task.ps1`
   (yoki foydalanuvchidan `ORNATISH.bat` ni bosishni so'ra). Admin so'rovini foydalanuvchi o'zi tasdiqlaydi.
3. Oldingi urinishda **Python o'rnatish bosqichida xato chiqqan**. Xato bo'lsa `install.log` va `python_install.log` ni o'qib, sababini top va tuzat. Muhim:
   - Python faqat **3.10–3.13** bo'lsin (requirements.txt dagi aiogram 3.13.1 / pydantic / Pillow 10.4 3.14+ da o'rnatilmasligi mumkin). Yangiroq Python bo'lsa, uni o'chirma, yoniga 3.12 o'rnat.
   - `python` buyrug'i Microsoft Store "App execution alias" bo'lishi mumkin, unga ishonma, to'liq yo'lni ishlat.
   - Qo'lda o'rnatish varianti: `https://www.python.org/ftp/python/3.12.10/python-3.12.10-amd64.exe`, "Add python.exe to PATH" belgilansin, keyin skriptni qayta ishga tushir.
   - Skriptni tuzatsang, o'zgarishni foydalanuvchiga ayt (bu repo: github.com/usmonaliyevm/photocounter).
4. Tekshirish (hammasi bajarilishi shart):
   - `Get-ScheduledTask TelegramPhotoBot` bor, `Get-ScheduledTaskInfo` da `LastTaskResult` xato emas.
   - `python.exe ... bot.py` jarayoni ishlayapti.
   - `bot.log` oxirida "Bot ishga tushdi: @checking_photo_bot" bor, "Conflict" yoki Traceback yo'q.
   - Foydalanuvchidan Telegram'da `/bugun` yozib ko'rishini so'ra.
   - Imkon bo'lsa, foydalanuvchi ruxsati bilan noutbukni qayta yoqib, bot o'zi ishga tushganini tekshir.
5. 23.10.2026 dan keyingi hisoblarni tiklash (bot ishlab turganda ham mumkin):
   `cd C:\telegram_bot; venv\Scripts\python import_history.py --dry-run`, natijani ko'rsat, keyin `--dry-run` siz.
   Telefon raqam va Telegram kodini **foydalanuvchi o'zi** kiritadi. Qayta ishga tushirish xavfsiz (sanalgan xabarlar qayta sanalmaydi).

## Qoidalar
- Bot faqat bitta joyda ishlasin (ikki nusxa = "Conflict: terminated by other getUpdates request").
- `data.db`, `.env`, media va foydalanuvchi fayllarini o'chirma. Biror narsani o'chirish yoki o'rnatishdan oldin so'ra.
- Parol, admin (UAC) va Telegram kodini foydalanuvchi o'zi kiritadi.
- Javoblar o'zbek tilida, qisqa. Tekshirmagan narsani "tayyor" dema.
