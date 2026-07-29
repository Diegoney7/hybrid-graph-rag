@echo off
echo Activando entorno virtual LangOllama...
call ..\LangOllama\Scripts\activate.bat

echo Verificando dependencias...
pip install -r requirements.txt

echo.
echo Iniciando servicio Flask en http://0.0.0.0:5000
echo.
python app.py

pause

