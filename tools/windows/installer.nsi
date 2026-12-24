; tools/windows/installer.nsi — Installateur Windows de « Moustache et La Patte Du Destin » (24/12/2026).
; Construit par tools/windows/build_windows.sh (makensis -DVERSION=… -DAPPDIR=… -DOUTFILE=…).
; Installation pour l'utilisateur seul (pas besoin d'être administrateur), dans
; %LOCALAPPDATA%\Programs\Moustache ; raccourcis menu Démarrer et Bureau ; désinstallation depuis les
; Paramètres de Windows (Applications). Les parties sauvegardées (%APPDATA%\laventurier) sont gardées.
Unicode true
SetCompressor /SOLID lzma

!define APPNAME "Moustache et La Patte Du Destin"
!define COMPANY "Oxy Game"
!define UNINSTKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\MoustacheEtLaPatteDuDestin"
!ifndef VERSION
  !define VERSION "1.0.0"
!endif

Name "${APPNAME}"
OutFile "${OUTFILE}"
InstallDir "$LOCALAPPDATA\Programs\Moustache"
InstallDirRegKey HKCU "${UNINSTKEY}" "InstallLocation"
RequestExecutionLevel user
BrandingText "${COMPANY} — ${APPNAME} ${VERSION}"

VIProductVersion "${VERSION}.0"
VIAddVersionKey /LANG=1036 "ProductName" "${APPNAME}"
VIAddVersionKey /LANG=1036 "CompanyName" "${COMPANY}"
VIAddVersionKey /LANG=1036 "FileDescription" "Installation de ${APPNAME}"
VIAddVersionKey /LANG=1036 "FileVersion" "${VERSION}"
VIAddVersionKey /LANG=1036 "ProductVersion" "${VERSION}"
VIAddVersionKey /LANG=1036 "LegalCopyright" "${COMPANY}"

!include "MUI2.nsh"

!define MUI_ICON "moustache.ico"
!define MUI_UNICON "moustache.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "welcome.bmp"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "welcome.bmp"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_RIGHT
!define MUI_HEADERIMAGE_BITMAP "header.bmp"
!define MUI_HEADERIMAGE_UNBITMAP "header.bmp"
!define MUI_ABORTWARNING

!define MUI_WELCOMEPAGE_TITLE "Bienvenue dans l'installation de$\r$\n${APPNAME}"
!define MUI_WELCOMEPAGE_TEXT "Moustache, chat aventurier, part à la recherche de la Patte du Destin à travers la jungle, les souterrains et les sables d'Égypte.$\r$\n$\r$\nCet assistant va installer le jeu sur votre ordinateur.$\r$\n$\r$\nCliquez sur Suivant pour continuer."
!define MUI_FINISHPAGE_TITLE "Moustache est prêt pour l'aventure !"
!define MUI_FINISHPAGE_TEXT "${APPNAME} est installé.$\r$\n$\r$\nRaccourcis : sur le Bureau et dans le menu Démarrer."
!define MUI_FINISHPAGE_RUN "$INSTDIR\Moustache.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Lancer ${APPNAME}"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "French"

Section "Le jeu (obligatoire)" SecGame
  SectionIn RO
  SetOutPath "$INSTDIR"
  File /r "${APPDIR}\*.*"
  File "moustache.ico"
  WriteUninstaller "$INSTDIR\Desinstaller.exe"
  CreateDirectory "$SMPROGRAMS\${APPNAME}"
  CreateShortcut "$SMPROGRAMS\${APPNAME}\${APPNAME}.lnk" "$INSTDIR\Moustache.exe" "" "$INSTDIR\moustache.ico" 0
  CreateShortcut "$SMPROGRAMS\${APPNAME}\Désinstaller.lnk" "$INSTDIR\Desinstaller.exe"
  WriteRegStr HKCU "${UNINSTKEY}" "DisplayName" "${APPNAME}"
  WriteRegStr HKCU "${UNINSTKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINSTKEY}" "Publisher" "${COMPANY}"
  WriteRegStr HKCU "${UNINSTKEY}" "DisplayIcon" "$INSTDIR\moustache.ico"
  WriteRegStr HKCU "${UNINSTKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNINSTKEY}" "UninstallString" '"$INSTDIR\Desinstaller.exe"'
  WriteRegDWORD HKCU "${UNINSTKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINSTKEY}" "NoRepair" 1
SectionEnd

Section "Raccourci sur le Bureau" SecDesktop
  CreateShortcut "$DESKTOP\${APPNAME}.lnk" "$INSTDIR\Moustache.exe" "" "$INSTDIR\moustache.ico" 0
SectionEnd

!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${SecGame} "Le jeu Moustache et La Patte Du Destin."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecDesktop} "Une icône sur le Bureau pour lancer le jeu."
!insertmacro MUI_FUNCTION_DESCRIPTION_END

Section "Uninstall"
  Delete "$DESKTOP\${APPNAME}.lnk"
  RMDir /r "$SMPROGRAMS\${APPNAME}"
  RMDir /r "$INSTDIR"
  DeleteRegKey HKCU "${UNINSTKEY}"
SectionEnd
