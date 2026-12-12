@echo off
rem Writes LootLedger's saved loot as one .xlsx per raid group and night into
rem Documents\LootLedger, then opens that folder. /reload or log out first: the
rem game only writes addon data to disk then.
python "%~dp0export.py" --open %*
if errorlevel 1 (
    echo.
    echo If Python itself is missing, install it from python.org, then run:
    echo     python -m pip install openpyxl
)
echo.
pause
