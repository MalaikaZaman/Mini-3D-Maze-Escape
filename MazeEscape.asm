TITLE Mini 3D Maze Escape - Multi-Level Timed Edition (Irvine32)

INCLUDE Irvine32.inc
INCLUDE MazeSupport.inc

; Public data exported by MazeSupport.asm; the support procedures are declared PROTO in the include.
EXTERN SupportLinkSignature:DWORD

MAZE_ROWS   EQU 12
MAZE_COLS   EQU 12
MAZE_SIZE   EQU 144          ; 12 * 12
VIEW_COLS   EQU 42
VIEW_HEIGHT EQU 16
MAX_LEVELS  EQU 3

.data
; -------------------------------------------------------------------------
; LEVEL MAPS (0 = Path, 1 = Wall, 2 = Key, 3 = Exit)
; -------------------------------------------------------------------------
level1Map BYTE 1,1,1,1,1,1,1,1,1,1,1,1
          BYTE 1,0,0,0,1,0,0,0,0,0,0,1
          BYTE 1,0,1,0,1,0,1,1,1,1,0,1
          BYTE 1,0,1,0,0,0,0,0,0,1,0,1
          BYTE 1,0,1,1,1,1,1,1,0,1,0,1
          BYTE 1,0,0,0,0,0,2,1,0,0,0,1
          BYTE 1,1,1,0,1,1,0,1,1,1,0,1
          BYTE 1,0,0,0,1,0,0,0,0,1,0,1
          BYTE 1,0,1,1,1,0,1,1,0,1,0,1
          BYTE 1,0,0,0,0,0,1,0,0,0,0,1
          BYTE 1,0,1,1,1,0,0,0,1,1,3,1
          BYTE 1,1,1,1,1,1,1,1,1,1,1,1

level2Map BYTE 1,1,1,1,1,1,1,1,1,1,1,1
          BYTE 1,0,0,1,0,0,0,1,0,0,0,1
          BYTE 1,1,0,1,0,1,0,1,0,1,0,1
          BYTE 1,0,0,0,0,1,0,0,0,1,0,1
          BYTE 1,0,1,1,1,1,1,1,0,1,0,1
          BYTE 1,0,1,2,0,0,0,1,0,0,0,1
          BYTE 1,0,1,1,1,1,0,1,1,1,0,1
          BYTE 1,0,0,0,0,1,0,0,0,1,0,1
          BYTE 1,1,1,1,0,1,1,1,0,1,0,1
          BYTE 1,0,0,0,0,0,0,1,0,0,0,1
          BYTE 1,0,1,1,1,1,0,0,0,1,3,1
          BYTE 1,1,1,1,1,1,1,1,1,1,1,1

level3Map BYTE 1,1,1,1,1,1,1,1,1,1,1,1
          BYTE 1,0,1,0,0,0,1,0,0,0,2,1
          BYTE 1,0,1,0,1,0,1,0,1,1,1,1
          BYTE 1,0,0,0,1,0,0,0,0,0,0,1
          BYTE 1,1,1,0,1,1,1,1,1,1,0,1
          BYTE 1,0,0,0,0,0,0,0,0,1,0,1
          BYTE 1,0,1,1,1,1,1,1,0,1,0,1
          BYTE 1,0,1,0,0,0,0,1,0,0,0,1
          BYTE 1,0,1,0,1,1,0,1,1,1,0,1
          BYTE 1,0,0,0,1,0,0,0,0,1,0,1
          BYTE 1,1,1,0,0,3,1,1,0,0,0,1
          BYTE 1,1,1,1,1,1,1,1,1,1,1,1

; Active working map buffer
mazeMap   BYTE MAZE_SIZE DUP(0)

; Level time limits in seconds: L1 = 60s, L2 = 40s, L3 = 30s
levelTimes DWORD 60, 40, 30

; -------------------------------------------------------------------------
; PLAYER, TIMER & GAME STATE
; -------------------------------------------------------------------------
currentLevel DWORD 1
playerRow    SDWORD 1
playerCol    SDWORD 1
playerDir    DWORD 0         ; 0 = East(>), 1 = South(v), 2 = West(<), 3 = North(^)
hasKey       DWORD 0
movesCount   DWORD 0
gameWon      DWORD 0
timeUpFlag   DWORD 0
needRedraw   DWORD 1

timeLeft     DWORD 60
lastTickMs   DWORD 0

keyRow       SDWORD 0
keyCol       SDWORD 0
exitRow      SDWORD 0
exitCol      SDWORD 0
hintActive   DWORD 0

; -------------------------------------------------------------------------
; RAYCASTING VARIABLES
; -------------------------------------------------------------------------
rayCol       DWORD 0
rayDist      DWORD 0
wallHeight   DWORD 0
wallTop      DWORD 0
wallBot      DWORD 0
shadeChar    BYTE 0DBh
shadeColor   DWORD white

; -------------------------------------------------------------------------
; UI BORDERS, TITLES & MESSAGES
; -------------------------------------------------------------------------
bannerTop    BYTE 0C9h, 58 DUP(0CDh), 0BBh, 0
bannerMid    BYTE 0BAh, "          MINI 3D MAZE ESCAPE  ::  TIMED EDITION          ", 0BAh, 0
bannerBot    BYTE 0C8h, 58 DUP(0CDh), 0BCh, 0

menuBoxTop   BYTE 0DAh, 42 DUP(0C4h), 0BFh, 0
menuOpt1     BYTE 0B3h, "   [1]  Start Escape (3 Timed Levels)     ", 0B3h, 0
menuOpt2     BYTE 0B3h, "   [2]  How to Play & Controls            ", 0B3h, 0
menuOpt3     BYTE 0B3h, "   [3]  Exit Game                         ", 0B3h, 0
menuBoxBot   BYTE 0C0h, 42 DUP(0C4h), 0D9h, 0
promptMsg    BYTE "Select an option (1-3): ", 0
badChoice    BYTE "Invalid input! Press any key to try again...", 0

helpTitle    BYTE "=== HOW TO PLAY & SURVIVAL GUIDE ===", 0
helpL1       BYTE "* Beat 3 levels before the countdown hits 00:00!", 0
helpL2       BYTE "    Level 1 = 60s  |  Level 2 = 40s  |  Level 3 = 30s", 0
helpL3       BYTE "* Move with W/S, turn with A/D, press H for a live compass hint.", 0
helpL4       BYTE "* Grab the golden Key (K) first, then enter the green Exit (E).", 0
anyKeyMsg    BYTE "Press any key to continue...", 0

hudBarTop    BYTE 0C9h, 66 DUP(0CDh), 0BBh, 0
hudBarBot    BYTE 0C8h, 66 DUP(0CDh), 0BCh, 0
lblLevel     BYTE "LVL: ", 0
lblOfMax     BYTE "/3", 0
lblTime      BYTE "TIME: ", 0
lblKeyYes    BYTE "KEY: COLLECTED", 0
lblKeyNo     BYTE "KEY: MISSING  ", 0
lblMoves     BYTE "MOVES: ", 0

viewTopBdr   BYTE 0DAh, 42 DUP(0C4h), 0BFh, 0
viewBotBdr   BYTE 0C0h, 42 DUP(0C4h), 0D9h, 0
viewTitle    BYTE " 3D FIRST-PERSON VIEW ", 0

mapHdrText   BYTE " 2D RADAR ", 0
mapTopBdr    BYTE 0DAh, 14 DUP(0C4h), 0BFh, 0
mapBotBdr    BYTE 0C0h, 14 DUP(0C4h), 0D9h, 0
legend1      BYTE "@ You  # Wall", 0
legend2      BYTE "K Key  E Exit", 0

ctrlBarText  BYTE "[W] Fwd  [S] Back  [A] Left  [D] Right  [H] Hint  [Q] Menu", 0

dirEastStr   BYTE "EAST (>)", 0
dirSouthStr  BYTE "SOUTH (v)", 0
dirWestStr   BYTE "WEST (<)", 0
dirNorthStr  BYTE "NORTH (^)", 0

hintPrefix   BYTE "HINT [Facing ", 0
hintMidKey   BYTE "]: Head ", 0
hintToKey    BYTE " toward the KEY (K)!       ", 0
hintToExit   BYTE " toward the EXIT (E)!      ", 0
hintBlank    BYTE 66 DUP(' '), 0

dirNStr      BYTE "NORTH", 0
dirSStr      BYTE "SOUTH", 0
dirEStr      BYTE "EAST", 0
dirWStr      BYTE "WEST", 0
dirDash      BYTE "-", 0

lvlClearMsg  BYTE "LEVEL COMPLETE! Press any key for the next level...", 0
timeUpTitle  BYTE "TIME'S UP! The maze sealed shut before you escaped.", 0
timeUpSub    BYTE "Press any key to return to the Main Menu...", 0
grandWin1    BYTE "VICTORY! You conquered all 3 levels in time!", 0
grandWin2    BYTE "Press any key to return to the Main Menu...", 0

.code
main PROC
    call Randomize
    INVOKE Support_ExternalMarker
    mov eax, SupportLinkSignature
    INVOKE Support_ResetDiagnostics

MainMenu:
    call Clrscr
    mov eax, lightCyan + (black * 16)
    call SetTextColor

    mov dh, 2
    mov dl, 10
    call Gotoxy
    mov edx, OFFSET bannerTop
    call WriteString

    mov dh, 3
    mov dl, 10
    call Gotoxy
    mov edx, OFFSET bannerMid
    call WriteString

    mov dh, 4
    mov dl, 10
    call Gotoxy
    mov edx, OFFSET bannerBot
    call WriteString

    mov eax, white + (black * 16)
    call SetTextColor

    mov dh, 7
    mov dl, 18
    call Gotoxy
    mov edx, OFFSET menuBoxTop
    call WriteString

    mov dh, 8
    mov dl, 18
    call Gotoxy
    mov edx, OFFSET menuOpt1
    call WriteString

    mov dh, 9
    mov dl, 18
    call Gotoxy
    mov edx, OFFSET menuOpt2
    call WriteString

    mov dh, 10
    mov dl, 18
    call Gotoxy
    mov edx, OFFSET menuOpt3
    call WriteString

    mov dh, 11
    mov dl, 18
    call Gotoxy
    mov edx, OFFSET menuBoxBot
    call WriteString

    mov eax, yellow + (black * 16)
    call SetTextColor
    mov dh, 14
    mov dl, 22
    call Gotoxy
    mov edx, OFFSET promptMsg
    call WriteString

    call ReadInt
    cmp eax, 1
    je StartNewCampaign
    cmp eax, 2
    je ShowHelp
    cmp eax, 3
    je ExitProgram

    mov eax, lightRed + (black * 16)
    call SetTextColor
    mov dh, 16
    mov dl, 18
    call Gotoxy
    mov edx, OFFSET badChoice
    call WriteString
    call ReadChar
    jmp MainMenu

ShowHelp:
    call Clrscr
    mov eax, yellow + (black * 16)
    call SetTextColor
    mov dh, 3
    mov dl, 8
    call Gotoxy
    mov edx, OFFSET helpTitle
    call WriteString

    mov eax, lightCyan + (black * 16)
    call SetTextColor
    mov dh, 5
    mov dl, 8
    call Gotoxy
    mov edx, OFFSET helpL1
    call WriteString

    mov eax, lightGreen + (black * 16)
    call SetTextColor
    mov dh, 6
    mov dl, 8
    call Gotoxy
    mov edx, OFFSET helpL2
    call WriteString

    mov eax, white + (black * 16)
    call SetTextColor
    mov dh, 8
    mov dl, 8
    call Gotoxy
    mov edx, OFFSET helpL3
    call WriteString

    mov dh, 9
    mov dl, 8
    call Gotoxy
    mov edx, OFFSET helpL4
    call WriteString

    mov eax, gray + (black * 16)
    call SetTextColor
    mov dh, 12
    mov dl, 8
    call Gotoxy
    mov edx, OFFSET anyKeyMsg
    call WriteString
    call ReadChar
    jmp MainMenu

StartNewCampaign:
    mov currentLevel, 1

InitLevel:
    call LoadLevelData
    call Clrscr
    mov needRedraw, 1
    call GetMseconds
    mov lastTickMs, eax

GameLoop:
    ; --- 1. Update Countdown Timer ---
    call GetMseconds
    mov ebx, eax
    sub ebx, lastTickMs
    cmp ebx, 1000
    jl CheckRender

    add lastTickMs, 1000
    cmp timeLeft, 0
    je TriggerTimeUp
    dec timeLeft
    call DrawTimerOnly
    cmp timeLeft, 0
    je TriggerTimeUp

CheckRender:
    cmp needRedraw, 1
    jne PollInput

    call DrawHUD
    call Draw3DView
    call DrawMinimap
    call DrawHintBar
    mov needRedraw, 0

    cmp gameWon, 1
    je LevelCompleted

PollInput:
    call ReadKey             ; Non-blocking key check (ZF=1 if no key pressed)
    jz IdleWait

    cmp al, 'w'
    je DoForward
    cmp al, 'W'
    je DoForward

    cmp al, 's'
    je DoBackward
    cmp al, 'S'
    je DoBackward

    cmp al, 'a'
    je DoTurnLeft
    cmp al, 'A'
    je DoTurnLeft

    cmp al, 'd'
    je DoTurnRight
    cmp al, 'D'
    je DoTurnRight

    cmp al, 'h'
    je DoHint
    cmp al, 'H'
    je DoHint

    cmp al, 'q'
    je MainMenu
    cmp al, 'Q'
    je MainMenu

    jmp GameLoop

IdleWait:
    mov eax, 25              ; Small delay prevents 100% CPU usage
    call Delay
    jmp GameLoop

DoForward:
    mov ebx, 1
    call MovePlayer
    mov needRedraw, 1
    jmp GameLoop

DoBackward:
    mov ebx, -1
    call MovePlayer
    mov needRedraw, 1
    jmp GameLoop

DoTurnLeft:
    dec playerDir
    and playerDir, 3
    mov needRedraw, 1
    jmp GameLoop

DoTurnRight:
    inc playerDir
    and playerDir, 3
    mov needRedraw, 1
    jmp GameLoop

DoHint:
    xor hintActive, 1        ; Toggle hint bar on/off
    mov needRedraw, 1
    jmp GameLoop

TriggerTimeUp:
    call Clrscr
    mov eax, lightRed + (black * 16)
    call SetTextColor
    mov dh, 8
    mov dl, 12
    call Gotoxy
    mov edx, OFFSET timeUpTitle
    call WriteString

    mov eax, white + (black * 16)
    call SetTextColor
    mov dh, 10
    mov dl, 16
    call Gotoxy
    mov edx, OFFSET timeUpSub
    call WriteString
    call ReadChar
    jmp MainMenu

LevelCompleted:
    mov eax, currentLevel
    cmp eax, MAX_LEVELS
    jge AllLevelsWon

    mov eax, lightGreen + (black * 16)
    call SetTextColor
    mov dh, 23
    mov dl, 10
    call Gotoxy
    mov edx, OFFSET lvlClearMsg
    call WriteString
    call ReadChar

    inc currentLevel
    jmp InitLevel

AllLevelsWon:
    call Clrscr
    mov eax, lightGreen + (black * 16)
    call SetTextColor
    mov dh, 8
    mov dl, 14
    call Gotoxy
    mov edx, OFFSET grandWin1
    call WriteString

    mov eax, yellow + (black * 16)
    call SetTextColor
    mov dh, 10
    mov dl, 15
    call Gotoxy
    mov edx, OFFSET grandWin2
    call WriteString
    call ReadChar
    jmp MainMenu

ExitProgram:
    exit
main ENDP

; -------------------------------------------------------------------------
; LoadLevelData: Copies selected level map, sets timer, locates Key & Exit
; -------------------------------------------------------------------------
LoadLevelData PROC USES eax ebx ecx esi edi
    mov playerRow, 1
    mov playerCol, 1
    mov playerDir, 0
    mov hasKey, 0
    mov movesCount, 0
    mov gameWon, 0
    mov hintActive, 0

    ; Load timer from levelTimes[currentLevel - 1]
    mov eax, currentLevel
    dec eax
    mov ebx, levelTimes[eax * 4]
    mov timeLeft, ebx

    ; Select source map pointer
    cmp currentLevel, 1
    je SelMap1
    cmp currentLevel, 2
    je SelMap2
    mov esi, OFFSET level3Map
    jmp CopyMapLoop

SelMap1:
    mov esi, OFFSET level1Map
    jmp CopyMapLoop
SelMap2:
    mov esi, OFFSET level2Map

CopyMapLoop:
    mov edi, OFFSET mazeMap
    mov ecx, MAZE_SIZE
    rep movsb

    ; Scan mazeMap to record Key (2) and Exit (3) coordinates for Hints
    xor esi, esi
ScanLoop:
    cmp esi, MAZE_SIZE
    jge DoneScan

    mov al, mazeMap[esi]
    cmp al, 2
    je FoundKeyPos
    cmp al, 3
    je FoundExitPos
    jmp NextScanCell

FoundKeyPos:
    mov eax, esi
    xor edx, edx
    mov ebx, MAZE_COLS
    div ebx
    mov keyRow, eax
    mov keyCol, edx
    jmp NextScanCell

FoundExitPos:
    mov eax, esi
    xor edx, edx
    mov ebx, MAZE_COLS
    div ebx
    mov exitRow, eax
    mov exitCol, edx

NextScanCell:
    inc esi
    jmp ScanLoop

DoneScan:
    ; Supplemental analysis is read-only with respect to the live maze and game state.
    ; It demonstrates additional COAL concepts without changing gameplay or display.
    INVOKE Support_RunAnalysis, ADDR mazeMap, ADDR levelTimes, currentLevel, timeLeft,  ADDR keyRow, ADDR keyCol, ADDR exitRow, ADDR exitCol
    ret
LoadLevelData ENDP

; -------------------------------------------------------------------------
; MovePlayer: EBX = +1 (forward) or -1 (backward)
; -------------------------------------------------------------------------
MovePlayer PROC USES eax ecx edx esi
    LOCAL dRow:SDWORD, dCol:SDWORD, newRow:SDWORD, newCol:SDWORD

    mov dRow, 0
    mov dCol, 0

    cmp playerDir, 0
    je M_East
    cmp playerDir, 1
    je M_South
    cmp playerDir, 2
    je M_West
    jmp M_North

M_East:
    mov dCol, 1
    jmp ApplyStep
M_South:
    mov dRow, 1
    jmp ApplyStep
M_West:
    mov dCol, -1
    jmp ApplyStep
M_North:
    mov dRow, -1

ApplyStep:
    mov eax, dRow
    imul eax, ebx
    add eax, playerRow
    mov newRow, eax

    mov eax, dCol
    imul eax, ebx
    add eax, playerCol
    mov newCol, eax

    cmp newRow, 0
    jl DoneMove
    cmp newRow, MAZE_ROWS
    jge DoneMove
    cmp newCol, 0
    jl DoneMove
    cmp newCol, MAZE_COLS
    jge DoneMove

    mov eax, newRow
    mov ecx, MAZE_COLS
    mul ecx
    add eax, newCol
    mov esi, eax

    mov dl, mazeMap[esi]
    cmp dl, 1
    je DoneMove

    mov eax, newRow
    mov playerRow, eax
    mov eax, newCol
    mov playerCol, eax
    inc movesCount

    cmp dl, 2
    jne CheckExit
    mov hasKey, 1
    mov mazeMap[esi], 0

CheckExit:
    cmp dl, 3
    jne DoneMove
    cmp hasKey, 1
    jne DoneMove
    mov gameWon, 1

DoneMove:
    ret
MovePlayer ENDP

; -------------------------------------------------------------------------
; DrawTimerOnly: Updates MM:SS countdown cleanly without flickering screen
; -------------------------------------------------------------------------
DrawTimerOnly PROC USES eax ebx edx
    mov dh, 1
    mov dl, 16
    call Gotoxy

    cmp timeLeft, 10
    jle TimerDanger
    mov eax, lightGreen + (black * 16)
    jmp PrintClock
TimerDanger:
    mov eax, lightRed + (black * 16)
PrintClock:
    call SetTextColor
    mov edx, OFFSET lblTime
    call WriteString

    ; Format seconds as MM:SS
    mov eax, timeLeft
    xor edx, edx
    mov ebx, 60
    div ebx                  ; EAX = minutes, EDX = seconds
    push edx

    cmp eax, 10
    jge PrintMin
    push eax
    mov al, '0'
    call WriteChar
    pop eax
PrintMin:
    call WriteDec

    mov al, ':'
    call WriteChar

    pop eax                  ; seconds
    cmp eax, 10
    jge PrintSec
    push eax
    mov al, '0'
    call WriteChar
    pop eax
PrintSec:
    call WriteDec

    mov al, ' '
    call WriteChar
    ret
DrawTimerOnly ENDP

; -------------------------------------------------------------------------
; DrawHUD: Draws top status box and bottom control legend
; -------------------------------------------------------------------------
DrawHUD PROC USES eax edx
    mov eax, lightCyan + (black * 16)
    call SetTextColor
    mov dh, 0
    mov dl, 2
    call Gotoxy
    mov edx, OFFSET hudBarTop
    call WriteString

    mov dh, 2
    mov dl, 2
    call Gotoxy
    mov edx, OFFSET hudBarBot
    call WriteString

    ; Level indicator
    mov eax, yellow + (black * 16)
    call SetTextColor
    mov dh, 1
    mov dl, 4
    call Gotoxy
    mov edx, OFFSET lblLevel
    call WriteString
    mov eax, currentLevel
    call WriteDec
    mov edx, OFFSET lblOfMax
    call WriteString

    ; Live Timer
    call DrawTimerOnly

    ; Key Status
    mov dh, 1
    mov dl, 31
    call Gotoxy
    cmp hasKey, 1
    je HudHasKey
    mov eax, lightRed + (black * 16)
    call SetTextColor
    mov edx, OFFSET lblKeyNo
    jmp PrintHudKey
HudHasKey:
    mov eax, lightGreen + (black * 16)
    call SetTextColor
    mov edx, OFFSET lblKeyYes
PrintHudKey:
    call WriteString

    ; Moves Count
    mov eax, white + (black * 16)
    call SetTextColor
    mov dh, 1
    mov dl, 49
    call Gotoxy
    mov edx, OFFSET lblMoves
    call WriteString
    mov eax, movesCount
    call WriteDec

    ; Bottom Controls
    mov eax, lightCyan + (black * 16)
    call SetTextColor
    mov dh, 21
    mov dl, 4
    call Gotoxy
    mov edx, OFFSET ctrlBarText
    call WriteString
    ret
DrawHUD ENDP

; -------------------------------------------------------------------------
; DrawHintBar: Displays compass direction and vector to Key or Exit
; -------------------------------------------------------------------------
DrawHintBar PROC USES eax ebx edx
    LOCAL targetR:SDWORD, targetC:SDWORD

    mov dh, 22
    mov dl, 2
    call Gotoxy
    mov eax, white + (black * 16)
    call SetTextColor
    mov edx, OFFSET hintBlank
    call WriteString

    cmp hintActive, 1
    jne DoneHintBar

    mov dh, 22
    mov dl, 4
    call Gotoxy
    mov eax, yellow + (black * 16)
    call SetTextColor
    mov edx, OFFSET hintPrefix
    call WriteString

    ; Current facing label
    cmp playerDir, 0
    je F_East
    cmp playerDir, 1
    je F_South
    cmp playerDir, 2
    je F_West
    mov edx, OFFSET dirNorthStr
    jmp PrintFacing
F_East:
    mov edx, OFFSET dirEastStr
    jmp PrintFacing
F_South:
    mov edx, OFFSET dirSouthStr
    jmp PrintFacing
F_West:
    mov edx, OFFSET dirWestStr
PrintFacing:
    call WriteString

    mov edx, OFFSET hintMidKey
    call WriteString

    ; Pick target: Key if hasKey == 0, else Exit
    cmp hasKey, 0
    jne TargetIsExit
    mov eax, keyRow
    mov targetR, eax
    mov eax, keyCol
    mov targetC, eax
    jmp CalcCompass

TargetIsExit:
    mov eax, exitRow
    mov targetR, eax
    mov eax, exitCol
    mov targetC, eax

CalcCompass:
    mov eax, lightGreen + (black * 16)
    call SetTextColor

    xor ebx, ebx             ; EBX = 1 if N/S printed
    mov eax, targetR
    cmp eax, playerRow
    je CheckEW
    jl NeedNorth
    mov edx, OFFSET dirSStr
    call WriteString
    mov ebx, 1
    jmp CheckEW
NeedNorth:
    mov edx, OFFSET dirNStr
    call WriteString
    mov ebx, 1

CheckEW:
    mov eax, targetC
    cmp eax, playerCol
    je FinishHintText
    cmp ebx, 1
    jne SkipDash
    mov edx, OFFSET dirDash
    call WriteString
SkipDash:
    mov eax, targetC
    cmp eax, playerCol
    jl NeedWest
    mov edx, OFFSET dirEStr
    call WriteString
    jmp FinishHintText
NeedWest:
    mov edx, OFFSET dirWStr
    call WriteString

FinishHintText:
    mov eax, yellow + (black * 16)
    call SetTextColor
    cmp hasKey, 0
    jne PrintExitSuffix
    mov edx, OFFSET hintToKey
    call WriteString
    jmp DoneHintBar
PrintExitSuffix:
    mov edx, OFFSET hintToExit
    call WriteString

DoneHintBar:
    ret
DrawHintBar ENDP

; -------------------------------------------------------------------------
; Draw3DView: Framed pseudo-3D raycaster with distance shading
; -------------------------------------------------------------------------
Draw3DView PROC USES eax ebx ecx edx esi edi
    LOCAL fRow:SDWORD, fCol:SDWORD
    LOCAL rRow:SDWORD, rCol:SDWORD
    LOCAL curR:SDWORD, curC:SDWORD
    LOCAL side:SDWORD, lateral:SDWORD
    LOCAL distLocal:SDWORD, rowLoop:DWORD

    ; Draw viewport frame
    mov eax, gray + (black * 16)
    call SetTextColor
    mov dh, 3
    mov dl, 2
    call Gotoxy
    mov edx, OFFSET viewTopBdr
    call WriteString

    mov eax, lightCyan + (black * 16)
    call SetTextColor
    mov dh, 3
    mov dl, 12
    call Gotoxy
    mov edx, OFFSET viewTitle
    call WriteString

    mov eax, gray + (black * 16)
    call SetTextColor
    mov dh, 20
    mov dl, 2
    call Gotoxy
    mov edx, OFFSET viewBotBdr
    call WriteString

    ; Forward and screen-right vectors depend on player direction.
    ; A fan of 42 rays creates perspective across the whole screen.
    cmp playerDir, 0
    je ViewEast
    cmp playerDir, 1
    je ViewSouth
    cmp playerDir, 2
    je ViewWest

    ; North
    mov fRow, -1
    mov fCol, 0
    mov rRow, 0
    mov rCol, 1
    jmp VectorsReady
ViewEast:
    mov fRow, 0
    mov fCol, 1
    mov rRow, 1
    mov rCol, 0
    jmp VectorsReady
ViewSouth:
    mov fRow, 1
    mov fCol, 0
    mov rRow, 0
    mov rCol, -1
    jmp VectorsReady
ViewWest:
    mov fRow, 0
    mov fCol, -1
    mov rRow, -1
    mov rCol, 0

VectorsReady:
    mov rayCol, 0

RayColumnLoop:
    mov eax, rayCol
    cmp eax, VIEW_COLS
    jge Done3D

    ; side ranges from -21 to +20; farther rays spread wider.
    mov eax, rayCol
    sub eax, 21
    mov side, eax
    mov distLocal, 1

CastRayLoop:
    ; lateral offset = side * distance / 20
    mov eax, side
    imul eax, distLocal
    cdq
    mov ecx, 20
    idiv ecx
    mov lateral, eax

    ; cell row = player row + forward row * distance + right row * lateral
    mov eax, fRow
    imul eax, distLocal
    mov ebx, rRow
    imul ebx, lateral
    add eax, ebx
    add eax, playerRow
    mov curR, eax

    ; cell col = player col + forward col * distance + right col * lateral
    mov eax, fCol
    imul eax, distLocal
    mov ebx, rCol
    imul ebx, lateral
    add eax, ebx
    add eax, playerCol
    mov curC, eax

    cmp curR, 0
    jl RayHitWall
    cmp curR, MAZE_ROWS
    jge RayHitWall
    cmp curC, 0
    jl RayHitWall
    cmp curC, MAZE_COLS
    jge RayHitWall

    mov eax, curR
    imul eax, MAZE_COLS
    add eax, curC
    mov esi, eax
    mov al, mazeMap[esi]

    cmp al, 1
    je RayHitWall
    cmp al, 2
    je RayHitKey
    cmp al, 3
    je RayHitExit

    inc distLocal
    cmp distLocal, 10
    jle CastRayLoop

    ; Open view at maximum distance
    mov rayDist, 10
    mov shadeChar, 0B0h
    mov shadeColor, gray + (black * 16)
    jmp RenderRayColumn

RayHitKey:
    mov eax, distLocal
    mov rayDist, eax
    mov shadeChar, 'K'
    mov shadeColor, yellow + (black * 16)
    jmp RenderRayColumn

RayHitExit:
    mov eax, distLocal
    mov rayDist, eax
    mov shadeChar, 'E'
    mov shadeColor, lightGreen + (black * 16)
    jmp RenderRayColumn

RayHitWall:
    mov eax, distLocal
    mov rayDist, eax
    cmp distLocal, 2
    jle WallNear
    cmp distLocal, 4
    jle WallMedium
    mov shadeChar, 0B0h
    mov shadeColor, gray + (black * 16)
    jmp RenderRayColumn
WallMedium:
    mov shadeChar, 0B1h
    mov shadeColor, gray + (black * 16)
    jmp RenderRayColumn
WallNear:
    mov shadeChar, 0DBh
    mov shadeColor, white + (black * 16)

RenderRayColumn:
    ; Wall height shrinks with distance, producing perspective.
    mov eax, VIEW_HEIGHT
    mov ecx, rayDist
    cmp ecx, 1
    jge HeightDiv
    mov ecx, 1
HeightDiv:
    xor edx, edx
    div ecx
    cmp eax, 2
    jge HeightMinimumOk
    mov eax, 2
HeightMinimumOk:
    mov wallHeight, eax
    shr eax, 1
    mov ebx, 11
    sub ebx, eax
    mov wallTop, ebx
    mov ecx, 11
    add ecx, eax
    mov wallBot, ecx

    mov rowLoop, 4
RenderRows:
    cmp rowLoop, 19
    jg NextRayColumn

    mov dh, BYTE PTR rowLoop
    mov dl, BYTE PTR rayCol
    add dl, 3
    call Gotoxy

    mov eax, rowLoop
    cmp eax, wallTop
    jl RenderCeiling
    cmp eax, wallBot
    jg RenderFloor

    mov eax, shadeColor
    call SetTextColor
    mov al, shadeChar
    call WriteChar
    jmp NextRenderRow

RenderCeiling:
    mov eax, blue + (black * 16)
    call SetTextColor
    mov al, ' '
    call WriteChar
    jmp NextRenderRow

RenderFloor:
    mov eax, gray + (black * 16)
    call SetTextColor
    mov al, 0B0h
    call WriteChar

NextRenderRow:
    inc rowLoop
    jmp RenderRows

NextRayColumn:
    inc rayCol
    jmp RayColumnLoop

Done3D:
    ; Side borders
    mov eax, gray + (black * 16)
    call SetTextColor
    mov rowLoop, 4
SideBorderLoop:
    cmp rowLoop, 19
    jg EndViewFrame
    mov dh, BYTE PTR rowLoop
    mov dl, 2
    call Gotoxy
    mov al, 0B3h
    call WriteChar

    mov dh, BYTE PTR rowLoop
    mov dl, 45
    call Gotoxy
    mov al, 0B3h
    call WriteChar
    inc rowLoop
    jmp SideBorderLoop

EndViewFrame:
    ret
Draw3DView ENDP

; -------------------------------------------------------------------------
; DrawMinimap: Bordered 12x12 radar with directional player icon
; -------------------------------------------------------------------------
DrawMinimap PROC USES eax ebx ecx edx esi
    LOCAL rIdx:DWORD, cIdx:DWORD

    mov eax, gray + (black * 16)
    call SetTextColor
    mov dh, 3
    mov dl, 50
    call Gotoxy
    mov edx, OFFSET mapTopBdr
    call WriteString

    mov eax, yellow + (black * 16)
    call SetTextColor
    mov dh, 3
    mov dl, 53
    call Gotoxy
    mov edx, OFFSET mapHdrText
    call WriteString

    mov rIdx, 0
MapRowLoop:
    mov eax, rIdx
    cmp eax, MAZE_ROWS
    jge FinishMapFrame

    ; Left radar border
    mov eax, gray + (black * 16)
    call SetTextColor
    mov dh, BYTE PTR rIdx
    add dh, 4
    mov dl, 50
    call Gotoxy
    mov al, 0B3h
    call WriteChar

    mov cIdx, 0
MapColLoop:
    mov eax, cIdx
    cmp eax, MAZE_COLS
    jge RightMapBorder

    mov dh, BYTE PTR rIdx
    add dh, 4
    mov dl, BYTE PTR cIdx
    add dl, 52
    call Gotoxy

    mov eax, rIdx
    cmp eax, playerRow
    jne ShowMazeCell
    mov eax, cIdx
    cmp eax, playerCol
    jne ShowMazeCell

    ; Draw directional arrow for player
    mov eax, lightMagenta + (black * 16)
    call SetTextColor
    cmp playerDir, 0
    je P_East
    cmp playerDir, 1
    je P_South
    cmp playerDir, 2
    je P_West
    mov al, '^'
    jmp WritePlayerIcon
P_East:
    mov al, '>'
    jmp WritePlayerIcon
P_South:
    mov al, 'v'
    jmp WritePlayerIcon
P_West:
    mov al, '<'
WritePlayerIcon:
    call WriteChar
    jmp NextMapCol

ShowMazeCell:
    mov eax, rIdx
    mov ecx, MAZE_COLS
    mul ecx
    add eax, cIdx
    mov bl, mazeMap[eax]

    cmp bl, 1
    je DrawWallCell
    cmp bl, 2
    je DrawKeyCell
    cmp bl, 3
    je DrawExitCell

    mov eax, gray + (black * 16)
    call SetTextColor
    mov al, '.'
    call WriteChar
    jmp NextMapCol

DrawWallCell:
    mov eax, lightCyan + (black * 16)
    call SetTextColor
    mov al, 0DBh
    call WriteChar
    jmp NextMapCol

DrawKeyCell:
    mov eax, yellow + (black * 16)
    call SetTextColor
    mov al, 'K'
    call WriteChar
    jmp NextMapCol

DrawExitCell:
    mov eax, lightGreen + (black * 16)
    call SetTextColor
    mov al, 'E'
    call WriteChar

NextMapCol:
    inc cIdx
    jmp MapColLoop

RightMapBorder:
    mov eax, gray + (black * 16)
    call SetTextColor
    mov dh, BYTE PTR rIdx
    add dh, 4
    mov dl, 65
    call Gotoxy
    mov al, 0B3h
    call WriteChar

    inc rIdx
    jmp MapRowLoop

FinishMapFrame:
    mov eax, gray + (black * 16)
    call SetTextColor
    mov dh, 16
    mov dl, 50
    call Gotoxy
    mov edx, OFFSET mapBotBdr
    call WriteString

    mov eax, white + (black * 16)
    call SetTextColor
    mov dh, 18
    mov dl, 51
    call Gotoxy
    mov edx, OFFSET legend1
    call WriteString

    mov dh, 19
    mov dl, 51
    call Gotoxy
    mov edx, OFFSET legend2
    call WriteString
    ret
DrawMinimap ENDP

END main
