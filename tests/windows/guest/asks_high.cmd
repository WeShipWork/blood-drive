@echo off
rem What a terminal of an administrator gets from Blood Drive, for prompts.py.
set BLOOD_DRIVE_HOME=C:\drive\out\high home
C:\drive\blood-drive.exe call list_windows {} > C:\drive\out\asks_high.txt 2>&1
echo ends with %ERRORLEVEL% >> C:\drive\out\asks_high.txt
