; ============================================================================
; MazeSupport.asm
; Supplemental MASM32/Irvine32 module for Mini 3D Maze Escape.
;
; IMPORTANT:
; - This module is deliberately separate from the existing game procedures.
; - It analyzes copies/scratch data only; it does not modify mazeMap, player
;   position, timer, controls, level rules, or the text drawn by the game.
; - The Win32 NUL-device probe does not create a persistent file.
; ============================================================================

.386
.model flat, stdcall

INCLUDE Irvine32.inc
INCLUDE MazeSupport.inc

includelib kernel32.lib
includelib user32.lib

; SmallWin.inc used by Irvine32 provides the other listed Win32 prototypes.
GetAsyncKeyState PROTO, nVirtKey:DWORD

PUBLIC Support_ExternalMarker
PUBLIC SupportLinkSignature
PUBLIC Support_ResetDiagnostics
PUBLIC Support_RunAnalysis
PUBLIC Support_FloodFillRecursive
PUBLIC Support_BreadthFirstSearch
PUBLIC Support_DepthFirstSearch
PUBLIC Support_BacktrackingSearch
PUBLIC Support_RecursiveBinarySearch
PUBLIC Support_LCGNext
PUBLIC Support_ReadConsoleInputSample
PUBLIC Support_FileIoProbe
PUBLIC Support_EnterLeaveDemo

.data
SupportLinkSignature DWORD 1

; Row-major 12x12 numeric scratch grid and 12x12 fixed-width string grid.
supportNumericGrid   BYTE SUPPORT_ROWS DUP (SUPPORT_COLS DUP (0))
supportStringGrid    BYTE SUPPORT_ROWS DUP (SUPPORT_COLS DUP (SUPPORT_CELL_WIDTH DUP (' ')))

; Scratch copies and graph workspaces. These never replace the game's live map.
supportMapCopy       BYTE SUPPORT_CELLS DUP (0)
supportVisited       BYTE SUPPORT_CELLS DUP (0)
supportQueue         DWORD SUPPORT_CELLS DUP (0)
supportStack         DWORD SUPPORT_CELLS DUP (0)
supportDistances     DWORD SUPPORT_CELLS DUP (0)
supportSortedTimes   DWORD SUPPORT_LEVELS DUP (0)

; Requirement demonstration: structures, a union, and an array of structures.
supportLevelRecords  LEVEL_RESULT SUPPORT_LEVELS DUP (<>)
supportCellOverlay   CELL_OVERLAY <>

; Scratch values for instruction/algorithm demonstrations.
supportReachable    DWORD 0
supportKeyExitDist   SDWORD -1
supportDfsFound      DWORD 0
supportBacktrackFound DWORD 0
supportSearchIndex   SDWORD -1
supportFeatureFlags  DWORD 0
supportPathFlag      BYTE 0
supportBitFlag       BYTE 0
supportCompareFlag   BYTE 0
supportSortedFound   BYTE 0
supportDiagnosticBuild BYTE 0
supportLcgValue      DWORD 0
supportLCGSeed       DWORD 13579BDFh
supportTickValue     DWORD 0
supportStdOut        DWORD 0
supportStdIn         DWORD 0
supportCursorTopLeft COORD <0,0>
supportFileHandle    DWORD 0
supportBytesWritten  DWORD 0
supportBytesRead     DWORD 0
supportInputCount    DWORD 0
supportReadCount     DWORD 0
supportWriteCount    DWORD 0
supportInputRecord   INPUT_RECORD <>
supportNullName      BYTE "NUL",0
supportProbeByte     BYTE 5Ah
supportReadByte      BYTE 0

; FPU scratch: a harmless 3D projection scale calibration (1.0 + 0.5) * 1.0.
supportFpuOne        REAL4 1.0
supportFpuHalf       REAL4 0.5
supportFpuResult     REAL4 0.0
supportFpuDiscard    REAL4 0.0

.code

; A separate external symbol makes the PUBLIC/EXTERN multi-module linkage
; explicit. It intentionally has no visible/gameplay side effect.
Support_ExternalMarker PROC
    ret
Support_ExternalMarker ENDP

; Called once at startup. It obtains safe OS values and performs a temporary
; NUL-device I/O probe. No game state or visible console text is changed.
Support_ResetDiagnostics PROC USES eax edx
    INVOKE GetStdHandle, STD_OUTPUT_HANDLE
    mov supportStdOut, eax

    INVOKE GetStdHandle, STD_INPUT_HANDLE
    mov supportStdIn, eax

    INVOKE GetTickCount
    mov supportTickValue, eax
    mov supportLCGSeed, eax

    ; Non-blocking keyboard-state sample. The result is discarded; it does not
    ; consume or alter the W/S/A/D/Q input handled by the original game loop.
    INVOKE GetAsyncKeyState, 10h

    ; Reposition the cursor to (0,0) before the original menu's Clrscr call.
    ; Each level also clears the screen immediately after LoadLevelData.
    cmp supportStdOut, 0
    je NoCursorMove
    INVOKE SetConsoleCursorPosition, supportStdOut, supportCursorTopLeft
NoCursorMove:
    call Support_LCGNext
    mov supportLcgValue, eax

    ; Exercise the Irvine32 RandomRange routine without using its result.
    mov eax, 100
    call RandomRange

    call Support_FileIoProbe
    ret
Support_ResetDiagnostics ENDP

; ---------------------------------------------------------------------------
; Support_RunAnalysis
; Called from LoadLevelData after the existing key/exit scan.
; Every algorithm uses a private copy or scratch arrays. EAX result values are
; retained only as analysis metadata and are not used by game decisions.
; ---------------------------------------------------------------------------
Support_RunAnalysis PROC USES eax ebx ecx edx esi edi,  pMap:PTR BYTE, pTimes:PTR DWORD, levelNo:DWORD, secondsLeft:DWORD,  pKeyRow:PTR SDWORD, pKeyCol:PTR SDWORD, pExitRow:PTR SDWORD, pExitCol:PTR SDWORD
    LOCAL startIndex:DWORD
    LOCAL keyIndex:DWORD
    LOCAL exitIndex:DWORD
    LOCAL levelLimit:DWORD

    ; Preserve the active maze in two scratch representations.
    mov esi, pMap
    lea edi, supportMapCopy
    mov ecx, SUPPORT_CELLS
    cld
    rep movsb

    mov esi, pMap
    lea edi, supportNumericGrid
    mov ecx, SUPPORT_CELLS
    cld
    rep movsb

    ; Build one four-character string for each numeric cell. The base + index*4
    ; addressing demonstrates a 2D row-major array of fixed-width strings.
    mov esi, 0
    mov ecx, SUPPORT_CELLS
    jecxz StringGridDone
BuildStringGridLoop:
    mov ebx, pMap
    mov al, BYTE PTR [ebx+esi]
    lea edi, supportStringGrid
    cmp al, 1
    je LabelWall
    cmp al, 2
    je LabelKey
    cmp al, 3
    je LabelExit
    STORE_CELL_LABEL edi, esi, 48544150h       ; "PATH"
    jmp NextStringCell
LabelWall:
    STORE_CELL_LABEL edi, esi, 4C4C4157h       ; "WALL"
    jmp NextStringCell
LabelKey:
    STORE_CELL_LABEL edi, esi, 2059454Bh       ; "KEY "
    jmp NextStringCell
LabelExit:
    STORE_CELL_LABEL edi, esi, 54495845h       ; "EXIT"
NextStringCell:
    inc esi
    loop BuildStringGridLoop
StringGridDone:

    ; LODSB scan of the original map.
    mov esi, pMap
    mov ecx, SUPPORT_CELLS
    cld
ScanMapWithLodsb:
    lodsb
    cmp al, 2
    je FoundKeyByte
    cmp al, 3
    je FoundExitByte
    loop ScanMapWithLodsb
    jmp StringOpsDone
FoundKeyByte:
    ; Store a small flag in the union scratch area.
    mov supportCellOverlay.coByte, al
    loop ScanMapWithLodsb
    jmp StringOpsDone
FoundExitByte:
    mov supportCellOverlay.coWord, 3
    loop ScanMapWithLodsb
StringOpsDone:

    ; SCASB search for the key marker in the original map.
    mov edi, pMap
    mov ecx, SUPPORT_CELLS
    mov al, 2
    cld
    repne scasb
    setz supportPathFlag

    ; CMPSB verifies that the read-only analysis copy matches the live map.
    mov esi, pMap
    lea edi, supportMapCopy
    mov ecx, SUPPORT_CELLS
    cld
    repe cmpsb
    setz supportCompareFlag

    ; Bit test/set plus logical and rotate/shift instructions on scratch only.
    mov supportFeatureFlags, 0
    bts supportFeatureFlags, 0
    bt supportFeatureFlags, 0
    setc supportBitFlag
    mov eax, supportFeatureFlags
    test eax, 1
    jz BitFlagClear
    or eax, 2
BitFlagClear:
    and eax, 0FFh
    mov al, 81h
    shl al, 1
    shr al, 1
    rol al, 1
    ror al, 1
    stc
    rcl al, 1
    clc
    rcr al, 1
    mov supportCellOverlay.coByte, al

    ; SETcc and CMOVcc examples: retain only scratch flags/results.
    mov eax, secondsLeft
    mov edx, 0
    cmp eax, edx
    setg supportCompareFlag
    cmovg edx, eax

    ; Recursive flood fill on a private map copy, starting at the original
    ; starting cell (1,1). It counts reachable non-wall cells only.
    CLEAR_BYTE_ARRAY supportVisited, SUPPORT_CELLS
    INVOKE Support_FloodFillRecursive, ADDR supportMapCopy, 1, 1
    mov supportReachable, eax

    ; Convert key and exit row/column pairs to row-major indexes for BFS and DFS.
    mov eax, pKeyRow
    mov eax, DWORD PTR [eax]
    imul eax, SUPPORT_COLS
    mov edx, pKeyCol
    add eax, DWORD PTR [edx]
    mov keyIndex, eax

    mov eax, pExitRow
    mov eax, DWORD PTR [eax]
    imul eax, SUPPORT_COLS
    mov edx, pExitCol
    add eax, DWORD PTR [edx]
    mov exitIndex, eax

    mov eax, SUPPORT_COLS
    add eax, 1
    mov startIndex, eax

    INVOKE Support_BreadthFirstSearch, ADDR supportMapCopy, keyIndex, exitIndex
    mov supportKeyExitDist, eax

    INVOKE Support_DepthFirstSearch, ADDR supportMapCopy, startIndex, exitIndex
    mov supportDfsFound, eax

    ; Recursive backtracking solver from the original player start to the exit.
    CLEAR_BYTE_ARRAY supportVisited, SUPPORT_CELLS
    INVOKE Support_BacktrackingSearch, ADDR supportMapCopy, 1, 1, exitIndex
    mov supportBacktrackFound, eax

    ; Copy and sort the level-time limits, then use recursive binary search.
    mov esi, pTimes
    lea edi, supportSortedTimes
    mov ecx, SUPPORT_LEVELS
    cld
    rep movsd
    call Support_SortThreeTimes

    mov eax, levelNo
    dec eax
    mov esi, pTimes
    mov ebx, DWORD PTR [esi+eax*4]
    mov levelLimit, ebx
    INVOKE Support_RecursiveBinarySearch, ADDR supportSortedTimes, 0, SUPPORT_LEVELS-1, ebx
    cmp eax, -1
    sete supportSortedFound

    ; FPU requirement: harmless projection-scale calculation. The result is
    ; stored for analysis and is not used to draw or move the player.
    fld supportFpuOne
    fld supportFpuHalf
    fadd st(0), st(1)
    fmul st(0), st(1)
    fstp supportFpuResult
    fstp supportFpuDiscard

    ; LCG generator runs beside the original Randomize call and does not feed
    ; any random value into the fixed maze/gameplay.
    call Support_LCGNext
    mov supportLcgValue, eax

    ; Demonstrate ENTER/LEAVE using a separate nested stack frame.
    call Support_EnterLeaveDemo

    ; Conditional assembly: compile the diagnostic marker in/out without
    ; changing any game-facing branch or output.
IF SUPPORT_DIAGNOSTICS EQ 1
    mov supportDiagnosticBuild, 1
ELSE
    mov supportDiagnosticBuild, 0
ENDIF

    ; Populate the array of structures for the active level.
    mov eax, levelNo
    dec eax
    imul eax, SIZEOF LEVEL_RESULT
    lea edi, supportLevelRecords
    add edi, eax
    mov eax, levelNo
    mov [edi].LEVEL_RESULT.lrLevel, eax
    mov eax, levelLimit
    mov [edi].LEVEL_RESULT.lrTimeLimit, eax
    mov eax, secondsLeft
    mov [edi].LEVEL_RESULT.lrTimeLeft, eax
    mov [edi].LEVEL_RESULT.lrMoves, 0
    mov eax, supportReachable
    mov [edi].LEVEL_RESULT.lrReachable, eax
    mov eax, supportKeyExitDist
    mov [edi].LEVEL_RESULT.lrKeyToExit, eax

    ; Keep a scratch value with LEA and the union overlay.
    lea esi, supportNumericGrid
    mov al, BYTE PTR [esi]
    mov supportCellOverlay.coByte, al

    ret
Support_RunAnalysis ENDP

; ---------------------------------------------------------------------------
; Recursive flood fill. Map values are read-only; supportVisited is the only
; array modified. Returns the number of reachable cells in EAX.
; ---------------------------------------------------------------------------
Support_FloodFillRecursive PROC USES ebx ecx edx esi edi,  pMap:PTR BYTE, rowNo:SDWORD, colNo:SDWORD
    LOCAL cellIndex:DWORD
    LOCAL totalCount:DWORD

    cmp rowNo, 0
    jl FloodReturnZero
    cmp rowNo, SUPPORT_ROWS
    jge FloodReturnZero
    cmp colNo, 0
    jl FloodReturnZero
    cmp colNo, SUPPORT_COLS
    jge FloodReturnZero

    mov eax, rowNo
    imul eax, SUPPORT_COLS
    add eax, colNo
    mov cellIndex, eax
    cmp BYTE PTR supportVisited[eax], 0
    jne FloodReturnZero

    mov edx, pMap
    cmp BYTE PTR [edx+eax], 1
    je FloodReturnZero

    mov BYTE PTR supportVisited[eax], 1
    mov totalCount, 1

    mov eax, rowNo
    dec eax
    INVOKE Support_FloodFillRecursive, pMap, eax, colNo
    add totalCount, eax

    mov eax, rowNo
    inc eax
    INVOKE Support_FloodFillRecursive, pMap, eax, colNo
    add totalCount, eax

    mov eax, colNo
    dec eax
    INVOKE Support_FloodFillRecursive, pMap, rowNo, eax
    add totalCount, eax

    mov eax, colNo
    inc eax
    INVOKE Support_FloodFillRecursive, pMap, rowNo, eax
    add totalCount, eax

    mov eax, totalCount
    ret

FloodReturnZero:
    xor eax, eax
    ret
Support_FloodFillRecursive ENDP

; ---------------------------------------------------------------------------
; Breadth-first search with an explicit queue. Returns distance to target or
; -1 when unreachable. Input map is read-only.
; ---------------------------------------------------------------------------
Support_BreadthFirstSearch PROC USES ebx ecx edx esi edi,  pMap:PTR BYTE, startIndex:DWORD, targetIndex:DWORD
    LOCAL headIndex:DWORD
    LOCAL tailIndex:DWORD

    CLEAR_BYTE_ARRAY supportVisited, SUPPORT_CELLS
    mov ecx, SUPPORT_CELLS
    lea edi, supportDistances
    xor eax, eax
    rep stosd

    mov eax, startIndex
    cmp eax, SUPPORT_CELLS
    jae BfsNotFound
    mov BYTE PTR supportVisited[eax], 1
    mov supportQueue[0], eax
    mov headIndex, 0
    mov tailIndex, 1

BfsLoop:
    mov eax, headIndex
    cmp eax, tailIndex
    jge BfsNotFound
    mov esi, supportQueue[eax*4]
    inc headIndex

    cmp esi, targetIndex
    je BfsFound

    ; North neighbor.
    cmp esi, SUPPORT_COLS
    jb BfsTrySouth
    mov eax, esi
    sub eax, SUPPORT_COLS
    call BfsEnqueueNeighbor

BfsTrySouth:
    cmp esi, SUPPORT_CELLS-SUPPORT_COLS
    jae BfsTryWest
    mov eax, esi
    add eax, SUPPORT_COLS
    call BfsEnqueueNeighbor

BfsTryWest:
    mov eax, esi
    xor edx, edx
    mov ebx, SUPPORT_COLS
    div ebx
    cmp edx, 0
    je BfsTryEast
    mov eax, esi
    dec eax
    call BfsEnqueueNeighbor

BfsTryEast:
    mov eax, esi
    xor edx, edx
    mov ebx, SUPPORT_COLS
    div ebx
    cmp edx, SUPPORT_COLS-1
    je BfsLoop
    mov eax, esi
    inc eax
    call BfsEnqueueNeighbor
    jmp BfsLoop

BfsEnqueueNeighbor:
    push eax
    mov edx, pMap
    cmp BYTE PTR [edx+eax], 1
    je BfsEnqueueDone
    cmp BYTE PTR supportVisited[eax], 0
    jne BfsEnqueueDone
    mov BYTE PTR supportVisited[eax], 1
    mov ebx, supportDistances[esi*4]
    inc ebx
    mov supportDistances[eax*4], ebx
    mov ecx, tailIndex
    mov supportQueue[ecx*4], eax
    inc tailIndex
BfsEnqueueDone:
    pop eax
    ret

BfsFound:
    mov eax, supportDistances[esi*4]
    ret
BfsNotFound:
    mov eax, -1
    ret
Support_BreadthFirstSearch ENDP

; ---------------------------------------------------------------------------
; Depth-first search with an explicit stack. Returns 1 if target is reachable.
; ---------------------------------------------------------------------------
Support_DepthFirstSearch PROC USES ebx ecx edx esi edi,  pMap:PTR BYTE, startIndex:DWORD, targetIndex:DWORD
    LOCAL stackTop:DWORD
    LOCAL candidateIndex:DWORD

    CLEAR_BYTE_ARRAY supportVisited, SUPPORT_CELLS
    mov eax, startIndex
    cmp eax, SUPPORT_CELLS
    jae DfsNotFound
    mov BYTE PTR supportVisited[eax], 1
    mov supportStack[0], eax
    mov stackTop, 1

DfsLoop:
    cmp stackTop, 0
    je DfsNotFound
    dec stackTop
    mov eax, stackTop
    mov esi, supportStack[eax*4]
    cmp esi, targetIndex
    je DfsFound

    ; Push all valid four-way neighbors, marking them when pushed so the
    ; bounded 144-entry stack cannot overflow with duplicate cells.
    cmp esi, SUPPORT_COLS
    jb DfsTrySouth
    mov eax, esi
    sub eax, SUPPORT_COLS
    call DfsPushCandidate
DfsTrySouth:
    cmp esi, SUPPORT_CELLS-SUPPORT_COLS
    jae DfsTryWest
    mov eax, esi
    add eax, SUPPORT_COLS
    call DfsPushCandidate
DfsTryWest:
    mov eax, esi
    xor edx, edx
    mov ebx, SUPPORT_COLS
    div ebx
    cmp edx, 0
    je DfsTryEast
    mov eax, esi
    dec eax
    call DfsPushCandidate
DfsTryEast:
    mov eax, esi
    xor edx, edx
    mov ebx, SUPPORT_COLS
    div ebx
    cmp edx, SUPPORT_COLS-1
    je DfsLoop
    mov eax, esi
    inc eax
    call DfsPushCandidate
    jmp DfsLoop

DfsPushCandidate:
    push eax
    mov edx, pMap
    cmp BYTE PTR [edx+eax], 1
    je DfsPushDone
    cmp BYTE PTR supportVisited[eax], 0
    jne DfsPushDone
    mov BYTE PTR supportVisited[eax], 1
    mov ecx, stackTop
    mov supportStack[ecx*4], eax
    inc stackTop
DfsPushDone:
    pop eax
    ret

DfsFound:
    mov eax, 1
    ret
DfsNotFound:
    xor eax, eax
    ret
Support_DepthFirstSearch ENDP

; ---------------------------------------------------------------------------
; Recursive backtracking path search. It marks a candidate cell, explores
; neighbors, and unmarks the cell when that branch cannot reach the target.
; It operates on the private supportVisited array and never changes the game.
; ---------------------------------------------------------------------------
Support_BacktrackingSearch PROC USES ebx ecx edx esi edi, pMap:PTR BYTE, rowNo:SDWORD, colNo:SDWORD, targetIndex:DWORD
    LOCAL cellIndex:DWORD

    cmp rowNo, 0
    jl BacktrackFail
    cmp rowNo, SUPPORT_ROWS
    jge BacktrackFail
    cmp colNo, 0
    jl BacktrackFail
    cmp colNo, SUPPORT_COLS
    jge BacktrackFail

    mov eax, rowNo
    imul eax, SUPPORT_COLS
    add eax, colNo
    mov cellIndex, eax
    cmp BYTE PTR supportVisited[eax], 0
    jne BacktrackFail

    mov edx, pMap
    cmp BYTE PTR [edx+eax], 1
    je BacktrackFail

    mov BYTE PTR supportVisited[eax], 1
    cmp eax, targetIndex
    je BacktrackSuccess

    mov eax, rowNo
    dec eax
    INVOKE Support_BacktrackingSearch, pMap, eax, colNo, targetIndex
    cmp eax, 1
    je BacktrackSuccess

    mov eax, rowNo
    inc eax
    INVOKE Support_BacktrackingSearch, pMap, eax, colNo, targetIndex
    cmp eax, 1
    je BacktrackSuccess

    mov eax, colNo
    dec eax
    INVOKE Support_BacktrackingSearch, pMap, rowNo, eax, targetIndex
    cmp eax, 1
    je BacktrackSuccess

    mov eax, colNo
    inc eax
    INVOKE Support_BacktrackingSearch, pMap, rowNo, eax, targetIndex
    cmp eax, 1
    je BacktrackSuccess

    ; All four directions failed: undo this branch (backtracking).
    mov eax, cellIndex
    mov BYTE PTR supportVisited[eax], 0
BacktrackFail:
    xor eax, eax
    ret

BacktrackSuccess:
    mov eax, 1
    ret
Support_BacktrackingSearch ENDP

; ---------------------------------------------------------------------------
; Recursive binary search: a divide-and-conquer search over sorted DWORDs.
; Returns matching index in EAX or -1 when absent.
; ---------------------------------------------------------------------------
Support_RecursiveBinarySearch PROC USES ebx esi,  pArray:PTR DWORD, lowIndex:SDWORD, highIndex:SDWORD, targetValue:DWORD
    LOCAL midIndex:DWORD

    mov eax, lowIndex
    cmp eax, highIndex
    jg BinaryNotFound
    add eax, highIndex
    shr eax, 1
    mov midIndex, eax
    mov esi, pArray
    mov ebx, DWORD PTR [esi+eax*4]
    cmp ebx, targetValue
    je BinaryFound
    jl BinarySearchRight

    mov eax, midIndex
    dec eax
    INVOKE Support_RecursiveBinarySearch, pArray, lowIndex, eax, targetValue
    ret

BinarySearchRight:
    mov eax, midIndex
    inc eax
    INVOKE Support_RecursiveBinarySearch, pArray, eax, highIndex, targetValue
    ret

BinaryFound:
    mov eax, midIndex
    ret
BinaryNotFound:
    mov eax, -1
    ret
Support_RecursiveBinarySearch ENDP

; Bubble sort of three copied time limits. XCHG performs the swap.
Support_SortThreeTimes PROC USES eax ebx ecx esi
    mov ecx, SUPPORT_LEVELS-1
SortOuterLoop:
    mov esi, 0
SortInnerLoop:
    mov eax, supportSortedTimes[esi*4]
    mov ebx, supportSortedTimes[esi*4+4]
    cmp eax, ebx
    jle SortNoSwap
    xchg eax, ebx
    mov supportSortedTimes[esi*4], eax
    mov supportSortedTimes[esi*4+4], ebx
SortNoSwap:
    inc esi
    cmp esi, SUPPORT_LEVELS-1
    jl SortInnerLoop
    loop SortOuterLoop
    ret
Support_SortThreeTimes ENDP

; Linear congruential generator: X(n+1) = 1664525*X(n) + 1013904223.
; Its output is stored only in support diagnostics, never used by the maze.
Support_LCGNext PROC USES edx
    mov eax, supportLCGSeed
    imul eax, 1664525
    add eax, 1013904223
    mov supportLCGSeed, eax
    ret
Support_LCGNext ENDP

; ENTER/LEAVE demonstration with an independent nested stack frame.
Support_EnterLeaveDemo PROC
    enter 8, 0
    mov DWORD PTR [ebp-4], 12
    mov DWORD PTR [ebp-8], 30
    mov eax, DWORD PTR [ebp-4]
    add eax, DWORD PTR [ebp-8]
    leave
    ret
Support_EnterLeaveDemo ENDP

; Win32 file I/O demonstration through the NUL device. It cannot create a
; persistent file and does not affect the game's high-level-score or controls.
Support_FileIoProbe PROC USES eax edx
    INVOKE CreateFile, ADDR supportNullName, GENERIC_READ+GENERIC_WRITE,  FILE_SHARE_READ+FILE_SHARE_WRITE, 0, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0
    cmp eax, INVALID_HANDLE_VALUE
    je FileProbeDone
    mov supportFileHandle, eax

    INVOKE WriteFile, supportFileHandle, ADDR supportProbeByte, 1, ADDR supportBytesWritten, 0
    INVOKE ReadFile, supportFileHandle, ADDR supportReadByte, 1, ADDR supportBytesRead, 0
    INVOKE CloseHandle, supportFileHandle
FileProbeDone:
    ret
Support_FileIoProbe ENDP

; Optional console-input API sample. It is intentionally NOT called by the
; game loop because it consumes one console event. The main game continues
; using Irvine32 ReadKey non-blockingly, exactly as before.
Support_ReadConsoleInputSample PROC USES eax ebx edx
    INVOKE GetStdHandle, STD_INPUT_HANDLE
    mov ebx, eax
    cmp ebx, 0
    je ReadInputDone
    INVOKE GetNumberOfConsoleInputEvents, ebx, ADDR supportInputCount
    cmp eax, 0
    je ReadInputDone
    cmp supportInputCount, 0
    je ReadInputDone
    INVOKE ReadConsoleInput, ebx, ADDR supportInputRecord, 1, ADDR supportReadCount
ReadInputDone:
    ret
Support_ReadConsoleInputSample ENDP

END
