@echo off
title SHIFTWARD v0.3 WebGL Server (http://127.0.0.1:8788)
start "" http://127.0.0.1:8788/
C:\Users\admin\AppData\Local\Programs\Python\Python312\python.exe "%~dp0tools\serve_web.py" 8788
