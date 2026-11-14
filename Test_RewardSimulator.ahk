#Requires AutoHotkey v2.0
#SingleInstance Force

CoordMode "Mouse", "Screen"
CoordMode "Pixel", "Screen"

; ==========================================================
; Fortnite Mock Reward Screen Simulator & Automated Test Suite
; Provides a live mock environment to test reward detection,
; screenshot capturing, and automatic claiming without waiting for in-game drops.
; ==========================================================

; Initialize GDI+
pGdiToken := 0
gdiStartupInput := Buffer(24, 0)
NumPut("UInt", 1, gdiStartupInput, 0)
DllCall("gdiplus\GdiplusStartup", "Ptr*", &pGdiToken, "Ptr", gdiStartupInput, "Ptr", 0)

sampleClaimAll := A_ScriptDir "\Samples\Reward_Sample_ClaimAll.jpg"
sampleClaim    := A_ScriptDir "\Samples\Reward_Sample_Claim.jpg"

if (!FileExist(sampleClaimAll) || !FileExist(sampleClaim)) {
    MsgBox "Sample images not found in Samples\ directory!`nMake sure Reward_Sample_ClaimAll.jpg and Reward_Sample_Claim.jpg exist.", "Missing Samples", "0x10"
    ExitApp
}

currentSample := sampleClaimAll

; Build Simulator GUI
SimGui := Gui("+AlwaysOnTop +Border", "Fortnite Mock Reward Screen")
SimGui.BackColor := "0B0E14"
SimGui.MarginX := 10
SimGui.MarginY := 10

; Header Controls
HeaderTitle := SimGui.AddText("x15 y10 w350 h24 cF8FAFC", "FORTNITE REWARD SCREEN SIMULATOR")
HeaderTitle.SetFont("s10 Bold", "Segoe UI")

SampleRadio1 := SimGui.AddRadio("x380 y12 w160 h20 cF8FAFC Checked", "Sample 1: CLAIM ALL")
SampleRadio1.SetFont("s9", "Segoe UI")
SampleRadio1.OnEvent("Click", (*) => SwitchSample(sampleClaimAll))

SampleRadio2 := SimGui.AddRadio("x550 y12 w140 h20 cF8FAFC", "Sample 2: CLAIM")
SampleRadio2.SetFont("s9", "Segoe UI")
SampleRadio2.OnEvent("Click", (*) => SwitchSample(sampleClaim))

BtnAutoTest := SimGui.AddButton("x700 y8 w130 h28", "Run Auto Test")
BtnAutoTest.SetFont("s9 Bold", "Segoe UI")
BtnAutoTest.OnEvent("Click", (*) => RunSelfTest())

BtnOpenRewards := SimGui.AddButton("x840 y8 w110 h28", "View Rewards")
BtnOpenRewards.SetFont("s9", "Segoe UI")
BtnOpenRewards.OnEvent("Click", (*) => OpenRewardsFolder())

HelpHint := SimGui.AddText("x15 y36 w930 h18 c8E9AA8", "Standalone test environment: Click 'Run Auto Test' to test reward detection, screenshot capture, and auto-claiming.")
HelpHint.SetFont("s8", "Segoe UI")

; Display Area for the Reward Screen (1024x576 client size)
RewardPic := SimGui.AddPicture("x10 y58 w1024 h576", currentSample)

; Success overlay banner (hidden by default)
SuccessBanner := SimGui.AddText("x10 y58 w1024 h48 Background10B981 cFFFFFF Center +0x200 Hidden", "CLAIM SUCCESSFUL! Button clicked at (0, 0)")
SuccessBanner.SetFont("s12 Bold", "Segoe UI")

SimGui.OnEvent("Close", (*) => ExitApp())
SimGui.Show("w1044 h646")

SwitchSample(imgPath) {
    global currentSample, RewardPic
    currentSample := imgPath
    RewardPic.Value := currentSample
}

OpenRewardsFolder() {
    rewardsDir := A_ScriptDir "\Rewards"
    if !DirExist(rewardsDir)
        try DirCreate(rewardsDir)
    try Run('explorer.exe "' rewardsDir '"')
}

; Intercept Left-Clicks on the Simulator to provide visual feedback when the CLAIM button is clicked
OnMessage(0x0201, WM_LBUTTONDOWN)
WM_LBUTTONDOWN(wParam, lParam, msg, hwnd) {
    global SimGui, RewardPic, SuccessBanner
    if (!IsSet(SimGui) || hwnd != SimGui.Hwnd)
        return

    CoordMode "Mouse", "Client"
    MouseGetPos &mx, &my

    ; Check if click landed on the CLAIM button area (bottom center)
    ; In client coordinates: Pic is at x=10, y=58, w=1024, h=576
    picX := 10, picY := 58, picW := 1024, picH := 576
    rx := mx - picX
    ry := my - picY

    btnCenterX := picW * 0.500
    btnCenterY := picH * 0.913

    if (Abs(rx - btnCenterX) <= (picW * 0.12) && Abs(ry - btnCenterY) <= (picH * 0.04)) {
        SoundBeep 880, 100
        SoundBeep 1175, 150
        SuccessBanner.Text := "CLAIM SUCCESSFUL! Button clicked at X: " mx ", Y: " my
        SuccessBanner.Opt("-Hidden")
        SetTimer () => SuccessBanner.Opt("+Hidden"), -3000
    }
}

; ----------------------------------------------------------
; Self-Contained Automated Detection & Claim Test
; ----------------------------------------------------------
RunSelfTest() {
    global SimGui, currentSample
    WinActivate("ahk_id " SimGui.Hwnd)
    Sleep 150

    WinGetClientPos &cx, &cy, &cw, &ch, SimGui.Hwnd
    ; Account for top controls bar (58px offset)
    ox := cx + 10
    oy := cy + 58
    fw := 1024
    fh := 576

    centerX := ox + Round(fw * 0.500)
    CoordMode "Pixel", "Screen"

    sampleSpan := Round(fw * 0.10)
    numSamples := 21
    step := Max(1, Round(sampleSpan / numSamples))

    detected := false
    claimX := 0, claimY := 0

    Loop 5 {
        offsetIdx := A_Index - 3
        testY := oy + Round(fh * (0.913 + offsetIdx * 0.006))

        brightCount := 0
        darkTextCount := 0

        Loop numSamples {
            sx := centerX - Round(sampleSpan / 2) + (A_Index - 1) * step
            col := PixelGetColor(sx, testY)
            r := (col >> 16) & 0xFF
            g := (col >> 8) & 0xFF
            b := col & 0xFF

            if (r >= 215 && g >= 190 && b >= 165)
                brightCount++
            else if (r <= 145 && g <= 145 && b <= 145)
                darkTextCount++
        }

        yAbove := testY - Round(fh * 0.045)
        yBelow := testY + Round(fh * 0.045)
        colAbove := PixelGetColor(centerX, yAbove)
        colBelow := PixelGetColor(centerX, yBelow)
        rA := (colAbove >> 16) & 0xFF, gA := (colAbove >> 8) & 0xFF
        rB := (colBelow >> 16) & 0xFF, gB := (colBelow >> 8) & 0xFF

        bgAboveDarker := (rA < 215 || gA < 185)
        bgBelowDarker := (rB < 215 || gB < 185)

        if (brightCount >= 8 && darkTextCount >= 4 && bgAboveDarker && bgBelowDarker) {
            detected := true
            claimX := centerX
            claimY := testY
            break
        }
    }

    if !detected {
        MsgBox "Detection failed: Could not recognize the CLAIM button.", "Test Result", "0x30"
        return
    }

    ; Capture lossless screenshot to Rewards\
    rewardsDir := A_ScriptDir "\Rewards"
    if !DirExist(rewardsDir)
        try DirCreate(rewardsDir)

    timestamp := FormatTime(A_Now, "yyyy-MM-dd_HH-mm-ss")
    shotFileName := "Reward_Test_" timestamp ".png"
    shotFullPath := rewardsDir "\" shotFileName

    CaptureRegionToPng(ox, oy, fw, fh, shotFullPath)

    ; Move mouse and click CLAIM button
    CoordMode "Mouse", "Screen"
    MouseMove claimX, claimY, 5
    Sleep 150
    Click

    ToolTip "Test passed! Saved screenshot: " shotFileName
    SetTimer () => ToolTip(), -3500
}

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
