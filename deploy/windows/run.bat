@echo off
rem Botni ishga tushirish (Task Scheduler shu faylni chaqiradi). venv ORNATISH.bat bilan yaratiladi.
rem Bot yiqilsa 10 soniyadan keyin o'zi qayta ishga tushadi.
cd /d "%~dp0..\.."
set PYTHONUTF8=1
set PYTHONIOENCODING=utf-8
:loop
"%~dp0..\..\venv\Scripts\python.exe" bot.py
ping -n 11 127.0.0.1 >nul
goto loop
