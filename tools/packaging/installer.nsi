; DAX: Missione Arachne - setup Windows per utente (senza diritti di amministratore). Compressione zlib (predefinita).
Unicode true
!include "MUI2.nsh"
!define NAME "DAX: Missione Arachne"
!define DIRNAME "DAX Missione Arachne"
!define EXE "DAX-Missione-Arachne.exe"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\DaxMissioneArachne"
Name "${NAME}"
OutFile "${OUTFILE}"
RequestExecutionLevel user
InstallDir "$LOCALAPPDATA\Programs\${DIRNAME}"
InstallDirRegKey HKCU "${UNKEY}" "InstallLocation"
!define MUI_ICON "${SRC}/icon.ico"
!define MUI_UNICON "${SRC}/icon.ico"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "${SRC}/LICENSE.txt"
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN "$INSTDIR\${EXE}"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "Italian"
!insertmacro MUI_LANGUAGE "English"

Section "Gioco"
	SetOutPath "$INSTDIR"
	File "${SRC}/${EXE}"
	File "${SRC}/LEGGIMI.txt"
	File "${SRC}/LICENSE.txt"
	File "${SRC}/CREDITS.txt"
	File "${SRC}/THIRD-PARTY-LICENSES.txt"
	WriteUninstaller "$INSTDIR\uninstall.exe"
	CreateDirectory "$SMPROGRAMS\${DIRNAME}"
	CreateShortcut "$SMPROGRAMS\${DIRNAME}\${DIRNAME}.lnk" "$INSTDIR\${EXE}"
	CreateShortcut "$SMPROGRAMS\${DIRNAME}\Disinstalla.lnk" "$INSTDIR\uninstall.exe"
	CreateShortcut "$DESKTOP\${DIRNAME}.lnk" "$INSTDIR\${EXE}"
	WriteRegStr HKCU "${UNKEY}" "DisplayName" "${NAME}"
	WriteRegStr HKCU "${UNKEY}" "DisplayVersion" "0.2"
	WriteRegStr HKCU "${UNKEY}" "Publisher" "Quirino Scaramastra"
	WriteRegStr HKCU "${UNKEY}" "URLInfoAbout" "https://www.mdsc.it"
	WriteRegStr HKCU "${UNKEY}" "DisplayIcon" "$INSTDIR\${EXE}"
	WriteRegStr HKCU "${UNKEY}" "InstallLocation" "$INSTDIR"
	WriteRegStr HKCU "${UNKEY}" "UninstallString" '"$INSTDIR\uninstall.exe"'
	WriteRegDWORD HKCU "${UNKEY}" "NoModify" 1
	WriteRegDWORD HKCU "${UNKEY}" "NoRepair" 1
SectionEnd

; rimuove solo i file installati (niente cancellazione ricorsiva); i salvataggi in %APPDATA% restano
Section "Uninstall"
	Delete "$INSTDIR\${EXE}"
	Delete "$INSTDIR\LEGGIMI.txt"
	Delete "$INSTDIR\LICENSE.txt"
	Delete "$INSTDIR\CREDITS.txt"
	Delete "$INSTDIR\THIRD-PARTY-LICENSES.txt"
	Delete "$INSTDIR\uninstall.exe"
	RMDir "$INSTDIR"
	Delete "$DESKTOP\${DIRNAME}.lnk"
	Delete "$SMPROGRAMS\${DIRNAME}\${DIRNAME}.lnk"
	Delete "$SMPROGRAMS\${DIRNAME}\Disinstalla.lnk"
	RMDir "$SMPROGRAMS\${DIRNAME}"
	DeleteRegKey HKCU "${UNKEY}"
SectionEnd
