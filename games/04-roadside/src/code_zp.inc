; The variables of the screen that shows the report's QR code (shared/qr/code.inc)
; and of what makes it (pack.inc, shared/qr/message.inc). The game is over by
; then: they lie over the road's, from Frame to KeepEnd.
QEC     = Frame                 ; the 20 bytes that correct a block, while they are worked out, and one more
QF0     = QEC+21                ; 2 bytes: where the right column's fixed squares are listed,
QF1     = QF0+2                 ; and the left one's,
QM0     = QF0+4                 ; and the dot of each in its strip
QM1     = QF0+5
QLINE   = QF0+6                 ; the display routine's
QHOLD   = QF0+7
CdHeld  = QF0+8                 ; was fire held last frame?
QST     = CdHeld+1              ; what is being done: QS_COPY on
QI      = QST+1                 ; how far it has got
QK      = QST+2                 ; the byte of the code, or the block of the message
QB      = QST+3                 ; its bits, as they go
QROW    = QST+4                 ; the walk: the row of squares, from the bottom,
QS      = QST+5                 ; 0 the right of its two columns, 1 the left,
QDIR    = QST+6                 ; 0 up, 1 down,
QC      = QST+7                 ; and which the right one is
QCNT    = QST+8
QT      = QST+9                 ; short-lived
QT2     = QST+10
PKJ     = QST+11                ; the next letter of the report
PKLEN   = QST+12                ; and how many there are, with the game's own and the check
PKACC   = QST+13                ; the message: bits on their way to a byte
PKNB    = QST+14                ;   how many it still wants
PKLO    = QST+15                ;   the bits being put, from the top of PKHI on
PKHI    = QST+16
PKPH    = QST+17                ;   and which part comes next
        IF QST + 18 > KeepEnd
            ECHO "the code's variables run past the places found for them"
            ERR
        ENDIF

; pack.inc's own, over QEC's and those after it, but for the display's: it is done with them before
; they are needed
PN      = QEC                   ; letters written
PACC    = QEC+1                 ; bits on their way to a letter,
PNB     = QEC+2                 ;   and how many it still wants
PCHK    = QEC+3                 ; the check
PY      = QEC+4
PI      = QEC+5                 ; the piece being written,
PX      = QEC+6                 ;   how far into it,
PT      = QEC+7                 ;   and which part of a thing in parts
PL      = QEC+8                 ; what is left out: 0 to 3
PDRY    = QEC+9                 ; not 0: the bits are only counted, to see whether they fit
PS0     = QEC+10                ; how many there are so far
PS1     = QEC+11
PMN     = QEC+12                ; seasons the game had,
PWH     = QEC+13                ;   and those that were paid for
PPART   = QEC+14                ; not 0: a building was pulled down
PLOT    = QEC+15                ; the lot being told of,
POLD    = QEC+16                ;   the next to look at of the buildings that others have followed,
PROW    = QEC+17                ;   and the line of the building being told of
PD0     = QEC+18                ; short-lived
PD1     = QEC+19
PD2     = QEC+20
PD3     = QEC+21
        IF PD3 + 1 > QLINE
            ECHO "the packer's variables run past the places found for them"
            ERR
        ENDIF

; In the RAM bank RAM_QR
SP_LET  = $F200                 ; the report's letters, after the game's own: 0 to 31 each
MSG_PAGE = $F3                  ; the code's message, 156 bytes, and its correction, 40

QS_COPY = 0                     ; the display routine and the empty code to the RAM (code.inc)
QS_PACK = 1                     ; the report (pack.inc)
QS_TEXT = 2                     ; the message (message.inc),
QS_FIX  = 3                     ;   and its correction
QS_WALK = 4                     ; the message's squares, a few at a time (code.inc)
QS_DONE = 5
QR_ROUND = $80                  ; the colour round the code
