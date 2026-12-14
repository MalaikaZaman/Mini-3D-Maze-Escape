; ============================================================================
; MazeSupport.inc
; Shared declarations for the supplemental COAL support module.
; The game logic and on-screen behaviour remain in MazeEscape.asm.
; ============================================================================

SUPPORT_ROWS        EQU 12
SUPPORT_COLS        EQU 12
SUPPORT_CELLS       EQU 144
SUPPORT_LEVELS      EQU 3
SUPPORT_CELL_WIDTH  EQU 4
SUPPORT_DIAGNOSTICS EQU 1

; Macro: clear a byte array using REP STOSB.
CLEAR_BYTE_ARRAY MACRO arrayName, byteCount
    lea edi, arrayName
    xor eax, eax
    mov ecx, byteCount
    cld
    rep stosb
ENDM

; Macro: store a fixed-width four-character cell label using scaled indexing.
STORE_CELL_LABEL MACRO baseReg, indexReg, labelValue
    mov DWORD PTR [baseReg + indexReg*SUPPORT_CELL_WIDTH], labelValue
ENDM

; Record array demonstrates structures and arrays of structures.
LEVEL_RESULT STRUCT
    lrLevel       DWORD ?
    lrTimeLimit   DWORD ?
    lrTimeLeft    DWORD ?
    lrMoves       DWORD ?
    lrReachable   DWORD ?
    lrKeyToExit   DWORD ?
LEVEL_RESULT ENDS

; Union overlays byte/word/dword views of the same scratch storage.
CELL_OVERLAY UNION
    coByte  BYTE ?
    coWord  WORD ?
    coDword DWORD ?
CELL_OVERLAY ENDS

Support_ExternalMarker PROTO
Support_ResetDiagnostics PROTO
Support_RunAnalysis PROTO, pMap:PTR BYTE, pTimes:PTR DWORD, levelNo:DWORD, secondsLeft:DWORD,  pKeyRow:PTR SDWORD, pKeyCol:PTR SDWORD, pExitRow:PTR SDWORD, pExitCol:PTR SDWORD
Support_FloodFillRecursive PROTO, pMap:PTR BYTE, rowNo:SDWORD, colNo:SDWORD
Support_BreadthFirstSearch PROTO, pMap:PTR BYTE, startIndex:DWORD, targetIndex:DWORD
Support_DepthFirstSearch PROTO, pMap:PTR BYTE, startIndex:DWORD, targetIndex:DWORD
Support_BacktrackingSearch PROTO, pMap:PTR BYTE, rowNo:SDWORD, colNo:SDWORD, targetIndex:DWORD
Support_RecursiveBinarySearch PROTO, pArray:PTR DWORD, lowIndex:SDWORD, highIndex:SDWORD, targetValue:DWORD
Support_LCGNext PROTO
Support_ReadConsoleInputSample PROTO
Support_FileIoProbe PROTO
Support_EnterLeaveDemo PROTO
