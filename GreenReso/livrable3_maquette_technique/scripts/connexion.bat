@echo off
rem GreenReso - script de connexion (copie dans NETLOGON par 05_Creer-GPO.ps1)
rem Monte les lecteurs reseau selon le service de l'utilisateur. Les droits NTFS font le reste.
set SRV=\\SRV-AD01
net use T: %SRV%\COMMUN /persistent:no >nul 2>&1
whoami /groups | find /i "GG_DIRECTION"    >nul && net use S: %SRV%\DIRECTION    /persistent:no >nul 2>&1
whoami /groups | find /i "GG_RH"           >nul && net use S: %SRV%\RH           /persistent:no >nul 2>&1
whoami /groups | find /i "GG_COMPTABILITE" >nul && net use S: %SRV%\COMPTABILITE /persistent:no >nul 2>&1
whoami /groups | find /i "GG_COMMERCIAL"   >nul && net use S: %SRV%\COMMERCIAL   /persistent:no >nul 2>&1
whoami /groups | find /i "GG_SUPPORT"      >nul && net use S: %SRV%\SUPPORT      /persistent:no >nul 2>&1
exit /b 0
