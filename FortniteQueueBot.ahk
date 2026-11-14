#Requires AutoHotkey v2.0
#SingleInstance Force
CoordMode "Mouse", "Screen"
CoordMode "Pixel", "Screen"

; Set explicit AppUserModelID so Windows Taskbar associates our custom icon and doesn't group under AutoHotkey
try DllCall("shell32\SetCurrentProcessExplicitAppUserModelID", "WStr", "FortniteQueueBot.App")

; Set Tray and Application Icons
iconPath := A_ScriptDir "\FortniteQueueBot.ico"
if !FileExist(iconPath)
    iconPath := A_ScriptDir "\AutoQueueFN.ico"
try TraySetIcon(iconPath)

; ==========================================================
; Fortnite Queue Bot — Windows 11 Fluent Gaming Dashboard (v7.1)
; ==========================================================

; Windows Registry configuration path (persists settings without creating any files on disk)
REG_SETTINGS := "HKEY_CURRENT_USER\Software\FortniteQueueBot"

; Load persisted settings with defaults fallback
initPlayX     := Integer(RegRead(REG_SETTINGS, "PlayX", 349))
initPlayY     := Integer(RegRead(REG_SETTINGS, "PlayY", 1216))
initOptX      := Integer(RegRead(REG_SETTINGS, "OptionsX", 2237))
initOptY      := Integer(RegRead(REG_SETTINGS, "OptionsY", 97))
initLeaveX    := Integer(RegRead(REG_SETTINGS, "LeaveX", 2075))
initLeaveY    := Integer(RegRead(REG_SETTINGS, "LeaveY", 231))
initGameMin   := Integer(RegRead(REG_SETTINGS, "GameMinutes", 8))
initLobbySec  := Integer(RegRead(REG_SETTINGS, "LobbySeconds", 15))
initHotkey    := RegRead(REG_SETTINGS, "Hotkey", "F8")
if !(initHotkey = "F8" || initHotkey = "L" || initHotkey = "9")
    initHotkey := "F8"

initAudioAlert   := Integer(RegRead(REG_SETTINGS, "AudioAlert", 1))
if !(initAudioAlert = 0 || initAudioAlert = 1)
    initAudioAlert := 1

initThankKey     := RegRead(REG_SETTINGS, "ThankKey", "B")
if (Trim(initThankKey) = "")
    initThankKey := "B"
thankKey         := initThankKey

; Permanent core features (always active)
smartRestore   := 1
squadAutoLeave := 1
antiAfk        := 1

; Load persisted lifetime statistics across all sessions
initTotalRounds     := Integer(RegRead(REG_SETTINGS, "TotalRounds", 0))
initTotalRuntimeSec := Integer(RegRead(REG_SETTINGS, "TotalRuntimeSec", 0))

PlayBtn     := [initPlayX, initPlayY]
OptionsBtn  := [initOptX, initOptY]
LeaveBtn    := [initLeaveX, initLeaveY]

InGameTime  := initGameMin * 60 * 1000
LoadTime    := 150 * 1000 ; 2.5-minute safety loading timeout (or early start when Battle Bus green doors icon is detected)
LobbyTime   := initLobbySec * 1000

running := false
rounds := 0
totalRounds := initTotalRounds
totalRuntimeSec := initTotalRuntimeSec
sessionActiveSec := 0
activeStartTick := 0
matchInProgress := false
bypassMatch := false
phase := "Ready"
phaseTick := 0
gameStartTick := 0
currentPage := "home"
startHotkey := initHotkey
selectedHotkey := initHotkey
audioAlert := initAudioAlert
selectedAudioAlert := initAudioAlert
busJumpTick := 0
matchEndTick := 0
afkStatusText := ""
isEmergencyLeave := false
patrolManualPause := false
isLocalKnocked := false
knockedTick := 0

; Theme Colors
BG         := "0B0E14"   ; Midnight black background
HEADER_BG  := "0F131C"   ; Top header navy
PANEL_BG   := "131926"   ; Hero & stat card background
INPUT_BG   := "182030"   ; Inputs and secondary buttons
BORDER     := "222C3F"   ; Fine border lines
TEXT_WHITE := "F8FAFC"   ; Primary text
TEXT_MUTED := "8E9AA8"   ; Secondary / label text
TEXT_DIM   := "566273"   ; Hint & subtitle text
ACCENT     := "7C3AED"   ; Electric violet / purple
ACCENT_RED := "E11D48"   ; Status stopped red
ACCENT_GRN := "10B981"   ; Status running emerald green

; Initialize GDI+
pGdiToken := 0
gdiStartupInput := Buffer(24, 0)
NumPut("UInt", 1, gdiStartupInput, 0)
DllCall("gdiplus\GdiplusStartup", "Ptr*", &pGdiToken, "Ptr", gdiStartupInput, "Ptr", 0)

; Hand cursor handle for smooth hover feedback
hHandCursor := DllCall("user32\LoadCursor", "Ptr", 0, "Int", 32649, "Ptr")
ClickableHwnds := Map()

; ----------------------------------------------------------
; Fluent GDI+ Rounded Rectangle & Button Bitmap Generator
; Uses UnitPoint (3) for genuine Windows font point sizing & bold weights
; ----------------------------------------------------------
CreateRoundedHBitmap(w, h, r, fillColor, borderColor := 0, borderWidth := 1, text := "", fontName := "Segoe UI", fontSize := 10, textColor := 0xFFFFFFFF, bold := false, bgParent := 0xFF0B0E14) {
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", w, "Int", h, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &pBitmap := 0)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pBitmap, "Ptr*", &pGraphics := 0)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", pGraphics, "Int", 4)      ; High-Quality Anti-Alias
    DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", pGraphics, "Int", 4)  ; AntiAliasGridFit

    ; Clear surface with parent background so smooth rounded corners blend invisibly
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", pGraphics, "UInt", bgParent)

    ; Build smooth rounded path
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pPath := 0)
    d := r * 2
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", 0, "Float", 0, "Float", d, "Float", d, "Float", 180, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", w - d - 1, "Float", 0, "Float", d, "Float", d, "Float", 270, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", w - d - 1, "Float", h - d - 1, "Float", d, "Float", d, "Float", 0, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", 0, "Float", h - d - 1, "Float", d, "Float", d, "Float", 90, "Float", 90)
    DllCall("gdiplus\GdipClosePathFigure", "Ptr", pPath)

    ; Fill rounded interior
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", fillColor, "Ptr*", &pBrush := 0)
    DllCall("gdiplus\GdipFillPath", "Ptr", pGraphics, "Ptr", pBrush, "Ptr", pPath)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrush)

    ; Optional border stroke
    if (borderColor != 0 && borderWidth > 0) {
        DllCall("gdiplus\GdipCreatePen1", "UInt", borderColor, "Float", borderWidth, "Int", 2, "Ptr*", &pPen := 0)
        DllCall("gdiplus\GdipDrawPath", "Ptr", pGraphics, "Ptr", pPen, "Ptr", pPath)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
    }
    DllCall("gdiplus\GdipDeletePath", "Ptr", pPath)

    ; Centered anti-aliased text rendering with true point sizing
    if (text != "") {
        DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", fontName, "Ptr", 0, "Ptr*", &pFamily := 0)
        fontStyle := bold ? 1 : 0
        ; UnitPoint = 3 ensures bold, prominent text identical to native Windows controls
        DllCall("gdiplus\GdipCreateFont", "Ptr", pFamily, "Float", fontSize, "Int", fontStyle, "Int", 3, "Ptr*", &pFont := 0)
        DllCall("gdiplus\GdipDeleteFontFamily", "Ptr", pFamily)

        DllCall("gdiplus\GdipCreateStringFormat", "Int", 0, "Int", 0, "Ptr*", &pFormat := 0)
        DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", pFormat, "Int", 1)     ; Horizontal center
        DllCall("gdiplus\GdipSetStringFormatLineAlign", "Ptr", pFormat, "Int", 1) ; Vertical center

        DllCall("gdiplus\GdipCreateSolidFill", "UInt", textColor, "Ptr*", &pTextBrush := 0)
        layoutRect := Buffer(16, 0)
        NumPut("Float", 0, layoutRect, 0), NumPut("Float", 0, layoutRect, 4), NumPut("Float", w, layoutRect, 8), NumPut("Float", h, layoutRect, 12)

        DllCall("gdiplus\GdipDrawString", "Ptr", pGraphics, "WStr", text, "Int", -1, "Ptr", pFont, "Ptr", layoutRect, "Ptr", pFormat, "Ptr", pTextBrush)

        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pTextBrush)
        DllCall("gdiplus\GdipDeleteStringFormat", "Ptr", pFormat)
        DllCall("gdiplus\GdipDeleteFont", "Ptr", pFont)
    }

    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGraphics)
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", pBitmap, "Ptr*", &hBitmap := 0, "UInt", bgParent)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
    return hBitmap
}

; ----------------------------------------------------------
; Pre-render All Fluent Windows 11 UI Bitmaps
; Each control receives a unique HBITMAP handle to avoid Win32 sharing errors
; ----------------------------------------------------------
; Header elements
hVersionBadge    := CreateRoundedHBitmap(42, 20, 6, 0xFF182030, 0xFF2B374E, 1, "v7.1", "Segoe UI", 8, 0xFF8E9AA8, true, 0xFF0F131C)
hTabDashActive   := CreateRoundedHBitmap(108, 36, 10, 0xFF7C3AED, 0, 0, "DASHBOARD", "Segoe UI", 9, 0xFFFFFFFF, true, 0xFF0F131C)
hTabDashInactive := CreateRoundedHBitmap(108, 36, 10, 0xFF141A26, 0xFF222C3F, 1, "DASHBOARD", "Segoe UI", 9, 0xFF8E9AA8, true, 0xFF0F131C)
hTabSetActive    := CreateRoundedHBitmap(108, 36, 10, 0xFF7C3AED, 0, 0, "SETTINGS", "Segoe UI", 9, 0xFFFFFFFF, true, 0xFF0F131C)
hTabSetInactive  := CreateRoundedHBitmap(108, 36, 10, 0xFF141A26, 0xFF222C3F, 1, "SETTINGS", "Segoe UI", 9, 0xFF8E9AA8, true, 0xFF0F131C)
hTabLogsActive   := CreateRoundedHBitmap(90, 36, 10, 0xFF7C3AED, 0, 0, "LOGS", "Segoe UI", 9, 0xFFFFFFFF, true, 0xFF0F131C)
hTabLogsInactive := CreateRoundedHBitmap(90, 36, 10, 0xFF141A26, 0xFF222C3F, 1, "LOGS", "Segoe UI", 9, 0xFF8E9AA8, true, 0xFF0F131C)
hMinBtn   := CreateRoundedHBitmap(32, 32, 8, 0xFF182030, 0xFF2B374E, 1, Chr(0xE921), "Segoe MDL2 Assets", 10, 0xFF8E9AA8, false, 0xFF0F131C)
hCloseBtn := CreateRoundedHBitmap(32, 32, 8, 0xFF182030, 0xFF2B374E, 1, Chr(0xE8BB), "Segoe MDL2 Assets", 10, 0xFFFF6B81, false, 0xFF0F131C)

; Dashboard cards & buttons (Unique handles per control)
hHeroCard        := CreateRoundedHBitmap(640, 134, 14, 0xFF131926, 0xFF222C3F, 1, "", "", 0, 0, false, 0xFF0B0E14)
hStatusRed       := CreateRoundedHBitmap(4, 114, 2, 0xFFEF4444, 0, 0, "", "", 0, 0, false, 0xFF131926)
hStatusGreen     := CreateRoundedHBitmap(4, 114, 2, 0xFF10B981, 0, 0, "", "", 0, 0, false, 0xFF131926)
hLogsHeroCard    := CreateRoundedHBitmap(640, 72, 14, 0xFF131926, 0xFF222C3F, 1, "", "", 0, 0, false, 0xFF0B0E14)
hLogsStatusRed   := CreateRoundedHBitmap(4, 52, 2, 0xFFEF4444, 0, 0, "", "", 0, 0, false, 0xFF131926)
hLogsStatusGreen := CreateRoundedHBitmap(4, 52, 2, 0xFF10B981, 0, 0, "", "", 0, 0, false, 0xFF131926)
hCopyLogsBtn     := CreateRoundedHBitmap(140, 36, 8, 0xFF182030, 0xFF2B374E, 1, "COPY LOGS", "Segoe UI", 9, 0xFFFFFFFF, true, 0xFF0B0E14)
hClearLogsBtn    := CreateRoundedHBitmap(110, 36, 8, 0xFF182030, 0xFF2B374E, 1, "CLEAR", "Segoe UI", 9, 0xFFE11D48, true, 0xFF0B0E14)
hRewardsBtn      := CreateRoundedHBitmap(140, 36, 8, 0xFF182030, 0xFF2B374E, 1, "VIEW REWARDS", "Segoe UI", 9, 0xFF10B981, true, 0xFF0B0E14)
hStatCard1   := CreateRoundedHBitmap(202, 84, 12, 0xFF131926, 0xFF222C3F, 1, "", "", 0, 0, false, 0xFF0B0E14)
hStatCard2   := CreateRoundedHBitmap(202, 84, 12, 0xFF131926, 0xFF222C3F, 1, "", "", 0, 0, false, 0xFF0B0E14)
hStatCard3   := CreateRoundedHBitmap(202, 84, 12, 0xFF131926, 0xFF222C3F, 1, "", "", 0, 0, false, 0xFF0B0E14)
hStatCard4   := CreateRoundedHBitmap(202, 84, 12, 0xFF131926, 0xFF222C3F, 1, "", "", 0, 0, false, 0xFF0B0E14)
hStatCard5   := CreateRoundedHBitmap(202, 84, 12, 0xFF131926, 0xFF222C3F, 1, "", "", 0, 0, false, 0xFF0B0E14)
hStatCard6   := CreateRoundedHBitmap(202, 84, 12, 0xFF131926, 0xFF222C3F, 1, "", "", 0, 0, false, 0xFF0B0E14)
hFooterStrip := CreateRoundedHBitmap(640, 44, 10, 0xFF101520, 0xFF1E2738, 1, "", "", 0, 0, false, 0xFF0B0E14)

; Dynamic Start Button Generator
MakeStartBtnBmp(isRunning, key) {
    if isRunning
        return CreateRoundedHBitmap(640, 56, 12, 0xFFE11D48, 0, 0, "■   STOP AUTO QUEUE  (" StrUpper(key) ")", "Segoe UI", 12, 0xFFFFFFFF, true, 0xFF0B0E14)
    else
        return CreateRoundedHBitmap(640, 56, 12, 0xFF7C3AED, 0, 0, "▶   START AUTO QUEUE  (" StrUpper(key) ")", "Segoe UI", 12, 0xFFFFFFFF, true, 0xFF0B0E14)
}

; Settings cards (3 cards: Timings, Smart Multitasking, Coordinates & Presets)
hSettingsCard1 := CreateRoundedHBitmap(640, 112, 14, 0xFF131926, 0xFF222C3F, 1, "", "", 0, 0, false, 0xFF0B0E14)
hSettingsCard2 := CreateRoundedHBitmap(640, 104, 14, 0xFF131926, 0xFF222C3F, 1, "", "", 0, 0, false, 0xFF0B0E14)
hSettingsCard3 := CreateRoundedHBitmap(640, 144, 14, 0xFF131926, 0xFF222C3F, 1, "", "", 0, 0, false, 0xFF0B0E14)

; Inputs backgrounds
hInputBox_Duration := CreateRoundedHBitmap(102, 34, 8, 0xFF182030, 0xFF2B374E, 1, "", "", 0, 0, false, 0xFF131926)
hInputBox_Lobby    := CreateRoundedHBitmap(102, 34, 8, 0xFF182030, 0xFF2B374E, 1, "", "", 0, 0, false, 0xFF131926)
hInputBox_PlayX    := CreateRoundedHBitmap(72, 34, 8, 0xFF182030, 0xFF2B374E, 1, "", "", 0, 0, false, 0xFF131926)
hInputBox_PlayY    := CreateRoundedHBitmap(72, 34, 8, 0xFF182030, 0xFF2B374E, 1, "", "", 0, 0, false, 0xFF131926)
hInputBox_OptX     := CreateRoundedHBitmap(72, 34, 8, 0xFF182030, 0xFF2B374E, 1, "", "", 0, 0, false, 0xFF131926)
hInputBox_OptY     := CreateRoundedHBitmap(72, 34, 8, 0xFF182030, 0xFF2B374E, 1, "", "", 0, 0, false, 0xFF131926)
hInputBox_LeaveX   := CreateRoundedHBitmap(72, 34, 8, 0xFF182030, 0xFF2B374E, 1, "", "", 0, 0, false, 0xFF131926)
hInputBox_LeaveY   := CreateRoundedHBitmap(72, 34, 8, 0xFF182030, 0xFF2B374E, 1, "", "", 0, 0, false, 0xFF131926)
hInputBox_ThankKey := CreateRoundedHBitmap(64, 28, 6, 0xFF182030, 0xFF2B374E, 1, "", "", 0, 0, false, 0xFF131926)

; Hotkey pill buttons
hPillActive_F8   := CreateRoundedHBitmap(52, 34, 8, 0xFF7C3AED, 0, 0, "F8", "Segoe UI", 10, 0xFFFFFFFF, true, 0xFF131926)
hPillInactive_F8 := CreateRoundedHBitmap(52, 34, 8, 0xFF182030, 0xFF2B374E, 1, "F8", "Segoe UI", 10, 0xFF8E9AA8, true, 0xFF131926)
hPillActive_L    := CreateRoundedHBitmap(52, 34, 8, 0xFF7C3AED, 0, 0, "L", "Segoe UI", 10, 0xFFFFFFFF, true, 0xFF131926)
hPillInactive_L  := CreateRoundedHBitmap(52, 34, 8, 0xFF182030, 0xFF2B374E, 1, "L", "Segoe UI", 10, 0xFF8E9AA8, true, 0xFF131926)
hPillActive_9    := CreateRoundedHBitmap(52, 34, 8, 0xFF7C3AED, 0, 0, "9", "Segoe UI", 10, 0xFFFFFFFF, true, 0xFF131926)
hPillInactive_9  := CreateRoundedHBitmap(52, 34, 8, 0xFF182030, 0xFF2B374E, 1, "9", "Segoe UI", 10, 0xFF8E9AA8, true, 0xFF131926)

; Audio Pre-alert pill buttons
hPillActive_AudioOn    := CreateRoundedHBitmap(66, 28, 6, 0xFF7C3AED, 0, 0, "BEEP ON", "Segoe UI", 8, 0xFFFFFFFF, true, 0xFF131926)
hPillInactive_AudioOn  := CreateRoundedHBitmap(66, 28, 6, 0xFF182030, 0xFF2B374E, 1, "BEEP ON", "Segoe UI", 8, 0xFF8E9AA8, true, 0xFF131926)
hPillActive_AudioOff   := CreateRoundedHBitmap(62, 28, 6, 0xFF64748B, 0, 0, "MUTED", "Segoe UI", 8, 0xFFFFFFFF, true, 0xFF131926)
hPillInactive_AudioOff := CreateRoundedHBitmap(62, 28, 6, 0xFF182030, 0xFF2B374E, 1, "MUTED", "Segoe UI", 8, 0xFF8E9AA8, true, 0xFF131926)

; Resolution Preset pill buttons
hPillActive_1080p   := CreateRoundedHBitmap(68, 26, 6, 0xFF7C3AED, 0, 0, "1080p", "Segoe UI", 9, 0xFFFFFFFF, true, 0xFF131926)
hPillInactive_1080p := CreateRoundedHBitmap(68, 26, 6, 0xFF182030, 0xFF2B374E, 1, "1080p", "Segoe UI", 9, 0xFF8E9AA8, true, 0xFF131926)

hPillActive_1440p   := CreateRoundedHBitmap(84, 26, 6, 0xFF7C3AED, 0, 0, "1440p (2K)", "Segoe UI", 8, 0xFFFFFFFF, true, 0xFF131926)
hPillInactive_1440p := CreateRoundedHBitmap(84, 26, 6, 0xFF182030, 0xFF2B374E, 1, "1440p (2K)", "Segoe UI", 8, 0xFF8E9AA8, true, 0xFF131926)

hPillActive_4K      := CreateRoundedHBitmap(54, 26, 6, 0xFF7C3AED, 0, 0, "4K", "Segoe UI", 9, 0xFFFFFFFF, true, 0xFF131926)
hPillInactive_4K    := CreateRoundedHBitmap(54, 26, 6, 0xFF182030, 0xFF2B374E, 1, "4K", "Segoe UI", 9, 0xFF8E9AA8, true, 0xFF131926)

hBtn_Auto           := CreateRoundedHBitmap(108, 26, 6, 0xFF7C3AED, 0, 0, "⚡ AUTO-DETECT", "Segoe UI", 8, 0xFFFFFFFF, true, 0xFF131926)

; Settings action buttons
hSaveBtn       := CreateRoundedHBitmap(310, 42, 12, 0xFF7C3AED, 0, 0, "SAVE SETTINGS", "Segoe UI", 11, 0xFFFFFFFF, true, 0xFF0B0E14)
hResetBtn      := CreateRoundedHBitmap(310, 42, 12, 0xFF182030, 0xFF2B374E, 1, "RESET DEFAULTS", "Segoe UI", 11, 0xFF8E9AA8, true, 0xFF0B0E14)
hResetStatsBtn := CreateRoundedHBitmap(240, 30, 8, 0xFF182030, 0xFF2B374E, 1, "RESET LIFETIME STATS", "Segoe UI", 8, 0xFFE11D48, true, 0xFF0B0E14)

; ==========================================================
; Main GUI Construction
; ==========================================================
MainGui := Gui("-Caption +MinimizeBox +Border", "Fortnite Queue Bot")
MainGui.BackColor := BG
try MainGui.SetIcon(iconPath)
MainGui.MarginX := 0
MainGui.MarginY := 0

; ----------------------------------------------------------
; Top Header & Window Background Brushes
; Drawn directly via WM_ERASEBKGND so no controls ever cover buttons/tabs
; ----------------------------------------------------------
hBrushHeader := DllCall("gdi32\CreateSolidBrush", "UInt", 0x1C130F, "Ptr") ; 0x0F131C BGR
hBrushBorder := DllCall("gdi32\CreateSolidBrush", "UInt", 0x3F2C22, "Ptr") ; 0x222C3F BGR
hBrushBody   := DllCall("gdi32\CreateSolidBrush", "UInt", 0x140E0B, "Ptr") ; 0x0B0E14 BGR

OnMessage(0x0014, WM_ERASEBKGND)
WM_ERASEBKGND(wParam, lParam, msg, hwnd) {
    global MainGui, hBrushHeader, hBrushBorder, hBrushBody
    if (!IsSet(MainGui) || hwnd != MainGui.Hwnd)
        return
    hdc := wParam
    rH := Buffer(16, 0)
    NumPut("Int", 0, rH, 0), NumPut("Int", 0, rH, 4), NumPut("Int", 700, rH, 8), NumPut("Int", 59, rH, 12)
    DllCall("user32\FillRect", "Ptr", hdc, "Ptr", rH, "Ptr", hBrushHeader)
    rB := Buffer(16, 0)
    NumPut("Int", 0, rB, 0), NumPut("Int", 59, rB, 4), NumPut("Int", 700, rB, 8), NumPut("Int", 60, rB, 12)
    DllCall("user32\FillRect", "Ptr", hdc, "Ptr", rB, "Ptr", hBrushBorder)
    rBody := Buffer(16, 0)
    NumPut("Int", 0, rBody, 0), NumPut("Int", 60, rBody, 4), NumPut("Int", 700, rBody, 8), NumPut("Int", 650, rBody, 12)
    DllCall("user32\FillRect", "Ptr", hdc, "Ptr", rBody, "Ptr", hBrushBody)
    return 1
}

; Brand Title (Clicking opens GitHub repository)
Brand := MainGui.AddText("x26 y17 w166 h28 Background0F131C cF8FAFC +0x100", "Fortnite Queue Bot")
Brand.SetFont("s13 Bold", "Segoe UI")
Brand.OnEvent("Click", (*) => Run("https://github.com/prompts2repo/Fortnite-Queue-Bot"))
ClickableHwnds[Brand.Hwnd] := true

; Helper to swap bitmap on Picture control safely without Win32/AHK handle invalidation
SetCtrlBitmap(ctrl, hBitmap, deletePrevious := false) {
    oldHbm := SendMessage(0x172, 0, hBitmap, ctrl.Hwnd)
    if (deletePrevious && oldHbm)
        DllCall("gdi32\DeleteObject", "Ptr", oldHbm)
    DllCall("user32\InvalidateRect", "Ptr", ctrl.Hwnd, "Ptr", 0, "Int", 1)
}

; Safe Picture control creator: avoids AHK taking ownership or deleting HBITMAP handles
AddCustomPicture(options, hBitmap) {
    ctrl := MainGui.AddPicture(options . " +0x0E")
    SetCtrlBitmap(ctrl, hBitmap)
    return ctrl
}

; Version Badge (Clicking opens GitHub repository)
VersionBadge := AddCustomPicture("x196 y19 w42 h20", hVersionBadge)
VersionBadge.OnEvent("Click", (*) => Run("https://github.com/prompts2repo/Fortnite-Queue-Bot"))
ClickableHwnds[VersionBadge.Hwnd] := true

; Navigation Tabs
NavHome := AddCustomPicture("x256 y12 w108 h36", hTabDashActive)
NavHome.OnEvent("Click", (*) => ShowPage("home"))
ClickableHwnds[NavHome.Hwnd] := true

NavSettings := AddCustomPicture("x372 y12 w108 h36", hTabSetInactive)
NavSettings.OnEvent("Click", (*) => ShowPage("settings"))
ClickableHwnds[NavSettings.Hwnd] := true

NavLogs := AddCustomPicture("x488 y12 w90 h36", hTabLogsInactive)
NavLogs.OnEvent("Click", (*) => ShowPage("logs"))
ClickableHwnds[NavLogs.Hwnd] := true

; Window Control Buttons
MinBtn := AddCustomPicture("x616 y14 w32 h32", hMinBtn)
MinBtn.OnEvent("Click", (*) => WinMinimize("ahk_id " MainGui.Hwnd))
ClickableHwnds[MinBtn.Hwnd] := true

CloseBtn := AddCustomPicture("x652 y14 w32 h32", hCloseBtn)
CloseBtn.OnEvent("Click", (*) => ExitApp())
ClickableHwnds[CloseBtn.Hwnd] := true

; ==========================================================
; PAGE 1: DASHBOARD
; ==========================================================

; Hero Card
HeroPic := AddCustomPicture("x30 y74 w640 h134", hHeroCard)
StatusStripe := AddCustomPicture("x44 y84 w4 h114", hStatusRed)

StatusEyebrow := MainGui.AddText("x58 y86 w240 h16 Background131926 c8E9AA8", "SYSTEM STATUS")
StatusEyebrow.SetFont("s8 Bold", "Segoe UI")
StatusText := MainGui.AddText("x58 y104 w280 h30 Background131926 cF8FAFC", "STOPPED")
StatusText.SetFont("s16 Bold", "Segoe UI")
PhaseText := MainGui.AddText("x58 y136 w310 h56 Background131926 c94A3B8", "Ready to queue. Press Start or hit " StrUpper(startHotkey) ".")
PhaseText.SetFont("s9", "Segoe UI")

Divider := MainGui.AddText("x390 y84 w1 h114 Background1E2738")

TimerLabel := MainGui.AddText("x415 y86 w230 h16 Background131926 c8E9AA8", "CYCLE COUNTDOWN")
TimerLabel.SetFont("s8 Bold", "Segoe UI")
TimerText := MainGui.AddText("x415 y104 w230 h44 Background131926 cF8FAFC", "08:00")
TimerText.SetFont("s26 Bold", "Segoe UI")
TimerSub := MainGui.AddText("x415 y154 w230 h16 Background131926 c566273", "Next match trigger / return timer")
TimerSub.SetFont("s8", "Segoe UI")

; Row 1: Session & Timing Metric Cards
Stat1Pic := AddCustomPicture("x30 y218 w202 h84", hStatCard1)
Stat1Lbl := MainGui.AddText("x46 y228 w170 h15 Background131926 c8E9AA8", "MATCH TIME")
Stat1Lbl.SetFont("s8 Bold", "Segoe UI")
GameValue := MainGui.AddText("x46 y245 w170 h28 Background131926 cF8FAFC", "08:00")
GameValue.SetFont("s15 Bold", "Segoe UI")
Stat1Sub := MainGui.AddText("x46 y275 w170 h15 Background131926 c566273", "in-game duration")
Stat1Sub.SetFont("s8", "Segoe UI")

Stat2Pic := AddCustomPicture("x249 y218 w202 h84", hStatCard2)
Stat2Lbl := MainGui.AddText("x265 y228 w170 h15 Background131926 c8E9AA8", "LOBBY DELAY")
Stat2Lbl.SetFont("s8 Bold", "Segoe UI")
LobbyValue := MainGui.AddText("x265 y245 w170 h28 Background131926 cF8FAFC", "00:15")
LobbyValue.SetFont("s15 Bold", "Segoe UI")
Stat2Sub := MainGui.AddText("x265 y275 w170 h15 Background131926 c566273", "return cooldown")
Stat2Sub.SetFont("s8", "Segoe UI")

Stat3Pic := AddCustomPicture("x468 y218 w202 h84", hStatCard3)
Stat3Lbl := MainGui.AddText("x484 y228 w170 h15 Background131926 c8E9AA8", "SESSION ROUNDS")
Stat3Lbl.SetFont("s8 Bold", "Segoe UI")
RoundsValue := MainGui.AddText("x484 y245 w170 h28 Background131926 cF8FAFC", "0")
RoundsValue.SetFont("s15 Bold", "Segoe UI")
Stat3Sub := MainGui.AddText("x484 y275 w170 h15 Background131926 c566273", "rounds this session")
Stat3Sub.SetFont("s8", "Segoe UI")

; Row 2: Lifetime & Session Time Metric Cards
Stat4Pic := AddCustomPicture("x30 y312 w202 h84", hStatCard4)
Stat4Lbl := MainGui.AddText("x46 y322 w170 h15 Background131926 c8E9AA8", "SESSION TIME")
Stat4Lbl.SetFont("s8 Bold", "Segoe UI")
SessionTimeValue := MainGui.AddText("x46 y339 w170 h28 Background131926 cF8FAFC", "00:00:00")
SessionTimeValue.SetFont("s15 Bold", "Segoe UI")
Stat4Sub := MainGui.AddText("x46 y369 w170 h15 Background131926 c566273", "active queue duration")
Stat4Sub.SetFont("s8", "Segoe UI")

Stat5Pic := AddCustomPicture("x249 y312 w202 h84", hStatCard5)
Stat5Lbl := MainGui.AddText("x265 y322 w170 h15 Background131926 c8E9AA8", "TOTAL ROUNDS")
Stat5Lbl.SetFont("s8 Bold", "Segoe UI")
TotalRoundsValue := MainGui.AddText("x265 y339 w170 h28 Background131926 cF8FAFC", String(initTotalRounds))
TotalRoundsValue.SetFont("s15 Bold", "Segoe UI")
Stat5Sub := MainGui.AddText("x265 y369 w170 h15 Background131926 c566273", "all-time completed")
Stat5Sub.SetFont("s8", "Segoe UI")

Stat6Pic := AddCustomPicture("x468 y312 w202 h84", hStatCard6)
Stat6Lbl := MainGui.AddText("x484 y322 w170 h15 Background131926 c8E9AA8", "TOTAL RUNTIME")
Stat6Lbl.SetFont("s8 Bold", "Segoe UI")
TotalRuntimeValue := MainGui.AddText("x484 y339 w170 h28 Background131926 cF8FAFC", FormatRuntime(initTotalRuntimeSec))
TotalRuntimeValue.SetFont("s15 Bold", "Segoe UI")
Stat6Sub := MainGui.AddText("x484 y369 w170 h15 Background131926 c566273", "lifetime queue execution")
Stat6Sub.SetFont("s8", "Segoe UI")

; Hero Action Button
hStartCurBmp := MakeStartBtnBmp(false, startHotkey)
StartBtn := AddCustomPicture("x30 y408 w640 h56", hStartCurBmp)
StartBtn.OnEvent("Click", (*) => ToggleRunning())
ClickableHwnds[StartBtn.Hwnd] := true

; Hotkey Footer Strip
FooterPic := AddCustomPicture("x30 y472 w640 h44", hFooterStrip)
HomeHint := MainGui.AddText("x30 y484 w640 h20 Background101520 c8E9AA8 Center", "[ " StrUpper(startHotkey) " ]  START / STOP   •   [ F7 ]  BYPASS   •   [ F10 ]  PAUSE   •   [ F9 ]  COORDS   •   [ F12 ]  EXIT")
HomeHint.SetFont("s8 Bold", "Segoe UI")

HomeControls := [HeroPic, StatusStripe, StatusEyebrow, StatusText, PhaseText, Divider, TimerLabel, TimerText, TimerSub
    , Stat1Pic, Stat1Lbl, GameValue, Stat1Sub
    , Stat2Pic, Stat2Lbl, LobbyValue, Stat2Sub
    , Stat3Pic, Stat3Lbl, RoundsValue, Stat3Sub
    , Stat4Pic, Stat4Lbl, SessionTimeValue, Stat4Sub
    , Stat5Pic, Stat5Lbl, TotalRoundsValue, Stat5Sub
    , Stat6Pic, Stat6Lbl, TotalRuntimeValue, Stat6Sub
    , StartBtn, FooterPic, HomeHint]

; ==========================================================
; PAGE 2: SETTINGS
; ==========================================================

; Card 1: Cycle Timings & Keybind
Card1Pic := AddCustomPicture("x30 y74 w640 h112 Hidden", hSettingsCard1)
TimingHead := MainGui.AddText("x50 y86 w500 h18 Background131926 cF8FAFC Hidden", "CYCLE TIMINGS && HOTKEY")
TimingHead.SetFont("s9 Bold", "Segoe UI")
TimingSub := MainGui.AddText("x50 y104 w500 h16 Background131926 c8E9AA8 Hidden", "Adjust active match duration, lobby return delay, and hotkey toggle.")
TimingSub.SetFont("s8", "Segoe UI")

; Match Duration Box
GameLabel := MainGui.AddText("x50 y122 w130 h16 Background131926 c8E9AA8 Hidden", "MATCH DURATION")
GameLabel.SetFont("s8 Bold", "Segoe UI")
GameBoxPic := AddCustomPicture("x50 y140 w102 h34 Hidden", hInputBox_Duration)
GameEdit := MainGui.AddEdit("x56 y146 w90 h22 -VScroll -E0x200 Background182030 cF8FAFC Center Hidden", String(initGameMin))
GameEdit.SetFont("s11 Bold", "Segoe UI")
GameBoxPic.OnEvent("Click", (*) => (ControlFocus(GameEdit), SelectAllText(GameEdit)))
GameUnit := MainGui.AddText("x160 y148 w34 h20 Background131926 c8E9AA8 Hidden", "min")
GameUnit.SetFont("s9 Bold", "Segoe UI")

; Lobby Delay Box
LobbyLabel := MainGui.AddText("x240 y122 w130 h16 Background131926 c8E9AA8 Hidden", "LOBBY DELAY")
LobbyLabel.SetFont("s8 Bold", "Segoe UI")
LobbyBoxPic := AddCustomPicture("x240 y140 w102 h34 Hidden", hInputBox_Lobby)
LobbyEdit := MainGui.AddEdit("x246 y146 w90 h22 -VScroll -E0x200 Background182030 cF8FAFC Center Hidden", String(initLobbySec))
LobbyEdit.SetFont("s11 Bold", "Segoe UI")
LobbyBoxPic.OnEvent("Click", (*) => (ControlFocus(LobbyEdit), SelectAllText(LobbyEdit)))
LobbyUnit := MainGui.AddText("x350 y148 w34 h20 Background131926 c8E9AA8 Hidden", "sec")
LobbyUnit.SetFont("s9 Bold", "Segoe UI")

; Keybind Selector Pills
HotkeyLabel := MainGui.AddText("x440 y122 w200 h16 Background131926 c8E9AA8 Hidden", "START / STOP KEY")
HotkeyLabel.SetFont("s8 Bold", "Segoe UI")
KeyBtn_F8 := AddCustomPicture("x440 y140 w52 h34 Hidden", initHotkey = "F8" ? hPillActive_F8 : hPillInactive_F8)
KeyBtn_F8.OnEvent("Click", (*) => SelectKey("F8"))
ClickableHwnds[KeyBtn_F8.Hwnd] := true

KeyBtn_L := AddCustomPicture("x498 y140 w52 h34 Hidden", initHotkey = "L" ? hPillActive_L : hPillInactive_L)
KeyBtn_L.OnEvent("Click", (*) => SelectKey("L"))
ClickableHwnds[KeyBtn_L.Hwnd] := true

KeyBtn_9 := AddCustomPicture("x556 y140 w52 h34 Hidden", initHotkey = "9" ? hPillActive_9 : hPillInactive_9)
KeyBtn_9.OnEvent("Click", (*) => SelectKey("9"))
ClickableHwnds[KeyBtn_9.Hwnd] := true

; Card 2: Audio Alerts & In-Game Actions
Card2Pic := AddCustomPicture("x30 y194 w640 h104 Hidden", hSettingsCard2)
MultiHead := MainGui.AddText("x50 y204 w580 h18 Background131926 cF8FAFC Hidden", "AUDIO ALERTS && IN-GAME ACTIONS")
MultiHead.SetFont("s9 Bold", "Segoe UI")
MultiSub := MainGui.AddText("x50 y222 w580 h16 Background131926 c8E9AA8 Hidden", "Audible cues, event alerts, and automated Battle Bus keybind to thank the driver for bonus XP.")
MultiSub.SetFont("s8", "Segoe UI")

; Audio Pre-alert Toggle Pills (Col 1)
AudioLabel := MainGui.AddText("x50 y240 w136 h14 Background131926 c8E9AA8 Hidden", "AUDIO ALERTS")
AudioLabel.SetFont("s8 Bold", "Segoe UI")
AudioBtn_On := AddCustomPicture("x50 y256 w66 h28 Hidden", initAudioAlert = 1 ? hPillActive_AudioOn : hPillInactive_AudioOn)
AudioBtn_On.OnEvent("Click", (*) => SelectAudioAlert(1))
ClickableHwnds[AudioBtn_On.Hwnd] := true

AudioBtn_Off := AddCustomPicture("x120 y256 w62 h28 Hidden", initAudioAlert = 0 ? hPillActive_AudioOff : hPillInactive_AudioOff)
AudioBtn_Off.OnEvent("Click", (*) => SelectAudioAlert(0))
ClickableHwnds[AudioBtn_Off.Hwnd] := true

; Thank Bus Driver Key Setting (Col 2)
ThankDriverLabel := MainGui.AddText("x240 y240 w180 h14 Background131926 c8E9AA8 Hidden", "THANK DRIVER KEY")
ThankDriverLabel.SetFont("s8 Bold", "Segoe UI")
ThankKeyBoxPic := AddCustomPicture("x240 y256 w64 h28 Hidden", hInputBox_ThankKey)
ThankKeyEdit := MainGui.AddEdit("x244 y259 w56 h22 -VScroll -E0x200 Background182030 cF8FAFC Center Hidden", initThankKey)
ThankKeyEdit.SetFont("s10 Bold", "Segoe UI")
ThankKeyBoxPic.OnEvent("Click", (*) => (ControlFocus(ThankKeyEdit), SelectAllText(ThankKeyEdit)))
ClickableHwnds[ThankKeyBoxPic.Hwnd] := true

ThankKeyDesc := MainGui.AddText("x316 y262 w330 h18 Background131926 c8E9AA8 Hidden", "Emote key pressed on bus departure for XP (default: B)")
ThankKeyDesc.SetFont("s8", "Segoe UI")

; Card 3: Fortnite Coordinates & Resolution Presets
Card3Pic := AddCustomPicture("x30 y306 w640 h144 Hidden", hSettingsCard3)
CoordHead := MainGui.AddText("x50 y316 w500 h18 Background131926 cF8FAFC Hidden", "FORTNITE BUTTON COORDINATES")
CoordHead.SetFont("s9 Bold", "Segoe UI")
CoordSub := MainGui.AddText("x50 y334 w580 h16 Background131926 c8E9AA8 Hidden", "Press [ F9 ] in Fortnite to copy coordinates. Paste into inputs below with Ctrl+V.")
CoordSub.SetFont("s8", "Segoe UI")

; Row 2: Resolution Preset Buttons
PresetLbl := MainGui.AddText("x50 y356 w65 h20 Background131926 c8E9AA8 Hidden", "PRESETS:")
PresetLbl.SetFont("s8 Bold", "Segoe UI")

initPreset := DetectInitialPreset()

Btn_1080p := AddCustomPicture("x118 y352 w68 h26 Hidden", initPreset = "1080" ? hPillActive_1080p : hPillInactive_1080p)
Btn_1080p.OnEvent("Click", (*) => ApplyPreset("1080"))
ClickableHwnds[Btn_1080p.Hwnd] := true

Btn_1440p := AddCustomPicture("x192 y352 w84 h26 Hidden", initPreset = "1440" ? hPillActive_1440p : hPillInactive_1440p)
Btn_1440p.OnEvent("Click", (*) => ApplyPreset("1440"))
ClickableHwnds[Btn_1440p.Hwnd] := true

Btn_4K := AddCustomPicture("x282 y352 w54 h26 Hidden", initPreset = "4K" ? hPillActive_4K : hPillInactive_4K)
Btn_4K.OnEvent("Click", (*) => ApplyPreset("4K"))
ClickableHwnds[Btn_4K.Hwnd] := true

Btn_Auto := AddCustomPicture("x342 y352 w108 h26 Hidden", hBtn_Auto)
Btn_Auto.OnEvent("Click", (*) => ApplyAutoDetect())
ClickableHwnds[Btn_Auto.Hwnd] := true

PresetHint := MainGui.AddText("x458 y357 w210 h16 Background131926 c566273 Hidden", "Click to auto-fill coordinates")
PresetHint.SetFont("s8", "Segoe UI")

; Row 3: Coordinate Inputs
; Play Button Coordinates (Col 1)
PlayLabel := MainGui.AddText("x50 y384 w180 h14 Background131926 c8E9AA8 Hidden", "PLAY BUTTON (LOBBY)")
PlayLabel.SetFont("s8 Bold", "Segoe UI")

PlayXTag := MainGui.AddText("x50 y403 w16 h32 Background131926 c8E9AA8 Center +0x200 Hidden", "X")
PlayXTag.SetFont("s9 Bold", "Segoe UI")
PlayXBoxPic := AddCustomPicture("x68 y402 w72 h34 Hidden", hInputBox_PlayX)
PlayX := MainGui.AddEdit("x72 y408 w64 h22 -VScroll -E0x200 Background182030 cF8FAFC Center Hidden", String(initPlayX))
PlayX.SetFont("s10 Bold", "Segoe UI")
PlayXBoxPic.OnEvent("Click", (*) => (ControlFocus(PlayX), SelectAllText(PlayX)))

PlayYTag := MainGui.AddText("x144 y403 w16 h32 Background131926 c8E9AA8 Center +0x200 Hidden", "Y")
PlayYTag.SetFont("s9 Bold", "Segoe UI")
PlayYBoxPic := AddCustomPicture("x162 y402 w72 h34 Hidden", hInputBox_PlayY)
PlayY := MainGui.AddEdit("x166 y408 w64 h22 -VScroll -E0x200 Background182030 cF8FAFC Center Hidden", String(initPlayY))
PlayY.SetFont("s10 Bold", "Segoe UI")
PlayYBoxPic.OnEvent("Click", (*) => (ControlFocus(PlayY), SelectAllText(PlayY)))

; Options / Menu Button Coordinates (Col 2)
OptionsLabel := MainGui.AddText("x254 y384 w180 h14 Background131926 c8E9AA8 Hidden", "OPTIONS MENU (ESC)")
OptionsLabel.SetFont("s8 Bold", "Segoe UI")

OptionsXTag := MainGui.AddText("x254 y403 w16 h32 Background131926 c8E9AA8 Center +0x200 Hidden", "X")
OptionsXTag.SetFont("s9 Bold", "Segoe UI")
OptionsXBoxPic := AddCustomPicture("x272 y402 w72 h34 Hidden", hInputBox_OptX)
OptionsX := MainGui.AddEdit("x276 y408 w64 h22 -VScroll -E0x200 Background182030 cF8FAFC Center Hidden", String(initOptX))
OptionsX.SetFont("s10 Bold", "Segoe UI")
OptionsXBoxPic.OnEvent("Click", (*) => (ControlFocus(OptionsX), SelectAllText(OptionsX)))

OptionsYTag := MainGui.AddText("x348 y403 w16 h32 Background131926 c8E9AA8 Center +0x200 Hidden", "Y")
OptionsYTag.SetFont("s9 Bold", "Segoe UI")
OptionsYBoxPic := AddCustomPicture("x366 y402 w72 h34 Hidden", hInputBox_OptY)
OptionsY := MainGui.AddEdit("x370 y408 w64 h22 -VScroll -E0x200 Background182030 cF8FAFC Center Hidden", String(initOptY))
OptionsY.SetFont("s10 Bold", "Segoe UI")
OptionsYBoxPic.OnEvent("Click", (*) => (ControlFocus(OptionsY), SelectAllText(OptionsY)))

; Leave Button Coordinates (Col 3)
LeaveLabel := MainGui.AddText("x458 y384 w180 h14 Background131926 c8E9AA8 Hidden", "RETURN TO LOBBY")
LeaveLabel.SetFont("s8 Bold", "Segoe UI")

LeaveXTag := MainGui.AddText("x458 y403 w16 h32 Background131926 c8E9AA8 Center +0x200 Hidden", "X")
LeaveXTag.SetFont("s9 Bold", "Segoe UI")
LeaveXBoxPic := AddCustomPicture("x476 y402 w72 h34 Hidden", hInputBox_LeaveX)
LeaveX := MainGui.AddEdit("x480 y408 w64 h22 -VScroll -E0x200 Background182030 cF8FAFC Center Hidden", String(initLeaveX))
LeaveX.SetFont("s10 Bold", "Segoe UI")
LeaveXBoxPic.OnEvent("Click", (*) => (ControlFocus(LeaveX), SelectAllText(LeaveX)))

LeaveYTag := MainGui.AddText("x552 y403 w16 h32 Background131926 c8E9AA8 Center +0x200 Hidden", "Y")
LeaveYTag.SetFont("s9 Bold", "Segoe UI")
LeaveYBoxPic := AddCustomPicture("x570 y402 w72 h34 Hidden", hInputBox_LeaveY)
LeaveY := MainGui.AddEdit("x574 y408 w64 h22 -VScroll -E0x200 Background182030 cF8FAFC Center Hidden", String(initLeaveY))
LeaveY.SetFont("s10 Bold", "Segoe UI")
LeaveYBoxPic.OnEvent("Click", (*) => (ControlFocus(LeaveY), SelectAllText(LeaveY)))

; Auto-select all text on click or focus for convenient numeric input & instant deletion
SelectAllText(ctrlOrHwnd, *) {
    h := IsObject(ctrlOrHwnd) ? ctrlOrHwnd.Hwnd : ctrlOrHwnd
    PostMessage 0x00B1, 0, -1, h ; EM_SETSEL: select all
}

SettingsEdits := Map(
    GameEdit.Hwnd, GameEdit,
    LobbyEdit.Hwnd, LobbyEdit,
    ThankKeyEdit.Hwnd, ThankKeyEdit,
    PlayX.Hwnd, PlayX,
    PlayY.Hwnd, PlayY,
    OptionsX.Hwnd, OptionsX,
    OptionsY.Hwnd, OptionsY,
    LeaveX.Hwnd, LeaveX,
    LeaveY.Hwnd, LeaveY
)
for h, ctrl in SettingsEdits {
    ctrl.OnEvent("Focus", SelectAllText)
}

; Auto-split pasted coordinates into X and Y
HandleCoordChange(ctrlX, ctrlY, label, ctrl, *) {
    static inChange := false
    if inChange
        return
    val := Trim(ctrl.Value)
    if RegExMatch(val, "(\d+)\D+(\d+)", &m) {
        inChange := true
        ctrlX.Value := m[1]
        ctrlY.Value := m[2]
        inChange := false
        SetPresetHighlight("")
        ToolTip "Coordinates auto-split (" label "):`nX: " m[1] "   Y: " m[2]
        SetTimer () => ToolTip(), -2000
    }
}
PlayX.OnEvent("Change", HandleCoordChange.Bind(PlayX, PlayY, "Play"))
PlayY.OnEvent("Change", HandleCoordChange.Bind(PlayX, PlayY, "Play"))
OptionsX.OnEvent("Change", HandleCoordChange.Bind(OptionsX, OptionsY, "Options"))
OptionsY.OnEvent("Change", HandleCoordChange.Bind(OptionsX, OptionsY, "Options"))
LeaveX.OnEvent("Change", HandleCoordChange.Bind(LeaveX, LeaveY, "Lobby"))
LeaveY.OnEvent("Change", HandleCoordChange.Bind(LeaveX, LeaveY, "Lobby"))

; Action Buttons
SaveBtn := AddCustomPicture("x30 y456 w310 h42 Hidden", hSaveBtn)
SaveBtn.OnEvent("Click", (*) => SaveSettings())
ClickableHwnds[SaveBtn.Hwnd] := true

ResetBtn := AddCustomPicture("x360 y456 w310 h42 Hidden", hResetBtn)
ResetBtn.OnEvent("Click", (*) => ResetSettings())
ClickableHwnds[ResetBtn.Hwnd] := true

ResetStatsBtn := AddCustomPicture("x230 y506 w240 h30 Hidden", hResetStatsBtn)
ResetStatsBtn.OnEvent("Click", (*) => ResetLifetimeStats())
ClickableHwnds[ResetStatsBtn.Hwnd] := true

SettingsHint := MainGui.AddText("x30 y542 w640 h16 Background0B0E14 c566273 Center Hidden", "Changes take effect starting on the next queue cycle.")
SettingsHint.SetFont("s8", "Segoe UI")

SettingsControls := [Card1Pic, TimingHead, TimingSub, GameLabel, GameBoxPic, GameEdit, GameUnit
    , LobbyLabel, LobbyBoxPic, LobbyEdit, LobbyUnit
    , HotkeyLabel, KeyBtn_F8, KeyBtn_L, KeyBtn_9
    , Card2Pic, MultiHead, MultiSub, AudioLabel, AudioBtn_On, AudioBtn_Off
    , ThankDriverLabel, ThankKeyBoxPic, ThankKeyEdit, ThankKeyDesc
    , Card3Pic, CoordHead, CoordSub, PresetLbl, Btn_1080p, Btn_1440p, Btn_4K, Btn_Auto, PresetHint
    , PlayLabel, PlayXTag, PlayXBoxPic, PlayX, PlayYTag, PlayYBoxPic, PlayY
    , OptionsLabel, OptionsXTag, OptionsXBoxPic, OptionsX, OptionsYTag, OptionsYBoxPic, OptionsY
    , LeaveLabel, LeaveXTag, LeaveXBoxPic, LeaveX, LeaveYTag, LeaveYBoxPic, LeaveY
    , SaveBtn, ResetBtn, ResetStatsBtn, SettingsHint]

; ==========================================================
; PAGE 3: MATCH LOGS
; ==========================================================

; Mini-Hero Card with Live Cycle Countdown
LogsHeroPic := AddCustomPicture("x30 y74 w640 h72 Hidden", hLogsHeroCard)
LogsStatusStripe := AddCustomPicture("x44 y84 w4 h52 Hidden", hLogsStatusRed)

LogsStatusEyebrow := MainGui.AddText("x58 y84 w240 h14 Background131926 c8E9AA8 Hidden", "SYSTEM STATUS")
LogsStatusEyebrow.SetFont("s7 Bold", "Segoe UI")
LogsStatusText := MainGui.AddText("x58 y97 w250 h22 Background131926 cF8FAFC Hidden", "STOPPED")
LogsStatusText.SetFont("s11 Bold", "Segoe UI")
LogsPhaseText := MainGui.AddText("x58 y121 w320 h18 Background131926 c94A3B8 Hidden", "Ready to queue.")
LogsPhaseText.SetFont("s8", "Segoe UI")

LogsDivider := MainGui.AddText("x395 y84 w1 h52 Background1E2738 Hidden")

LogsTimerLabel := MainGui.AddText("x415 y84 w230 h14 Background131926 c8E9AA8 Hidden", "CYCLE COUNTDOWN")
LogsTimerLabel.SetFont("s7 Bold", "Segoe UI")
LogsTimerText := MainGui.AddText("x415 y97 w230 h30 Background131926 cF8FAFC Hidden", "08:00")
LogsTimerText.SetFont("s18 Bold", "Segoe UI")
LogsTimerSub := MainGui.AddText("x415 y127 w230 h14 Background131926 c566273 Hidden", "Next match trigger / return timer")
LogsTimerSub.SetFont("s7", "Segoe UI")

; Match Activity Table (ListView)
LogsList := MainGui.AddListView("x30 y154 w640 h334 Background131926 cF8FAFC -E0x200 +Report -Multi +NoSortHdr Hidden", ["TIME", "MATCH ACTIVITY / EVENT"])
LogsList.SetFont("s9", "Segoe UI")
try DllCall("uxtheme\SetWindowTheme", "Ptr", LogsList.Hwnd, "WStr", "DarkMode_Explorer", "Ptr", 0)
LogsList.ModifyCol(1, 95)
LogsList.ModifyCol(2, 520)

; Action Buttons & Stats
CopyLogsBtn := AddCustomPicture("x30 y496 w140 h36 Hidden", hCopyLogsBtn)
CopyLogsBtn.OnEvent("Click", (*) => CopyMatchLogs())
ClickableHwnds[CopyLogsBtn.Hwnd] := true

ClearLogsBtn := AddCustomPicture("x178 y496 w110 h36 Hidden", hClearLogsBtn)
ClearLogsBtn.OnEvent("Click", (*) => ClearMatchLogs())
ClickableHwnds[ClearLogsBtn.Hwnd] := true

RewardsBtn := AddCustomPicture("x296 y496 w140 h36 Hidden", hRewardsBtn)
RewardsBtn.OnEvent("Click", (*) => OpenRewardsFolder())
ClickableHwnds[RewardsBtn.Hwnd] := true

LogsCountText := MainGui.AddText("x444 y505 w226 h20 Background0B0E14 c8E9AA8 Right Hidden", "0 events recorded in current match")
LogsCountText.SetFont("s8 Bold", "Segoe UI")

LogsHint := MainGui.AddText("x30 y538 w640 h16 Background0B0E14 c566273 Center Hidden", "Logs automatically clear when starting a new match queue.")
LogsHint.SetFont("s8", "Segoe UI")

LogsControls := [LogsHeroPic, LogsStatusStripe, LogsStatusEyebrow, LogsStatusText, LogsPhaseText
    , LogsDivider, LogsTimerLabel, LogsTimerText, LogsTimerSub
    , LogsList, CopyLogsBtn, ClearLogsBtn, RewardsBtn, LogsCountText, LogsHint]

; ==========================================================
; Window Events & Dragging
; ==========================================================
MainGui.OnEvent("Close", (*) => ExitApp())
MainGui.OnEvent("Escape", (*) => ToggleRunning())

; Native Windows 11 Dragging
OnMessage(0x84, WM_NCHITTEST)
WM_NCHITTEST(wParam, lParam, msg, hwnd) {
    global MainGui
    ptX := lParam << 48 >> 48
    ptY := lParam << 32 >> 48
    WinGetPos &wx, &wy,,, "ahk_id " MainGui.Hwnd
    relX := ptX - wx
    relY := ptY - wy
    if relY <= 60 {
        if (relX >= 26 && relX <= 240 && relY >= 14 && relY <= 48)
            return 1 ; Let Brand title & version badge receive clicks to open repository
        if (relX >= 250 && relX <= 585) || relX >= 610
            return 1 ; Let tabs and control buttons receive clicks
        return 2 ; Top header drag (HTCAPTION)
    }
}

OnMessage(0x201, WM_LBUTTONDOWN)
WM_LBUTTONDOWN(wParam, lParam, msg, hwnd) {
    global MainGui, MinBtn, CloseBtn, NavHome, NavSettings, NavLogs, Brand, VersionBadge
    if (hwnd == MinBtn.Hwnd || hwnd == CloseBtn.Hwnd || hwnd == NavHome.Hwnd || hwnd == NavSettings.Hwnd || hwnd == NavLogs.Hwnd || hwnd == Brand.Hwnd || hwnd == VersionBadge.Hwnd)
        return
    CoordMode "Mouse", "Window"
    MouseGetPos &mx, &my
    CoordMode "Mouse", "Screen"
    if (my <= 60 && !(mx >= 26 && mx <= 240 && my >= 14 && my <= 48) && !(mx >= 250 && mx <= 585) && mx < 610) {
        DllCall("user32\ReleaseCapture")
        PostMessage 0xA1, 2,,, "ahk_id " MainGui.Hwnd ; WM_NCLBUTTONDOWN, HTCAPTION
    }
}

; Hover Hand Cursor
OnMessage(0x0020, WM_SETCURSOR)
WM_SETCURSOR(wParam, lParam, msg, hwnd) {
    global hHandCursor, ClickableHwnds
    if ClickableHwnds.Has(wParam) {
        DllCall("user32\SetCursor", "Ptr", hHandCursor)
        return true
    }
}

; Auto-select all text on mouse click in any settings input box
OnMessage(0x0202, WM_LBUTTONUP)
WM_LBUTTONUP(wParam, lParam, msg, hwnd) {
    global SettingsEdits
    if SettingsEdits.Has(hwnd) {
        SelectAllText(hwnd)
    }
}

; ==========================================================
; Show Window & Apply Native Windows 11 Styling
; ==========================================================
MainGui.Show("w700 h570")

; Windows 11 Native Rounded Corners via DWM (DWMWA_WINDOW_CORNER_PREFERENCE = 33, DWMWCP_ROUND = 2)
try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", MainGui.Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)

; Windows 11 Native Drop Shadow
margins := Buffer(16, 0)
NumPut("Int", 1, margins, 0), NumPut("Int", 1, margins, 4), NumPut("Int", 1, margins, 8), NumPut("Int", 1, margins, 12)
try DllCall("dwmapi\DwmExtendFrameIntoClientArea", "Ptr", MainGui.Hwnd, "Ptr", margins)

; Periodic UI Updater (Timer 250ms with state-diffing)
SetTimer UpdateUI, 250

; Global Hotkeys
HotIf HotkeyContext
Hotkey(startHotkey, ToggleRunning, "On")
HotIf

; F7 Match Bypass: skips remaining in-match countdown, immediately exits to lobby and starts a new match
#HotIf running || WinActive("ahk_id " MainGui.Hwnd)
F7:: {
    global running, phase, bypassMatch, audioAlert, startHotkey
    if (running && phase = "In match") {
        bypassMatch := true
        AddLog("Match countdown bypassed manually (F7)")
        if audioAlert
            SoundBeep 1046, 150
        ToolTip "Match countdown bypassed! Leaving match..."
        SetTimer () => ToolTip(), -2000
    } else if (running) {
        ToolTip "F7 bypass is only available during an active match."
        SetTimer () => ToolTip(), -2000
    } else {
        ToolTip "Auto Queue is not running. Press Start or hit " StrUpper(startHotkey) " first."
        SetTimer () => ToolTip(), -2000
    }
}
#HotIf

; Smart Multi-Monitor F9: automatically calculates coordinates relative to Fortnite canvas
F9:: {
    CoordMode "Mouse", "Screen"
    MouseGetPos &mx, &my
    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"

    ox := 0, oy := 0
    isInsideGame := false
    if WinActive(fnExe) {
        if GetFortniteOrigin(&fox, &foy, &fw, &fh) {
            ox := fox
            oy := foy
            isInsideGame := true
        }
    }

    relX := mx - ox
    relY := my - oy

    A_Clipboard := relX ", " relY
    if isInsideGame && (ox != 0 || oy != 0) {
        ToolTip "Coordinates copied (Fortnite Canvas):`nX: " relX "   Y: " relY "`n(Adjusted for display at X: " ox ", Y: " oy ")"
    } else {
        ToolTip "Coordinates copied:`nX: " relX "   Y: " relY
    }
    SetTimer () => ToolTip(), -2500
}

; F10 Patrol Pause: toggles manual control, pausing Anti-AFK ground patrol & diving inputs during active match
#HotIf running || WinActive("ahk_id " MainGui.Hwnd)
F10:: {
    global running, phase, patrolManualPause, audioAlert, startHotkey
    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    if (running && phase = "In match") {
        patrolManualPause := !patrolManualPause
        if (patrolManualPause) {
            if WinExist(fnExe)
                SendEvent "{w up}{a up}{s up}{d up}{Space up}"
            AddLog("Manual control active (Patrol paused via F10)")
            if audioAlert
                SoundBeep 600, 150
            ToolTip "Patrol PAUSED — Manual control active (Press F10 to resume)"
            SetTimer () => ToolTip(), -2500
        } else {
            AddLog("Patrol resumed via F10")
            if audioAlert
                SoundBeep 1000, 150
            ToolTip "Patrol RESUMED — Bot exploration active"
            SetTimer () => ToolTip(), -2500
        }
    } else if (running) {
        ToolTip "F10 Patrol Pause is only available during an active match."
        SetTimer () => ToolTip(), -2000
    } else {
        ToolTip "Auto Queue is not running. Press Start or hit " StrUpper(startHotkey) " first."
        SetTimer () => ToolTip(), -2000
    }
}
#HotIf

; F12: Instant exit
F12::ExitApp

; Smart paste inside GUI: automatically splits "X, Y" (e.g. copied via F9) into separate X and Y fields
#HotIf WinActive("ahk_id " MainGui.Hwnd)
$^v:: {
    global PlayX, PlayY, OptionsX, OptionsY, LeaveX, LeaveY, MainGui
    fCtrl := MainGui.FocusedCtrl
    clip := Trim(A_Clipboard)
    if (fCtrl && RegExMatch(clip, "(\d+)\D+(\d+)", &m)) {
        if (fCtrl == PlayX || fCtrl == PlayY) {
            PlayX.Value := m[1]
            PlayY.Value := m[2]
            SetPresetHighlight("")
            ToolTip "Coordinates auto-split (Play):`nX: " m[1] "   Y: " m[2]
            SetTimer () => ToolTip(), -2000
            return
        }
        if (fCtrl == OptionsX || fCtrl == OptionsY) {
            OptionsX.Value := m[1]
            OptionsY.Value := m[2]
            SetPresetHighlight("")
            ToolTip "Coordinates auto-split (Options):`nX: " m[1] "   Y: " m[2]
            SetTimer () => ToolTip(), -2000
            return
        }
        if (fCtrl == LeaveX || fCtrl == LeaveY) {
            LeaveX.Value := m[1]
            LeaveY.Value := m[2]
            SetPresetHighlight("")
            ToolTip "Coordinates auto-split (Lobby):`nX: " m[1] "   Y: " m[2]
            SetTimer () => ToolTip(), -2000
            return
        }
    }
    Send "^v"
}

; Ensure Backspace always deletes immediately even if caret lands at position 0
$Backspace:: {
    global MainGui, SettingsEdits
    fCtrl := MainGui.FocusedCtrl
    if (fCtrl && SettingsEdits.Has(fCtrl.Hwnd)) {
        buf := Buffer(8, 0)
        SendMessage 0x00B0, buf.Ptr, buf.Ptr + 4, fCtrl.Hwnd ; EM_GETSEL
        s := NumGet(buf, 0, "UInt"), e := NumGet(buf, 4, "UInt")
        if (s == 0 && e == 0) {
            val := fCtrl.Value
            if (StrLen(val) > 0) {
                fCtrl.Value := SubStr(val, 1, -1)
                PostMessage 0x00B1, StrLen(fCtrl.Value), StrLen(fCtrl.Value), fCtrl.Hwnd
                return
            }
        }
    }
    Send "{Backspace}"
}
#HotIf

; ==========================================================
; UI Navigation, Log Tracking & Control Functions
; ==========================================================

CurrentMatchLogs := []

AddLog(eventText) {
    global CurrentMatchLogs, LogsList, LogsCountText
    curTime := FormatTime(A_Now, "HH:mm:ss")
    CurrentMatchLogs.Push({time: curTime, event: eventText})
    if IsSet(LogsList) {
        rowIdx := LogsList.Add(, curTime, "  " eventText)
        LogsList.Modify(rowIdx, "Vis")
    }
    if IsSet(LogsCountText) {
        cnt := CurrentMatchLogs.Length
        LogsCountText.Text := cnt " event" (cnt == 1 ? "" : "s") " recorded in current match"
    }
}

ClearMatchLogs() {
    global CurrentMatchLogs, LogsList, LogsCountText
    CurrentMatchLogs := []
    if IsSet(LogsList)
        LogsList.Delete()
    if IsSet(LogsCountText)
        LogsCountText.Text := "0 events recorded in current match"
}

CopyMatchLogs() {
    global CurrentMatchLogs
    if (CurrentMatchLogs.Length == 0) {
        ToolTip "No logs recorded for this match yet."
        SetTimer () => ToolTip(), -2000
        return
    }
    out := "=== Fortnite Queue Bot — Match Log (" FormatTime(A_Now, "yyyy-MM-dd") ") ===`r`n"
    for item in CurrentMatchLogs {
        out .= "[" item.time "] " item.event "`r`n"
    }
    A_Clipboard := out
    ToolTip "Match logs (" CurrentMatchLogs.Length " events) copied to clipboard!"
    SetTimer () => ToolTip(), -2500
}

OpenRewardsFolder() {
    rewardsDir := A_ScriptDir "\Rewards"
    if !DirExist(rewardsDir)
        try DirCreate(rewardsDir)
    try Run('explorer.exe "' rewardsDir '"')
}

ShowPage(page) {
    global currentPage, HomeControls, SettingsControls, LogsControls
    global NavHome, NavSettings, NavLogs
    global hTabDashActive, hTabDashInactive, hTabSetActive, hTabSetInactive, hTabLogsActive, hTabLogsInactive
    if (page = currentPage)
        return
    currentPage := page

    if (page = "home") {
        for ctrl in SettingsControls
            ctrl.Opt("+Hidden")
        for ctrl in LogsControls
            ctrl.Opt("+Hidden")
        for ctrl in HomeControls
            ctrl.Opt("-Hidden")
        SetCtrlBitmap(NavHome, hTabDashActive)
        SetCtrlBitmap(NavSettings, hTabSetInactive)
        SetCtrlBitmap(NavLogs, hTabLogsInactive)
    } else if (page = "settings") {
        for ctrl in HomeControls
            ctrl.Opt("+Hidden")
        for ctrl in LogsControls
            ctrl.Opt("+Hidden")
        for ctrl in SettingsControls
            ctrl.Opt("-Hidden")
        SetCtrlBitmap(NavHome, hTabDashInactive)
        SetCtrlBitmap(NavSettings, hTabSetActive)
        SetCtrlBitmap(NavLogs, hTabLogsInactive)
    } else if (page = "logs") {
        for ctrl in HomeControls
            ctrl.Opt("+Hidden")
        for ctrl in SettingsControls
            ctrl.Opt("+Hidden")
        for ctrl in LogsControls
            ctrl.Opt("-Hidden")
        SetCtrlBitmap(NavHome, hTabDashInactive)
        SetCtrlBitmap(NavSettings, hTabSetInactive)
        SetCtrlBitmap(NavLogs, hTabLogsActive)
    }
}

SelectKey(key) {
    global selectedHotkey, KeyBtn_F8, KeyBtn_L, KeyBtn_9
    global hPillActive_F8, hPillInactive_F8, hPillActive_L, hPillInactive_L, hPillActive_9, hPillInactive_9
    selectedHotkey := key
    SetCtrlBitmap(KeyBtn_F8, key = "F8" ? hPillActive_F8 : hPillInactive_F8)
    SetCtrlBitmap(KeyBtn_L,  key = "L"  ? hPillActive_L  : hPillInactive_L)
    SetCtrlBitmap(KeyBtn_9,  key = "9"  ? hPillActive_9  : hPillInactive_9)
}

SelectAudioAlert(val) {
    global selectedAudioAlert, AudioBtn_On, AudioBtn_Off
    global hPillActive_AudioOn, hPillInactive_AudioOn, hPillActive_AudioOff, hPillInactive_AudioOff
    selectedAudioAlert := val
    SetCtrlBitmap(AudioBtn_On,  val = 1 ? hPillActive_AudioOn  : hPillInactive_AudioOn)
    SetCtrlBitmap(AudioBtn_Off, val = 0 ? hPillActive_AudioOff : hPillInactive_AudioOff)
}

DetectInitialPreset() {
    global initPlayX, initPlayY, initOptX, initOptY
    if (initPlayX = 262 && initPlayY = 912 && initOptX = 1678 && initOptY = 73)
        return "1080"
    if (initPlayX = 349 && initPlayY = 1216 && initOptX = 2237 && initOptY = 97)
        return "1440"
    if (initPlayX = 524 && initPlayY = 1824 && initOptX = 3356 && initOptY = 146)
        return "4K"
    return ""
}

SetPresetHighlight(activePreset) {
    global Btn_1080p, Btn_1440p, Btn_4K
    global hPillActive_1080p, hPillInactive_1080p
    global hPillActive_1440p, hPillInactive_1440p
    global hPillActive_4K, hPillInactive_4K

    SetCtrlBitmap(Btn_1080p, activePreset = "1080" ? hPillActive_1080p : hPillInactive_1080p)
    SetCtrlBitmap(Btn_1440p, activePreset = "1440" ? hPillActive_1440p : hPillInactive_1440p)
    SetCtrlBitmap(Btn_4K,    activePreset = "4K"   ? hPillActive_4K    : hPillInactive_4K)
}

ApplyPreset(name) {
    global PlayX, PlayY, OptionsX, OptionsY, LeaveX, LeaveY

    if (name = "1080") {
        PlayX.Value := "262"
        PlayY.Value := "912"
        OptionsX.Value := "1678"
        OptionsY.Value := "73"
        LeaveX.Value := "1556"
        LeaveY.Value := "173"
        SetPresetHighlight("1080")
        ToolTip "Applied 1080p (FHD) preset!`nPlay: (262, 912)  Options: (1678, 73)  Leave: (1556, 173)"
    } else if (name = "1440") {
        PlayX.Value := "349"
        PlayY.Value := "1216"
        OptionsX.Value := "2237"
        OptionsY.Value := "97"
        LeaveX.Value := "2075"
        LeaveY.Value := "231"
        SetPresetHighlight("1440")
        ToolTip "Applied 1440p (2K) preset!`nPlay: (349, 1216)  Options: (2237, 97)  Leave: (2075, 231)"
    } else if (name = "4K") {
        PlayX.Value := "524"
        PlayY.Value := "1824"
        OptionsX.Value := "3356"
        OptionsY.Value := "146"
        LeaveX.Value := "3113"
        LeaveY.Value := "347"
        SetPresetHighlight("4K")
        ToolTip "Applied 4K (UHD) preset!`nPlay: (524, 1824)  Options: (3356, 146)  Leave: (3113, 347)"
    }
    SetTimer () => ToolTip(), -2500
}

; Auto-detect display resolution and automatically adapt to Fortnite canvas on any monitor
ApplyAutoDetect() {
    global PlayX, PlayY, OptionsX, OptionsY, LeaveX, LeaveY
    GetFortniteOrigin &ox, &oy, &sw, &sh

    if (sw = 1920 && sh = 1080) {
        ApplyPreset("1080")
        return
    } else if (sw = 2560 && sh = 1440) {
        ApplyPreset("1440")
        return
    } else if (sw = 3840 && sh = 2160) {
        ApplyPreset("4K")
        return
    }

    ; Scale dynamically for custom or ultrawide resolution
    pX := Round(349 * (sw / 2560))
    pY := Round(1216 * (sh / 1440))
    optX := Round(2237 * (sw / 2560))
    optY := Round(97 * (sh / 1440))
    lvX := Round(2075 * (sw / 2560))
    lvY := Round(231 * (sh / 1440))

    PlayX.Value := String(pX)
    PlayY.Value := String(pY)
    OptionsX.Value := String(optX)
    OptionsY.Value := String(optY)
    LeaveX.Value := String(lvX)
    LeaveY.Value := String(lvY)

    SetPresetHighlight("")
    ToolTip "Auto-detected " sw "x" sh " display (Fortnite canvas)!`nCoordinates scaled & updated."
    SetTimer () => ToolTip(), -2500
}

SaveSettings() {
    global InGameTime, LobbyTime, GameEdit, LobbyEdit, PlayBtn, OptionsBtn, LeaveBtn
    global PlayX, PlayY, OptionsX, OptionsY, LeaveX, LeaveY, selectedHotkey, startHotkey, StartBtn, running, REG_SETTINGS
    global audioAlert, selectedAudioAlert, thankKey, ThankKeyEdit

    gVal := Trim(GameEdit.Value)
    lVal := Trim(LobbyEdit.Value)
    pX := Trim(PlayX.Value)
    pY := Trim(PlayY.Value)
    optX := Trim(OptionsX.Value)
    optY := Trim(OptionsY.Value)
    lvX := Trim(LeaveX.Value)
    lvY := Trim(LeaveY.Value)

    if !IsInteger(gVal) || !IsInteger(lVal) || !IsInteger(pX) || !IsInteger(pY) || !IsInteger(optX) || !IsInteger(optY) || !IsInteger(lvX) || !IsInteger(lvY) {
        MsgBox "Please enter valid numbers in all fields.", "Invalid Settings", "Icon!"
        return
    }
    gameMinutes := Integer(gVal)
    lobbySeconds := Integer(lVal)
    if gameMinutes < 1 || gameMinutes > 180 || lobbySeconds < 0 || lobbySeconds > 600 {
        MsgBox "Enter valid values. Match: 1–180 minutes, lobby: 0–600 seconds.", "Invalid Settings", "Icon!"
        return
    }
    newHotkey := selectedHotkey
    if !(newHotkey = "L" || newHotkey = "9" || newHotkey = "F8") {
        MsgBox "Choose L, 9 or F8 for the Start / Stop hotkey.", "Invalid Hotkey", "Icon!"
        return
    }
    try {
        HotIf HotkeyContext
        Hotkey(newHotkey, ToggleRunning, "On")
        if startHotkey != newHotkey
            Hotkey(startHotkey, "Off")
        HotIf
    } catch as err {
        HotIf
        MsgBox "That key could not be assigned. Choose L, 9 or F8.`n`n" err.Message, "Invalid Hotkey", "Icon!"
        return
    }
    startHotkey := newHotkey

    ; Thank Bus Driver Key
    tKey := StrUpper(Trim(ThankKeyEdit.Value))
    tKey := StrReplace(StrReplace(tKey, "{", ""), "}", "")
    if (tKey = "")
        tKey := "B"
    ThankKeyEdit.Value := tKey
    thankKey := tKey

    InGameTime := gameMinutes * 60 * 1000
    LobbyTime := lobbySeconds * 1000
    PlayBtn := [Integer(pX), Integer(pY)]
    OptionsBtn := [Integer(optX), Integer(optY)]
    LeaveBtn := [Integer(lvX), Integer(lvY)]

    audioAlert := selectedAudioAlert

    ; Persist settings in Windows Registry (no external files needed, 100% portable single EXE)
    try {
        RegWrite(Integer(pX), "REG_DWORD", REG_SETTINGS, "PlayX")
        RegWrite(Integer(pY), "REG_DWORD", REG_SETTINGS, "PlayY")
        RegWrite(Integer(optX), "REG_DWORD", REG_SETTINGS, "OptionsX")
        RegWrite(Integer(optY), "REG_DWORD", REG_SETTINGS, "OptionsY")
        RegWrite(Integer(lvX), "REG_DWORD", REG_SETTINGS, "LeaveX")
        RegWrite(Integer(lvY), "REG_DWORD", REG_SETTINGS, "LeaveY")
        RegWrite(gameMinutes, "REG_DWORD", REG_SETTINGS, "GameMinutes")
        RegWrite(lobbySeconds, "REG_DWORD", REG_SETTINGS, "LobbySeconds")
        RegWrite(newHotkey, "REG_SZ", REG_SETTINGS, "Hotkey")
        RegWrite(audioAlert, "REG_DWORD", REG_SETTINGS, "AudioAlert")
        RegWrite(thankKey, "REG_SZ", REG_SETTINGS, "ThankKey")
    }

    ; Update Start button graphic with new hotkey
    hNewBmp := MakeStartBtnBmp(running, startHotkey)
    SetCtrlBitmap(StartBtn, hNewBmp, true)

    ToolTip "Settings saved successfully!"
    SetTimer () => ToolTip(), -1500
    UpdateUI()
}

ResetSettings() {
    global GameEdit, LobbyEdit, ThankKeyEdit, thankKey, REG_SETTINGS, totalRounds, initTotalRuntimeSec, sessionActiveSec, activeStartTick, running
    GameEdit.Value := "8"
    LobbyEdit.Value := "15"
    ThankKeyEdit.Value := "B"
    thankKey := "B"
    SelectKey("F8")
    SelectAudioAlert(1)
    ApplyAutoDetect()
    savedTotalR := totalRounds
    currentRunSec := (running && activeStartTick) ? Floor((A_TickCount - activeStartTick) / 1000) : 0
    savedTotalSec := initTotalRuntimeSec + sessionActiveSec + currentRunSec
    try RegDeleteKey(REG_SETTINGS)
    try {
        RegWrite(savedTotalR, "REG_DWORD", REG_SETTINGS, "TotalRounds")
        RegWrite(savedTotalSec, "REG_DWORD", REG_SETTINGS, "TotalRuntimeSec")
        RegWrite("B", "REG_SZ", REG_SETTINGS, "ThankKey")
    }
    SaveSettings()
}

ResetLifetimeStats() {
    result := MsgBox("Are you sure you want to reset all lifetime statistics?`n`nTotal Rounds and Total Runtime will be reset to 0.", "Reset Lifetime Stats", "YesNo Icon?")
    if (result = "Yes") {
        global totalRounds, initTotalRuntimeSec, sessionActiveSec, activeStartTick, running, REG_SETTINGS
        totalRounds := 0
        initTotalRuntimeSec := 0
        sessionActiveSec := 0
        if (running)
            activeStartTick := A_TickCount
        else
            activeStartTick := 0
        try {
            RegWrite(0, "REG_DWORD", REG_SETTINGS, "TotalRounds")
            RegWrite(0, "REG_DWORD", REG_SETTINGS, "TotalRuntimeSec")
        }
        UpdateUI()
        ToolTip "Lifetime stats reset to zero."
        SetTimer () => ToolTip(), -2000
    }
}

HotkeyContext(*) {
    global MainGui
    return !WinActive("ahk_id " MainGui.Hwnd)
}

ToggleRunning(*) {
    global running, phase, phaseTick, gameStartTick, activeStartTick, sessionActiveSec, initTotalRuntimeSec, REG_SETTINGS
    global matchInProgress, rounds, totalRounds, bypassMatch, matchEndTick, afkStatusText, startHotkey, isEmergencyLeave, patrolManualPause, isLocalKnocked, knockedTick
    bypassMatch := false
    isEmergencyLeave := false
    patrolManualPause := false
    isLocalKnocked := false
    knockedTick := 0
    running := !running
    if running {
        ClearMatchLogs()
        AddLog("Auto Queue started (Key: " StrUpper(startHotkey) ")")
        phase := "Starting queue..."
        phaseTick := A_TickCount
        gameStartTick := 0
        matchEndTick := 0
        afkStatusText := ""
        activeStartTick := A_TickCount
        SetTimer MainLoop, -10
    } else {
        AddLog("Auto Queue stopped")
        phase := "Stopped"
        phaseTick := A_TickCount
        matchEndTick := 0
        afkStatusText := ""
        if (activeStartTick) {
            sessionActiveSec += Floor((A_TickCount - activeStartTick) / 1000)
            activeStartTick := 0
            try RegWrite(initTotalRuntimeSec + sessionActiveSec, "REG_DWORD", REG_SETTINGS, "TotalRuntimeSec")
        }
        if (matchInProgress) {
            matchInProgress := false
            rounds += 1
            totalRounds += 1
            try RegWrite(totalRounds, "REG_DWORD", REG_SETTINGS, "TotalRounds")
        }
        gameStartTick := 0
        ToolTip ; Clear any active countdown tooltip
    }
    UpdateUI()
}

; ----------------------------------------------------------
; Multi-Monitor Dynamic Origin Resolver
; Accurately resolves the virtual screen top-left coordinates of Fortnite
; ----------------------------------------------------------
GetFortniteOrigin(&origX, &origY, &winW, &winH) {
    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    origX := 0
    origY := 0
    winW := A_ScreenWidth
    winH := A_ScreenHeight

    if WinExist(fnExe) {
        try {
            WinGetClientPos &cx, &cy, &cw, &ch, fnExe
            if (cw > 100 && ch > 100) {
                origX := cx
                origY := cy
                winW := cw
                winH := ch
                return true
            }
        }
        try {
            WinGetPos &wx, &wy, &ww, &wh, fnExe
            if (ww > 100 && wh > 100) {
                origX := wx
                origY := wy
                winW := ww
                winH := wh
                return true
            }
        }
    }
    return false
}

; ----------------------------------------------------------
; Reliable Foreground Window Activator
; Bypasses Windows Foreground Lock restrictions across multiple monitors
; ----------------------------------------------------------
ForceWinActivate(hwnd) {
    if !WinExist("ahk_id " hwnd)
        return false

    curHwnd := WinActive("A")
    if (curHwnd == hwnd)
        return true

    ; Attach this script thread to current foreground window thread so we have full foreground rights
    foreHwnd := DllCall("user32\GetForegroundWindow", "Ptr")
    foreTid := (foreHwnd ? DllCall("user32\GetWindowThreadProcessId", "Ptr", foreHwnd, "Ptr", 0, "UInt") : 0)
    appTid  := DllCall("kernel32\GetCurrentThreadId", "UInt")

    if (foreTid && appTid && foreTid != appTid)
        DllCall("user32\AttachThreadInput", "UInt", appTid, "UInt", foreTid, "Int", 1)

    ; SwitchToThisWindow bypasses foreground restrictions
    DllCall("user32\SwitchToThisWindow", "Ptr", hwnd, "Int", 1)
    DllCall("user32\BringWindowToTop", "Ptr", hwnd)
    DllCall("user32\SetForegroundWindow", "Ptr", hwnd)
    WinActivate "ahk_id " hwnd

    if (foreTid && appTid && foreTid != appTid)
        DllCall("user32\AttachThreadInput", "UInt", appTid, "UInt", foreTid, "Int", 0)

    try WinWaitActive("ahk_id " hwnd,, 1.5)
    Sleep 150
    return WinActive("ahk_id " hwnd)
}

MainLoop() {
    global running, PlayBtn, OptionsBtn, LeaveBtn, InGameTime, LoadTime, LobbyTime, rounds, totalRounds, REG_SETTINGS
    global phase, phaseTick, gameStartTick, matchInProgress, bypassMatch, matchEndTick, isEmergencyLeave
    while running {
        ClearMatchLogs()
        ; Check and claim any pending reward modal before queueing for a new match
        CheckAndClaimReward()
        if !running
            return

        AddLog("Searching for a match...")
        phase := "Searching for a match..."
        phaseTick := A_TickCount
        UpdateUI()
        DoPlayAction()
        if !running
            return
        matchInProgress := true
        AddLog("Match loading screen entered")
        if !WaitPhase(LoadTime, "Match loading...")
            return
        gameStartTick := A_TickCount
        matchEndTick := gameStartTick + InGameTime
        bypassMatch := false
        patrolManualPause := false
        isLocalKnocked := false
        knockedTick := 0
        AddLog("In match — cycle countdown started (" FormatTimeLeft(InGameTime) ")")
        if !WaitPhase(InGameTime, "In match", true, true, true) {
            matchEndTick := 0
            patrolManualPause := false
            isLocalKnocked := false
            knockedTick := 0
            return
        }
        matchEndTick := 0
        patrolManualPause := false
        isLocalKnocked := false
        knockedTick := 0
        if (isEmergencyLeave) {
            isEmergencyLeave := false
            AddLog("Emergency exit (spectator escape)")
            phase := "Leaving match (emergency)..."
            phaseTick := A_TickCount
            UpdateUI()
            DoEmergencyLeaveAction()
        } else {
            AddLog("Leaving match (ESC -> Options -> Return to Lobby)")
            phase := "Leaving match..."
            phaseTick := A_TickCount
            UpdateUI()
            DoLeaveAction()
        }
        if (matchInProgress) {
            matchInProgress := false
            rounds += 1
            totalRounds += 1
            try RegWrite(totalRounds, "REG_DWORD", REG_SETTINGS, "TotalRounds")
        }
        gameStartTick := 0
        AddLog("Returned to lobby — cooldown active (" FormatTimeLeft(LobbyTime) ")")
        phase := "Lobby cooldown"
        phaseTick := A_TickCount
        UpdateUI()
        if !WaitPhase(LobbyTime, "Lobby cooldown", true)
            return

        ; Verify that we have successfully returned to the lobby (with up to 3 retries)
        if !VerifyLobbyArrival()
            return

        ; Safety verification: check for any reward modal after returning to lobby
        CheckAndClaimReward()
    }
}

DoPlayAction() {
    global PlayBtn, smartRestore, running
    if !running
        return

    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    fnHwnd := WinExist(fnExe)
    userHwnd := 0
    savedX := 0, savedY := 0

    if (smartRestore && fnHwnd) {
        userHwnd := WinActive("A")
        CoordMode "Mouse", "Screen"
        MouseGetPos &savedX, &savedY
    }

    if fnHwnd {
        ; Pre-move cursor into Fortnite window on its monitor before activating
        GetFortniteOrigin &ox, &oy, &gw, &gh
        CoordMode "Mouse", "Screen"
        MouseMove ox + PlayBtn[1], oy + PlayBtn[2], 0
        Sleep 100
        ForceWinActivate(fnHwnd)
    }

    ClickAt(PlayBtn)

    if (smartRestore && fnHwnd && userHwnd && userHwnd != fnHwnd) {
        Sleep 250
        if WinExist("ahk_id " userHwnd)
            ForceWinActivate(userHwnd)
        CoordMode "Mouse", "Screen"
        MouseMove savedX, savedY, 0
    }
}


; ----------------------------------------------------------
; Emergency Fast-Leave Sequence (Spectator Escape)
; Ultra-rapid exit sequence specifically tuned for when a dead teammate starts spectating
; Sends ESC FIRST to release 3D raw input camera lock into 2D UI mode (zero camera flick)
; Compresses menu animations down to balanced safety minimums (~1.1s - 1.2s total)
; ----------------------------------------------------------
DoEmergencyLeaveAction() {
    global OptionsBtn, LeaveBtn, smartRestore, running
    if !running
        return

    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    fnHwnd := WinExist(fnExe)
    userHwnd := 0
    savedX := 0, savedY := 0

    if (smartRestore && fnHwnd) {
        userHwnd := WinActive("A")
        CoordMode "Mouse", "Screen"
        MouseGetPos &savedX, &savedY
    }

    ox := 0, oy := 0, gw := 0, gh := 0
    GetFortniteOrigin &ox, &oy, &gw, &gh
    optX := ox + OptionsBtn[1]
    optY := oy + OptionsBtn[2]
    leaveX := ox + LeaveBtn[1]
    leaveY := oy + LeaveBtn[2]

    CoordMode "Mouse", "Screen"

    if (fnHwnd && !WinActive("ahk_id " fnHwnd)) {
        ForceWinActivate(fnHwnd)
        Sleep 100
    }

    ; 1. Instant ESC keystroke with hold duration for Unreal Engine
    ; Sent FIRST before any mouse movement so Fortnite unlocks 3D raw input into 2D GUI cursor (zero camera flick)
    Send "{Esc down}"
    Sleep 60
    Send "{Esc up}"

    ; 2. Balanced 400ms safety buffer for Fortnite pause overlay animation
    Sleep 400

    ; 3. Instant snap and click on Options button (cursor is now in 2D UI mode)
    MouseMove optX, optY, 0
    Sleep 40
    Click
    Sleep 60

    ; 4. Balanced 400ms safety buffer for sidebar options panel
    Sleep 400

    ; 5. Instant snap and click on Leave Match button
    MouseMove leaveX, leaveY, 0
    Sleep 40
    Click
    Sleep 300

    ; 6. Restore previous active window and cursor position if Smart Multitasking is enabled
    if (smartRestore && fnHwnd && userHwnd && userHwnd != fnHwnd) {
        Sleep 150
        if WinExist("ahk_id " userHwnd)
            ForceWinActivate(userHwnd)
        CoordMode "Mouse", "Screen"
        MouseMove savedX, savedY, 0
    }
}
DoLeaveAction() {
    global OptionsBtn, LeaveBtn, smartRestore, running
    if !running
        return

    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    fnHwnd := WinExist(fnExe)
    userHwnd := 0
    savedX := 0, savedY := 0

    if (smartRestore && fnHwnd) {
        userHwnd := WinActive("A")
        CoordMode "Mouse", "Screen"
        MouseGetPos &savedX, &savedY
    }

    if fnHwnd {
        ; Pre-position mouse cursor inside Fortnite on its monitor before activating to ensure Unreal Engine captures input
        GetFortniteOrigin &ox, &oy, &gw, &gh
        optX := ox + OptionsBtn[1]
        optY := oy + OptionsBtn[2]
        CoordMode "Mouse", "Screen"
        MouseMove optX, optY, 0
        Sleep 50
        ForceWinActivate(fnHwnd)
        Sleep 200
    }

    ; Send ESC first to unlock 3D mouse look into 2D GUI cursor before moving the mouse
    Send "{Esc down}"
    Sleep 100
    Send "{Esc up}"
    Sleep 1500

    ; Click Options menu and Leave button
    ClickAt(OptionsBtn)
    Sleep 1500
    ClickAt(LeaveBtn)
    Sleep 1200

    ; Restore previous active window and cursor position if Smart Multitasking is enabled
    if (smartRestore && fnHwnd && userHwnd && userHwnd != fnHwnd) {
        Sleep 250
        if WinExist("ahk_id " userHwnd)
            ForceWinActivate(userHwnd)
        CoordMode "Mouse", "Screen"
        MouseMove savedX, savedY, 0
    }
}

ThankBusDriver() {
    global thankKey, smartRestore, running
    if !running
        return

    key := Trim(thankKey)
    if (key = "" || StrUpper(key) = "NONE" || StrUpper(key) = "OFF")
        return

    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    fnHwnd := WinExist(fnExe)
    if !fnHwnd
        return

    userHwnd := 0
    savedX := 0, savedY := 0

    if (smartRestore && fnHwnd) {
        userHwnd := WinActive("A")
        CoordMode "Mouse", "Screen"
        MouseGetPos &savedX, &savedY
    }

    if fnHwnd {
        ForceWinActivate(fnHwnd)
        Sleep 150
    }

    if WinActive("ahk_id " fnHwnd) {
        sendKey := (StrLen(key) == 1) ? StrLower(key) : key
        SendEvent "{" sendKey " down}"
        Sleep 100
        SendEvent "{" sendKey " up}"
        AddLog("Thanked the Battle Bus driver (Key: " StrUpper(key) ")")
        ToolTip "Thanked bus driver! (" StrUpper(key) ")"
        SetTimer () => ToolTip(), -2500
    }

    if (smartRestore && fnHwnd && userHwnd && userHwnd != fnHwnd) {
        Sleep 250
        if WinExist("ahk_id " userHwnd)
            ForceWinActivate(userHwnd)
        CoordMode "Mouse", "Screen"
        MouseMove savedX, savedY, 0
    }
}

WaitPhase(ms, label, enablePreAlert := false, enableSquadCheck := false, enableAntiAfk := false) {
    global running, phase, phaseTick, smartRestore, audioAlert, bypassMatch, squadAutoLeave, gameStartTick, antiAfk, busJumpTick, matchEndTick, afkStatusText, isEmergencyLeave, patrolManualPause, isLocalKnocked, knockedTick
    phase := label
    phaseTick := A_TickCount
    UpdateUI()
    end := A_TickCount + ms
    if (phase = "In match")
        matchEndTick := end
    else
        matchEndTick := 0
    alertDone := false
    lastSquadCheckTick := 0
    isEmergencyLeave := false

    ; Anti-AFK state tracking (only active during "In match" and when antiAfk == 1)
    isAfkActive := (enableAntiAfk && antiAfk && phase = "In match")
    afkSubPhase := "bus_waiting" ; "bus_waiting", "gliding", "ground_patrol"
    if (phase != "In match") {
        patrolManualPause := false
        isLocalKnocked := false
        knockedTick := 0
    }
    busFoundTick := 0
    busWaitStartTick := A_TickCount
    jumpScheduledTick := 0
    if (busJumpTick > 0) {
        if (isAfkActive) {
            jumpScheduledTick := busJumpTick
            busFoundTick := busJumpTick - 13000
        }
        busJumpTick := 0
    }
    gliderEndTick := 0
    nextGlideTurnTick := 0
    nextPatrolActionTick := 0
    isGliderKeyDown := false

    ; Spectator eye tracking
    lastEyeCheckTick := 0
    spectatorEyeStreak := 0
    lastSpectatorHudCheckTick := 0
    spectatorHudStreak := 0
    spectatorLostStreak := 0
    isLocalSpectating := false
    hasDiedInMatch := false
    spectatorCappedCountdown := false
    isLocalKnocked := false
    knockedStreak := 0
    knockedTick := 0
    reviveStreak := 0
    lastKnockedCheckTick := 0
    lastLoggedFnFocus := -1
    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"

    while A_TickCount < end {
        if !running {
            if isAfkActive && WinExist(fnExe)
                SendEvent "{w up}{a up}{s up}{d up}{Space up}"
            ToolTip
            matchEndTick := 0
            afkStatusText := ""
            patrolManualPause := false
            isLocalKnocked := false
            knockedTick := 0
            return false
        }

        ; Early loading exit: if Battle Bus is detected early during match loading screen
        if (phase = "Match loading..." && DetectBusActive()) {
            AddLog("Battle Bus detected early during loading screen")
            ThankBusDriver()
            busJumpTick := A_TickCount + 13000
            matchEndTick := 0
            afkStatusText := ""
            return true
        }

        ; Bypass match countdown early when F7 is pressed
        if (bypassMatch && phase = "In match") {
            bypassMatch := false
            patrolManualPause := false
            isLocalKnocked := false
            knockedTick := 0
            if isAfkActive && WinExist(fnExe)
                SendEvent "{w up}{a up}{s up}{d up}{Space up}"
            matchEndTick := 0
            afkStatusText := ""
            return true
        }

        ; Automatic Squad Abandon Check: starts after 30s in match, checks every 5000ms
        if (enableSquadCheck && squadAutoLeave && gameStartTick && (A_TickCount - gameStartTick >= 30000)) {
            if (A_TickCount - lastSquadCheckTick >= 5000) {
                lastSquadCheckTick := A_TickCount
                if !CheckTeammatesPresent() {
                    AddLog("Squad abandoned! Leaving match early...")
                    phase := "Squad abandoned! Leaving match early..."
                    phaseTick := A_TickCount
                    UpdateUI()
                    if audioAlert
                        SoundBeep 750, 200
                    ToolTip "Squad abandoned! Leaving match early..."
                    SetTimer () => ToolTip(), -3000
                    if isAfkActive && WinExist(fnExe)
                        SendEvent "{w up}{a up}{s up}{d up}{Space up}"
                    matchEndTick := 0
                    afkStatusText := ""
                    return true ; Exit wait loop immediately to trigger DoLeaveAction()
                }
            }
        }

        ; ======================================================
        ; Local Knocked Down (DBNO) & Revive Monitoring
        ; Detects when the local player's health bar turns red (knocked down / DBNO)
        ; Also tracks genuine teammate revives (health returns to green while not spectating)
        ; ======================================================
        isSafeForKnockCheck := (isAfkActive ? (afkSubPhase = "ground_patrol") : (gameStartTick && (A_TickCount - gameStartTick >= 45000)))
        if (phase = "In match" && isSafeForKnockCheck && (A_TickCount - lastKnockedCheckTick >= 100)) {
            lastKnockedCheckTick := A_TickCount
            if (!isLocalSpectating) {
                if DetectLocalPlayerKnocked() {
                    reviveStreak := 0
                    knockedStreak++
                    if (knockedStreak >= 2 && !isLocalKnocked) {
                        isLocalKnocked := true
                        hasDiedInMatch := true
                        knockedTick := A_TickCount
                        spectatorEyeStreak := 0
                        nextPatrolActionTick := A_TickCount + 999999
                        if isAfkActive && WinExist(fnExe)
                            SendEvent "{w up}{a up}{s up}{d up}{Space up}"
                        isGliderKeyDown := false
                        AddLog("Player knocked down (DBNO) detected! Anti-AFK paused")
                        ToolTip "Knocked down (DBNO)! Protecting AFK status..."
                        SetTimer () => ToolTip(), -3000
                    }
                } else {
                    knockedStreak := 0
                    if (isLocalKnocked) {
                        ; Revive detection: requires at least 3.5s elapsed, green health bar restored,
                        ; no red DBNO bar, and no spectator HUD for 3 consecutive checks (~1s)
                        if ((!knockedTick || A_TickCount - knockedTick >= 3500) && DetectLocalPlayerAlive() && !DetectSpectatorHUD()) {
                            reviveStreak++
                            if (reviveStreak >= 3) {
                                isLocalKnocked := false
                                hasDiedInMatch := false
                                reviveStreak := 0
                                knockedTick := 0
                                if (isAfkActive) {
                                    afkSubPhase := "ground_patrol"
                                    nextPatrolActionTick := A_TickCount + 1000
                                }
                                AddLog("Player revived by teammate! Resuming Anti-AFK patrol")
                                ToolTip "Revived by teammate! Resuming Anti-AFK simulation..."
                                SetTimer () => ToolTip(), -3000
                            }
                        } else {
                            reviveStreak := 0
                        }
                    }
                }
            }
        }

        ; ======================================================
        ; Local Spectator Mode Monitoring (Eliminated & Spectating a Teammate)
        ; Active ONLY once on the ground (cannot die or spectate while in the Battle Bus or diving)
        ; Validated strictly by DetectSpectatorHUD() (dual-banner: "SPECTATING" + lime-yellow teammate name)
        ; ======================================================
        isSafeForSpectatorCheck := (isAfkActive ? (afkSubPhase = "ground_patrol") : (gameStartTick && (A_TickCount - gameStartTick >= 45000)))
        if (phase = "In match" && isSafeForSpectatorCheck && (A_TickCount - lastSpectatorHudCheckTick >= 300)) {
            lastSpectatorHudCheckTick := A_TickCount
            wasSpectating := isLocalSpectating

            if DetectSpectatorHUD() {
                spectatorHudStreak++
                spectatorLostStreak := 0
                if (spectatorHudStreak >= 2) {
                    isLocalSpectating := true
                    isLocalKnocked := false
                    knockedTick := 0
                    hasDiedInMatch := true
                    spectatorEyeStreak := 0

                    if (!wasSpectating) {
                        ; Just died and became spectator: immediately release held movement keys
                        if isAfkActive && WinExist(fnExe)
                            SendEvent "{w up}{a up}{s up}{d up}{Space up}"
                        isGliderKeyDown := false

                        ; Cap remaining match countdown to 2 minutes if greater than 2m
                        remMs := end - A_TickCount
                        if (remMs > 120000) {
                            end := A_TickCount + 120000
                            matchEndTick := end
                            spectatorCappedCountdown := true
                            AddLog("Player eliminated — Spectator mode active (countdown reduced to 2m)")
                            ToolTip "Spectator mode detected! Inputs paused, countdown reduced to 2m"
                        } else {
                            AddLog("Player eliminated — Spectator mode active (" Max(0, Ceil(remMs / 1000)) "s remaining)")
                            ToolTip "Spectator mode detected! Inputs paused (" Max(0, Ceil(remMs / 1000)) "s remaining)"
                        }
                        SetTimer () => ToolTip(), -3500
                    }
                }
            } else {
                spectatorHudStreak := 0
                if (wasSpectating) {
                    ; High hysteresis: require at least 15 consecutive checks (~4.5s) with NO spectator HUD
                    ; to confirm a genuine reboot
                    spectatorLostStreak++
                    if (spectatorLostStreak >= 15 && !DetectSpectatorHUD()) {
                        isLocalSpectating := false
                        hasDiedInMatch := false
                        spectatorLostStreak := 0
                        if (isAfkActive) {
                            afkSubPhase := "ground_patrol"
                            nextPatrolActionTick := A_TickCount + 500
                        }
                        AddLog("Player rebooted! Resuming Anti-AFK patrol")
                        ToolTip "Rebooted! Resuming Anti-AFK simulation..."
                        SetTimer () => ToolTip(), -3000
                    }
                }
            }
        } else if (!isSafeForSpectatorCheck) {
            ; Enforce that local spectating is strictly impossible before touching down on the island
            isLocalSpectating := false
            isLocalKnocked := false
            knockedTick := 0
            hasDiedInMatch := false
            spectatorHudStreak := 0
            spectatorLostStreak := 0
        }

        ; ======================================================
        ; Anti-AFK Engine: Spectator Detection & Motion Simulator
        ; ======================================================
        if (isAfkActive) {
            ; Window focus tracking for Anti-AFK logging
            curFnFocus := WinActive(fnExe) ? 1 : 0
            if (lastLoggedFnFocus != -1 && curFnFocus != lastLoggedFnFocus) {
                if (curFnFocus == 0)
                    AddLog("Anti-AFK paused (Fortnite window not focused)")
                else
                    AddLog("Anti-AFK resumed (Fortnite window focused)")
            }
            lastLoggedFnFocus := curFnFocus

            ; Spectator Eye Detection (continuous check spaced by 100ms)
            ; STRICTLY INHIBITED if WE are in local spectator mode or have died in this match (watching a teammate from the grave)
            ; or if manual control is active (patrol paused via F10)
            if (isLocalSpectating || hasDiedInMatch || patrolManualPause) {
                spectatorEyeStreak := 0
            } else if (isSafeForSpectatorCheck && (A_TickCount - lastEyeCheckTick >= 100)) {
                lastEyeCheckTick := A_TickCount
                if DetectSpectatorEye() {
                    spectatorEyeStreak++
                    if (spectatorEyeStreak >= 2) {
                        AddLog("Teammate spectating detected! Emergency leave initiated")
                        phase := "Spectator detected! Leaving match..."
                        phaseTick := A_TickCount
                        UpdateUI()
                        if audioAlert
                            SoundBeep 1200, 250
                        ToolTip "Teammate spectating! Leaving match to protect AFK..."
                        SetTimer () => ToolTip(), -3000
                        if WinExist(fnExe)
                            SendEvent "{w up}{a up}{s up}{d up}{Space up}"
                        matchEndTick := 0
                        afkStatusText := ""
                        isEmergencyLeave := true
                        return true ; Breaks out of WaitPhase and triggers DoEmergencyLeaveAction()!
                    }
                } else {
                    spectatorEyeStreak := 0
                }
            }

            ; Safety time-based landing transition: after 30s of diving, the player has 100% landed on the island
            if (afkSubPhase = "descending" && gliderEndTick && A_TickCount >= gliderEndTick) {
                if (isGliderKeyDown) {
                    SendEvent "{w up}"
                    isGliderKeyDown := false
                }
                if (WinActive(fnExe) && !patrolManualPause) {
                    Sleep 150
                    SmoothMouseMoveRel(0, -2400, 500)
                }
                afkSubPhase := "ground_patrol"
                nextPatrolActionTick := A_TickCount + 1000
                AddLog("Touchdown confirmed — Anti-AFK ground patrol active")
                ToolTip "Landed! Anti-AFK ground patrol active."
                SetTimer () => ToolTip(), -3000
            }

            ; Update real-time Anti-AFK dashboard status (displayed live under SYSTEM STATUS)
            if (patrolManualPause) {
                afkStatusText := "Paused (Manual control - Press F10 to resume)"
            } else if (!WinActive(fnExe)) {
                afkStatusText := "Paused (Fortnite window not focused)"
            } else if (isLocalSpectating) {
                afkStatusText := "Paused (Spectator mode detected)"
            } else if (isLocalKnocked) {
                afkStatusText := "Paused (Knocked down / DBNO detected)"
            } else if (afkSubPhase = "bus_waiting") {
                if (busFoundTick && jumpScheduledTick && A_TickCount < jumpScheduledTick) {
                    remSec := Max(0, Ceil((jumpScheduledTick - A_TickCount) / 1000))
                    afkStatusText := "Bus doors open: jumping in " remSec "s"
                } else {
                    afkStatusText := "Waiting for Battle Bus..."
                }
            } else if (afkSubPhase = "descending") {
                remDesc := Max(0, Ceil((gliderEndTick - A_TickCount) / 1000))
                afkStatusText := "Diving: landing in " remDesc "s"
            } else if (afkSubPhase = "ground_patrol") {
                afkStatusText := "Ground patrol active (WASD + Camera)"
            }


            ; 3. In-Game Movement Simulation (executed ONLY when Fortnite window is active, NOT spectating, NOT knocked, and NOT paused manually)
            if (!patrolManualPause && !isLocalSpectating && !isLocalKnocked && WinActive(fnExe)) {
                if (afkSubPhase = "bus_waiting") {
                    ; Scan for green bus icon
                    if (!busFoundTick && DetectBusActive()) {
                        busFoundTick := A_TickCount
                        jumpScheduledTick := busFoundTick + 13000
                        AddLog("Battle Bus doors open — jump scheduled in 13s")
                        ThankBusDriver()
                    } else if (!busFoundTick && (A_TickCount - busWaitStartTick >= 13000)) {
                        ; Safety fallback: triggers after 15s in-match if icon was completely missed after the 2.5-minute loading phase
                        busFoundTick := A_TickCount
                        jumpScheduledTick := A_TickCount + 100
                        AddLog("Battle Bus timer fallback — executing jump")
                    }

                    ; Live countdown tooltip so the user can see exact seconds remaining
                    if (busFoundTick && jumpScheduledTick && A_TickCount < jumpScheduledTick) {
                        remSec := Max(0, Ceil((jumpScheduledTick - A_TickCount) / 1000))
                        ToolTip "Bus doors open (Driver thanked)! Jumping in " remSec "s..."
                    } else if (!busFoundTick) {
                        ToolTip "Anti-AFK: Waiting for Battle Bus green doors icon..."
                    }

                    ; Execute bus jump and dive toward landing zone
                    if (jumpScheduledTick && A_TickCount >= jumpScheduledTick) {
                        AddLog("Jumping from Battle Bus — diving toward landing zone")
                        ToolTip "Jumping from bus! Diving toward landing zone..."
                        SendEvent "{Space down}"
                        Sleep 150
                        SendEvent "{Space up}"
                        Sleep 250

                        ; Pitch camera downward toward the ground for steep dive descent
                        SmoothMouseMoveRel(0, 1600, 500)

                        ; Hold W down for fast forward diving descent
                        SendEvent "{w down}"
                        isGliderKeyDown := true

                        afkSubPhase := "descending"
                        gliderEndTick := A_TickCount + 22000 ; dive & landing phase
                    }
                } else if (afkSubPhase = "descending") {
                    ; Check if 30s elapsed -> level camera and transition to ground patrol
                    if (A_TickCount >= gliderEndTick) {
                        SendEvent "{w up}"
                        isGliderKeyDown := false
                        Sleep 150

                        ; Pitch camera back upward to level horizon (counteract the initial dive tilt)
                        SmoothMouseMoveRel(0, -2400, 500)

                        afkSubPhase := "ground_patrol"
                        nextPatrolActionTick := A_TickCount + 1000
                        AddLog("Touchdown confirmed — Anti-AFK ground patrol active")
                        ToolTip "Landed! Anti-AFK ground patrol active."
                        SetTimer () => ToolTip(), -3000
                    } else {
                        ; Maintain continuous forward dive toward ground
                        if (!isGliderKeyDown) {
                            SendEvent "{w down}"
                            isGliderKeyDown := true
                        }

                        ; Live landing countdown tooltip
                        remDesc := Max(0, Ceil((gliderEndTick - A_TickCount) / 1000))
                        ToolTip "Diving toward island: landing in " remDesc "s..."
                    }
                } else if (afkSubPhase = "ground_patrol") {
                    ; High-Activity Fluid Ground Patrol: continuous active WASD exploration & dynamic camera steering
                    ; Extended organic stride lengths (~1.8s - 3.0s) while impactful turns (60°-135°) rotate the minimap arrow
                    if (A_TickCount >= nextPatrolActionTick) {
                        actionRoll := Random(1, 100)

                        if (actionRoll <= 45) {
                            ; 1. Active Forward Stride & Fluid Steering (45% chance):
                            ; Walks forward for 1.8s - 3.0s with dynamic steering (60°-105°) and continuous active scanning
                            SendEvent "{w down}"

                            ; Optional diagonal strafe key for organic traversal (35% chance)
                            strafeKey := (Random(1, 100) <= 35) ? (Random(0, 1) ? "d" : "a") : ""
                            if (strafeKey != "")
                                SendEvent "{" strafeKey " down}"

                            ; Primary smooth camera heading turn while in forward motion (60° to 105°)
                            steerDx := Random(2200, 3600) * (Random(0, 1) ? 1 : -1)
                            steerDy := Random(-50, 50)
                            SmoothMouseMoveRel(steerDx, steerDy, Random(800, 1150))

                            ; 40% chance of a hop mid-stride without stopping
                            if (!isLocalKnocked && Random(1, 100) <= 40)
                                SendEvent "{Space}"

                            ; Secondary horizon micro-adjustment to keep camera active throughout stride
                            steerDx2 := Random(800, 1600) * (Random(0, 1) ? 1 : -1)
                            SmoothMouseMoveRel(steerDx2, Random(-30, 30), Random(600, 950))

                            if (!isLocalKnocked)
                                InterruptiblePatrolSleep(Random(550, 1250))

                            SendEvent "{w up}"
                            if (strafeKey != "")
                                SendEvent "{" strafeKey " up}"

                            ; Snappy natural cadence hesitation (60-140ms)
                            nextPatrolActionTick := A_TickCount + Random(60, 140)

                        } else if (actionRoll <= 75) {
                            ; 2. Pronounced Directional Reorientation & Pivot (30% chance):
                            ; Powerful 85°-135° turn with active 1.8s - 3.0s stride, visibly pivoting the minimap arrow
                            dirKey := (Random(1, 100) <= 70) ? "w" : (Random(0, 1) ? "d" : "a")
                            SendEvent "{" dirKey " down}"

                            ; Impactful reorientation turn (clearly rotates the minimap arrow)
                            turnDx := Random(3400, 5200) * (Random(0, 1) ? 1 : -1)
                            turnDy := Random(-60, 60)
                            SmoothMouseMoveRel(turnDx, turnDy, Random(850, 1200))

                            ; Continuous forward scanning glide so the camera never freezes while moving
                            scanDx := Random(1000, 1800) * (Random(0, 1) ? 1 : -1)
                            SmoothMouseMoveRel(scanDx, Random(-30, 30), Random(550, 900))

                            if (!isLocalKnocked)
                                InterruptiblePatrolSleep(Random(550, 1250))

                            SendEvent "{" dirKey " up}"

                            ; Snappy natural cadence hesitation (60-140ms)
                            nextPatrolActionTick := A_TickCount + Random(60, 140)

                        } else if (actionRoll <= 90) {
                            ; 3. Tactical Lateral Strafe & Horizon Sweep (15% chance):
                            ; Strafes sideways for 1.8s - 2.9s while sweeping camera across opposite sector
                            strafeDir := Random(0, 1) ? "d" : "a"
                            oppDir := (strafeDir = "d") ? -1 : 1
                            SendEvent "{" strafeDir " down}"

                            ; Opposing camera sweep for authentic tactical strafing (75° to 115°)
                            SmoothMouseMoveRel(Random(2400, 3800) * oppDir, Random(-40, 40), Random(800, 1150))

                            ; Secondary micro-scan while completing the strafe
                            SmoothMouseMoveRel(Random(900, 1600) * oppDir, Random(-20, 20), Random(600, 950))

                            if (!isLocalKnocked)
                                InterruptiblePatrolSleep(Random(550, 1100))

                            SendEvent "{" strafeDir " up}"

                            ; Snappy natural cadence hesitation (60-140ms)
                            nextPatrolActionTick := A_TickCount + Random(60, 140)

                        } else {
                            ; 4. Dynamic Momentum Hop & Evasive Pivot (10% chance):
                            ; Directional jump-stride for 1.8s - 2.8s with dynamic 85°-125° camera pivot
                            hopKey := (Random(1, 100) <= 70) ? "w" : (Random(0, 1) ? "d" : "a")
                            SendEvent "{" hopKey " down}"

                            if (!isLocalKnocked) {
                                SendEvent "{Space}"
                                ; Smooth evasive camera pivot during momentum jump
                                panDx := Random(2800, 4400) * (Random(0, 1) ? 1 : -1)
                                panDy := Random(-40, 40)
                                SmoothMouseMoveRel(panDx, panDy, Random(750, 1100))

                                ; Smooth settling glide
                                SmoothMouseMoveRel(Random(900, 1600) * (Random(0, 1) ? 1 : -1), Random(-20, 20), Random(550, 850))

                                if (!isLocalKnocked)
                                    InterruptiblePatrolSleep(Random(700, 1150))
                            }
                            SendEvent "{" hopKey " up}"

                            ; Snappy natural cadence hesitation (60-140ms)
                            nextPatrolActionTick := A_TickCount + Random(60, 140)
                        }
                    }
                }
            } else {
                ; If user switched away from Fortnite or spectator mode is active, release any held dive keys
                if (isGliderKeyDown) {
                    SendEvent "{w up}{a up}{s up}{d up}{Space up}"
                    isGliderKeyDown := false
                }
            }
        }

        ; Pre-alert 3 seconds before action when Smart Multitasking is active
        if (enablePreAlert && smartRestore && !alertDone && (end - A_TickCount <= 3200)) {
            alertDone := true
            if audioAlert
                SoundBeep 880, 180
            ToolTip "Fortnite Queue Bot acting in 3s... (cursor will be restored)"
        }

        Sleep 25
    }

    if isAfkActive && WinExist(fnExe)
        SendEvent "{w up}{a up}{s up}{d up}{Space up}"
    ToolTip
    matchEndTick := 0
    afkStatusText := ""
    return true
}

; ----------------------------------------------------------
; Teammate Presence Visual Detector (Squad Auto-Leave)
; Scans the 3 teammate HUD slots in bottom-left for player name white text pixels or health bar
; Returns true if ANY teammate is detected; returns false if ALL have abandoned
; ----------------------------------------------------------
CheckTeammatesPresent() {
    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    fnHwnd := WinExist(fnExe)
    if !fnHwnd
        return true ; If game window is not found, do not falsely abort

    ; If Fortnite window is minimized to the taskbar, temporarily pause check to avoid false alarms
    try {
        minMax := WinGetMinMax("ahk_id " fnHwnd)
        if (minMax == -1)
            return true
    }

    ox := 0, oy := 0, fw := 0, fh := 0
    if !GetFortniteOrigin(&ox, &oy, &fw, &fh)
        return true

    scaleX := fw / 1920.0
    scaleY := fh / 1080.0

    ; Teammate 1, 2, 3 name baseline Y-coordinates in 1080p HUD
    slotNamesY := [748, 804, 860]
    slotHealthY := [776, 832, 888]

    baseX := 75
    nameBoxW := 160
    nameBoxH := 24
    healthBoxW := 160
    healthBoxH := 18

    CoordMode "Pixel", "Screen"

    for i in [1, 2, 3] {
        ny := slotNamesY[i]
        hy := slotHealthY[i]

        nx1 := ox + Round(baseX * scaleX)
        ny1 := oy + Round(ny * scaleY)
        nx2 := ox + Round((baseX + nameBoxW) * scaleX)
        ny2 := oy + Round((ny + nameBoxH) * scaleY)

        hx1 := ox + Round(baseX * scaleX)
        hy1 := oy + Round(hy * scaleY)
        hx2 := ox + Round((baseX + healthBoxW) * scaleX)
        hy2 := oy + Round((hy + healthBoxH) * scaleY)

        ; 1. Search for bright white text pixels of teammate's name (#FFFFFF with 45 variation)
        if PixelSearch(&fx, &fy, nx1, ny1, nx2, ny2, 0xFFFFFF, 45)
            return true

        ; 2. Search for green health bar pixels (#74D64D with 35 variation)
        if PixelSearch(&fx, &fy, hx1, hy1, hx2, hy2, 0x74D64D, 35)
            return true

        ; 3. Cyan Reboot Card or DBNO/strikethrough (player is eliminated or knocked, but STILL in match)
        if PixelSearch(&fx, &fy, hx1, hy1, hx2, hy2, 0x4F95C9, 35) || PixelSearch(&fx, &fy, nx1, ny1, nx2, ny2, 0xD94C3A, 35) || PixelSearch(&fx, &fy, hx1, hy1, hx2, hy2, 0xDC2626, 35)
            return true
    }

    return false
}

; ----------------------------------------------------------
; Battle Bus Presence Visual Detector
; Scans the dedicated box to the left of minimap for the distinct mint green skydiver icon (#65F6A0)
; Validates a 9x9 cluster of matching mint pixels to completely prevent false positives from grass/sky
; ----------------------------------------------------------
DetectBusActive() {
    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    fnHwnd := WinExist(fnExe)
    if !fnHwnd
        return false

    try {
        if (WinGetMinMax("ahk_id " fnHwnd) == -1)
            return false
    }

    ox := 0, oy := 0, fw := 0, fh := 0
    if !GetFortniteOrigin(&ox, &oy, &fw, &fh)
        return false

    ; Tightly bounded box specifically around the Battle Bus skydiver icon (to the left of minimap)
    ; In 2560x1440, the 45x45 solid green square is at X: 2115..2160, Y: 198..243
    bx1 := ox + Round(fw * 0.805)
    by1 := oy + Round(fh * 0.120)
    bx2 := ox + Round(fw * 0.865)
    by2 := oy + Round(fh * 0.190)

    CoordMode "Pixel", "Screen"

    ; The green skydiver square has solid mint color 0x65F6A0 (RGB: 101, 246, 160)
    if PixelSearch(&fx, &fy, bx1, by1, bx2, by2, 0x65F6A0, 20) {
        ; Verify that this is a solid square cluster (at least 12 matching points in a 9x9 sample grid)
        step := Max(1, Round(fw / 1920.0))
        clusterCount := 0
        Loop 9 {
            dy := (A_Index - 5) * step
            Loop 9 {
                dx := (A_Index - 5) * step
                col := PixelGetColor(fx + dx, fy + dy)
                r := (col >> 16) & 0xFF
                g := (col >> 8) & 0xFF
                b := col & 0xFF
                ; Mint neon green signature: high green, moderate blue > red, large green contrast
                if (g >= 215 && r >= 65 && r <= 135 && b >= 130 && b <= 190 && (g - r >= 80) && (b > r)) {
                    clusterCount++
                }
            }
        }
        if (clusterCount >= 12)
            return true
    }

    return false
}

; ----------------------------------------------------------
; Spectator Eye Visual Detector
; Scans bottom-left area specifically below the player health bar for the white spectator eye icon
; Uses multi-point cluster verification to completely avoid false positives on health bar numbers or background
; ----------------------------------------------------------
DetectSpectatorEye() {
    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    fnHwnd := WinExist(fnExe)
    if !fnHwnd
        return false

    try {
        if (WinGetMinMax("ahk_id " fnHwnd) == -1)
            return false
    }

    ox := 0, oy := 0, fw := 0, fh := 0
    if !GetFortniteOrigin(&ox, &oy, &fw, &fh)
        return false

    ; Strictly below the health/shield bar (health bar ends at ~0.944*fh, eye is at 0.962..0.982*fh)
    ex1 := ox + Round(fw * 0.018)
    ex2 := ox + Round(fw * 0.052)
    ey1 := oy + Round(fh * 0.958)
    ey2 := oy + Round(fh * 0.984)

    CoordMode "Pixel", "Screen"
    ; 1. Search for bright white pixel (tolerance 25)
    if PixelSearch(&fx, &fy, ex1, ey1, ex2, ey2, 0xFFFFFF, 25) {
        ; 2. Verify that this is a real glyph cluster (at least 5 white pixels in a 7x7 grid)
        step := Max(1, Round(fw / 1920.0))
        whiteCount := 0
        Loop 7 {
            dy := (A_Index - 4) * step
            Loop 7 {
                dx := (A_Index - 4) * step
                col := PixelGetColor(fx + dx, fy + dy)
                r := (col >> 16) & 0xFF
                g := (col >> 8) & 0xFF
                b := col & 0xFF
                if (r >= 210 && g >= 210 && b >= 200) {
                    whiteCount++
                }
            }
        }
        if (whiteCount >= 5)
            return true
    }

    return false
}

; ----------------------------------------------------------
; Local Spectator Mode Visual Detector
; Detects when the local player is eliminated and currently spectating a teammate
; Requires BOTH:
;  1. White "SPECTATING" banner at top center (X: 0.40..0.54, Y: 0.017..0.057)
;  2. Lime-yellow spectated teammate name directly below it (X: 0.44..0.56, Y: 0.054..0.090)
; Grid-sampled verification: completely immune to compass, terrain, teammate world tags, and normal gameplay
; ----------------------------------------------------------
DetectSpectatorHUD() {
    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    fnHwnd := WinExist(fnExe)
    if !fnHwnd
        return false

    try {
        if (WinGetMinMax("ahk_id " fnHwnd) == -1)
            return false
    }

    ox := 0, oy := 0, fw := 0, fh := 0
    if !GetFortniteOrigin(&ox, &oy, &fw, &fh)
        return false

    CoordMode "Pixel", "Screen"
    sampleGap := Max(2, Round(3 * fw / 1024.0))

    ; Mandatory Step 1: Scan for the solid white "SPECTATING" banner at top center (X: 0.40..0.54, Y: 0.017..0.057)
    sx1 := ox + Round(fw * 0.400)
    sx2 := ox + Round(fw * 0.540)
    sy1 := oy + Round(fh * 0.017)
    sy2 := oy + Round(fh * 0.057)

    whiteHits := 0
    y := sy1
    while (y <= sy2) {
        x := sx1
        while (x <= sx2) {
            col := PixelGetColor(x, y)
            r := (col >> 16) & 0xFF
            g := (col >> 8) & 0xFF
            b := col & 0xFF
            if (r >= 235 && g >= 235 && b >= 235)
                whiteHits++
            x += sampleGap
        }
        y += sampleGap
    }

    ; When spectating, "SPECTATING" banner produces ~60+ hits; normal gameplay produces 0-2 hits
    if (whiteHits < 15)
        return false

    ; Mandatory Step 2: Scan for the spectated teammate's lime-yellow name directly below it (X: 0.44..0.56, Y: 0.054..0.090)
    yx1 := ox + Round(fw * 0.440)
    yx2 := ox + Round(fw * 0.560)
    yy1 := oy + Round(fh * 0.054)
    yy2 := oy + Round(fh * 0.090)

    yellowHits := 0
    y := yy1
    while (y <= yy2) {
        x := yx1
        while (x <= yx2) {
            col := PixelGetColor(x, y)
            r := (col >> 16) & 0xFF
            g := (col >> 8) & 0xFF
            b := col & 0xFF
            ; Lime-yellow signature: vibrant green and red, low blue, green noticeably higher than blue
            if (r >= 180 && g >= 170 && b <= 90 && (g - b >= 70) && Abs(r - g) <= 35)
                yellowHits++
            x += sampleGap
        }
        y += sampleGap
    }

    ; When spectating, teammate name produces ~90+ hits; normal gameplay produces 0 hits
    if (yellowHits < 15)
        return false

    return true
}

; ----------------------------------------------------------
; Spectator Controls Visual Detector (Deprecated - Fully Handled by DetectSpectatorHUD)
; ----------------------------------------------------------
DetectSpectatorControls() {
    return false
}

; ----------------------------------------------------------
; Local Player Alive Visual Detector
; Confirms the local player is genuinely alive by scanning the bottom-left area for the local health or shield bar
; Used to eliminate false-positive reboots while spectating and prevent false DBNO triggers (calibrated for 100% HUD scale)
; ----------------------------------------------------------
DetectLocalPlayerAlive() {
    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    fnHwnd := WinExist(fnExe)
    if !fnHwnd
        return false

    try {
        if (WinGetMinMax("ahk_id " fnHwnd) == -1)
            return false
    }

    ox := 0, oy := 0, fw := 0, fh := 0
    if !GetFortniteOrigin(&ox, &oy, &fw, &fh)
        return false

    ; Local player health and shield bar area in bottom-left (tightly calibrated for 100% HUD scale)
    ; Shield bar: Y from ~0.884 to ~0.908 | Health bar: Y from ~0.914 to ~0.943
    hx1 := ox + Round(fw * 0.038)
    hx2 := ox + Round(fw * 0.210)
    hy1 := oy + Round(fh * 0.884)
    hy2 := oy + Round(fh * 0.943)

    CoordMode "Pixel", "Screen"
    ; Search for green health bar (#74D64D with tolerance 35) or blue shield (#45B2EF with tolerance 30)
    if PixelSearch(&fx, &fy, hx1, hy1, hx2, hy2, 0x74D64D, 35) || PixelSearch(&fx, &fy, hx1, hy1, hx2, hy2, 0x45B2EF, 30)
        return true

    return false
}

; ----------------------------------------------------------
; Local Player Knocked Down (DBNO) Visual Detector
; Detects when the local player is knocked down (Down But Not Out)
; Scans the local health bar area for the distinctive magenta bleed-out bar (#BA2660)
; ----------------------------------------------------------
DetectLocalPlayerKnocked() {
    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    fnHwnd := WinExist(fnExe)
    if !fnHwnd
        return false

    try {
        if (WinGetMinMax("ahk_id " fnHwnd) == -1)
            return false
    }

    ; 1. Primary In-Game Guard: if local player has green health or blue shield, they are 100% alive!
    ; In Fortnite, a knocked player NEVER has a green health bar or blue shield.
    if DetectLocalPlayerAlive()
        return false

    ox := 0, oy := 0, fw := 0, fh := 0
    if !GetFortniteOrigin(&ox, &oy, &fw, &fh)
        return false

    ; Local player DBNO bleed-out bar area strictly inside the health bar (calibrated for 100% HUD scale)
    ; Strictly confined to the inner health bar box to prevent catching ground terrain, flowers, or icons
    hx1 := ox + Round(fw * 0.038)
    hx2 := ox + Round(fw * 0.210)
    hy1 := oy + Round(fh * 0.914)
    hy2 := oy + Round(fh * 0.943)

    CoordMode "Pixel", "Screen"
    step := Max(1, Round(fw / 1920.0))

    ; Search for genuine DBNO bleed-out pixels (modern magenta #BA2660 with tolerance 40)
    if PixelSearch(&fx, &fy, hx1, hy1, hx2, hy2, 0xBA2660, 40) {
        ; Verify dense solid bar core: check 7x7 cluster around detected point
        centerY := fy + Round(3 * step)
        redCount := 0
        Loop 7 {
            dy := (A_Index - 4) * step
            Loop 7 {
                dx := (A_Index - 4) * step
                col := PixelGetColor(fx + dx, centerY + dy)
                r := (col >> 16) & 0xFF
                g := (col >> 8) & 0xFF
                b := col & 0xFF
                ; Distinctive magenta DBNO signature: high red, low green, medium blue, red > blue
                if (r >= 140 && g <= 75 && b >= 50 && b <= 135 && (r - g >= 65) && (r >= b))
                    redCount++
            }
        }
        ; Real DBNO bar is solid and has high cluster fill (>= 25 of 49 pixels), completely rejecting stray noise
        if (redCount >= 25)
            return true
    }

    return false
}

; ----------------------------------------------------------
; Capture Screen / Window Region to PNG File using GDI+
; Saves a lossless screenshot of the target region to disk
; ----------------------------------------------------------
CaptureRegionToPng(x, y, w, h, outFile) {
    if (w <= 0 || h <= 0)
        return false

    SplitPath outFile, , &dirPath
    if (dirPath != "" && !DirExist(dirPath))
        try DirCreate(dirPath)

    hDC := DllCall("GetDC", "Ptr", 0, "Ptr")
    if !hDC
        return false

    mDC := DllCall("CreateCompatibleDC", "Ptr", hDC, "Ptr")
    hBM := DllCall("CreateCompatibleBitmap", "Ptr", hDC, "Int", w, "Int", h, "Ptr")
    oBM := DllCall("SelectObject", "Ptr", mDC, "Ptr", hBM, "Ptr")

    ; SRCCOPY = 0x00CC0020
    DllCall("BitBlt", "Ptr", mDC, "Int", 0, "Int", 0, "Int", w, "Int", h, "Ptr", hDC, "Int", x, "Int", y, "UInt", 0x00CC0020)

    DllCall("SelectObject", "Ptr", mDC, "Ptr", oBM)
    DllCall("DeleteDC", "Ptr", mDC)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hDC)

    pBitmap := 0
    DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "Ptr", hBM, "Ptr", 0, "Ptr*", &pBitmap := 0)
    DllCall("DeleteObject", "Ptr", hBM)

    if !pBitmap
        return false

    clsid := Buffer(16, 0)
    DllCall("ole32\CLSIDFromString", "WStr", "{557cf406-1a04-11d3-9a73-0000f81ef32e}", "Ptr", clsid)
    status := DllCall("gdiplus\GdipSaveImageToFile", "Ptr", pBitmap, "WStr", outFile, "Ptr", clsid, "Ptr", 0)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)

    return (status == 0)
}

; ----------------------------------------------------------
; Fortnite Post-Match Reward Claim Visual Detector
; Detects "CLAIM" or "CLAIM ALL" modal screen (e.g. "TREASURE FOUND!", Battle Pass rewards)
; Validates button position, pill color, and inner dark text cluster to avoid false positives
; ----------------------------------------------------------
DetectRewardClaimActive(&claimX := 0, &claimY := 0, checkWithActivate := false) {
    global smartRestore
    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    fnHwnd := WinExist(fnExe)
    if !fnHwnd
        return false

    try {
        if (WinGetMinMax("ahk_id " fnHwnd) == -1)
            return false
    }

    ox := 0, oy := 0, fw := 0, fh := 0
    if !GetFortniteOrigin(&ox, &oy, &fw, &fh)
        return false

    ; In-Match Safety Guard: if local player is alive, knocked, or spectator HUD is active, we are in a match
    if (DetectLocalPlayerAlive() || DetectLocalPlayerKnocked() || DetectSpectatorHUD())
        return false

    centerX := ox + Round(fw * 0.500)
    CoordMode "Pixel", "Screen"

    CheckRewardAtOffset(&foundX, &foundY) {
        sampleSpan := Round(fw * 0.10)
        numSamples := 21
        step := Max(1, Round(sampleSpan / numSamples))

        Loop 5 {
            offsetIdx := A_Index - 3 ; -2, -1, 0, 1, 2
            cy := oy + Round(fh * (0.913 + offsetIdx * 0.006))

            brightCount := 0
            darkTextCount := 0

            Loop numSamples {
                sx := centerX - Round(sampleSpan / 2) + (A_Index - 1) * step
                col := PixelGetColor(sx, cy)
                r := (col >> 16) & 0xFF
                g := (col >> 8) & 0xFF
                b := col & 0xFF

                ; Bright cream / pastel button surface
                if (r >= 215 && g >= 190 && b >= 165)
                    brightCount++
                ; Dark bold "CLAIM" / "CLAIM ALL" lettering inside button
                else if (r <= 145 && g <= 145 && b <= 145)
                    darkTextCount++
            }

            yAbove := Max(oy, cy - Round(fh * 0.045))
            yBelow := Min(oy + fh - 1, cy + Round(fh * 0.045))
            colAbove := PixelGetColor(centerX, yAbove)
            colBelow := PixelGetColor(centerX, yBelow)
            rA := (colAbove >> 16) & 0xFF, gA := (colAbove >> 8) & 0xFF
            rB := (colBelow >> 16) & 0xFF, gB := (colBelow >> 8) & 0xFF

            bgAboveDarker := (rA < 215 || gA < 185)
            bgBelowDarker := (rB < 215 || gB < 185)

            if (brightCount >= 8 && darkTextCount >= 4 && bgAboveDarker && bgBelowDarker) {
                foundX := centerX
                foundY := cy
                return true
            }
        }
        return false
    }

    if CheckRewardAtOffset(&claimX, &claimY)
        return true

    ; If not found and checkWithActivate is true, bring Fortnite to front to verify unobscured
    if (checkWithActivate && smartRestore && fnHwnd && !WinActive("ahk_id " fnHwnd)) {
        userHwnd := WinActive("A")
        CoordMode "Mouse", "Screen"
        MouseGetPos &savedX, &savedY

        ForceWinActivate(fnHwnd)
        Sleep 150

        foundInFront := false
        if !(DetectLocalPlayerAlive() || DetectLocalPlayerKnocked() || DetectSpectatorHUD()) {
            if CheckRewardAtOffset(&claimX, &claimY)
                foundInFront := true
        }

        ; If not found, immediately restore user window
        if (!foundInFront && userHwnd && userHwnd != fnHwnd && WinExist("ahk_id " userHwnd)) {
            ForceWinActivate(userHwnd)
            CoordMode "Mouse", "Screen"
            MouseMove savedX, savedY, 0
        }

        return foundInFront
    }

    return false
}

; ----------------------------------------------------------
; Post-Match Reward Claim Handler & Screenshot Archiver
; Automatically screenshots the reward screen and clicks "CLAIM" or "CLAIM ALL"
; Loops to handle consecutive reward screens before proceeding to the lobby
; ----------------------------------------------------------
CheckAndClaimReward() {
    global running, smartRestore, audioAlert, phase, phaseTick
    if !running
        return false

    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    fnHwnd := WinExist(fnExe)
    if !fnHwnd
        return false

    userHwnd := 0
    savedX := 0, savedY := 0
    if (smartRestore) {
        userHwnd := WinActive("A")
        CoordMode "Mouse", "Screen"
        MouseGetPos &savedX, &savedY
    }

    claimX := 0, claimY := 0
    if !DetectRewardClaimActive(&claimX, &claimY, true)
        return false

    claimedAny := false
    rewardsDir := A_ScriptDir "\Rewards"

    Loop 5 {
        if !running
            break

        if (A_Index > 1) {
            if !DetectRewardClaimActive(&claimX, &claimY, false)
                break
        }

        claimedAny := true
        oldPhase := phase
        phase := "Claiming reward..."
        phaseTick := A_TickCount
        UpdateUI()

        ; Ensure Fortnite is active and frontmost for screenshot
        ForceWinActivate(fnHwnd)
        Sleep 250

        ox := 0, oy := 0, fw := 0, fh := 0
        GetFortniteOrigin(&ox, &oy, &fw, &fh)

        timestamp := FormatTime(A_Now, "yyyy-MM-dd_HH-mm-ss")
        shotFileName := "Reward_" timestamp ".png"
        shotFullPath := rewardsDir "\" shotFileName

        if FileExist(shotFullPath)
            shotFullPath := rewardsDir "\Reward_" timestamp "_" A_Index ".png"

        savedOk := CaptureRegionToPng(ox, oy, fw, fh, shotFullPath)

        if savedOk {
            AddLog("Reward detected! Saved: " shotFileName)
            ToolTip "Reward detected! Screenshot saved: " shotFileName
        } else {
            AddLog("Reward detected! (Claiming...)")
            ToolTip "Reward detected! Claiming..."
        }

        ; Click "CLAIM" / "CLAIM ALL" button
        ClickAt([claimX - ox, claimY - oy])

        if audioAlert {
            SoundBeep 880, 150
            Sleep 50
            SoundBeep 1175, 200
        }

        ; Wait 2 seconds for claim animation and any next reward to transition
        Sleep 2000

        phase := oldPhase
        phaseTick := A_TickCount
        UpdateUI()
    }

    ; Restore user's foreground window after all claims complete
    if (smartRestore && userHwnd && userHwnd != fnHwnd && WinExist("ahk_id " userHwnd)) {
        Sleep 200
        ForceWinActivate(userHwnd)
        CoordMode "Mouse", "Screen"
        MouseMove savedX, savedY, 0
    }

    if claimedAny {
        SetTimer () => ToolTip(), -3500
    }

    return claimedAny
}

; ----------------------------------------------------------
; Fortnite Lobby Active Visual Detector
; Scans the designated Play button coordinate area for the distinctive neon-yellow PLAY button (#F8FE2C)
; Uses 49-point cluster verification to completely prevent false positives from terrain, buildings, or loading art
; ----------------------------------------------------------
DetectLobbyActive(checkWithActivate := false) {
    global PlayBtn, smartRestore
    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    fnHwnd := WinExist(fnExe)
    if !fnHwnd
        return false

    try {
        if (WinGetMinMax("ahk_id " fnHwnd) == -1)
            return false
    }

    ox := 0, oy := 0, fw := 0, fh := 0
    if !GetFortniteOrigin(&ox, &oy, &fw, &fh)
        return false

    ; 1. In-Match Safety Guard: if local player health/shield, knocked DBNO, or spectator HUD is active,
    ; we are definitively STILL IN A MATCH and not in the lobby!
    if (DetectLocalPlayerAlive() || DetectLocalPlayerKnocked() || DetectSpectatorHUD())
        return false

    ; Search boundary tightly centered around configured PlayBtn coordinates
    bx1 := ox + PlayBtn[1] - Round(fw * 0.05)
    bx2 := ox + PlayBtn[1] + Round(fw * 0.05)
    by1 := oy + PlayBtn[2] - Round(fh * 0.03)
    by2 := oy + PlayBtn[2] + Round(fh * 0.03)

    ; Keep within window bounds
    bx1 := Max(ox, bx1), bx2 := Min(ox + fw - 1, bx2)
    by1 := oy + Max(0, by1 - oy), by2 := oy + Min(fh - 1, by2 - oy)

    CoordMode "Pixel", "Screen"

    ; 2. Search for Fortnite Lobby Yellow (#F8FE2C with variation 35)
    ; Real lobby PLAY button is a massive solid yellow rectangle (49/49 cluster density)
    if PixelSearch(&fx, &fy, bx1, by1, bx2, by2, 0xF8FE2C, 35) {
        step := Max(1, Round(fw / 1920.0))
        clusterCount := 0
        Loop 7 {
            dy := (A_Index - 4) * step
            Loop 7 {
                dx := (A_Index - 4) * step
                col := PixelGetColor(fx + dx, fy + dy)
                r := (col >> 16) & 0xFF
                g := (col >> 8) & 0xFF
                b := col & 0xFF
                ; Fortnite Lobby Yellow signature: vibrant red and green, low blue, high yellow saturation
                if (r >= 200 && g >= 195 && b <= 95 && (g - b >= 90) && Abs(r - g) <= 45) {
                    clusterCount++
                }
            }
        }
        if (clusterCount >= 20) {
            AddLog("Lobby Play button confirmed at (" fx ", " fy ") | Cluster: " clusterCount "/49")
            return true
        }
    }

    ; If not found and checkWithActivate is true and smartRestore is enabled and Fortnite is not foreground:
    ; Briefly bring Fortnite to the front to verify if it was covered by another window
    if (checkWithActivate && smartRestore && fnHwnd && !WinActive("ahk_id " fnHwnd)) {
        userHwnd := WinActive("A")
        CoordMode "Mouse", "Screen"
        MouseGetPos &savedX, &savedY

        ForceWinActivate(fnHwnd)
        Sleep 150

        foundInFront := false
        ; Re-verify in-match guard after bringing Fortnite to front
        if !(DetectLocalPlayerAlive() || DetectLocalPlayerKnocked() || DetectSpectatorHUD()) {
            if PixelSearch(&fx, &fy, bx1, by1, bx2, by2, 0xF8FE2C, 35) {
                step := Max(1, Round(fw / 1920.0))
                clusterCount := 0
                Loop 7 {
                    dy := (A_Index - 4) * step
                    Loop 7 {
                        dx := (A_Index - 4) * step
                        col := PixelGetColor(fx + dx, fy + dy)
                        r := (col >> 16) & 0xFF
                        g := (col >> 8) & 0xFF
                        b := col & 0xFF
                        if (r >= 200 && g >= 195 && b <= 95 && (g - b >= 90) && Abs(r - g) <= 45) {
                            clusterCount++
                        }
                    }
                }
                if (clusterCount >= 20) {
                    AddLog("Lobby Play button confirmed after activating window at (" fx ", " fy ") | Cluster: " clusterCount "/49")
                    foundInFront := true
                }
            }
        }

        ; Restore user window and mouse cursor
        if (userHwnd && userHwnd != fnHwnd && WinExist("ahk_id " userHwnd)) {
            ForceWinActivate(userHwnd)
            CoordMode "Mouse", "Screen"
            MouseMove savedX, savedY, 0
        }

        return foundInFront
    }

    return false
}

; ----------------------------------------------------------
; Lobby Return Verification & Retry Engine
; Verifies that the player is safely back in the lobby after leaving match and lobby cooldown
; If not in lobby, retries DoLeaveAction() up to 3 times with 20-second delay between attempts
; If all retries fail, executes recovery ESC sequence to clear stuck modals before moving on
; ----------------------------------------------------------
VerifyLobbyArrival() {
    global running, phase, phaseTick, audioAlert
    if !running
        return false

    phase := "Verifying lobby arrival..."
    phaseTick := A_TickCount
    UpdateUI()
    AddLog("Verifying lobby arrival...")

    ; Check if a reward screen popped up upon returning to lobby and claim it
    CheckAndClaimReward()

    ; Initial check
    if DetectLobbyActive(true) {
        AddLog("Returned to lobby successfully!")
        ToolTip "Returned to lobby successfully!"
        SetTimer () => ToolTip(), -2500
        return true
    }

    ; Lobby not detected: Retry up to 3 times with 20-second delay between attempts
    maxRetries := 3
    retryDelayMs := 20000

    Loop maxRetries {
        if !running
            return false

        ; Check if reward screen appeared during the delay
        if CheckAndClaimReward() {
            Sleep 1000
            if DetectLobbyActive(true) {
                AddLog("Returned to lobby successfully after claiming reward!")
                ToolTip "Returned to lobby successfully!"
                SetTimer () => ToolTip(), -2500
                return true
            }
        }

        retryIndex := A_Index
        phase := "Lobby not found! Retrying exit (" retryIndex "/" maxRetries ")..."
        phaseTick := A_TickCount
        UpdateUI()
        AddLog("Lobby not detected! Re-sending leave command (" retryIndex "/" maxRetries ")")

        if audioAlert
            SoundBeep 750, 250

        ToolTip "Lobby not detected! Re-sending leave command (" retryIndex "/" maxRetries ")..."

        ; Execute leave action again
        DoLeaveAction()

        ; Wait 20 seconds for the leave action and loading transition
        if !WaitPhase(retryDelayMs, "Lobby retry (" retryIndex "/" maxRetries ")", true)
            return false

        ; Check if reward screen appeared after leaving
        CheckAndClaimReward()

        ; Check again if we reached lobby
        if DetectLobbyActive(true) {
            AddLog("Lobby detected after retry (" retryIndex "/" maxRetries ")!")
            ToolTip "Lobby detected after retry (" retryIndex "/" maxRetries ")!"
            SetTimer () => ToolTip(), -3000
            return true
        }
    }

    ; All 3 retries exhausted: execute recovery ESC sequence to dismiss any stuck modals
    phase := "Sending recovery ESC..."
    phaseTick := A_TickCount
    UpdateUI()
    AddLog("Lobby not detected after 3 retries — sending recovery ESC")
    if audioAlert
        SoundBeep 600, 300
    ToolTip "Lobby not detected after 3 retries. Sending recovery ESC before continuing..."
    SetTimer () => ToolTip(), -3500

    SendRecoveryEsc()
    Sleep 1500

    ; Final check for reward or lobby after ESC
    CheckAndClaimReward()
    return true
}

; ----------------------------------------------------------
; Recovery ESC Emergency Sequence
; Sends multiple ESC inputs to close stuck confirmation modals or menus if lobby was missed
; ----------------------------------------------------------
SendRecoveryEsc() {
    global smartRestore
    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    fnHwnd := WinExist(fnExe)
    if !fnHwnd
        return

    userHwnd := 0
    savedX := 0, savedY := 0
    if (smartRestore) {
        userHwnd := WinActive("A")
        CoordMode "Mouse", "Screen"
        MouseGetPos &savedX, &savedY
    }

    ForceWinActivate(fnHwnd)
    Sleep 200

    ; Send multiple ESC keys to close any open dropdowns, pause menus, or dialogs
    Send "{Esc down}"
    Sleep 100
    Send "{Esc up}"
    Sleep 300
    Send "{Esc down}"
    Sleep 100
    Send "{Esc up}"
    Sleep 300

    if (smartRestore && userHwnd && userHwnd != fnHwnd && WinExist("ahk_id " userHwnd)) {
        ForceWinActivate(userHwnd)
        CoordMode "Mouse", "Screen"
        MouseMove savedX, savedY, 0
    }
}

; ----------------------------------------------------------
; Interruptible Patrol Sleep Helper
; Slices sleep into 100ms increments while verifying window focus and checking for Knocked Down
; Immediately returns false and releases held WASD keys if knocked occurs
; ----------------------------------------------------------
InterruptiblePatrolSleep(ms) {
    global patrolManualPause, isLocalKnocked, knockedTick
    fnExe := "ahk_exe FortniteClient-Win64-Shipping.exe"
    endTick := A_TickCount + ms
    lastKnockCheckTick := 0
    while (A_TickCount < endTick) {
        if (!WinActive(fnExe) || patrolManualPause || isLocalKnocked) {
            if (patrolManualPause && WinExist(fnExe))
                SendEvent "{w up}{a up}{s up}{d up}{Space up}"
            return false
        }
        if (ms >= 300 && (A_TickCount - lastKnockCheckTick >= 200)) {
            lastKnockCheckTick := A_TickCount
            if DetectLocalPlayerKnocked() {
                isLocalKnocked := true
                knockedTick := A_TickCount
                SendEvent "{w up}{a up}{s up}{d up}{Space up}"
                return false
            }
        }
        Sleep Min(50, Max(1, endTick - A_TickCount))
    }
    return true
}

; ----------------------------------------------------------
; Smooth Natural Camera Panning (Relative Raw Input)
; Emulates realistic minimum-jerk human hand trajectories
; Immediately aborts and releases held keys if dead teammate begins spectating or patrol is paused
; ----------------------------------------------------------
SmoothMouseMoveRel(totalDx, totalDy, durationMs := 400) {
    global patrolManualPause, isLocalKnocked
    if (!WinActive("ahk_exe FortniteClient-Win64-Shipping.exe") || patrolManualPause || isLocalKnocked)
        return

    ; Enable 1ms multimedia timer resolution so Windows sleep steps are precise and fluid
    DllCall("winmm\timeBeginPeriod", "UInt", 1)
    try {
        stepMs := 15
        steps := Max(1, Floor(durationMs / stepMs))
        prevX := 0
        prevY := 0
        pi := 3.141592653589793

        Loop steps {
            if (!WinActive("ahk_exe FortniteClient-Win64-Shipping.exe") || patrolManualPause || isLocalKnocked)
                break


            ; Sinusoidal ease-in ease-out factor: 0.5 * (1 - cos(pi * t))
            t := A_Index / steps
            factor := 0.5 * (1 - Cos(pi * t))
            curX := Round(totalDx * factor)
            curY := Round(totalDy * factor)
            stepDx := curX - prevX
            stepDy := curY - prevY
            prevX := curX
            prevY := curY

            if (stepDx != 0 || stepDy != 0) {
                DllCall("mouse_event", "UInt", 0x0001, "Int", stepDx, "Int", stepDy, "UInt", 0, "UPtr", 0)
            }
            Sleep stepMs
        }
    } finally {
        DllCall("winmm\timeEndPeriod", "UInt", 1)
    }
}

ClickAt(pos) {
    GetFortniteOrigin &ox, &oy, &w, &h
    targetX := ox + pos[1]
    targetY := oy + pos[2]
    CoordMode "Mouse", "Screen"
    MouseMove targetX, targetY, 5
    Sleep 200
    Click
    Sleep 500
}

; High-performance anti-flicker UI updater
UpdateUI(*) {
    global running, phase, phaseTick, gameStartTick, InGameTime, LoadTime, LobbyTime, rounds, totalRounds, matchEndTick
    global StatusStripe, StatusText, PhaseText, TimerText, GameValue, LobbyValue, RoundsValue
    global SessionTimeValue, TotalRoundsValue, TotalRuntimeValue
    global StartBtn, HomeHint, startHotkey, hStatusRed, hStatusGreen, smartRestore, squadAutoLeave, antiAfk, afkStatusText
    global initTotalRuntimeSec, sessionActiveSec, activeStartTick, REG_SETTINGS
    global LogsStatusStripe, LogsStatusText, LogsPhaseText, LogsTimerText, hLogsStatusGreen, hLogsStatusRed

    static prevRunning := -1
    static prevPhase := ""
    static prevTimer := ""
    static prevGame := ""
    static prevLobby := ""
    static prevRounds := -1
    static prevSessionTime := ""
    static prevTotalRounds := -1
    static prevTotalRuntime := ""
    static prevHotkey := ""
    static lastPersistTick := 0

    ; Calculate active execution time (only accumulates when Auto Queue is active)
    currentRunSec := (running && activeStartTick) ? Floor((A_TickCount - activeStartTick) / 1000) : 0
    curSessionTimeSec := sessionActiveSec + currentRunSec
    curTotalRuntimeSec := initTotalRuntimeSec + curSessionTimeSec

    ; Periodic total runtime registry persistence (every 10 seconds while running)
    if (running && A_TickCount - lastPersistTick >= 10000) {
        lastPersistTick := A_TickCount
        try RegWrite(curTotalRuntimeSec, "REG_DWORD", REG_SETTINGS, "TotalRuntimeSec")
    }

    ; Only update buttons and status badge when running state flips
    if (running != prevRunning) {
        prevRunning := running
        if running {
            SetCtrlBitmap(StatusStripe, hStatusGreen)
            SetCtrlBitmap(LogsStatusStripe, hLogsStatusGreen)
            StatusText.Text := "QUEUE ACTIVE"
            LogsStatusText.Text := "QUEUE ACTIVE"
            hBmp := MakeStartBtnBmp(true, startHotkey)
            SetCtrlBitmap(StartBtn, hBmp, true)
        } else {
            SetCtrlBitmap(StatusStripe, hStatusRed)
            SetCtrlBitmap(LogsStatusStripe, hLogsStatusRed)
            StatusText.Text := "STOPPED"
            LogsStatusText.Text := "STOPPED"
            hBmp := MakeStartBtnBmp(false, startHotkey)
            SetCtrlBitmap(StartBtn, hBmp, true)
        }
    }

    ; Phase description text with real-time Anti-AFK engine status
    if (running && phase = "In match" && antiAfk) {
        currentPhaseText := "In match`n" . (afkStatusText ? afkStatusText : "Ground patrol active")
    } else {
        currentPhaseText := running ? phase : ("Ready to queue. Press Start or hit " StrUpper(startHotkey) ".")
    }
    if (currentPhaseText != prevPhase) {
        prevPhase := currentPhaseText
        PhaseText.Text := currentPhaseText
        LogsPhaseText.Text := StrReplace(currentPhaseText, "`n", " • ")
    }

    ; Countdown timer text
    if running {
        remaining := 0
        if phase = "In match" && matchEndTick
            remaining := Max(0, matchEndTick - A_TickCount)
        else if phase = "In match" && gameStartTick
            remaining := Max(0, InGameTime - (A_TickCount - gameStartTick))
        else if phase = "Lobby cooldown"
            remaining := Max(0, LobbyTime - (A_TickCount - phaseTick))
        else if InStr(phase, "Lobby retry")
            remaining := Max(0, 20000 - (A_TickCount - phaseTick))
        else if InStr(phase, "Match loading")
            remaining := Max(0, LoadTime - (A_TickCount - phaseTick))
        curTimer := FormatTimeLeft(remaining)
    } else {
        curTimer := FormatTimeLeft(InGameTime)
    }

    if (curTimer != prevTimer) {
        prevTimer := curTimer
        TimerText.Text := curTimer
        LogsTimerText.Text := curTimer
    }

    ; Metric Cards
    curGame := FormatTimeLeft(InGameTime)
    if (curGame != prevGame) {
        prevGame := curGame
        GameValue.Text := curGame
    }

    curLobby := FormatTimeLeft(LobbyTime)
    if (curLobby != prevLobby) {
        prevLobby := curLobby
        LobbyValue.Text := curLobby
    }

    if (rounds != prevRounds) {
        prevRounds := rounds
        RoundsValue.Text := rounds
    }

    curSessionTime := FormatSessionTime(curSessionTimeSec)
    if (curSessionTime != prevSessionTime) {
        prevSessionTime := curSessionTime
        SessionTimeValue.Text := curSessionTime
    }

    if (totalRounds != prevTotalRounds) {
        prevTotalRounds := totalRounds
        TotalRoundsValue.Text := totalRounds
    }

    curTotalRuntime := FormatRuntime(curTotalRuntimeSec)
    if (curTotalRuntime != prevTotalRuntime) {
        prevTotalRuntime := curTotalRuntime
        TotalRuntimeValue.Text := curTotalRuntime
    }

    if (startHotkey != prevHotkey) {
        prevHotkey := startHotkey
        HomeHint.Text := "[ " StrUpper(startHotkey) " ]  START / STOP   •   [ F7 ]  BYPASS   •   [ F10 ]  PAUSE   •   [ F9 ]  COORDS   •   [ F12 ]  EXIT"
    }
}

FormatTimeLeft(ms) {
    totalSeconds := Ceil(Max(0, ms) / 1000)
    return Format("{:02}:{:02}", Floor(totalSeconds / 60), Mod(totalSeconds, 60))
}

FormatSessionTime(sec) {
    sec := Max(0, sec)
    hours := Floor(sec / 3600)
    rem := Mod(sec, 3600)
    mins := Floor(rem / 60)
    secs := Mod(rem, 60)
    return Format("{:02}:{:02}:{:02}", hours, mins, secs)
}

FormatRuntime(sec) {
    sec := Max(0, sec)
    days := Floor(sec / 86400)
    rem := Mod(sec, 86400)
    hours := Floor(rem / 3600)
    rem := Mod(rem, 3600)
    mins := Floor(rem / 60)
    secs := Mod(rem, 60)

    if (days > 0)
        return days "d " hours "h " mins "m"
    else if (hours > 0)
        return hours "h " Format("{:02}m", mins) " " Format("{:02}s", secs)
    else
        return Format("{:02}m {:02}s", mins, secs)
}

OnExit SaveOnExit
SaveOnExit(exitReason, exitCode) {
    global initTotalRuntimeSec, sessionActiveSec, activeStartTick, running, matchInProgress, totalRounds, REG_SETTINGS
    try {
        currentRunSec := (running && activeStartTick) ? Floor((A_TickCount - activeStartTick) / 1000) : 0
        finalSec := initTotalRuntimeSec + sessionActiveSec + currentRunSec
        RegWrite(finalSec, "REG_DWORD", REG_SETTINGS, "TotalRuntimeSec")
        if (matchInProgress) {
            matchInProgress := false
            totalRounds += 1
            RegWrite(totalRounds, "REG_DWORD", REG_SETTINGS, "TotalRounds")
        }
    }
}
