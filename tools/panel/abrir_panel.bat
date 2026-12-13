@echo off
rem Panel de ajustes sin abrir el juego. Para el modo en vivo, ejecuta el juego
rem en depuracion: el autoload PanelVivo abre el mismo puerto.
cd /d "%~dp0..\.."
start "" cmd /c "timeout /t 2 >nul & start http://127.0.0.1:8787"
godot --headless --path . --script tools/panel/servidor.gd
