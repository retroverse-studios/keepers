; park.asm: Paddock.
;
; A 32K cartridge with RAM of its own (type 3E), 262 lines a frame.
;
; The rules are the Python version's, sims/park_model.py, and tools/compare.py
; holds this file to it tick by tick: same order of work, same random numbers.
; Change a rule there first, then here.
;
; A tick is four frames. Each frame has two spells of spare time, one before
; the picture (V) and one after (O), so a tick's work is cut into eight parts:
;
;   V0 the keeper                    O0 loose animals, the wardens
;   V1 the path: open, and scares;   O1 the week's stalls money, and a look
;      the week's gate money            round for the report's notes
;   V2 the week: the park's name,    O2 the clock: the season's account
;      the animals
;   V3 the money for the strip       O3 read the stick
;
; The week's work is done on the week's last tick, before the clock turns.
;
; The cartridge's 32K is sixteen slices of 2K. The last is always at $F800.
; One of the others, or one of 32 RAM banks of 1K, is in the window below it, at
; $F000: write a slice's number to $3F, or a RAM bank's to $3E. The RAM is read
; at $F000 and written at $F400. So code that works on the RAM directly has to
; be in the last slice, or go through one of its small routines (RdF, WrF).

        PROCESSOR 6502
        INCLUDE "tia.inc"
        INCLUDE "frame.inc"
T48_NO_PREP     = 1             ; the words here set the six pointers themselves
        INCLUDE "text48.inc"
        INCLUDE "numdisp.inc"
        INCLUDE "gen/consts.inc"
        INCLUDE "gen/tables1.inc"

SL_FLOOR        = 0             ; the park's picture, and the sound
SL_RULES        = 1             ; the rules of a tick, and the season's account
SL_STRIP        = 2             ; the status strip
SL_TITLE        = 3
SL_SUMS         = 4             ; the pages' sums, and the end screen's
SL_PAGES        = 5             ; the pages, and the end screen
SL_LABELS       = 6             ; labels and numbers,
SL_WORDS        = 7             ; and lines of words, for those
SL_WEEK         = 8             ; the rules of a week
SL_CODE         = 9             ; the report's QR code: its screen and its squares (shared/qr/code.inc),
SL_PACK         = 10            ; what it says (pack.inc),
SL_MESS         = 11            ; and that as the code's message (shared/qr/message.inc)
SL_FIXED        = 15            ; the last

RAM_FLOOR       = 0             ; the RAM bank with the park, and what has been counted
RAM_LEDGER      = 1             ; the things that happened
RAM_QR          = 2             ; the QR code's letters and message,
RAM_PIC         = 3             ; and its squares

; ---- RAM bank RAM_FLOOR. Never read the write addresses: a read there writes
; rubbish. So no INC, DEC or shifts on this memory: read, change, write.
SC_R            = $F000
SC_W            = $F400
PGRADE          = 0             ; 5: each pen's fence: 0 wire, 1 timber, 2 steel. (First: RdF and WrF with the pen reach it)
PPATH           = 10            ; 5: where its animal is on the path, when loose
PMOVE           = 15            ; 5: ticks until a loose animal moves
K0X             = 20            ; 5 each, for the kernel, by band: the pen's animal: where,
K0G             = 25            ; its picture,
K0C             = 30            ; its colour;
K1X             = 35            ; the keeper, or a loose animal on the path: where,
K1G             = 40            ; its picture,
K1C             = 45            ; its colours,
K1N             = 50            ; its width;
KPF             = 55            ; and the colour of the gate and the fence
KRAIL           = 60            ; the fence's rails: a table in RailPage
K0N             = 65            ; NUSIZ0: the gate post is wide for a fed animal, thin for a hungry one
K0R             = 70            ; REFP0: which way the animal faces
KHC             = 76            ; the health dashes at the top of the pen: their colour,
KHD             = 81            ; and which of the four are lit
; what the report needs: see notes.inc
V_EVENTS        = 86            ; how many things have been noted
V_FULL          = 87            ; not 0: more happened than there is room to note
V_SHORTS        = 88            ; seasons the till could not pay in full,
V_FIRST         = 89            ; and the first of them, 1 to 40, or 0
OUTEV           = 90            ; 5: a loose animal's escape: which thing noted, and 1; 0 for none
OWK             = 96            ; 5: the weeks it has been out, 1 to 7, or 0 if it is in
ShNum           = 104           ; 18: six numbers as a page shows them, three bytes each
ONPATH          = 122           ; 5: which animal is on the path beside each pen, for the picture's plan
YSUM            = 128           ; by year: animals looked at, hungry ones, weak fences: thirty low bytes and thirty high;
                                ; then ten of weeks the ticket was dearer than fair, and ten of weeks it was cheaper
; and in its second page
TAKES           = 0             ; 80: each season's takings, 40 low bytes and 40 high
BOOKS           = 80            ; 50: as each year ended: the cash, 10 low bytes and 10 high, the debt, the same, and the name

; ---- RAM bank RAM_LEDGER: a byte in each of three pages for each thing that happened
EVENTS          = 250           ; how many there is room for: tools/report.py's
EWHAT           = $F000         ; which thing * 8, and the pen
ESEA            = $F100         ; the season
EARG            = $F200         ; the animal bought; or of an escape, the answer * 32, visitors hurt * 8, weeks out
E_PEN           = 0*8           ; the things: a pen built,
E_BUY           = 1*8           ; an animal bought,
E_SELL          = 2*8           ; sold,
E_DIE           = 3*8           ; or dead,
E_FENCE         = 4*8           ; a better fence,
E_ESCAPE        = 5*8           ; an escape
NO_ANSWER       = 3*32

COL_STRIP       = $0E
COL_STRIP_BK    = $90

        SEG.U ram
        ORG $80
; The report's code is made and shown in the first part, up to KeepEnd: see code_zp.inc
Frame           ds 1
Sub             ds 1            ; which of the tick's four frames
TickNo          ds 2            ; ticks played
Tick            ds 1            ; 0-63 in the week
Week            ds 1            ; 0-12
Stalls          ds 2            ; the stalls' part of this season's takings
Row             ds 1            ; the keeper: which pen,
MX              ds 1            ; and how far from its gate
Busy            ds 1
Job             ds 1            ; 0 none, 1 feeding, 2 mending, 3 darting
JobT            ds 1            ; the pen the job is for
StickNow        ds 1            ; 0 none, 1 left, 2 right, 3 up, 4 down
FireNow         ds 1
Price           ds 1            ; a ticket, 1-4 dollars
Cleared         ds 1            ; not 0: the visitors are in the shelters
WardenT         ds 1            ; ticks until the wardens have every animal back; 0: not called
Pending         ds 1            ; not 0: an animal has just got out, and the alarm page is due
OpenTicks       ds 1            ; ticks this week with the path open
Crowd           ds 1            ; last week's visitors, in tens
DrawNow         ds 1            ; the park's draw, as last worked out
PState          ds 5            ; each pen's animal: 0 in, 1 loose, 2 darted
PHunger         ds 5
PFence          ds 5
PSICK           ds 5            ; weeks its animal has been sick; 0: well
DispA           ds 1            ; the money as the strip shows it: sign and thousands,
DispB           ds 1            ; hundreds and tens,
DispC           ds 1            ; units (of ten dollars)
OfficeOpen      ds 1            ; not 0: the game is stopped and a page is on screen
Snd             ds 1            ; the sound playing
SndT            ds 1            ; frames it has left; $FF = just asked for
SfxNew          ds 1
Msg             ds 1            ; a word for the top line: which in bits 0-2, how long yet in bits 3-7
LeftWas         ds 1            ; the stick as last read: a page opens on a new push left, not a held one
KeepEnd
Season          ds 1            ; 0-39
Cash            ds 2            ; tens of dollars
Debt            ds 2
Takings         ds 2            ; this season
Short           ds 1            ; not 0: a season's costs once went on the debt
Escapes         ds 1            ; animals that have got out, ever
Over            ds 1            ; 0 running, 1 closed, 2 survived, 3 shut down, 4 sold
Built           ds 1            ; pens built, 1-5
Name            ds 1            ; the park's good name
Hurt            ds 1            ; visitors hurt, ever
PKind           ds 5            ; each pen's animal, 0-5, or NO_KIND
G0              ds 2            ; for a band: the pictures,
G1              ds 2
C1              ds 2            ; and the colours of player 1
T48Ptr          ds 12
T48Line         ds 1
T48Tmp          ds 1
T0              ds 1
T1              ds 1
T2              ds 1
M1              ds 1
M2              ds 1
ProdLo          ds 1
AisleCnt        ds 1            ; the number routine's
KeepFrom                        ; a new game clears everything before this
Rand            ds 2
Level           ds 1            ; 0 easy, 1 normal, 2 hard
SndOff          ds 1
OClose          ds 1            ; the pages': not 0: back to work
OKind           ds 1            ; the animal the catalogue shows
OPage           ds 1            ; 0 the pen's page, 1 the books, 2 the alarm
OSel            ds 1            ; the menu line chosen
OAct            ds 1            ; what to do this frame: see OfficeOp
OPrev           ds 1            ; buttons held last frame
OVar            ds 1            ; the pen's page: 0 not built, 1 no animal, 2 an animal
curslice        ds 1            ; the slice in the window: what a call to the last slice goes back to
RamEnd
rp              = C1            ; where RamRd and RamWr look (the kernel's, only while the picture is drawn)
BPen            = T48Line       ; the band being drawn,
BPf             = T48Tmp        ; and the colour of its fence
Armed           = SfxNew        ; not 0: sell the park has been chosen once, and waits for a second fire
NumAt           = G1+1          ; on the pages: where the number in G0 to G1 goes
TSel            = Tick          ; the title screen borrows these
TPrev           = Week
TFrames         = TickNo
ERank           = OVar          ; and the end screen these
EFrames         = OPage
ESel            = OSel          ; the line of the menu chosen: 0 the report's code, 1 back to the title
EPrev           = OPrev
OverT           = StickNow      ; frames since the game ended
        IF RamEnd > $F0
            ECHO "too little room left for the stack"
            ERR
        ENDIF

        INCLUDE "code_zp.inc"
        INCLUDE "gen/qrtab.inc"

; SLICE n: slice n in the window
        MAC SLICE
        lda #{1}
        sta curslice
        sta $3F
        ENDM

        MAC SLICE_START
        ORG {1}*$800
        RORG $F000
        ENDM

        MAC SLICE_END
        IF * > $F800
            ECHO "slice", [{1}]d, "is", [* - $F800]d, "bytes too long"
            ERR
        ENDIF
        ECHO "slice", [{1}]d, [$F800 - *]d, "bytes free"
        ENDM

; HOP: to slice A, at one address in each of the three slices of the report's code.
        MAC HOP
        IF * > $F7F9
            ECHO "slice", [{1}]d, "is", [* - $F7F9]d, "bytes too long"
            ERR
        ENDIF
        ECHO "slice", [{1}]d, [$F7F9 - *]d, "bytes free"
        ORG {1}*$800 + $7F9
        RORG $F7F9
        sta curslice
        sta $3F
        jmp {2}
        ENDM

; SETLINE lo-table, hi-table: point the six cells at line X of the words.
        MAC SETLINE
        lda {2},x
        sta T48Ptr+1
        sta T48Ptr+3
        sta T48Ptr+5
        sta T48Ptr+7
        sta T48Ptr+9
        sta T48Ptr+11
        lda {1},x
        sta T48Ptr
        clc
        adc #5
        sta T48Ptr+2
        adc #5
        sta T48Ptr+4
        adc #5
        sta T48Ptr+6
        adc #5
        sta T48Ptr+8
        adc #5
        sta T48Ptr+10
        ENDM

; These of the rules' routines are needed in two slices: macros, so that each is
; written once. {1} is the slice's letter, which starts the names of its own copies.

; Costs: a season's costs in T0, T1.                         (costs)
        MAC COSTS_BODY
        lda Season
        lsr
        lsr
        ldy Level
        clc
        adc {1}By10,y
        tay
        lda {1}Rates,y             ; the rates
        sta T0
        lda #0
        sta T1
        ldx #PENS-1             ; the hands' wages for each animal
.wages  ldy PKind,x
        cpy #NO_KIND
        beq .none
        clc
        lda T0
        adc {1}WagesLo,y
        sta T0
        lda T1
        adc {1}WagesHi,y
        sta T1
.none   dex
        bpl .wages
        ldx Built               ; the pens' upkeep
.pens   clc
        lda T0
        adc #PEN_UPKEEP
        sta T0
        bcc .p
        inc T1
.p      dex
        bne .pens
        lda Debt+1              ; interest: a thirty-second of the debt
        sta M1
        lda Debt
        ldx #5
.shift  lsr M1
        ror
        dex
        bne .shift
        clc
        adc T0
        sta T0
        lda M1
        adc T1
        sta T1
        rts
        ENDM

; CalcDraw: how strongly the park pulls a crowd, in DrawNow.  (draw)
        MAC DRAW_BODY
        lda #0
        sta DrawNow
        ldx #PENS-1
.pen    lda PKind,x
        cmp #NO_KIND
        beq .next
        lda PState,x
        bne .next
        ldy PKind,x
        lda {1}Draw,y
        sta T0
        lda PHunger,x
        cmp #HUNGRY
        bcs .hides
        lda PSICK,x
        beq .add
.hides  lda T0                  ; it hides: a quarter less
        lsr
        lsr
        eor #$FF
        sec
        adc T0
        sta T0
.add    lda DrawNow
        clc
        adc T0
        sta DrawNow
.next   dex
        bpl .pen
        rts
        ENDM

; CapCash: the till holds no more than MONEY_MAX.
        MAC CAP_BODY
        lda #<MONEY_MAX
        cmp Cash
        lda #>MONEY_MAX
        sbc Cash+1
        bcs .ok
        lda #<MONEY_MAX
        sta Cash
        lda #>MONEY_MAX
        sta Cash+1
.ok     rts
        ENDM

; Pay: a running cost of A tens of dollars. What the till cannot
; pay goes on the debt. Keeps X.                              (_pay)
        MAC PAY_BODY
        SUBROUTINE
{1}Pay
        sta T0
        lda #0
        sta T1
{1}PayT                           ; the same, for the sum in T0, T1. C set on return: the till was short
        sec
        lda Cash
        sbc T0
        sta Cash
        lda Cash+1
        sbc T1
        sta Cash+1
        bcs .paid
        sec                     ; the debt, less a cash below nothing
        lda Debt
        sbc Cash
        sta Debt
        lda Debt+1
        sbc Cash+1
        sta Debt+1
        lda #0
        sta Cash
        sta Cash+1
        sec
        rts
.paid   clc
        rts
        ENDM

; LoseName: the park's name falls by A. Keeps X and Y.       (_lose_name)
        MAC LOSE_BODY
        sta T2
        lda Name
        sec
        sbc T2
        bcs .ok
        lda #0
.ok     sta Name
        rts
        ENDM

; Mul8: A times Y. The answer's high byte in A, low in ProdLo. Uses X.
        MAC MUL_BODY
        sta M1
        sty M2
        lda #0
        ldx #8
.mul    lsr M2
        bcc .noAdd
        clc
        adc M1
.noAdd  ror
        ror ProdLo
        dex
        bne .mul
        rts
        ENDM

; ============================== slice 0: the picture
        SEG rom
        SLICE_START SL_FLOOR

        INCLUDE "gen/tables0.inc"
        IF (GfxEnd - 1) / 256 != GfxPage / 256
            ECHO "the pictures do not fit their page"
            ERR
        ENDIF
        IF <BlankGfx != 0
            ECHO "BlankGfx must start its page"
            ERR
        ENDIF

; BandLine: the BAND_H lines of a pen's band. BandNext, in the last slice, has set
; everything up. The playfield is mirrored. A line stores PF0 and PF1 twice: once
; for its left half and once, after the beam has drawn that, for its right half.
        ALIGN 64                ; keeps the loop inside one page
BandLine
        sta WSYNC
        sta GRP0
        stx GRP1
        lda Pf0L,y
        sta PF0                 ; before the beam reaches the picture
        lda Pf1L,y
        sta PF1
        lda (C1),y
        sta COLUP1              ; by dot 16, where a pen starts
        lda Pf2,y
        sta PF2
        lda Pf0R,y
        sta PF0                 ; after dot 15, before dot 144
        lda (T48Ptr),y
        sta PF1                 ; after dot 47, before dot 112
        dey
        bmi BandOut
        lda (G1),y
        tax
        lda (G0),y
        jmp BandLine
BandOut
        SAME_PAGE BandLine, BandOut
        jmp BandNext

; Queue: under the last pen, the queue at the gate: more people for a bigger
; crowd, and none when the path is cleared.
        SUBROUTINE
Queue   lda #0
        sta REFP0               ; the last animal may have been facing the other way
        lda #20
        ldx #0
        jsr PosObject
        lda #68
        ldx #1
        jsr PosObject
        sta WSYNC
        sta HMOVE
        ldy #0
        lda Over
        ora Cleared
        bne .queue
        lda Crowd
        beq .queue
        lsr
        lsr
        lsr
        tay
        iny
        cpy #7
        bcc .queue
        ldy #6
.queue  lda QCopies0,y
        sta NUSIZ0
        lda QCopies1,y
        sta NUSIZ1
        lda QShow0,y
        sta T0
        lda QShow1,y
        sta T1
        ldy #7
.person sta WSYNC
        lda VisCol,y
        sta COLUP0
        sta COLUP1
        lda VisGfx,y
        and T0
        sta GRP0
        lda VisGfx,y
        and T1
        sta GRP1
        dey
        bpl .person
        sta WSYNC
        lda #0
        sta GRP1
        sta GRP0
        sta GRP1                ; twice: the first leaves a copy the top line's words would show
        sta NUSIZ0
        sta NUSIZ1
        jmp Bottom
; by how many are queueing, 0 to 6: one, two or three of each player
QCopies0 .byte 0, 0, 1, 3, 3, 3, 3
QCopies1 .byte 0, 0, 0, 0, 0, 1, 3
QShow0  .byte 0, $FF, $FF, $FF, $FF, $FF, $FF
QShow1  .byte 0, 0, 0, 0, $FF, $FF, $FF

; PlanSound: the sound, a frame of it.
        SUBROUTINE
PlanSound
        lda SndT                ; ---- the sound
        beq .quiet
        ldx Snd
        cmp #$FF
        bne .run
        lda SndLen,x
        sta SndT
.run    dec SndT
        lda SndC,x
        sta AUDC0
        lda SndT
        lsr
        and SndSlide,x
        clc
        adc SndF,x
        sta AUDF0
        lda SndT
        cmp #8
        bcc .quiet
        lda #8
.quiet  sta AUDV0
        rts

        SLICE_END SL_FLOOR

; ============================== slice 1: the rules of a tick
        SLICE_START SL_RULES

Seed            .word 1         ; tools/compare.py changes these in a copy of the cartridge
TestMode        .byte 0, 1      ; not 0: no title screen; and the level to play

; Each routine is the Python method named beside it.

; Home: the animal of pen X is back in its pen, behind a fence roped
; shut. Keeps X.                                              (_home)
        SUBROUTINE
Home
        lda #IN
        sta PState,x
        lda #CAUGHT_FENCE
        sta PFence,x
        jsr NoHome              ; the report's note of it
        ldy #PENS-1
.any    lda PKind,y
        cmp #NO_KIND
        beq .next
        lda PState,y
        bne .rts                ; another is still out
.next   dey
        bpl .any
        lda #0
        sta Cleared
        sta WardenT
.rts    rts

; ---- the keeper                                             (_keeper)
        SUBROUTINE
DoKeeper
        lda Busy
        beq .free
        dec Busy
        bne .rts
        lda Job
        beq .rts
        jsr Finish
        lda #0
        sta Job
.rts    rts
.free   ldx Row
        lda FireNow
        bne .fires
        jmp .walk
.fires
        lda MX
        cmp #LENGTH-NEAR
        bcc .gate
        ldy #0                  ; at the fence: an animal on the path beside him?
.q      lda PKind,y
        cmp #NO_KIND
        beq .nq
        lda PState,y
        cmp #LOOSE
        bne .nq
        tya
        clc
        adc #PPATH
        tax
        jsr RdF
        ldx Row
        cmp Row
        beq .dart
.nq     iny
        cpy #PENS
        bne .q
        cpx Built               ; none: a fence to mend?
        bcs .nothing
        jsr RdF                 ; (PGRADE is first)
        tay
        lda PFence,x
        cmp RFenceMax,y
        lda #MSG_FENCEOK
        bcs .say
        lda #MEND_TICKS
        ldy #2
        bne .start
.dart   lda #DARTED
        sta PState,y
        sty JobT
        lda #DART_TICKS
        sta Busy
        lda #3
        sta Job
        rts
.gate   lda MX                  ; at the gate: an animal to feed?
        beq .atGate
        lda #MSG_GOTOEND
        bne .say
.atGate lda PKind,x
        cmp #NO_KIND
        beq .nothing
        lda PState,x
        bne .nothing
        lda PHunger,x
        cmp #FEED_AT
        lda #MSG_NOTHUNGRY
        bcc .say
        lda #FEED_TICKS
        ldy #1
.start  sta Busy
        sty Job
        stx JobT
        rts
.nothing
        lda #MSG_NOTHING
.say    ora #$F8                ; fire did nothing: say why, for about a second
        sta Msg
        lda #SND_NO
        jsr Sfx
.walk   lda StickNow
        cmp #1
        bne .notL
        lda MX
        beq .rtsB
        dec MX
        rts
.notL   cmp #2
        bne .notR
        lda MX
        cmp #LENGTH
        bcs .rtsB
        inc MX
        rts
.notR   cmp #3
        bcc .rtsB
        ldy MX                  ; to the next pen, from either end of this one
        beq .ends
        cpy #LENGTH
        bne .rtsB
.ends   cmp #4
        beq .down
        dex
        bmi .rtsB
        bpl .moved
.rtsB   rts
.down   inx
        cpx #PENS
        bcs .rtsB
.moved  stx Row
        lda #ROW_TICKS
        sta Busy
        rts

; Finish: the job is done.                                    (_finish)
        SUBROUTINE
Finish
        ldx JobT
        lda Job
        cmp #2
        beq .mend
        bcs .dart
        lda PKind,x             ; fed, if it is still there
        cmp #NO_KIND
        beq .rts
        lda PState,x
        bne .rts
        ldy PKind,x
        lda KFeed,y
        jsr RPay
        lda #0
        sta PHunger,x
        lda #MSG_FED+$F8
        sta Msg
        lda #SND_FEED
        jmp Sfx
.mend   jsr RdF                 ; its grade (PGRADE is first)
        tay
        lda MendCost,y
        jsr RPay
        jsr RdF                 ; its grade
        tay
        lda RFenceMax,y
        sta PFence,x
        lda #MSG_MENDED+$F8
        sta Msg
        lda #SND_MEND
        jmp Sfx
.dart   jsr Home
        lda #MSG_DARTED+$F8
        sta Msg
        lda #SND_DART
        jmp Sfx
.rts    rts

; ---- the wardens                                            (_wardens)
        SUBROUTINE
Wardens
        lda WardenT
        beq .rts
        dec WardenT
        bne .rts
        ldx #0
.pen    lda PKind,x
        cmp #NO_KIND
        beq .next
        lda PState,x
        beq .next
        jsr Home
.next   inx
        cpx #PENS
        bne .pen
.rts    rts

; ---- the path: a tick with visitors on it, and what they meet   (_scare)
        SUBROUTINE
Scare
        lda Cleared
        bne .rts
        inc OpenTicks
        lda Tick
        and #15
        bne .rts
        ldx #0
.pen    lda PKind,x
        cmp #NO_KIND
        beq .next
        lda PState,x
        cmp #LOOSE
        bne .next
        lda #NAME_SCARE
        jsr RLoseName
        jsr Rand8
        ldy PKind,x
        cmp KDanger,y
        bcs .next
        inc Hurt                ; a visitor is hurt
        jsr NoHurt
        lda #NAME_HURT
        jsr RLoseName
        lda #HURT_COST
        jsr RPay
        lda #SND_HURT
        jsr Sfx
        ldy Level
        lda Hurt
        cmp HurtMax,y
        bcc .next
        lda #3                  ; the county shuts the park
        sta Over
        rts
.next   inx
        cpx #PENS
        bne .pen
.rts    rts

; ---- the clock                                              (step)
        SUBROUTINE
DoClock
        inc Tick
        lda Tick
        cmp #TICKS_PER_WEEK
        bcc .tick
        lda #0
        sta Tick
        inc Week
        lda Week
        cmp #WEEKS
        bcc .tick
        lda #0
        sta Week
        jsr SeasonEnd
.tick   inc TickNo
        bne .rts
        inc TickNo+1
.rts    rts

RCosts  COSTS_BODY R
RLoseName LOSE_BODY
        PAY_BODY R

; ---- the season's account                                   (_season_end)
        SUBROUTINE
SeasonEnd
        lda #SND_SEASON
        jsr Sfx
        jsr RCosts
        jsr RPayT
        bcc .paid
        lda #1
        sta Short
        jsr NoShort
.paid   jsr NoSeason
        lda #0
        sta Stalls
        sta Stalls+1
        sta Takings
        sta Takings+1
        ldy Level               ; over the limit: the bank closes the park
        lda RCreditLo,y
        cmp Debt
        lda RCreditHi,y
        sbc Debt+1
        bcs .open
        lda #1
        sta Over
        rts
.open   inc Season
        lda Season
        cmp #SEASONS
        bcc .rts
        dec Season
        lda #2
        sta Over
.rts    rts

; CashDisp: the till, for the strip.
CashDisp
        lda Cash
        sta T0
        lda Cash+1
        sta T1
        ldx #DispA
RNumDisp NUMDISP_BODY

; ---- read the stick, for the tick to come
        SUBROUTINE
ReadStick
        ldx #0                  ; read the stick, for the tick to come
        lda SWCHA
        asl
        bcs .nr
        ldx #2
.nr     asl
        bcs .nl
        ldx #1
.nl     asl
        bcs .nd
        ldx #4
.nd     asl
        bcs .nu
        ldx #3
.nu     stx StickNow
        lda INPT4
        eor #$80
        and #$80
        sta FireNow
        ldy LeftWas
        stx LeftWas
        lda Pending             ; an animal is out: the alarm page, before anything else
        beq .calm
        lda #2
        sta OfficeOpen
        bne .done
.calm   cpx #1                  ; the stick pushed left at a gate, nothing in hand: the pen's
        bne .done               ; page. Not if it was held there from the walk to the gate
        cpy #1
        beq .done
        lda MX
        ora Busy
        bne .done
        sta StickNow
        sta FireNow
        lda #1
        sta OfficeOpen
.done   rts

; ---- a new game                                             (__init__)
        SUBROUTINE
InitGame
        lda TestMode
        beq .level              ; the title screen left the level and the seed
        lda TestMode+1
        sta Level
        lda Seed
        sta Rand
        lda Seed+1
        sta Rand+1
.level  lda Rand
        ora Rand+1
        bne .seeded
        inc Rand                ; the random numbers must not start at nought
.seeded
        ldx #PENS-1
        lda #NO_KIND
.pen    sta PKind,x
        dex
        bpl .pen
        lda #0                  ; one iguanodon, behind a wire fence
        sta PKind
        lda RFenceMax
        sta PFence
        lda #1
        sta Built
        sta Price
        lda #START_NAME
        sta Name
        ldy Level
        lda StartCashLo,y
        sta Cash
        lda StartCashHi,y
        sta Cash+1
        lda #<START_DEBT
        sta Debt
        lda #>START_DEBT
        sta Debt+1
        lda Cash
        sta T0
        lda Cash+1
        sta T1
        ldx #DispA
        jsr RNumDisp
        IFCONST DEMO            ; a full park with the tyrannosaur out, for the site's pictures
        ldx #PENS-1
.demo   lda .dKind,x
        sta PKind,x
        lda .dFence,x
        sta PFence,x
        lda .dHunger,x
        sta PHunger,x
        lda #1
        jsr WrF
        dex
        bpl .demo
        lda #PENS
        sta Built
        lda #2
        sta Price
        lda #28
        sta Crowd
        lda #14
        sta Season
        lda #1
        sta Row
        lda #20
        sta MX
        jmp .demoEnd
.dKind  .byte 0, 2, 3, 5, 1
.dFence .byte 200, 150, 120, 90, 180
.dHunger .byte 10, 60, 140, 30, 90
.demoEnd
        ENDIF
        IFCONST ENDTEST         ; a build for looking at the end screen: see the Makefile
        lda #ENDTEST
        sta Over
        lda #22
        IF ENDTEST = 2
        lda #SEASONS-1
        ENDIF
        sta Season
        ENDIF
        rts

        INCLUDE "notes.inc"

        TABLES_RULES
        TABLES_COSTS R
        SLICE_END SL_RULES

; ============================== slice 2: the strip
        SLICE_START SL_STRIP

        INCLUDE "gen/tables2.inc"    ; first, where its pages waste least

        SUBROUTINE
Strip
        lda Over
        bne .turn
        lda Msg                 ; what the keeper just did, or why he could not
        beq .turn
        and #7
        clc
        adc #LINE_MSG1-1
        tax
        lda Frame
        lsr
        bcc .news               ; it counts down every other frame
        lda Msg
        sbc #8
        cmp #8
        bcs .keep
        lda #0
.keep   sta Msg
        jmp .news
.turn   lda Frame               ; news, turn about with the money
        and #$40
        beq .status
        ldx Over                ; the game is over
        dex
        bpl .news
        lda Cleared             ; the path is cleared: that, every other time
        beq .need
        ldx #LINE_SALARM
        lda Frame
        bmi .news
.need   ldy Row                 ; what the pen he stands in needs most
        ldx #LINE_NNOTBUILT
        cpy Built
        bcs .news
        ldx #LINE_NEMPTY
        lda PKind,y
        cmp #NO_KIND
        beq .news
        ldx #LINE_NLOOSE
        lda PState,y
        bne .news
        ldx #LINE_NMEND
        lda PFence,y
        cmp #WEAK+32
        bcc .news
        ldx #LINE_NVET
        lda PSICK,y
        bne .news
        ldx #LINE_NFEED
        lda PHunger,y
        cmp #HUNGRY
        bcs .news
        ldx #LINE_NWELL
.news   jsr SetLine
        jmp .draw
.status ; "SPR 90 $1000": six cells of two characters.
        lda Season
        and #3
        tay
        lda StSeaALo,y
        sta T48Ptr
        lda StSeaAHi,y
        sta T48Ptr+1
        lda StSeaBLo,y
        sta T48Ptr+2
        lda StSeaBHi,y
        sta T48Ptr+3
        lda Season
        lsr
        lsr
        tay
        lda StYearLo,y
        sta T48Ptr+4
        lda StYearHi,y
        sta T48Ptr+5
        ldy DispA
        lda StSignLo,y
        sta T48Ptr+6
        lda StSignHi,y
        sta T48Ptr+7
        ldy DispB
        lda StPairLo,y
        sta T48Ptr+8
        lda StPairHi,y
        sta T48Ptr+9
        ldy DispC
        lda StLastLo,y
        sta T48Ptr+10
        lda StLastHi,y
        sta T48Ptr+11
.draw   lda #COL_STRIP_BK
        sta WSYNC
        sta COLUBK              ; three cycles: Text48 must be reached at cycle 11
        lda #COL_STRIP
        jsr Text48
        rts
SetLine SETLINE LineLo, LineHi
        rts

        SLICE_END SL_STRIP

; ============================== slice 3: the title screen
        SLICE_START SL_TITLE

TestFlag3       .byte 0         ; not 0: no title screen. tools/compare.py sets it in a copy
TSetLine SETLINE TLineLo, TLineHi
        rts

        SUBROUTINE
TDrawX  jsr TSetLine
        sta WSYNC
        nop
        lda T2                  ; three cycles: the text must be reached at cycle 11
        jsr Text48
        rts
; TBadge: line X of the words, or thirteen empty lines if A is 0.
TBadge  bne TDrawX
        ldx #13
TGap    sta WSYNC
        dex
        bne TGap
        rts

; ---- the title screen. Up and down choose a line, left and right change
; it, SELECT changes the level, fire starts. It leaves by TBack with Level,
; SndOff and the random seed set.
        SUBROUTINE
Title
        lda #0
        sta TSel
        lda #$FF                ; nothing counts as newly pressed on the way in
        sta TPrev
        jsr DarkEnd
        lda TestFlag3
        beq TitleLoop
        jmp TBack
        ALIGN 8                 ; keeps the waits inside one page
TitleLoop
        FRAME_START
        inc TFrames
        bne .noHi
        inc TFrames+1
.noHi   lda SWCHA               ; right, left, down, up in bits 7 to 4
        eor #$FF
        and #$F0
        sta T0
        lda INPT4
        bmi .noFire
        inc T0                  ; bit 0 fire
.noFire lda SWCHB
        and #2
        bne .noSel
        lda T0
        ora #2                  ; bit 1 SELECT
        sta T0
.noSel  lda T0
        tax
        eor TPrev
        and T0                  ; newly pressed
        stx TPrev
        sta T1
        lsr T1
        bcc .stay
        lda TFrames             ; fire: the time spent here seeds the random numbers
        sta Rand
        lda TFrames+1
        sta Rand+1
        lda #$80                ; leave when this frame is done
        sta TSel
        jmp .drawn
.stay   lsr T1
        bcs .harder
        lda T1                  ; now up 4, down 8, left 16, right 32
        and #$0C
        beq .noUD
        lda TSel
        eor #1
        sta TSel
.noUD   lda T1
        and #$30
        beq .drawn
        ldx TSel
        beq .level
        lda SndOff
        eor #1
        sta SndOff
        jmp .drawn
.level  and #$20
        bne .harder
        dec Level
        bpl .drawn
        lda #2
        sta Level
        bne .drawn
.harder inc Level
        lda Level
        cmp #3
        bcc .drawn
        lda #0
        sta Level
.drawn  lda TFrames             ; the tyrannosaur crosses the screen
        lsr
        lsr
        and #$7F
        eor #$7F
        clc
        adc #4
        ldx #0
        jsr PosObject
        sta WSYNC
        sta HMOVE
        jmp TiShow
        ALIGN 16                ; keeps the wait inside one page
TiShow  VBLANK_END
        lda #227
        sta TIM64T
        lda #$D2
        sta COLUBK
        lda #$46
        sta COLUP0
        lda #5                  ; twice as wide, as in the park
        sta NUSIZ0
        lda #$F4
        sta COLUPF
        ldx #6
        jsr TGap
        ldy #TDINO_H-1
.dino   lda TDino,y
        sta WSYNC
        sta GRP0
        sta WSYNC
        dey
        bpl .dino
        sta WSYNC
        lda #0
        sta GRP0
        sta NUSIZ0
        lda #$FF                ; the ground
        sta PF0
        sta PF1
        sta PF2
        sta WSYNC
        sta WSYNC
        lda #0
        sta PF0
        sta PF1
        sta PF2
        ldx #6
        jsr TGap
        lda #$2A
        sta T2
        ldx #LINE_KEEPERS
        jsr TDrawX
        lda #$0E
        sta T2
        ldx #LINE_PADDOCK
        jsr TDrawX
        ldx #10
        jsr TGap
        lda #0
        jsr .pick
        lda Level
        clc
        adc #LINE_EASY
        tax
        jsr TDrawX
        lda #1
        jsr .pick
        lda SndOff
        clc
        adc #LINE_SOUNDON
        tax
        jsr TDrawX
        ldx #10
        jsr TGap
        lda #$0E
        sta T2
        ldx #LINE_FIRE
        lda TFrames
        and #$20
        jsr TBadge
        jmp TBottom
.pick   ldx #$08                ; the line chosen is bright
        cmp TSel
        bne .dim
        ldx #$1E
.dim    stx T2
        rts
        ALIGN 32                ; keeps the waits inside one page
TBottom
.bottom bit TIMINT
        bpl .bottom
        sta WSYNC
        OVERSCAN_START
        OVERSCAN_END
        lda TSel
        bmi .go
        jmp TitleLoop
.go     jmp TBack

        INCLUDE "gen/tables3.inc"
        SLICE_END SL_TITLE

; ============================== slice 4: the pages' sums, and the end's
        SLICE_START SL_SUMS

; NumDisp: the number in T0, T1 as three bytes for a text line, at X: an address, or
; for a page's numbers a slot of ShNum, in the RAM.
        SUBROUTINE
NumDisp cpx #$80
        bcs SNumDisp
        stx NumAt
        ldx #G0
        jsr SNumDisp
        ldx NumAt
        jmp WrNum
SNumDisp NUMDISP_BODY

; NumA: the sum A, in tens of dollars, as a number at X. NumCash: the till.
        SUBROUTINE
NumCash
        lda Cash
        sta T0
        lda Cash+1
        sta T1
        jmp NumDisp
NumA    sta T0
        lda #0
        sta T1
        jmp NumDisp

; Small: A, 0 to 99, as a plain number in slot X.
        SUBROUTINE
Small
        cmp #10
        bcs .two
        ora #$A0                ; one digit
        bne .put
.two    ldy #0
.ten    sec
        sbc #10
        iny
        cmp #10
        bcs .ten
        sta T0
        tya
        asl
        asl
        asl
        asl
        ora T0
.put    sta G0+1
        lda #22                 ; no dollar sign
        sta G0
        lda #10
        sta G1
        jmp WrNum

; ---- a page's work, one piece a frame. OAct says which:
;   1 the vet              2 a better fence         3 sell the animal
;   4 buy an animal        5 the catalogue's next   6 build the pen
;   7 the ticket's price   8 borrow                 9 repay
;  10 sell the park
;  11 stay open           12 clear the path        13 call the wardens
;  30 work out the page's numbers; 31 the rest of the books'
        SUBROUTINE
OfficeOp
        lda OAct
        bne .some
        lda OClose              ; leaving: the books borrowed the top line's money for the stalls
        beq .idle
.leave  ldx #DispA
        jsr NumCash
        rts
.idle   lda OSel                ; the bar has left sell the park: it must be chosen twice again
        cmp #4
        beq .ret
        lda #0
        sta Armed
.ret    rts
.some   cmp #30
        bcc .act
        jmp Numbers
.act    cmp #10
        bne .notS
        lda Armed               ; ---- sell the park: chosen twice             (sell_park)
        bne .sold
        lda #1
        sta Armed
        jmp OpDone
.sold   lda #4
        sta Over
        lda #1
        sta OClose
        lda #0
        sta OAct
        beq .leave
.notS   ldx Row
        cmp #1
        bne .n1
        lda PKind,x             ; ---- the vet                                  (vet)
        cmp #NO_KIND
        beq .jDone
        lda PSICK,x
        beq .jDone
        lda #VET
        jsr SPay
        lda #0
        sta PSICK,x
.jDone  jmp OpDone
.n1     cmp #2
        bne .n2
        cpx Built               ; ---- a better fence                           (better_fence)
        bcs .jDone
        jsr RdF                 ; (PGRADE is first)
        tay
        iny
        cpy #3
        bcs .jDone
        lda Cash
        cmp FenceCostLo,y
        lda Cash+1
        sbc FenceCostHi,y
        bcc .poor
        sec
        lda Cash
        sbc FenceCostLo,y
        sta Cash
        lda Cash+1
        sbc FenceCostHi,y
        sta Cash+1
        tya
        jsr WrF
        lda FenceMax,y
        sta PFence,x
        lda #E_FENCE
        jmp OpNote
.poor   lda #$FF                ; the till cannot pay: the page says so for a second
        sta Msg
        jmp OpDone
.n2     cmp #3
        bne .n3
        lda PKind,x             ; ---- sell the animal: in its pen, and well    (sell_animal)
        cmp #NO_KIND
        beq .jDone
        tay
        lda PState,x
        bne .jDone
        lda PSICK,x
        bne .jDone
        clc
        lda Cash
        adc KResaleLo,y
        sta Cash
        lda Cash+1
        adc KResaleHi,y
        sta Cash+1
        jsr SCapCash
        lda #NO_KIND
        sta PKind,x
        lda #E_SELL
        jmp OpNote
.n3     cmp #4
        bne .n4
        cpx Built               ; ---- buy the animal shown                     (buy_animal)
        bcs .jDone2
        lda PKind,x
        cmp #NO_KIND
        bne .jDone2
        ldy #PENS-1             ; one of each kind
        lda OKind
.own    cmp PKind,y
        beq .jDone2
        dey
        bpl .own
        tay
        lda Season
        lsr
        lsr
        cmp KOut,y
        bcc .jDone2
        lda Cash
        cmp KPriceLo,y
        lda Cash+1
        sbc KPriceHi,y
        bcc .poor
        sec
        lda Cash
        sbc KPriceLo,y
        sta Cash
        lda Cash+1
        sbc KPriceHi,y
        sta Cash+1
        sty PKind,x
        lda #0
        sta PState,x
        sta PHunger,x
        sta PSICK,x
        lda #E_BUY              ; and Y is the animal
        jmp OpNote
.jDone2 jmp OpDone
.n4     cmp #5
        bne .n5
        ldy OKind               ; ---- the next animal that is for sale yet
.nextK  iny
        cpy #KINDS
        bcc .k
        ldy #0
.k      lda Season
        lsr
        lsr
        cmp KOut,y
        bcc .nextK
        sty OKind
        jmp OpDone
.n5     cmp #6
        bne .n6
        cpx Built               ; ---- build this pen, if it is the next        (build_pen)
        bne .jDone2
        lda Cash
        cmp PenCostLo,x
        lda Cash+1
        sbc PenCostHi,x
        bcc .poor2
        sec
        lda Cash
        sbc PenCostLo,x
        sta Cash
        lda Cash+1
        sbc PenCostHi,x
        sta Cash+1
        lda FenceMax
        sta PFence,x
        lda #0
        jsr WrF
        inc Built
        lda #E_PEN
        jmp OpNote
.poor2  lda #$FF
        sta Msg
        jmp OpDone
.n6     cmp #7
        bne .n7
        ldy Price               ; ---- the ticket: a dollar more, and round again  (set_price)
        iny
        cpy #PRICE_MAX+1
        bcc .p
        ldy #1
.p      sty Price
        jmp OpDone
.n7     cmp #11
        bcc .loan
        cmp #12                 ; ---- the answer to the alarm                  (alarm)
        bcc .answered
        ldy #1
        sty Cleared
        cmp #13
        bcc .answered
        lda WardenT
        bne .answered
        lda #WARDEN_FEE
        jsr SPay
        lda #WARDEN_TICKS
        sta WardenT
.answered
        lda OAct
        sec
        sbc #11
        jsr NoAnswer
        lda #0
        sta Pending
        sta OAct
        lda #1
        sta OClose
        rts
.loan   cmp #8
        bne .n8
        ldy Level               ; ---- borrow $500, or what the bank will still lend  (borrow)
        sec
        lda CreditLo,y
        sbc Debt
        sta T0
        lda CreditHi,y
        sbc Debt+1
        bcc .jDone3
        bne .fifty
        lda T0
        cmp #50
        bcc .lend
.fifty  lda #50
.lend   sta T0
        clc
        adc Debt
        sta Debt
        bcc .b1
        inc Debt+1
.b1     lda T0
        clc
        adc Cash
        sta Cash
        bcc .jDone3
        inc Cash+1
        jmp OpDone
.n8     lda #50                 ; ---- repay $500, or what there is             (repay)
        ldy Debt+1
        bne .r1
        cmp Debt
        bcc .r1
        lda Debt
.r1     ldy Cash+1
        bne .r2
        cmp Cash
        bcc .r2
        lda Cash
.r2     sta T0
        sec
        lda Debt
        sbc T0
        sta Debt
        bcs .r3
        dec Debt+1
.r3     sec
        lda Cash
        sbc T0
        sta Cash
        bcs OpDone
        dec Cash+1
        jmp OpDone
OpNote  stx T0                  ; done, and it goes in the report's notes: A which thing, X the pen
        ora T0
        jsr NoteEv
OpDone  lda #30
        sta OAct
        rts
.jDone3 jmp OpDone

; Worth: what the park is worth, in T0, T1.                  (worth)
        SUBROUTINE
Worth
        sec
        lda Cash
        sbc Debt
        sta T0
        lda Cash+1
        sbc Debt+1
        sta T1
        ldx #PENS-1
.pen    ldy PKind,x
        cpy #NO_KIND
        beq .none
        clc
        lda T0
        adc KResaleLo,y
        sta T0
        lda T1
        adc KResaleHi,y
        sta T1
.none   dex
        bpl .pen
        ldy Built
        clc
        lda T0
        adc HalfPensLo,y
        sta T0
        lda T1
        adc HalfPensHi,y
        sta T1
        bmi .rts                ; below nothing
        lda #<MONEY_MAX         ; and counted as no more than the till can hold
        cmp T0
        lda #>MONEY_MAX
        sbc T1
        bcs .rts
        lda #<MONEY_MAX
        sta T0
        lda #>MONEY_MAX
        sta T1
.rts    rts

; EndSums: the game is over. The seasons it lasted, what the park is worth
; and its rank, then on to the end screen.                    (rank)
        SUBROUTINE
EndSums
        ldx #PENS-1             ; the report's last notes: the animals still out,
.out    jsr NoHome
        dex
        bpl .out
        lda Over                ; and the takings of a season cut short
        cmp #3
        bcc .whole
        jsr NoTake
.whole  ldx Season
        inx
        txa
        ldx #ShNum
        jsr Small
        jsr Worth
        lda Season
        lsr
        lsr
        clc
        adc #5                  ; closed or shut: ranked by the year
        ldy Over
        cpy #2
        beq .worth
        cpy #4
        bne .ranked
.worth  lda #0                  ; still open: by what it is worth
        ldy T1
        bmi .ranked
        ldx #0
.rank   lda T0
        cmp RankLo,x
        lda T1
        sbc RankHi,x
        bcc .got
        inx
        cpx #3
        bne .rank
.got    inx
        txa
        cmp #4                  ; the top rank is for a park that lasted the ten years, and is full
        bcc .ranked
        ldy Over
        cpy #4
        beq .third
        ldx #PENS-1
.full   ldy PKind,x
        cpy #NO_KIND
        beq .third
        dex
        bpl .full
        bmi .ranked
.third  lda #3
.ranked sta ERank
        ldx #ShNum+3
        jmp NumDisp

; Pct: A, 0 to 255, as 0 to 99 at X.
        SUBROUTINE
Pct
        stx T2
        ldy #100
        jsr SMul8
        ldx T2
        jmp Small

; Numbers: the numbers the page shows.
        SUBROUTINE
Numbers
        cmp #31
        bne .first
        lda Takings             ; ---- the books' second three
        sta T0
        lda Takings+1
        sta T1
        ldx #ShNum+9
        jsr NumDisp
        jsr Worth
        ldx #ShNum+12
        jsr NumDisp
        lda Name
        ldx #ShNum+15
        jsr Pct
        lda Stalls
        sta T0
        lda Stalls+1
        sta T1
        ldx #DispA
        jsr NumDisp
        jmp .done
.first  lda OPage
        beq .pen
        cmp #1
        beq .books
        jmp .done               ; the alarm has no numbers
.books  ldx #ShNum              ; ---- the books' first three
        jsr NumCash
        lda Debt
        sta T0
        lda Debt+1
        sta T1
        ldx #ShNum+3
        jsr NumDisp
        jsr SCosts
        ldx #ShNum+6
        jsr NumDisp
        jsr SCalcDraw            ; for the fair price
        lda #31
        sta OAct
        rts
.pen    ldx Row
        cpx Built
        bcc .isBuilt
        lda #0                  ; ---- not built: the till, and what building it costs
        sta OVar
        lda PenCostLo,x
        sta T0
        lda PenCostHi,x
        sta T1
        ldx #ShNum+3
        jsr NumDisp
        ldx #ShNum
        jsr NumCash
        jmp .done
.isBuilt
        lda PKind,x
        cmp #NO_KIND
        bne .animal
        lda #1                  ; ---- no animal: the till, and the catalogue
        sta OVar
        ldy OKind
        lda KPriceLo,y
        sta T0
        lda KPriceHi,y
        sta T1
        ldx #ShNum+3
        jsr NumDisp
        ldy OKind
        lda SDraw,y
        ldx #ShNum+6
        jsr Small
        ldy OKind
        lda SWagesLo,y
        sta T0
        lda SWagesHi,y
        sta T1
        ldx #ShNum+9
        jsr NumDisp
        ldx #ShNum
        jsr NumCash
        jmp .done
.animal lda #2                  ; ---- an animal: how it is, and its fence
        sta OVar
        lda PHunger,x
        ldx #ShNum
        jsr Pct
        ldx Row
        lda PFence,x
        ldx #ShNum+3
        jsr Pct
        ldx Row
        ldy PKind,x
        lda KResaleLo,y
        sta T0
        lda KResaleHi,y
        sta T1
        ldx #ShNum+6
        jsr NumDisp
        ldx Row
        jsr RdF
        tay
        cpy #2
        bcs .done
        lda FenceCostLo+1,y
        sta T0
        lda FenceCostHi+1,y
        sta T1
        ldx #ShNum+9
        jsr NumDisp
.done   lda #0
        sta OAct
        rts

SCosts  COSTS_BODY S
        PAY_BODY S
SMul8   MUL_BODY
SCalcDraw DRAW_BODY S
SCapCash CAP_BODY

; NoTake: this season's takings go down.
NoTake  ldx Season
        lda Takings
        jsr WrF1
        txa
        clc
        adc #40
        tax
        lda Takings+1
        jmp WrF1

        TABLES_SUMS
        TABLES_COSTS S
        TABLES_DRAW S
        SLICE_END SL_SUMS

; ============================== slice 5: the pages, and the end screen
        SLICE_START SL_PAGES

; Gap: X empty lines. MenuCol: bright if menu line A is the one chosen.
        SUBROUTINE
Gap     sta WSYNC
        dex
        bne Gap
        rts
MenuCol ldx #$06
        cmp OSel
        bne .dim
        ldx #$1E
.dim    stx T2
        rts

; MENU n, line: menu line n, the words' line `line`
        MAC MENU
        lda #{1}
        jsr MenuCol
        ldx #{2}
        jsr ShLine
        ENDM
; NUM label, slot: a label and the number in slot `slot`
        MAC NUM
        ldx #{1}
        ldy #ShNum+{2}*3
        jsr ShLab
        ENDM

; ---- a page. Entered from the park, late in a frame.
        SUBROUTINE
Office
        lda #0
        sta Msg
        sta OSel
        sta OKind
        sta OClose
        sta Armed
        sta AUDV0
        ldx OfficeOpen          ; 1 the pen's page, 2 the alarm
        dex
        beq .which
        ldx #2
.which  stx OPage
        lda #$FF
        sta OPrev               ; a button held on the way in does not count
        lda #30
        sta OAct
        jmp OEnd
        ALIGN 16                ; keeps the wait inside one page
OEnd
        OVERSCAN_END
OLoop
        FRAME_START
        lda OAct
        beq .read
        jmp OpGo              ; a sum is in hand: no buttons until it is done
.read   lda SWCHA               ; bit 4 up, bit 5 down
        eor #$FF
        and #$30
        sta T0
        lda INPT4
        bmi .noFire
        inc T0                  ; bit 0 fire
.noFire lda T0
        tax
        eor OPrev
        and T0                  ; newly pressed
        stx OPrev
        ldx OPage               ; which menu: the pen's three, the books, the alarm
        beq .pens
        inx
        inx
        bne .menu
.pens   ldx OVar
.menu   ldy MenuLen,x
        lsr
        bcs .fire
        and #$18                ; now bit 3 up, bit 4 down
        beq .op
        and #$08
        bne .up
        inc OSel
        cpy OSel
        bne .op
        lda #0
        sta OSel
        beq .op
.up     dec OSel
        bpl .op
        dey
        sty OSel
.op     jmp OpGo
.fire   lda PageBase,x          ; which action: by menu and line
        clc
        adc OSel
        tax
        lda Acts,x
        cmp #20
        bcs .screen
        sta OAct
        jmp OpGo
.screen cmp #23
        bne .page
        lda #1
        sta OClose
        jmp OpGo
.page   sec
        sbc #21                 ; 21 the books, 22 back to the pen
        eor #1
        sta OPage
        lda #0
        sta OSel
        lda #30
        sta OAct
        jmp OpGo
Acts    .byte 6, 8, 21, 23              ; a pen not built
        .byte 4, 5, 8, 21, 23           ; no animal
        .byte 1, 2, 3, 21, 23           ; an animal
        .byte 7, 8, 9, 22, 10           ; the books
        .byte 11, 12, 13                ; the alarm
MenuLen  .byte 4, 5, 5, 5, 3      ; lines on each menu: a pen not built, no animal, an animal; the books; the alarm
PageBase .byte 0, 4, 9, 14, 19    ; where each menu's actions begin in Acts
PageCol  .byte $F2, $62, $42      ; the pages' grounds

OpGo    jsr DoOp
        jmp OpBack
        ALIGN 16                ; keeps the wait inside one page
OpBack
        VBLANK_END
        lda #227
        sta TIM64T
        ldx OPage
        lda PageCol,x
        sta COLUBK
        ldx #5
        jsr Gap
        lda #$0E
        sta T2
        lda OPage
        beq .title
        cmp #1
        bne .alarm
        jmp DrawBooks
.alarm  jmp DrawAlarm
.title  lda Row                 ; the pen's number, or that the till cannot pay
        clc
        adc #LINE_PEN0
        tax
        lda Msg
        beq .named
        sbc #4                  ; (the carry is clear: five at a time)
        bcs .count
        lda #0
.count  sta Msg
        ldx #LAB_CASH           ; "CASH   SHORT"
        lda #23
        sta G0
        lda #$0F
        sta G0+1
        lda #12
        sta G1
        jsr ShLabG
        jmp .shown
.named  jsr ShLine
.shown
        ldx #3
        jsr Gap
        lda #$0A
        sta T2
        lda OVar
        beq Draw0
        cmp #1
        beq .d1
        jmp Draw2
.d1     jmp Draw1

; ---- a pen not built
Draw0
        NUM LAB_CASH, 0
        NUM LAB_COST, 1
        ldx #6
        jsr Gap
        lda #0
        jsr MenuCol
        ldx #LINE_BUILD
        lda Row
        cmp Built
        beq .next
        ldx #LINE_NOTYET        ; pens are built in order
.next   jsr ShLine
        MENU 1, LINE_BORROW
        MENU 2, LINE_BOOKS
        MENU 3, LINE_BACK
        jmp OBottom

; ---- no animal: the catalogue
Draw1
        NUM LAB_CASH, 0
        ldx #3
        jsr Gap
        lda OKind
        clc
        adc #LINE_K0
        tax
        jsr ShLine
        NUM LAB_COST, 1
        NUM LAB_DRAW, 2
        NUM LAB_WAGES, 3
        ldx #6
        jsr Gap
        MENU 0, LINE_BUY
        MENU 1, LINE_NEXT
        MENU 2, LINE_BORROW
        MENU 3, LINE_BOOKS
        MENU 4, LINE_BACK
        jmp OBottom

; ---- an animal
Draw2
        ldx Row
        lda PKind,x
        clc
        adc #LINE_K0
        tax
        jsr ShLine
        NUM LAB_HUNGER, 0
        NUM LAB_FENCE, 1
        ldy Row                 ; how it is
        ldx #LINE_OUT
        lda PState,y
        bne .state
        ldx #LINE_SICK
        lda PSICK,y
        bne .state
        ldx #LINE_HUNGRY
        lda PHunger,y
        cmp #HUNGRY
        bcs .state
        ldx #LINE_WELL
.state  jsr ShLine
        ldx #6
        jsr Gap
        MENU 0, LINE_VET
        lda #1
        jsr MenuCol
        ldx Row
        jsr RdF                 ; (PGRADE is first)
        cmp #2
        bcc .better
        ldx #LINE_BEST
        jsr ShLine
        jmp .sell
.better clc
        adc #LAB_TIMBER
        tax
        ldy #ShNum+9
        jsr ShLab
.sell   lda #2
        jsr MenuCol
        NUM LAB_SELL, 2
        MENU 3, LINE_BOOKS
        MENU 4, LINE_BACK
        jmp OBottom

; ---- the books
DrawBooks
        lda DrawNow             ; the price the visitors think fair, worked out here, where there is time
        asl
        rol
        rol
        and #3
        tay
        iny
        sty M1
        ldx #2
        jsr Gap
        lda #$0A
        sta T2
        NUM LAB_CASH, 0
        NUM LAB_DEBT, 1
        NUM LAB_COST, 2
        NUM LAB_TAKEN, 3
        lda DispA
        sta G0
        lda DispB
        sta G0+1
        lda DispC
        sta G1
        ldx #LAB_STALLS
        jsr ShLabG
        NUM LAB_WORTH, 4
        NUM LAB_NAME, 5
        ldy M1
        ldx #LAB_FAIR
        jsr ShPrice
        ldx #2
        jsr Gap
        lda #0
        jsr MenuCol
        ldy Price
        ldx #LAB_TICKET
        jsr ShPrice
        MENU 1, LINE_BORROW
        MENU 2, LINE_REPAY
        MENU 3, LINE_GOBACK
        lda Armed               ; chosen once: it asks, in another colour, to be chosen again
        beq .unsure
        lda #$3A
        sta T2
        bne .sells
.unsure lda #4
        jsr MenuCol
.sells  ldx #LINE_SELLPARK
        jsr ShLine
        jmp OBottom

; ---- the alarm
DrawAlarm
        ldx #LINE_ALARM
        jsr ShLine
        ldx #6
        jsr Gap
        ldy #0                  ; the first animal that is out
.who    lda PKind,y
        cmp #NO_KIND
        beq .nw
        lda PState,y
        bne .found
.nw     iny
        cpy #PENS-1
        bcc .who
.found  lda PKind,y
        cmp #NO_KIND
        bne .name
        lda #0
.name   clc
        adc #LINE_K0
        tax
        jsr ShLine
        ldx #LINE_OUT
        jsr ShLine
        ldx #10
        jsr Gap
        MENU 0, LINE_STAY
        MENU 1, LINE_CLEAR
        MENU 2, LINE_WARDENS
        jmp OBottom

        ALIGN 32                ; keeps the waits below inside one page
OBottom
.bottom bit TIMINT
        bpl .bottom
        sta WSYNC
        OVERSCAN_START
        lda #0
        sta COLUBK
        lda OClose
        bne .close
        OVERSCAN_END
        jmp OLoop
.close  lda #0
        sta Msg
        sta OfficeOpen
        jmp OWait

; ShPrice: label X and a price of Y dollars.
ShPrice lda #22                 ; no sign, and no more digits: the pairs' table has the price
        sta G0
        tya
        ora #$08
        clc
        adc #2
        sta G0+1
        lda #10
        sta G1
        jmp ShLabG

; ---- the end screen: still open or closed, how long it lasted, what the
; park is worth, a rank, and a badge for each thing done well. Then a menu:
; the report's QR code, or back to the title. Up and down choose, fire goes.
        SUBROUTINE
EndScreen
        lda #0
        sta AUDV0
        sta EFrames
        sta ESel
        lda #$FF                ; nothing counts as newly pressed on the way in
        sta EPrev
        jmp EnIn
        ALIGN 16                ; keeps the wait inside one page
EnIn    OVERSCAN_END            ; see out the park's last frame
        FRAME_START             ; and the sums have a dark frame: they can take long
        jsr Dark
        jsr DoSums
        jsr DarkEnd
EndLoop
        FRAME_START
        inc EFrames
        lda SWCHB               ; RESET: the title
        lsr
        bcc .title
        lda SWCHA               ; what is pressed now, a 1 for each
        eor #$FF
        and #$30
        sta T0
        lda INPT4
        bmi .noFire
        inc T0                  ; bit 0: fire
.noFire lda EPrev
        eor #$FF
        and T0
        sta T1                  ; newly pressed
        lda T0
        sta EPrev
        lda T1
        and #$30
        beq .noMove
        lda ESel
        eor #1
        sta ESel
.noMove lda T1
        lsr
        bcc EnShow
        lda ESel
        bne .title
        jmp ToCode
.title  jmp ToTitle
EnBack  lda #0                  ; from the code's screen, before the picture
        sta ESel
        lda #$FF
        sta EPrev
        jmp EnShow
        ALIGN 16                ; keeps the wait inside one page
EnShow
        VBLANK_END
        lda #227
        sta TIM64T
        ldx #$40                ; green for a park still open, red for one that is not
        lda Over
        lsr
        bcs .bk                 ; (closed and shut down are the odd ones)
        ldx #$C0
.bk     stx COLUBK
        ldx #8
        jsr Gap
        lda #$0E
        sta T2
        lda Over                ; closed by the bank, still open, or shut down
        clc
        adc #LINE_ECLOSED-1
        tax
        jsr ShLine
        ldx #6
        jsr Gap
        lda #$0A
        sta T2
        NUM LAB_SEASON, 0
        NUM LAB_WORTH, 1
        ldx #6
        jsr Gap
        lda #$1E
        sta T2
        lda ERank
        cmp #5
        bcs .gone
        adc #LINE_RANK0
        tax
        jsr ShLine
        jmp .badges
.gone   jsr ShGone              ; "GONE IN" and the year
.badges
        ldx #6
        jsr Gap
        lda #$0C
        sta T2
        ldx #LINE_DEBTFREE
        ldy #1
        lda Debt
        ora Debt+1
        beq .b1
        dey
.b1     tya
        jsr EBadge
        ldx #LINE_NEVERSHORT
        ldy #1
        lda Short
        beq .b2
        dey
.b2     tya
        jsr EBadge
        ldx #LINE_FULLPARK
        ldy #PENS-1
        lda #NO_KIND
.full   cmp PKind,y
        beq .no3
        dey
        bpl .full
        lda #1
        bne .b3
.no3    lda #0
.b3     jsr EBadge
        ldx #LINE_NOESCAPE
        ldy #1
        lda Escapes
        beq .b4
        dey
.b4     tya
        jsr EBadge
        ldx #6
        jsr Gap
        lda #0
        jsr MenuCol
        ldx #LINE_REPORT
        jsr ShLine
        lda #1
        jsr MenuCol
        ldx #LINE_AGAIN
        jsr ShLine
        jmp EWait
        ALIGN 16                ; keeps the waits inside one page
EWait
.bottom bit TIMINT
        bpl .bottom
        sta WSYNC
        OVERSCAN_START
        OVERSCAN_END
        jmp EndLoop

; EBadge: line X of the words, in colour T2, or thirteen empty lines if A is 0.
        SUBROUTINE
EBadge  bne .draw
        ldx #13
        jmp Gap
.draw   jmp ShLine

        SLICE_END SL_PAGES

; ============================== slice 6: labels and numbers
        SLICE_START SL_LABELS

        INCLUDE "gen/tables5.inc"   ; first, where its pages waste least

; DrawLab: label X in colour T2, and beside it the number whose three bytes are in
; G0 to G1. Two of its cells are looked up while Text48 would be waiting for the
; beam, so that a line of a page is no more than two lines after the last.
        SUBROUTINE
DrawLab
        lda SLabHi,x
        sta T48Ptr+1
        sta T48Ptr+3
        sta T48Ptr+5
        lda SLabLo,x
        sta T48Ptr
        clc
        adc #5
        sta T48Ptr+2
        adc #5
        sta T48Ptr+4
        ldx G0
        lda NmSignLo,x
        sta T48Ptr+6
        lda NmSignHi,x
        sta T48Ptr+7
        jmp .show
        ALIGN 64                ; keeps the loop inside one page
.show   sta WSYNC
        nop                     ; 2
        lda.w T2                ; 6
        nop                     ; 8
        bit T2                  ; 11  and from here it is Text48: see shared/text48.inc
        sta COLUP0              ; 14
        sta COLUP1              ; 17
        lda #$10                ; 19
        sta HMP0                ; 22
        lda #$20                ; 24
        sta HMP1                ; 27
        lda #9                  ; 29
        sta.w T48Line           ; 33
        nop                     ; 35
        nop                     ; 37
        sta RESP0               ; 40
        sta RESP1               ; 43
        lda #3                  ; 45
        sta WSYNC               ; 48
                                ; ---- line 1
        sta HMOVE               ; 3
        sta NUSIZ0              ; 6
        sta NUSIZ1              ; 9
        sta VDELP0              ; 12
        sta VDELP1              ; 15
        ldy G1                  ; 18  the number's last cell,
        lda NmLastLo,y          ; 22
        sta T48Ptr+10           ; 25
        lda NmLastHi,y          ; 29
        sta T48Ptr+11           ; 32
        ldy G0+1                ; 35  and the one before it
        lda NmPairLo,y          ; 39
        sta T48Ptr+8            ; 42
        lda NmPairHi,y          ; 46
        sta T48Ptr+9            ; 49
        nop                     ; 51
        nop                     ; 53
        bit T2                  ; 56
        sta HMCLR               ; 59
        nop                     ; 61
        sta T48Tmp              ; 64
.line
        lda T48Line             ; 67
        lsr                     ; 69
        tay                     ; 71
        lda (T48Ptr),y          ; 76
        sta GRP0                ; 3
        lda (T48Ptr+2),y        ; 8
        sta GRP1                ; 11
        lda (T48Ptr+4),y        ; 16
        sta GRP0                ; 19
        lda (T48Ptr+10),y       ; 24
        sta T48Tmp              ; 27
        lda (T48Ptr+8),y        ; 32
        tax                     ; 34
        lda (T48Ptr+6),y        ; 39
        ldy T48Tmp              ; 42
        sta GRP1                ; 45
        stx GRP0                ; 48
        sty GRP1                ; 51
        sta GRP0                ; 54
        nop                     ; 56
        dec T48Line             ; 61
        bpl .line               ; 64
.done
        IF ((.show) / 256) != ((.done) / 256)
            ECHO "DrawLab's line loop crosses a page"
            ERR
        ENDIF
        IF ((NmLastLo/256) != ((NmLastLo+12)/256)) || ((NmLastHi/256) != ((NmLastHi+12)/256)) || ((NmPairLo/256) != ((NmPairLo+170)/256)) || ((NmPairHi/256) != ((NmPairHi+170)/256))
            ECHO "the numbers' tables cross a page"
            ERR
        ENDIF
        sta WSYNC               ; 66
        lda #0                  ; 2
        sta GRP0                ; 5
        sta GRP1                ; 8
        sta GRP0                ; 11
        sta VDELP0              ; 14
        sta VDELP1              ; 17
        sta NUSIZ0              ; 20
        sta NUSIZ1              ; 23
        rts                     ; 29

        SLICE_END SL_LABELS

; ============================== slice 7: words
        SLICE_START SL_WORDS

        INCLUDE "gen/tables6.inc"   ; first, where its pages waste least

; DrawLine: line X of the words, drawn in colour T2.
        SUBROUTINE
DrawLine
        SETLINE SLineLo, SLineHi
DrawIt  sta WSYNC
        nop
        lda.w T2                ; four cycles, and with the next two the text is reached at cycle 11
        nop
        jmp Text48
; DrawGone: "GONE IN" and the year, by the rank.
DrawGone
        ldx #LINE_GONE
        SETLINE SLineLo, SLineHi
        ldy ERank
        lda YearLo-5,y
        sta T48Ptr+10
        lda #>YCell0
        sta T48Ptr+11
        jmp DrawIt
        SLICE_END SL_WORDS

; ============================== slice 8: the rules of a week
        SLICE_START SL_WEEK

; CrowdNow: tens of visitors in a whole week, as things stand, in A.  (crowd_now)
        SUBROUTINE
CrowdNow
        jsr WCalcDraw
        ldy Level
        lda LevelBy40,y
        clc
        adc Season
        tay
        lda CrowdA,y
        ldy DrawNow
        jsr WMul8                ; ... times the draw, over 64
        asl ProdLo
        rol
        asl ProdLo
        rol
        ldy Name
        jsr WMul8                ; ... times the name, over 256
        ldx Price
        ldy PriceCrowd,x
        jsr WMul8                ; ... times the share who pay the price, over 16
        asl
        asl
        asl
        asl
        sta T0
        lda ProdLo
        lsr
        lsr
        lsr
        lsr
        ora T0
        rts

; ---- the week, first part: the gate                         (_week)
        SUBROUTINE
WeekA
        jsr CrowdNow
        sta Crowd
        ldy OpenTicks
        jsr WMul8                ; for the ticks the path was open, of 64
        asl ProdLo
        rol
        asl ProdLo
        rol
        ldy Price
        jsr WMul8
        sta T1
        lda ProdLo
        sta T0
        clc
        adc Cash
        sta Cash
        lda Cash+1
        adc T1
        sta Cash+1
        jsr WCapCash
        clc
        lda Takings
        adc T0
        sta Takings
        lda Takings+1
        adc T1
        sta Takings+1
        rts                     ; OpenTicks is cleared by WeekB, which needs it for the stalls

; ---- the week's stalls money, between the two parts
        SUBROUTINE
WeekS
        lda Crowd               ; the stalls: a sixteenth of a dollar from each visitor who
        ldy OpenTicks           ; came, for each animal worth seeing
        jsr WMul8
        asl ProdLo
        rol
        asl ProdLo
        rol
        sta T2                  ; the visitors who came, in tens
        lda #0
        sta OpenTicks
        tay
        ldx #PENS-1
.seen   lda PKind,x
        cmp #NO_KIND
        beq .not
        lda PState,x
        bne .not
        lda PHunger,x
        cmp #HUNGRY
        bcs .not
        lda PSICK,x
        bne .not
        iny
.not    dex
        bpl .seen
        lda T2
        jsr WMul8
        lsr
        ror ProdLo
        lsr
        ror ProdLo
        lsr
        ror ProdLo
        lsr ProdLo              ; (the high byte is used up: at most five times 255)
        lda ProdLo
        clc
        adc Stalls
        sta Stalls
        bcc .s1
        inc Stalls+1
.s1     lda ProdLo
        clc
        adc Takings
        sta Takings
        bcc .s2
        inc Takings+1
.s2     lda ProdLo
        clc
        adc Cash
        sta Cash
        bcc .s3
        inc Cash+1
.s3     jsr WCapCash
        jmp YearLook            ; the report's look round

; ---- the week, second part: the park's name, the animals, a storm
        SUBROUTINE
WeekB
        ldy #0                  ; Y = 2: something is wrong for the visitors to see;
        ldx #PENS-1             ; 1: an animal is hungry, no more
.t      lda PKind,x
        cmp #NO_KIND
        beq .tn
        lda PState,x
        bne .yes
        lda PSICK,x
        bne .yes
        lda PHunger,x
        cmp #STARVING
        bcs .yes
        cmp #HUNGRY
        bcc .tn
        cpy #0
        bne .tn
        ldy #1
        bne .tn
.yes    ldy #2
.tn     dex
        bpl .t
        lda DrawNow             ; the fair price: $1, and $1 more for each 64 of draw
        lsr
        lsr
        lsr
        lsr
        lsr
        lsr
        clc
        adc #1
        cmp Price
        bcs .fair
        lda #2
        jsr WLoseName
        jmp .animals
.fair   tya
        beq .rise
        cpy #2
        bcc .animals            ; hungry: the name holds
        lda #1
        jsr WLoseName
        jmp .animals
.rise   lda Name
        cmp #255
        beq .animals
        inc Name
.animals
        ldx #0
.pen    lda PKind,x
        cmp #NO_KIND
        beq .skip
        lda PState,x
        beq .here
.skip   jmp .next
.here   ldy PKind,x
        lda PHunger,x
        clc
        adc KAppetite,y
        bcc .h
        lda #255
.h      sta PHunger,x
        lda PSICK,x
        beq .well
        inc PSICK,x
        cmp #SICK_MAX           ; as it was, before this week
        bcc .fence
        lda #NO_KIND            ; it dies
        sta PKind,x
        lda #NAME_DEATH
        jsr WLoseName
        txa
        ora #E_DIE
        jsr NoteEv
        jmp .next
.well   jsr Rand8
        sta T0
        lda #SICK_CHANCE
        ldy PHunger,x
        cpy #STARVING
        bcc .chance
        lda #STARVE_CHANCE
.chance cmp T0
        beq .fence
        bcc .fence
        lda #1
        sta PSICK,x
        lda #SND_SICK
        jsr Sfx
.fence  ldy PKind,x
        lda KWear,y
        ldy PHunger,x
        cpy #HUNGRY
        bcc .wear
        asl
.wear   sta T0
        lda PFence,x
        sec
        sbc T0
        bcs .f
        lda #0
.f      sta PFence,x
        cmp #WEAK
        bcs .next
        lda PSICK,x        ; a sick animal does not try its fence
        bne .next
        jsr Rand8
        sta T0
        lda #WEAK
        sec
        sbc PFence,x
        cmp T0
        beq .next
        bcc .next
        jsr Escape
.next   inx
        cpx #PENS
        beq .storm
        jmp .pen
.storm  ldy Level
        lda Season
        and #3
        clc
        adc LevelBy4,y
        tay
        jsr Rand8
        cmp Storm,y
        bcs .rts
        jsr Rand8
        and #31
        clc
        adc #24
        sta T0
        lda #SND_STORM
        jsr Sfx
        ldx Built
        dex
.s      lda PFence,x
        sec
        sbc T0
        bcs .sf
        lda #0
.sf     sta PFence,x
        dex
        bpl .s
.rts    rts

; Escape: the animal of pen X is out. Keeps X.               (_escape)
        SUBROUTINE
Escape
        lda #LOOSE
        sta PState,x
        jsr Fled                ; where it is on the path, when it moves, and the report's note
        inc Escapes
        bne .count
        dec Escapes
.count  lda #NAME_ESCAPE
        jsr WLoseName
        lda #1
        sta Pending
        lda #SND_ESCAPE
        jmp Sfx

WCalcDraw DRAW_BODY W
WMul8   MUL_BODY
WLoseName LOSE_BODY
WCapCash CAP_BODY

        TABLES_WEEK
        TABLES_DRAW W
        IFCONST DEMO
DemoOut ldx #3                  ; the tyrannosaur is out, by the third pen
        jsr Escape
        lda #2
        ldx #PPATH+3
        jmp WrF
        ENDIF

        SLICE_END SL_WEEK

; ============================== slices 9 to 11: the report's QR code
        SLICE_START SL_CODE

; CodeRoom: the code's own screen, from the end screen's menu, before the
; picture. Fire goes back there.
        SUBROUTINE
CodeRoom
        lda #$FF
        sta CdHeld
        jsr CodeInit
        jmp CdWork
        ALIGN 16                ; keeps the waits inside one page
CdFrame FRAME_START
        lda SWCHB               ; RESET: the title
        lsr
        bcs .stay
        jmp ToTitle
.stay   lda INPT4               ; fire, newly pressed
        and #$80
        eor #$80
        tax
        eor CdHeld
        stx CdHeld
        bpl CdWork
        cpx #0
        beq CdWork
        jmp EndAgain
CdWork  jsr CdDo
        jmp CdPict
        ALIGN 16
CdPict  VBLANK_END
        lda #227
        sta TIM64T
        lda #QR_ROUND
        sta COLUBK
        ldx #6
        jsr CdGap
        jsr CodeKernel
        ldx #4
        jsr CdGap
        lda #$0E
        sta T2
        ldx #LINE_SCAN1
        jsr ShLine
        ldx #LINE_SCAN2
        jsr ShLine
        lda #$1E                ; yellow: something the buttons do
        sta T2
        ldx #LINE_FIREBACK
        jsr ShLine
        jmp CdBot
        ALIGN 16
CdBot   bit TIMINT
        bpl CdBot
        sta WSYNC
        OVERSCAN_START
        jsr CdDo
        jmp CdOver
        ALIGN 16
CdOver  OVERSCAN_END
        jmp CdFrame

; CdGap: X empty lines.
CdGap   sta WSYNC
        dex
        bne CdGap
        rts

; PkStart: nothing of the report is written yet. A is 0.
PkStart sta PN
        sta PCHK
        sta PI
        sta PX
        lda #5
        sta PNB
        rts

        INCLUDE "qr/code.inc"
        HOP SL_CODE, CodeWork
HopTo   = $F7F9

        SLICE_START SL_PACK
        INCLUDE "pack.inc"
        HOP SL_PACK, PackWork
PkHop   = $F7F9

        SLICE_START SL_MESS
        INCLUDE "qr/message.inc"
        HOP SL_MESS, MessWork

; ============================== the last slice, always there
        ORG SL_FIXED*$800
        RORG $F800

Text48  TEXT48_BODY             ; first, as its loops must not cross a page

        INCLUDE "pos.inc"

; ------------------------------------------------------------ start
        SUBROUTINE
Start
        COLD_START
        lda #1
        sta Level
ToTitle                         ; after FRAME_START
        ldx #$FF
        txs
        lda #0
        sta AUDV0
        jsr Dark                ; see this frame out: it has only just begun
        SLICE SL_TITLE
        jmp Title
TBack   FRAME_START             ; a new game: clear all but the choices made
        jsr Dark
        ldx #KeepFrom-$80-1
        lda #0
.clear  sta $80,x
        dex
        bpl .clear
        dec Frame               ; the first is 0
        jsr WipeRam
        lda #GATE_X+1           ; the gate posts are missile 0, set in its place once
        ldx #2
        jsr PosObject
        sta WSYNC
        sta HMOVE
        sta WSYNC
        sta HMCLR
        SLICE SL_RULES
        jsr InitGame
        IFCONST DEMO
        IF DEMO > 1
        SLICE SL_WEEK
        jsr DemoOut
        ENDIF
        ENDIF
        jsr MapF
        jsr Pace
        jsr Plan
        jsr DarkEnd
MainLoop
        FRAME_START
        inc Frame
        lda SWCHB               ; RESET: back to the title
        lsr
        bcs .play
        jmp ToTitle
.play   jsr VLogic              ; this frame's share of the rules
        lda #1
        sta CTRLPF              ; a mirrored playfield
        lda #>GfxPage
        sta G0+1
        sta G1+1
        lda #>ColPage
        sta C1+1
        jmp MVbl
        ALIGN 16                ; keeps the wait inside one page
MVbl    VBLANK_END
        lda #227                ; 191 lines and a little: the picture's length
        sta TIM64T
        SLICE SL_STRIP
        jsr Strip               ; back about cycle 35 of a line
        lda #>RailPage
        sta T48Ptr+1
        lda #0
        sta REFP0
        sta REFP1
        sta BPen

; BandNext: the four lines above pen BPen's band, with the RAM in the window. They
; place its two sprites. Then BandLine, in slice SL_FLOOR, draws the band and
; comes back here for the next.
BandNext
        lda #RAM_FLOOR
        sta $3E
        sta WSYNC               ; ---- a black line: everything off
        lda #0
        sta COLUBK
        sta PF0
        sta PF1
        sta PF2
        sta GRP0
        sta GRP1
        sta ENAM0               ; 23
        ldx BPen
        cpx #PENS
        beq .queue              ; 30
        lda SC_R+K0R,x
        sta REFP0
        lda SC_R+K1N,x
        sta NUSIZ1
        lda SC_R+K0N,x
        sta NUSIZ0              ; 51
        ldy SC_R+K1X,x
        lda SC_R+K0X,x
        ldx #0                  ; 61
        jsr PosObject           ; its WSYNC at 72. A line: the pen's animal
        tya
        ldx #1
        jsr PosObject           ; a line: the keeper, or an animal on the path
        ldx BPen                ; 72, for an animal on the path
        ; ---- the animal's health: four dashes at the gate end, on this line
        ; and the next. The playfield is mirrored, so the dashes are taken
        ; away again before the beam reaches the other side.
        sta WSYNC
        sta HMOVE               ; 3
        lda SC_R+KHC,x          ; 7
        sta COLUPF              ; 10
        lda SC_R+KHD,x          ; 14
        sta PF1                 ; 17  before dot 16
        lda SC_R+K0G,x
        sta G0                  ; 24
        lda SC_R+K1G,x
        sta G1                  ; 31
        lda SC_R+K1C,x
        sta C1                  ; 38  its colours, line by line
        lda #0                  ; 40
        sta PF1                 ; 43  after dot 47, before dot 112
        lda SC_R+KRAIL,x
        sta T48Ptr              ; 50  the fence's rails (the words' pointers are free here)
        lda SC_R+K0C,x
        sta COLUP0              ; 57
        lda Ground,x            ; 61
        sta WSYNC
        sta COLUBK              ; 3   the band's top line: bare ground
        lda SC_R+KHD,x          ; 7
        sta PF1                 ; 10
        ldy #2                  ; 12
        sty ENAM0               ; 15  the gate post, in the animal's colour
        lda SC_R+KPF,x          ; 19
        sta BPf                 ; 22
        lda #SL_FLOOR           ; 24  the pictures in the window
        sta $3F                 ; 27
        ldy #BAND_H-2           ; 29
        lda (G1),y              ; 34
        tax                     ; 36
        lda #0                  ; 38
        sta PF1                 ; 41
        lda BPf                 ; 44
        sta COLUPF              ; 47  the fence's colour, for the lines below
        lda (G0),y              ; 52
        inc BPen                ; 57
        jmp BandLine            ; 60
.queue  lda #SL_FLOOR
        sta $3F
        jmp Queue               ; 39: and it comes back to Bottom

        ALIGN 8
Bottom  bit TIMINT
        bpl Bottom
        SAME_PAGE Bottom, Bottom+5
        sta WSYNC
        OVERSCAN_START
        jsr OLogic
        IFCONST SLACK           ; a test build: time thrown away, to see how much is to spare
        ldy #SLACK*13
.burn   dey
        bne .burn
        ENDIF
        lda OfficeOpen          ; a page is about to open: it needs no plan
        bne .noPlan
        lda Sub                 ; the picture is planned on the second and fourth frames of
        beq .noPlan             ; a tick's four. The first has the loose animals to move,
        cmp #2                  ; which can take most of the time there is; the third
        beq .pace               ; places the animals in their pens
        cmp #1
        bne .plan
        lda Tick                ; the second frame of a week's last tick counts the stalls'
        cmp #TICKS_PER_WEEK-1   ; money, and has no time left
        beq .noPlan
.plan   jsr MapF
        jsr Plan
        jmp .noPlan
.pace   lda Tick                ; (nor has the frame of the season's account)
        ora Week
        beq .noPlan
        jsr MapF
        jsr Pace
.noPlan SLICE SL_FLOOR
        jsr PlanSound
        inc Sub                 ; here, not after the wait: the wait ends late in the frame's last line
        lda Sub
        and #3
        sta Sub
        lda Over                ; the game is over: after a moment, the end screen
        beq .going
        inc OverT
        lda OverT
        cmp #150
        bcc .going
        SLICE SL_PAGES
        jmp EndScreen
.going  lda OfficeOpen          ; a page has its own frames
        beq OWait
        SLICE SL_PAGES
        jmp Office              ; and comes back to OWait late in its last frame: the picture's plan
                                ; from before the page will do for one frame
        ALIGN 16                ; keeps the wait inside one page
OWait   OVERSCAN_END
        jmp MainLoop

; Dark, DarkEnd: a frame with no picture, for work too long for the time round
; one. Dark is after FRAME_START, and the work is between the two.
        SUBROUTINE
Dark    bit TIMINT
        bpl Dark
        sta WSYNC
        lda #227
        sta TIM64T
        rts
DarkEnd bit TIMINT
        bpl DarkEnd
        sta WSYNC
        OVERSCAN_START
.over   bit TIMINT
        bpl .over
        rts
        SAME_PAGE Dark, DarkEnd+15

; ToCode, EndAgain: from the end screen to the code's, and back.
ToCode  SLICE SL_CODE
        jmp CodeRoom
EndAgain
        jsr DoSums
        jmp EnBack
DoSums  SLICE SL_SUMS
        jsr EndSums
        SLICE SL_PAGES
        rts

; CdDo: the work on the QR code, for as long as there is time. It ends in any of three slices.
CdDo    jsr CodeWork
        SLICE SL_CODE
        rts
; DoOp: OfficeOp, for the pages.
DoOp    SLICE SL_SUMS
        jsr OfficeOp
        SLICE SL_PAGES
        rts

; ShLine, ShLab, ShGone: DrawLine, DrawLab and DrawGone, from any slice. ShLab's number is
; in slot Y of ShNum; ShLabG's is in G0 to G1 already.
ShGone  lda #SL_WORDS
        sta $3F
        jsr DrawGone
        jmp BackS
ShLine  lda #SL_WORDS
        sta $3F
        jsr DrawLine
        lda curslice
        sta $3F
        rts
ShLab   lda #RAM_FLOOR
        sta $3E
        lda SC_R,y
        sta G0
        lda SC_R+1,y
        sta G0+1
        lda SC_R+2,y
        sta G1
ShLabG  lda #SL_LABELS
        sta $3F
        jsr DrawLab
BackS   lda curslice
        sta $3F
        rts

; MapF: the park's RAM in the window. Keeps A.
MapF    pha
        lda #RAM_FLOOR
        sta $3E
        pla
        rts

; ------------------------------------------------------------ the RAM, from a slice
; RamRd: A = the byte at (rp),y in RAM bank X. RamWr: A to it; rp is on the
; half that is read, and comes back on the half that is written. Both keep Y.
RamRd   stx $3E
        lda (rp),y
        jmp RBack
RamWr   stx $3E
        tax
        lda rp+1
        ora #$04
        sta rp+1
        txa
        sta (rp),y
        jmp RBack
; Byte X of the park's bank, and of its second page. They keep X and Y, and
; the flags are A's.
RdF     lda #RAM_FLOOR
        sta $3E
        lda SC_R,x
        jmp RBack
RdF1    lda #RAM_FLOOR
        sta $3E
        lda SC_R+$100,x
RBack   pha
        lda curslice
        sta $3F
        pla
        rts
WrF     jsr MapF
        sta SC_W,x
        jmp RBack
WrF1    jsr MapF
        sta SC_W+$100,x
        jmp RBack
; WrNum: the number in G0 to G1, to slot X of ShNum.
WrNum   jsr MapF
        lda G0
        sta SC_W,x
        lda G0+1
        sta SC_W+1,x
        lda G1
        sta SC_W+2,x
        jmp BackS

; WipeRam: the park's bank, all noughts.
        SUBROUTINE
WipeRam lda #RAM_FLOOR
        sta $3E
        lda #0
        tax
.wipe   sta SC_W,x
        sta SC_W+$100,x
        inx
        bne .wipe
        rts

; ------------------------------------------------------------ the picture's plan
; These have the park's RAM in the window.

; Pace: where each pen's animal stands and which way it faces. This is for show:
; the rules do not know where an animal stands. Once a tick, on the frame that
; does not plan the picture.
        SUBROUTINE
Pace
        ldx #PENS-1
.pen    lda PKind,x
        cmp #NO_KIND
        beq .home
        lda PState,x
        bne .home
        lda PSICK,x
        bne .next               ; sick: it stands where it is
        lda PFence,x
        cmp #WEAK
        bcs .holds
        lda Frame               ; the fence may go: it is at it, pushing
        lsr
        lsr
        lsr
        and #1
        clc
        adc #98
        ldy #8
        bne .set
.holds  lda PHunger,x
        cmp #HUNGRY
        bcc .paces
        lda #22                 ; hungry: it waits at the gate
        ldy #0
        beq .set
.paces  lda TickNo              ; it walks up and down its pen
        lsr
        clc
        adc PacePhase,x
        and #63
        ldy #8                  ; going out, facing the fence
        cmp #32
        bcc .step
        eor #63                 ; coming back, facing the gate
        ldy #0
.step   clc
        adc #40
        bne .set
.home   lda HomeX,x
        ldy #0
.set    sta SC_W+K0X,x
        tya
        sta SC_W+K0R,x
.next   dex
        bpl .pen
        rts

; Plan: what each band draws on the next frame.
        SUBROUTINE
Plan
        ldx #PENS-1             ; first, which animal is on the path beside each pen: the last of
        lda #$FF                ; them if there are two, and $FF for none
.clear  sta SC_W+ONPATH,x
        dex
        bpl .clear
.seek   inx                     ; from 0
        lda PState,x
        beq .in
        lda PKind,x
        cmp #NO_KIND
        beq .in
        ldy SC_R+PPATH,x
        txa
        sta SC_W+ONPATH,y
.in     cpx #PENS-1
        bne .seek
        ldx #PENS-1
.band   lda #$F8                ; ---- the pen's own animal. An empty pen's gate post: plain, or faint if not built
        cpx Built
        bcc .post
        lda Faint,x
.post   sta SC_W+K0C,x
        lda #$25                ; the gate post: four dots, unless an animal says otherwise
        sta SC_W+K0N,x
        ldy PKind,x
        cpy #NO_KIND
        beq .none
        ldy PState,x
        beq .isIn
.none   lda #<BlankGfx          ; no animal, or it is out
        jmp .set0
.isIn   ldy PKind,x
        lda PHunger,x           ; the gate post is a gauge: eight dots wide for a full
        cmp #FEED_AT            ; animal, then four, two and one as it gets hungrier
        lda #$35
        bcc .wide
        lda PHunger,x
        cmp #HUNGRY
        lda #$25
        bcc .wide
        lda PHunger,x
        cmp #STARVING
        lda #$15
        bcc .wide
        lda #$05
.wide   sta SC_W+K0N,x
        lda PHunger,x           ; a hungry animal loses its colour: grey, then dark
        cmp #HUNGRY
        lda AnimCol,y
        bcc .fed
        lda PHunger,x
        cmp #STARVING
        lda #$0A
        bcc .fed
        lda #$04
.fed    sta SC_W+K0C,x
        lda PSICK,x        ; a sick animal blinks
        beq .well
        lda Frame
        and #$20
        beq .well
        lda #<BlankGfx
        bne .set0
.well   lda AnimLo,y
.set0   sta SC_W+K0G,x
        ; ---- its health: four green dashes when it is well. Sick, they are red,
        ; and one goes each week until the vet comes or it dies
        lda #0
        ldy PKind,x
        cpy #NO_KIND
        beq .dash
        ldy PState,x
        bne .dash               ; out of its pen
        ldy PSICK,x
        cpy #5
        bcc .weeks
        ldy #4
.weeks  lda HealthCol,y
        sta SC_W+KHC,x
        lda HealthDots,y
.dash   sta SC_W+KHD,x
        ; ---- the keeper, an animal on the path, or the two turn about
        ldy SC_R+ONPATH,x
        cpx Row
        bne .other
        tya
        bmi .keeper
        lda Sub                 ; turn about, each time the picture is planned
        lsr
        lsr
        bcs .animal
.keeper lda MX
        asl
        clc
        adc #X0
        sta SC_W+K1X,x
        ldy #<Keeper0
        lda Job                 ; at work: he moves on the spot
        beq .walks
        lda Frame
        and #8
        bne .setK
        beq .alt
.walks  lda MX
        and #2
        beq .setK
.alt    ldy #<Keeper1
.setK   tya
        sta SC_W+K1G,x
        lda #<ColKeeper
        sta SC_W+K1C,x
        lda #0
        sta SC_W+K1N,x
        jmp .fence
.other  tya
        bmi .blank
.animal lda PState,y            ; a darted animal blinks
        cmp #DARTED
        bne .show
        lda Frame
        and #8
        beq .blank
.show   lda PKind,y
        tay
        lda AnimLo,y
        sta SC_W+K1G,x
        lda AnimColLo,y
        sta SC_W+K1C,x
        lda #PATH_X
        sta SC_W+K1X,x
        lda #5
        sta SC_W+K1N,x
        bne .fence
.blank  lda #<BlankGfx
        sta SC_W+K1G,x
        lda #<ColKeeper         ; any colours: the pointer must stay in its page
        sta SC_W+K1C,x
        lda #X0
        sta SC_W+K1X,x
        lda #0
        sta SC_W+K1N,x
.fence  ldy #4                  ; ---- the fence: four rails when sound, fewer as it wears
        cpx Built
        bcs .rails
        lda PFence,x
        cmp #WEAK+64
        bcs .rails
        dey
        cmp #WEAK+40
        bcs .rails
        dey
        cmp #WEAK+16
        bcs .rails
        dey
        cmp #WEAK
        bcs .rails
        dey
.rails  lda RailLo,y
        sta SC_W+KRAIL,x
        cpx Built               ; its colour
        bcc .built
        lda Faint,x
        bne .setPf
.built  lda PFence,x
        cmp #WEAK
        bcs .holds
        lda Frame               ; about to give: it flashes red and white
        and #$10
        beq .red
        lda #$0E
        bne .setPf
.red    lda #$46
        bne .setPf
.holds  cmp #WEAK+32
        lda #$F8                ; sound
        bcs .setPf
        lda #$38                ; wearing thin
.setPf  sta SC_W+KPF,x
        dex
        bmi .planned
        jmp .band
.planned
        rts

PacePhase .byte 0, 23, 41, 12, 52  ; so the five do not walk in step
HealthDots .byte $AA, $AA, $A8, $A0, $80   ; by the weeks it has been sick
HealthCol  .byte $C8, $48, $48, $48, $48

; ------------------------------------------------------------ the rules, shared
; Each routine is the Python method named beside it.

; Rand8: the next random number in A. Keeps X and Y.          (rand8)
        SUBROUTINE
Rand8
        lsr Rand+1
        ror Rand
        bcc .noTap
        lda Rand+1
        eor #$B4
        sta Rand+1
.noTap  lda Rand
        eor Rand+1
        rts

; Sfx: ask for sound A. A louder event wins over one still playing. Keeps X, Y.
        SUBROUTINE
Sfx
        sta SfxNew
        lda SndOff
        bne .no
        lda SndT
        beq .take
        lda SfxNew
        cmp Snd
        bcc .no
.take   lda SfxNew
        sta Snd
        lda #$FF
        sta SndT
.no     rts

; Roam: the animal of pen X, if it is loose, moves along the path.  (_roam)
        SUBROUTINE
Roam
        lda PKind,x
        cmp #NO_KIND
        beq .rts
        lda PState,x
        cmp #LOOSE
        bne .rts
        lda SC_R+PMOVE,x
        sec
        sbc #1
        sta SC_W+PMOVE,x
        bne .rts
        ldy PKind,x
        lda KMove,y
        sta SC_W+PMOVE,x
        lda SC_R+PPATH,x
        sta T0
        lda KMeat,y             ; a meat-eater keeps away from the keeper on the path
        beq .random
        lda MX
        cmp #LENGTH-NEAR
        bcc .random
        lda T0
        cmp Row
        beq .random
        bcs .plus
        bcc .minus
.random jsr Rand8
        and #1
        beq .minus
.plus   lda T0
        cmp #PENS-1
        bcc .up
.down   dec T0                  ; the end of the path: it turns back
        jmp .put
.minus  lda T0
        beq .up
        dec T0
        jmp .put
.up     inc T0
.put    lda T0
        sta SC_W+PPATH,x
.rts    rts

        NOTES_FIXED

; ---- a frame's work before the picture
        SUBROUTINE
VLogic
        lda Over
        bne .rts
        lda Sub
        bne .v1
        SLICE SL_RULES
        jmp DoKeeper
.v1     cmp #1
        bne .v2
        SLICE SL_RULES
        jsr Scare
        lda Tick                ; no scare falls on a week's last tick, so there is time
        cmp #TICKS_PER_WEEK-1
        bne .rts
        SLICE SL_WEEK
        jmp WeekA
.v2     cmp #2
        bne .money
        lda Tick
        cmp #TICKS_PER_WEEK-1
        bne .rts
        SLICE SL_WEEK
        jmp WeekB
.money  SLICE SL_RULES
        jmp CashDisp
.rts    rts

; ---- and after it
        SUBROUTINE
OLogic
        lda Over
        bne .rts
        lda Sub
        bne .o1
        jsr MapF
        ldx #0
.roam   jsr Roam
        inx
        cpx #PENS
        bne .roam
        SLICE SL_RULES
        jmp Wardens
.o1     cmp #1
        bne .o2
        lda Tick
        cmp #TICKS_PER_WEEK-1
        bne .rts
        SLICE SL_WEEK
        jmp WeekS
.o2     cmp #2
        bne .stick
        SLICE SL_RULES
        jmp DoClock
.stick  SLICE SL_RULES
        jmp ReadStick
.rts    rts

        INCLUDE "gen/tables15.inc"

        IF * > $FFFC
            ECHO "the last slice is", [* - $FFFC]d, "bytes too long"
            ERR
        ENDIF
        ECHO "the last slice:", [$FFFC - *]d, "bytes free"
        ORG SL_FIXED*$800 + $7FC
        RORG $FFFC
        .word Start
        .word Start
