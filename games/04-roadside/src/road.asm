; road.asm: Roadside.
;
; A 32K cartridge with RAM of its own (type 3E), 262 lines a frame.
;
; The rules are the Python version's, sims/road_model.py, and tools/compare.py
; holds this file to it tick by tick: same order of work, same random numbers.
; Change a rule there first, then here.
;
; A tick is four frames. Each frame has two spells of spare time, one before
; the picture (V) and one after (O), so a tick's work is cut into parts:
;
;   V0 the keeper; what a season has cost   O1 the money, as the strip shows it
;   V1 the far side's lots, and their cars
;   V2 the near side's
;   V3 a new car; the clock, week and season   O3 how busy the road is, in a new week;
;                                              read the stick; open a page
;
; After every picture, Plan (slice 1) works out who is drawn where.
;
; The cartridge's 32K is sixteen slices of 2K. The last is always at $F800.
; One of the others, or one of 32 RAM banks of 1K, is in the window below it, at
; $F000: write a slice's number to $3F, or a RAM bank's to $3E. The RAM is read
; at $F000 and written at $F400. So code that works on the RAM directly has to
; be in the last slice, or go through one of its small routines (RdF, WrF).

        PROCESSOR 6502
        INCLUDE "tia.inc"
        INCLUDE "frame.inc"
        INCLUDE "numdisp.inc"
T48_NO_PREP     = 1             ; the words here set the six pointers themselves
        INCLUDE "text48.inc"
        INCLUDE "gen/tables1.inc"

SL_ROAD         = 0             ; the picture: the street and the road
SL_PLAN         = 1             ; who is drawn where in it, and the sound
SL_RULES        = 2             ; the rules, but for those of a car, which are in the last
SL_STRIP        = 3             ; the status strip
SL_TITLE        = 4
SL_SUMS         = 5             ; the pages' sums, and the end screen's
SL_PAGES        = 6             ; the pages, and the end screen
SL_LABELS       = 7             ; labels and numbers,
SL_WORDS        = 8             ; and lines of words, for those
SL_CODE         = 9             ; the report's QR code: its screen and its squares (shared/qr/code.inc),
SL_PACK         = 10            ; what it says (pack.inc),
SL_MESS         = 11            ; and that as the code's message (shared/qr/message.inc)
SL_FIXED        = 15            ; the last

RAM_TOWN        = 0             ; the RAM bank with the lots, and the report's notes
RAM_QR          = 2             ; the QR code's letters and message,
RAM_PIC         = 3             ; and its squares

; ---- RAM bank RAM_TOWN. Never read the write addresses: a read there writes
; rubbish. So no INC, DEC or shifts on this memory: read, change, write.
SC_R            = $F000
SC_W            = $F400
LKIND           = 0             ; 12: what stands on each lot, 0-5, or 6 for nothing
LSTOCK          = 12            ; 12: what it has left to sell
LWAIT           = 24            ; 12: not 0: a car is at the door, and waits this many ticks more
LSEC            = 36            ; 12: that car has been served once already, next door
LHAND           = 48            ; 12: $80: a hired hand serves here. 1: one was let go this season, and is still to be paid
; the report's notes (notes.inc). Two bytes each, low then high, or eight low and eight high
V_CARS          = 60            ; 8, 8: cars that found nothing: sold out, by kind; 6 none in town; 7 all busy
V_STOCK         = 76            ; what restocking cost, in tens of dollars,
V_ROUNDS        = 78            ; and how many times
V_FULL          = 80            ; what the till had no room for, in tens of dollars
V_TOTAL         = 82            ; all that was taken
V_SHORTS        = 84            ; 1: seasons the till could not pay in full,
V_FIRST         = 85            ; 1: and the first of them, from 1
V_BOARDS        = 86            ; 3: the seasons the billboards were bought in,
V_EXIT          = 89            ; 1: and the exit sign, or 0
V_PARTED        = 90            ; 1: not 0: a building was pulled down
V_OLDS          = 91            ; 1: how many buildings others have followed on their lot. OLDS+1: more than there are lines for
V_UNTOLD        = 92            ; 1: and that with no such end, but 63 at most;
V_COST          = 93            ; what they cost, less what they fetched,
V_RAN           = 95            ; and what they and their hands cost to keep
RAM_TABS        = 97            ; tables that are read with this RAM in the window: see tools/make_tables.py
V_DUE           = RAM_TABS + RAM_TABS_N ; 2: the costs of the season about to end, in tens of dollars
        IF V_DUE + 2 > 256
            ECHO "the lots' RAM runs past its first page"
            ERR
        ENDIF
; and in its second page
TAKES           = 0             ; 80: each season's takings, 40 low bytes and 40 high
BOOKS           = 80            ; 50: as each year ended: the cash, 10 low bytes and 10 high, the debt, the same, and the name
; and in its third and fourth, a line of ROW bytes for each building: twelve for the
; last there has been on each lot, and then those that others have followed
ROWS            = $200
OLDS            = 21            ; as many of those as a report has room for, with nothing left out
F_KIND          = 0             ; the lot * 16, and its kind and 1. 0: there has been none
F_BUILT         = 1             ; the season it was built in,
F_GONE          = 2             ; and pulled down
NOT_GONE        = $FF
F_PAID          = 3             ; seasons a hand was paid for,
F_FIRST         = 4             ; and the first of them
F_SERVED        = 5             ; 2: cars served:
F_OWN           = 7             ; 2: by the keeper himself,
F_SECOND        = 9             ; 2: and on their second stop
F_GAVE          = 11            ; 2: and those that gave up waiting
ROWS1           = 256/ROW       ; how many of the lines are in the first page: see RowAt
        IF [LOTS+OLDS-ROWS1]*ROW > 256
            ECHO "the lines of the notes run past their RAM bank"
            ERR
        ENDIF

COL_FAR         = $1C
COL_NEAR        = $9C
COL_LOTBK       = $00
COL_SHOULDER    = $D0
COL_ROAD        = $04
COL_DASH        = $0C
COL_GAUGE       = $C8
COL_HAND        = $0E
COL_CAR0        = $3A
COL_CAR1        = $AC
COL_STRIP       = $0E
COL_STRIP_BK    = $90

SND_CAR         = 1             ; a car pulls in
SND_SERVE       = 2             ; a car pays
SND_STOCK       = 3
SND_BUILD       = 4
SND_SEASON      = 5
SND_LOST        = 6             ; later numbers win over earlier ones

        SEG.U ram
        ORG $80
; The report's code is made and shown in the first part, up to KeepEnd: see code_zp.inc
Frame           ds 1
Sub             ds 1            ; which of the tick's four frames
TickNo          ds 2            ; ticks played
Tick            ds 1            ; 0-63 in the week
Week            ds 1            ; 0-12
Holiday         ds 1            ; 1: a holiday week
Side            ds 1            ; the keeper: 0 the far side of the road, 1 the near
KX              ds 1            ; and how far along it, 0-47
Busy            ds 1
Job             ds 1            ; 0 none, 1 serving, 2 restocking
JobLot          ds 1
WkServed        ds 1            ; not 0: a car was served this week
WkLost          ds 1            ; not 0: one was lost
Road            ds 1            ; how busy the road is this week
StickNow        ds 1            ; 0 none, 1 left, 2 right, 3 up, 4 down
FireNow         ds 1
PrevStick       ds 1            ; the stick as it was a tick ago: a page opens on a new push only
AttX            ds 1
BlinkOr         ds 1
RoadX           ds 2            ; the two cars passing on the road
RoadOn          ds 2            ; $FF seen, 0 not
CarMask         ds 2            ; per side: bit n set = a car waits at lot n
AX0             ds 2            ; per side, for the kernel: x of player 0
AX1             ds 2
ANu0            ds 2            ; NUSIZ of player 0
ANu1            ds 2
AG0             ds 2            ; picture of player 0: 0 none, 1 keeper, 2 car, 3 keeper at work
AG1             ds 2
Gauge           ds 8            ; per side, four playfield bytes: each lot's stock
HandPF          ds 8            ; and its hired hand
KeepEnd
Season          ds 1            ; 0-39; 0 is spring 1950
Cash            ds 2            ; tens of dollars
Debt            ds 2
Takings         ds 2            ; this season
Short           ds 1            ; not 0: a season's costs once went on the debt
Name            ds 1            ; the town's name
Signs           ds 1            ; billboards, 0-3
Exit            ds 1            ; 1: the town's sign is on the bypass
Over            ds 1            ; 0 open, 1 closed, 2 survived, 3 sold
MPtr            ds 12           ; six pointers to building pictures
TmpC0           ds 1
TmpC1           ds 1
G0              ds 2            ; roadside pointers: pictures and colours
G1              ds 2
C0              ds 2
C1              ds 2
Temp            ds 1
MaskA           ds 1
MaskB           ds 1
LotIx           ds 1
T0              ds 1
T1              ds 1
T2              ds 1
M1              ds 1
M2              ds 1
ProdLo          ds 1
AisleCnt        ds 1            ; scratch for the numbers
DispA           ds 1            ; the money as the strip shows it: sign and thousands,
DispB           ds 1            ; hundreds and tens,
DispC           ds 1            ; units (of ten dollars)
Snd             ds 1            ; the sound playing
SndT            ds 1            ; frames it has left; $FF = just asked for
ShopOpen        ds 1            ; not 0: the game is stopped and a page is on screen
KeepFrom                        ; a new game clears everything before this
Rand            ds 2
Level           ds 1            ; 0 easy, 1 normal, 2 hard
SndOff          ds 1
Armed           ds 1            ; not 0: sell the town has been chosen once, and waits for a second fire
curslice        ds 1            ; the slice in the window: what a call to the last slice goes back to
RamEnd
rp              = MPtr          ; where RamRd and RamWr look (the pictures' and the words', only while they are drawn)
TSel            = Tick          ; the title screen borrows these
TPrev           = Week
TFrames         = TickNo
; The pages borrow memory the picture uses. It is worked out again on the
; way back (Plan).
ShNum           = AX0           ; 15: five numbers as the strip shows them, three bytes each
ShSel           = Gauge+3       ; the menu line chosen
ShAct           = Gauge+4       ; what to do this frame: see ShopOp
ShClose         = Gauge+5
ShType          = Gauge+6       ; 0 an empty lot: what to build. 1 a building
ShPrev          = Gauge+7       ; buttons held last frame
ShKind          = HandPF        ; the catalogue's page
ShShow          = HandPF+1      ; the kind named on screen
ShPage          = HandPF+2      ; 1: the books are on screen
ShHand          = HandPF+3      ; 1: the building has a hand
ShSlot          = LotIx         ; the lot the page is open for
; The end screen borrows these.
ERank           = MaskA         ; the rank, as tools/make_tables.py lists them
EPrev           = MaskB         ; fire held last frame
EKinds          = LotIx         ; a bit for each kind of building standing
EFull           = Temp          ; how many lots are built on
EFrames         = StickNow      ; frames since the game ended
ESel            = ShSel         ; the line of the menu chosen: 0 the report's code, 1 back to the title
T48Ptr          = MPtr          ; the strip borrows the buildings' pointers
T48Line         = TmpC0
T48Tmp          = TmpC1
KindNow         = MPtr          ; 12: what stands on each lot: see Kinds
ShWage          = M2            ; the hand of the lot asked about: see LotNow
        IF RamEnd > $F0
            ECHO "too little room left for the stack"
            ERR
        ENDIF

        INCLUDE "code_zp.inc"
        INCLUDE "gen/qrtab.inc"
        INCLUDE "notes.inc"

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
        rts
        ENDM

; TLINE colour-variable, routine: draw the line the pointers are set to.
        MAC TLINE
        sta WSYNC
        nop
        lda {1}                 ; three cycles: Text48 must be reached at cycle 11
        jsr {2}
        ENDM

; TGAP n: n blank lines
        MAC TGAP
        ldx #{1}
.gap    sta WSYNC
        dex
        bne .gap
        ENDM

; ---- six buildings in a row. {1} = side, {2} = their colour
        MAC LOT_ROW
        lda #6                  ; three copies of each player, 32 pixels apart
        sta NUSIZ0
        sta NUSIZ1
        lda #{2}
        sta COLUP0
        sta COLUP1
        lda #MX
        ldx #0
        jsr PosObject
        lda #MX+16
        ldx #1
        jsr PosObject
        ldx #{1}*6
        jsr LotPics             ; the six pointers: the lots are in the RAM
        ; The six pictures of a line are written to the two players as the
        ; beam passes: each player is drawn three times and is given a new
        ; picture between its copies. The loop is exactly one line, 76
        ; cycles, and must start 61 cycles into a line. It is under 64 bytes,
        ; so starting it on a multiple of 64 keeps it inside one page.
        jmp .go
        ALIGN 64
.go     sta WSYNC
        ldx #11
.wait   dex
        bne .wait
        ldy #2*ROW_H-1
        bit Temp
.line   lda (MPtr+8),y          ; fifth building, kept for later in the line
        sta TmpC0
        lda (MPtr+10),y         ; sixth
        sta TmpC1
        lda (MPtr),y            ; first
        sta GRP0
        lda (MPtr+2),y          ; second
        sta GRP1
        lda (MPtr+6),y          ; fourth
        tax
        lda (MPtr+4),y          ; third
        nop
        nop
        nop
        bit Temp
        sta GRP0                ; cycle 41: after copy one of player 0, before copy two
        stx GRP1                ; 44
        lda TmpC0
        sta GRP0                ; 50
        lda TmpC1
        sta GRP1                ; 56
        dey
        bpl .line
        IF ((.wait) / 256) != ((.line - 1) / 256)
            ECHO "the row's wait crosses a page"
            ERR
        ENDIF
        IF ((.line) / 256) != ((. ) / 256)
            ECHO "the row's loop crosses a page"
            ERR
        ENDIF
        sta WSYNC
        lda #0
        sta GRP0
        sta GRP1
        ENDM

; ---- a strip of marks under (or over) the six buildings, drawn with the
; playfield: two lines, then one to clear it. {1} = the four bytes, {2} = colour.
; A lot is four playfield dots wide. The playfield is drawn twice across the
; screen, so each register is written twice a line: once for each half.
        MAC PFSTRIP
        lda #{2}
        sta COLUPF
        ldx #2
.g      sta WSYNC
        lda #0                  ; 2
        sta PF0                 ; 5
        lda {1}                 ; 8
        sta PF1                 ; 11  lot 1
        lda {1}+1               ; 14
        sta PF2                 ; 17  lots 2 and 3
        nop
        nop
        nop
        nop                     ; 25
        lda {1}+2               ; 28
        sta PF0                 ; 31  lot 4: after the left PF0 is drawn, before the right
        lda {1}+3               ; 34
        nop
        nop                     ; 38
        sta PF1                 ; 41  lots 5 and 6
        lda #0                  ; 43
        nop
        nop
        nop                     ; 49
        sta PF2                 ; 52
        dex
        bne .g
        sta WSYNC
        lda #0
        sta PF0
        sta PF1
        ENDM

; ---- the roadside: the keeper, and the cars that have pulled in. {1} = side
        MAC SHOULDER
        lda AX0+{1}
        ldx #0
        jsr PosObject
        lda AX1+{1}
        ldx #1
        jsr PosObject
        sta WSYNC
        sta HMOVE
        lda #COL_SHOULDER
        sta COLUBK
        lda ANu0+{1}
        sta NUSIZ0
        lda ANu1+{1}
        sta NUSIZ1
        ldx AG0+{1}
        lda AisleGfxLo,x
        sta G0
        lda AisleColLo,x
        sta C0
        ldx AG1+{1}
        lda AisleGfxLo,x
        sta G1
        lda AisleColLo,x
        sta C1
        ldy #AISLE_H-1
.aisle  sta WSYNC
        lda (G0),y
        sta GRP0
        lda (G1),y
        sta GRP1
        lda (C0),y
        sta COLUP0
        lda (C1),y
        sta COLUP1
        dey
        bpl .aisle
        sta WSYNC
        lda #0
        sta GRP0
        sta GRP1
        ENDM

; ============================== slice 0: the picture
        SEG rom
        SLICE_START SL_ROAD

        INCLUDE "gen/tables0.inc"
        SAME_PAGE AisleGfx, AisleEnd

Street  ldx #TOP_GAP
.top    sta WSYNC
        dex
        bne .top

        LOT_ROW 0, COL_FAR
        PFSTRIP Gauge, COL_GAUGE
        PFSTRIP HandPF, COL_HAND
        SHOULDER 0

        ; ---- the road: a car each way, and a broken line between them
        lda RoadX
        ldx #0
        jsr PosObject
        lda RoadX+1
        ldx #1
        jsr PosObject
        sta WSYNC
        sta HMOVE
        lda #COL_ROAD
        sta COLUBK
        lda #5                  ; twice as wide
        sta NUSIZ0
        sta NUSIZ1
        lda #8
        sta REFP1               ; the second car faces the other way
        lda #COL_CAR0
        sta COLUP0
        lda #COL_CAR1
        sta COLUP1
        lda #COL_DASH
        sta COLUPF
        sta WSYNC
        ldy #ROADCAR_H-1
.lane0  sta WSYNC
        lda RoadCarGfx,y
        and RoadOn
        sta GRP0
        dey
        bpl .lane0
        sta WSYNC
        lda #0
        sta GRP0
        sta WSYNC
        lda #$60
        sta PF0
        lda #$66
        sta PF1
        sta PF2
        sta WSYNC
        sta WSYNC
        lda #0
        sta PF0
        sta PF1
        sta PF2
        sta WSYNC
        ldy #ROADCAR_H-1
.lane1  sta WSYNC
        lda RoadCarGfx,y
        and RoadOn+1
        sta GRP1
        dey
        bpl .lane1
        sta WSYNC
        lda #0
        sta GRP1
        sta REFP1
        sta WSYNC

        SHOULDER 1
        lda #COL_LOTBK
        sta COLUBK
        PFSTRIP HandPF+4, COL_HAND
        PFSTRIP Gauge+4, COL_GAUGE
        LOT_ROW 1, COL_NEAR

        jmp Bottom

        SLICE_END SL_ROAD

TOP_GAP         = 1
URGENT          = 24            ; ticks left at which a waiting car begins to blink

; ============================== slice 1: who is drawn where
        SLICE_START SL_PLAN

        INCLUDE "gen/tables4.inc"

; Plan: who draws what on the next frame, and the sound. It runs after
; the picture.
        SUBROUTINE
Plan
        ; ---- the keeper glides to the place the rules put him
        lda KX
        asl
        clc
        adc #MX-3
        sta T0
        lda AttX
        cmp T0
        beq .there
        bcc .right
        sbc #1
        bcs .glide
.right  adc #1
.glide  sta AttX
.there  ldx #0                  ; sold-out buildings show their shutters 16 frames in 32
        lda Frame
        and #$10
        beq .steady
        ldx #8
.steady stx BlinkOr

        ; ---- the cars passing on the road
        lda Frame
        asl
        tax
        ldy #$FF
        cpx #144
        bcc .c0
        ldx #0
        ldy #0
.c0     stx RoadX
        sty RoadOn
        lda Frame
        asl
        clc
        adc #100
        sta T0
        ldy #$FF
        lda #143
        sec
        sbc T0
        bcs .c1
        lda #0
        ldy #0
.c1     sta RoadX+1
        sty RoadOn+1

        ; ---- the sound
        ldx Snd
        lda SndT
        beq .quiet
        cmp #$FF
        bne .sounding
        lda SndLen,x            ; just asked for
        sta SndT
.sounding
        dec SndT
        lda SndT
        lsr
        ldy SndMode,x
        beq .flat
        dey
        beq .rise
        dey
        beq .fall
        and #2                  ; warble
        asl
        bpl .add
.fall   eor #$FF                ; the pitch falls as the number grows
        sec
        bcs .sum
.rise
.add    clc
.sum    adc SndF,x
        bne .pitch              ; always
.flat   lda SndF,x
.pitch  sta AUDF0
        lda SndC,x
        sta AUDC0
        lda SndV,x
.quiet  sta AUDV0

        ; ---- one side's cars, stock and hands: the far side and the near, turn about
        lda Frame
        and #1
        tax
        jsr SideS

        ; ---- who draws what on each side of the road
        ldx #1
.plan   ldy CarMask,x
        lda SplitA,y
        sta MaskA               ; what one player can draw
        lda SplitB,y
        sta MaskB               ; what is left over
        cpx Side
        bne .twoFree
        ; The keeper has player 0. Player 1 draws the cars if it can. If
        ; not, it draws part A and part B on alternate frames.
        lda AttX
        sta AX0,x
        lda #0
        sta ANu0,x
        ldy #1
        lda Job                 ; at work: wave the arms
        beq .pose
        lda Frame
        and #8
        beq .pose
        ldy #3
.pose   sty AG0,x
        ldy MaskA
        lda MaskB
        beq .p1
        lda Frame
        lsr
        bcc .p1
        ldy MaskB
        bcs .p1
.twoFree
        ; No keeper here: player 0 draws part A, player 1 part B.
        ldy MaskA
        lda DrawX,y
        sta AX0,x
        lda DrawNu,y
        sta ANu0,x
        lda #0
        cpy #0
        beq .none0
        lda #2
.none0  sta AG0,x
        ldy MaskB
.p1     lda DrawX,y
        sta AX1,x
        lda DrawNu,y
        sta ANu1,x
        lda #0
        cpy #0
        beq .none1
        lda #2
.none1  sta AG1,x
        dex
        bpl .plan
        rts

; Sounds, by number. Mode: 0 one note, 1 rising, 2 falling, 3 warble.
SndLen  .byte 0,  4,  6, 12, 16, 20, 18
SndC    .byte 0, 12,  4,  4, 12, 12,  8
SndF    .byte 0, 20,  9,  6,  8, 14, 18
SndV    .byte 0,  3,  5,  7,  8,  7,  8
SndMode .byte 0,  0,  0,  1,  1,  2,  0

        SLICE_END SL_PLAN

; ============================== slice 2: the rules
        SLICE_START SL_RULES

Seed    .word 1                 ; tools/compare.py writes these three
TestMode .byte 0, 1             ; 1: skip the title. Then the level

; Each routine is the Python method named beside it. The rules for a car are in the
; last slice, where the RAM the lots are in can be reached at once.

; Owe: if the till is below nothing, the shortfall goes on the debt.  (_pay)
        SUBROUTINE
Owe
        lda Cash+1
        bpl .rts
        sec
        lda Debt
        sbc Cash
        sta Debt
        lda Debt+1
        sbc Cash+1
        sta Debt+1
        lda #0
        sta Cash
        sta Cash+1
.rts    rts

; ---- a tick's first quarter: the keeper; and in a season's last tick, what it has cost.
; Nothing that counts can change after him before it is paid, and then there is no time for this.
        SUBROUTINE
V0      jsr DoKeeper
        lda Tick
        cmp #TICKS_PER_WEEK-1
        bne .rts
        lda Week
        cmp #WEEKS-1
        bne .rts
        jsr Costs
        ldx #V_DUE
        lda T0
        jsr WrF
        inx
        lda T1
        jmp WrF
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
        ldx JobLot
        ldy #0
        sty Job
        cmp #1
        bne .restock
        jmp KeepServe
.restock
        jsr LotNow
        cpy #NO_KIND
        beq .rts
        lda FullTab,y
        sec
        sbc T2
        sta T0                  ; cars served since it was last filled
        txa
        clc
        adc #LSTOCK
        tax
        lda FullTab,y
        jsr WrF
        lda UnitTab,y
        sta T1
        lda #0
        ldy T0
        beq .cost
.mul    clc
        adc T1
        dey
        bne .mul
.cost   sta T0
        sec
        lda Cash
        sbc T0
        sta Cash
        bcs .paid
        dec Cash+1
.paid   jsr NoStock             ; for the report
        jsr Owe
        lda #SND_STOCK
        jmp Sfx
.rts    rts
.free   ldx #0
        lda Side
        beq .far
        ldx #6
.far    stx T0
        lda KX
        lsr
        lsr
        lsr
        clc
        adc T0
        tax                     ; X = the lot he stands at
        lda FireNow
        beq .move
        jsr LotNow
        cpy #NO_KIND
        beq .move
        lda T1
        beq .noCar
        lda #SERVE_TICKS
        sta Busy
        lda #1
        bne .job
.noCar  lda T2
        cmp FullTab,y
        bcs .move
        lda #RESTOCK_TICKS
        sta Busy
        lda #2
.job    sta Job
        stx JobLot
        rts
.move   lda StickNow
        cmp #1
        bne .notL
        lda KX
        beq .rts2
        dec KX
        rts
.notL   cmp #2
        bne .notR
        lda KX
        cmp #LENGTH-1
        bcs .rts2
        inc KX
.rts2   rts
.notR   cmp #3
        bne .notU
        lda Side                ; up: across the road from the near side
        beq .rts2
        bne .cross
.notU   cmp #4
        bne .rts2
        lda Side                ; down: across from the far side
        bne .rts2
.cross  lda Side
        eor #1
        sta Side
        lda #ROW_TICKS
        sta Busy
        rts

; ---- the clock                                              (end of step, _week)
        SUBROUTINE
TickEnd
        inc Tick
        lda Tick
        cmp #TICKS_PER_WEEK
        bcc .rts
        lda #0
        sta Tick
        lda WkLost
        bne .wk
        lda WkServed
        beq .wk
        lda Name
        cmp #255
        beq .wk
        inc Name                ; a good week
.wk     lda #0
        sta WkLost
        sta WkServed
        jsr Rand8
        cmp #HOLIDAY
        lda #0
        bcs .h
        lda #1
.h      sta Holiday
        inc Week
        lda Week
        cmp #WEEKS
        bcc .road
        lda #0
        sta Week
        jmp SeasonEnd
.road                           ; how busy the road is this week: after the picture, see ORules
.rts    rts

; ---- the season's account                                   (_season_end)
        SUBROUTINE
SeasonEnd
        ldx #V_DUE              ; the costs were worked out at the start of the tick: see V0
        jsr RdF
        sta T0
        inx
        jsr RdF
        sta T1
        sec
        lda Cash
        sbc T0
        sta Cash
        lda Cash+1
        sbc T1
        sta Cash+1
        bpl .paid
        jsr Owe                 ; the till is short: it goes on the debt
        lda #1
        sta Short
        jsr NoShort             ; for the report
.paid   jsr HandsPaid           ; the hands let go this season have been paid, and are off the books
        jsr NoSeason            ; the report's notes, before the takings start again
        lda #0
        sta Takings
        sta Takings+1
        lda #SND_SEASON
        jsr Sfx
        ldx Level
        lda CreditLo,x
        cmp Debt
        lda CreditHi,x
        sbc Debt+1
        bcs .open
        lda #1                  ; over the limit: closed
        sta Over
        rts
.open   inc Season
        lda Season
        cmp #SEASONS
        bcc .rts
        lda #SEASONS-1
        sta Season
        lda #2                  ; ten years
        sta Over
.rts    rts

; Costs: T0, T1 = a season's costs, in tens of dollars.        (costs)
        SUBROUTINE
Costs
        lda Season
        lsr
        lsr
        ldx Level
        clc
        adc LevelBase10,x
        tax
        lda RatesTab,x
        sta T0
        lda #0
        sta T1
        jsr LotCosts            ; the upkeep of what stands there, and the hands' wages
        ldy Signs
        beq .int
.sg     lda #SIGN_UPKEEP_T
        jsr AddT
        dey
        bne .sg
.int    lda Debt+1              ; interest: the debt over 32
        asl
        asl
        asl
        sta M1
        lda Debt
        lsr
        lsr
        lsr
        lsr
        lsr
        ora M1
        jmp AddT

; SetRoad: how busy the road is.                               (traffic)
        SUBROUTINE
SetRoad
        lda Level
        asl
        ora Exit
        tax
        lda TrafBase,x
        clc
        adc Season
        tax
        lda TrafTab,x
        sta T0
        lsr
        lsr
        lsr
        lsr
        sta T1
        jsr Standing            ; Y = how many buildings there are
        tya
        sec
        sbc #LONG_STREET        ; each building past the eighth: two sixteenths more
        bcs .long
        lda #0
.long   asl                     ; and carry is clear
        adc Signs               ; each billboard: a sixteenth more
        tay
        lda T0
        cpy #0
        beq .hol
.s      clc
        adc T1
        dey
        bne .s
.hol    ldy Holiday
        beq .set
        asl                     ; a holiday week: twice as many
        bcc .set
        lda #255
.set    sta Road
        rts

; ---- the money as the strip shows it: Cash to DispA, DispB, DispC
        SUBROUTINE
CashDisp
        lda Cash
        sta T0
        lda Cash+1
        sta T1
        ldx #DispA
        NUMDISP_BODY

; ---- a new game. The RAM is clear
        SUBROUTINE
InitGame
        ldx #RAM_TABS
.tabs   lda RamTabs-RAM_TABS,x
        jsr WrF
        inx
        cpx #<[RAM_TABS+RAM_TABS_N]
        bne .tabs
        ldx #LOTS-1
        lda #NO_KIND
.fill   jsr WrF                 ; LKIND is the first of the bank
        dex
        bpl .fill
        ldx #START_LOT
        lda #0                  ; one gas station
        jsr WrF
        lda FullTab
        ldx #LSTOCK+START_LOT
        jsr WrF
        ldx #START_LOT          ; for the report: the first building
        lda #1
        jsr NewRow
        lda TestMode            ; tools/compare.py: no title, a known game
        beq .chosen
        lda TestMode+1
        sta Level
        lda Seed
        sta Rand
        lda Seed+1
        sta Rand+1
.chosen ldx Level
        lda StartCashLo,x
        sta Cash
        lda StartCashHi,x
        sta Cash+1
        lda #<START_DEBT_T
        sta Debt
        lda #>START_DEBT_T
        sta Debt+1
        lda #START_NAME
        sta Name
        lda #1
        sta Side
        lda #START_X
        sta KX
        IFCONST DEMO            ; a built-up town, for the site's pictures
        ldx #LOTS-1
.demo   lda DemoKinds,x
        jsr WrF
        dex
        bpl .demo
        ldx #3*LOTS-1
.demo2  txa
        pha
        lda DemoStock,x
        pha
        lda DemoAt,x
        tax
        pla
        jsr WrF
        pla
        tax
        dex
        bpl .demo2
        lda #17
        sta Season
        lda #<1234
        sta Cash
        lda #>1234
        sta Cash+1
        lda #2
        sta Signs
        ENDIF
        jsr SetRoad
        jsr CashDisp
        rts
        IFCONST DEMO
DemoKinds .byte 4, 1, 2, 5, 0, 6,  3, 1, 0, 2, 4, 6
DemoStock .byte 9, 10, 3, 16, 12, 0,  6, 0, 5, 8, 12, 0
DemoHands .byte $80, $80, $80, 0, $80, 0,  $80, 0, 0, $80, $80, 0
DemoWait  .byte 0, 200, 0, 0, 200, 0,  0, 0, 200, 0, 0, 0
DemoAt
.N      SET 0
        REPEAT LOTS
        .byte LSTOCK+.N
.N      SET .N+1
        REPEND
.N      SET 0
        REPEAT LOTS
        .byte LHAND+.N
.N      SET .N+1
        REPEND
.N      SET 0
        REPEAT LOTS
        .byte LWAIT+.N
.N      SET .N+1
        REPEND
        ENDIF

; ---- after the picture: the strip's numbers, the stick, and which quarter of the tick is next
        SUBROUTINE
ORules
        lda Sub
        cmp #3
        bne .over
        lda Tick                ; a new week: there is no time for this with the week's own work
        bne .over
        jsr SetRoad
.over   lda Over
        beq .run
        jmp OEnd
.run    lda Sub
        cmp #1
        bne .o3
        jsr CashDisp
        jmp OEnd
.o3     cmp #3
        beq .stick
        jmp OEnd
.stick  ; read the stick for the tick to come
        ldx #0
        lda SWCHA
        asl
        bcc .sRight
        asl
        bcc .sLeft
        asl
        bcc .sDown
        asl
        bcs .read
        ldx #3
        bne .read
.sDown   ldx #4
        bne .read
.sLeft   ldx #1
        bne .read
.sRight  ldx #2
.read   stx StickNow
        ldx #0
        lda INPT4
        bmi .noFire
        inx
.noFire stx FireNow
        ; A new push toward the buildings, with nothing in hand: the lot's
        ; page. The tick to come is then played with the stick at rest.
        lda #3                  ; on the far side they are up the screen,
        ldx Side
        beq .dir
        lda #4                  ; on the near side, down
.dir    cmp StickNow
        bne .noShop
        cmp PrevStick
        beq .noShop             ; held since the last tick: not a new push
        ldy Busy
        bne .noShop
        sta PrevStick
        ldx #0
        lda Side
        beq .far
        ldx #6
.far    stx T0
        lda KX
        lsr
        lsr
        lsr
        clc
        adc T0
        sta ShSlot
        lda #1
        sta ShopOpen
        lda #0
        sta StickNow
        sta FireNow
        beq .tick
.noShop lda StickNow
        sta PrevStick
.tick   inc TickNo
        bne OEnd
        inc TickNo+1
OEnd
        lda Sub
        clc
        adc #1
        and #3
        sta Sub
        rts

        NOTES_RULES

        TABLES_RULES
        SLICE_END SL_RULES

; ============================== slice 3: the status strip
        SLICE_START SL_STRIP

        INCLUDE "gen/tables2.inc"    ; first, where its pages waste least

        SUBROUTINE
Strip
        lda Over                ; the game is over: say so, turn about with the money
        beq .status
        lda Frame
        and #$40
        beq .status
        lda #LINE_CLOSED-1
        clc
        adc Over
        tax
        jsr SetLine
        jmp .draw
.status
        ; The status strip, "SPR 50$1500": six cells of two characters.
        lda Season
        and #3
        tay
        lda StMonALo,y
        sta T48Ptr
        lda StMonAHi,y
        sta T48Ptr+1
        lda StMonBLo,y
        sta T48Ptr+2
        lda StMonBHi,y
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
        lda #COL_LOTBK
        sta COLUBK
        jmp SBack

SetLine SETLINE LineLo, LineHi

        ALIGN 256
Text48  TEXT48_BODY

        SLICE_END SL_STRIP

; ============================== slice 4: the title screen
        SLICE_START SL_TITLE

TText48 TEXT48_BODY

; TPos: put object X at x = A. As PosObject in pos.inc, which the last slice has.
        SUBROUTINE
        ALIGN 16                ; keeps its loop inside one page
TPos    sec
        sta WSYNC
.div    sbc #15
        bcs .div
        IF ((.div) / 256) != ((.div+4) / 256)
            ECHO "TPos's loop crosses a page"
            ERR
        ENDIF
        eor #7
        asl
        asl
        asl
        asl
        sta.wx HMP0,x
        sta RESP0,x
        rts
TSetLine SETLINE TLineLo, TLineHi

; ---- the title screen. Up and down choose a line, left and right change
; it, SELECT changes the level, fire starts. It leaves by TBack with Level,
; SndOff and the random seed set.
        SUBROUTINE
Title
        lda TestFlag2
        beq .show
        jsr DarkEnd             ; tools/compare.py: straight to the game
        FRAME_START
        jmp TBack
.show   lda #0
        sta TSel
        lda #$FF                ; nothing counts as newly pressed on the way in
        sta TPrev
        jsr DarkEnd             ; the frame that led here
TitleLoop
        FRAME_START
        inc TFrames
        bne .noHi
        inc TFrames+1
.noHi   lda SWCHA               ; what is pressed now, a 1 for each
        eor #$FF
        and #$F0
        sta T0
        lda INPT4
        bmi .noFire
        inc T0                  ; bit 0: fire
.noFire lda SWCHB
        and #2
        bne .noSel
        lda T0
        ora #2                  ; bit 1: SELECT
        sta T0
.noSel  lda TPrev
        eor #$FF
        and T0
        sta T1                  ; newly pressed
        lda T0
        sta TPrev
        lda T1
        ldx TSel                ; 0 level, 1 sound
        and #$10                ; up
        beq .noUp
        dex
        bpl .setSel
        inx
.noUp   lda T1
        and #$20                ; down
        beq .noLine
        cpx #1
        bcs .noLine
        inx
.setSel stx TSel
.noLine lda T1
        and #2
        beq .noCycle
        ldx Level               ; SELECT: the next level
        inx
        cpx #3
        bcc .setLvl
        ldx #0
.setLvl stx Level
.noCycle
        lda T1
        and #$C0
        beq .noTurn
        ldx TSel
        beq .level
        cpx #1
        bne .noTurn
        lda SndOff
        eor #1
        sta SndOff
        bpl .noTurn
.level  asl                     ; carry: right
        bcc .down
        lda Level
        cmp #2
        bcs .noTurn
        inc Level
        bcc .noTurn
.down   lda Level
        beq .noTurn
        dec Level
.noTurn lda T1
        lsr
        bcc .stay
        lda TFrames             ; fire: the time spent here is the seed
        ora #1
        sta Rand
        lda TFrames+1
        sta Rand+1
        jmp TBack
.stay   jmp .vbl
        ALIGN 8                 ; keeps the wait inside one page
.vbl
        VBLANK_END
        lda #227
        sta TIM64T
        lda #$80
        sta COLUBK
        TGAP 5
        ldx #LINE_KEEPERS
        jsr TSetLine
        lda TFrames
        lsr
        lsr
        and #$F0
        ora #$0A
        sta T2
        TLINE T2, TText48
        TGAP 3
        ldx #LINE_ROADSIDE
        jsr TSetLine
        lda #$0E
        sta T2
        TLINE T2, TText48
        TGAP 3
        ; ---- a row of buildings, two kinds turn about, changing every two seconds
        lda TFrames
        asl
        lda TFrames+1
        rol
        and #7
        tax
        lda TPicLo,x
        sta T48Ptr
        lda TPicHi,x
        sta T48Ptr+1
        txa
        clc
        adc #3
        and #7
        tax
        lda TPicLo,x
        sta T48Ptr+2
        lda TPicHi,x
        sta T48Ptr+3
        lda #36
        ldx #0
        jsr TPos
        lda #52
        ldx #1
        jsr TPos
        sta WSYNC
        sta HMOVE
        lda #0
        sta COLUBK
        lda #6                  ; three of each, 32 apart
        sta NUSIZ0
        sta NUSIZ1
        lda #COL_FAR
        sta COLUP0
        lda #COL_NEAR
        sta COLUP1
        ldy #ROW_H-1
.mach   sta WSYNC
        lda (T48Ptr),y
        sta GRP0
        lda (T48Ptr+2),y
        sta GRP1
        sta WSYNC               ; each row twice
        dey
        bpl .mach
        sta WSYNC
        iny
        sty GRP0
        sty GRP1
        sty NUSIZ0
        sty NUSIZ1
        lda #COL_SHOULDER
        sta COLUBK
        sta HMCLR
        ; ---- and the keeper, walking the roadside below them
        lda TFrames
        lsr
        and #$7F
        clc
        adc #12
        ldx #0
        jsr TPos
        sta WSYNC
        sta HMOVE
        ldy #AISLE_H-1
.att    sta WSYNC
        lda TAttGfx,y
        sta GRP0
        lda TAttCol,y
        sta COLUP0
        dey
        bpl .att
        sta WSYNC
        iny
        sty GRP0
        lda #$80
        sta COLUBK
        sta HMCLR
        TGAP 10
        lda #LINE_EASY
        clc
        adc Level
        tax
        jsr TSetLine
        ldx #$06
        lda TSel
        bne .dim1
        ldx #$1E
.dim1   stx T2
        TLINE T2, TText48
        TGAP 6
        lda #LINE_SOUND_ON
        clc
        adc SndOff
        tax
        jsr TSetLine
        ldx #$06
        lda TSel
        beq .dim2
        ldx #$1E
.dim2   stx T2
        TLINE T2, TText48
        TGAP 8
        ldx #LINE_FIRE
        jsr TSetLine
        lda TFrames
        and #$20
        beq .lit
        lda #$80                ; the same as the background: unseen
        bne .fireCol
.lit    lda #$0E
.fireCol
        sta T2
        TLINE T2, TText48
        jmp TWait
        ALIGN 16                ; keeps the waits inside one page
TWait
.bottom bit TIMINT
        bpl .bottom
        sta WSYNC
        OVERSCAN_START
        OVERSCAN_END
        jmp TitleLoop

TestFlag2 .byte 0               ; tools/compare.py sets this: no title

        INCLUDE "gen/tables3.inc"

        SLICE_END SL_TITLE

; ============================== slice 5: the pages' sums, and the end's
        SLICE_START SL_SUMS

        SUBROUTINE
NumDisp NUMDISP_BODY

; Small: a number from 0 to 99, A, as the three bytes at address X, with no dollar sign.
        SUBROUTINE
Small   stx ProdLo
        ldx #0
.s10    cmp #10
        bcc .sd
        sbc #10
        inx
        bne .s10
.sd     sta T0
        txa
        beq .lone
        asl
        asl
        asl
        asl
        ora T0
        bne .put
.lone   lda T0
        ora #$A0
.put    ldx ProdLo
        sta $01,x
        lda #22
        sta $00,x
        lda #10
        sta $02,x
        rts

; Worth: M1, M2 = what the town is worth, in tens of dollars.  (worth)
        SUBROUTINE
Worth   jsr Kinds
        sec
        lda Cash
        sbc Debt
        sta M1
        lda Cash+1
        sbc Debt+1
        sta M2
        ldx #LOTS-1
.w      ldy KindNow,x
        cpy #NO_KIND
        beq .n
        clc
        lda ResaleLo,y
        adc M1
        sta M1
        lda ResaleHi,y
        adc M2
        sta M2
.n      dex
        bpl .w
        ldy Signs
        beq .e
.s      clc
        lda #SIGN_HALF_T
        adc M1
        sta M1
        bcc .s1
        inc M2
.s1     dey
        bne .s
.e      lda Exit
        beq .r
        clc
        lda #EXIT_HALF_T
        adc M1
        sta M1
        bcc .r
        inc M2
.r      rts

; ------------------------------------------------------------ the pages' sums
; ShopOp. ShAct says what was asked for:
;   1 build   2 pull down   3 hire the hand or let him go   4 borrow   5 repay
;   6 the next kind   7 the kind before   8 the page has just opened
;   10 nothing, but the screen has changed
;   13 sell the town   14 a billboard   15 the exit sign   16 the report's notes of a building
; Each is the Python method of the same name. The numbers on screen are
; then worked out again, a few a frame, so no frame runs long:
;   9, 11, 12 are the later steps of that.
        SUBROUTINE
ShopOp
        lda ShAct
        bne .some
        lda ShPage              ; the bar has left sell the town: it must be chosen twice again
        beq .disarm
        lda ShSel
        cmp #5
        beq .armed
.disarm lda #0
        sta Armed
.armed  rts
.some   cmp #13
        bne .notUp
        lda Armed               ; ---- sell the town: chosen twice             (sell_up)
        bne .sold
        inc Armed
        lda #0
        sta ShAct
        rts
.sold   jsr NoTake              ; the season stops here: its takings, for the report
        lda #3
        sta Over
        inc ShClose
        lda #0
        sta ShAct
        sta Armed
        rts
.notUp  ldx ShSlot
        cmp #9
        bcc .act
        bne .n9
        jmp .infoB
.n9     cmp #11
        bne .n11
        jmp .infoC
.n11    cmp #12
        bne .n12
        jmp .infoD
.n12    cmp #14
        bne .n14
        jmp .sign
.n14    cmp #15
        bne .n15
        jmp .exit
.n15    cmp #16
        bne .n16
        jsr NoBuild             ; for the report: a building
.n16    jmp .info
.act    cmp #1
        bne .not1
        ; ---- build                                                           (build)
        jsr RdF                 ; LKIND is the first of the bank
        cmp #NO_KIND
        bne .toInfo             ; the lot is taken
        ldy ShKind
        lda Season
        lsr
        lsr
        cmp OutTab,y
        bcc .toInfo             ; not out yet
        sec
        lda Cash
        sbc CostLo,y
        sta T0
        lda Cash+1
        sbc CostHi,y
        bcc .toInfo             ; cannot pay
        sta Cash+1
        lda T0
        sta Cash
        jsr NewLot
        jsr RoadS               ; a longer street may draw more
        lda #SND_BUILD
        jsr SfxNow
        lda #16                 ; the notes of it next, in a frame of their own
        sta ShAct
        rts
.toInfo jmp .info
.not1   cmp #2
        bne .not2
        ; ---- pull down: half the cost back, less a hand's wages              (pull_down)
        jsr LotNow
        cpy #NO_KIND
        beq .toInfo
        lda T1
        bne .toInfo             ; a car is at the door
        jsr Standing
        cpy #2
        bcc .toInfo             ; the last building stays
        ldx ShSlot
        jsr LotNow
        clc
        lda Cash
        adc ResaleLo,y
        sta Cash
        lda Cash+1
        adc ResaleHi,y
        sta Cash+1
        lda ShWage              ; 1 for one let go, or $80: from LotNow
        beq .noPay
        sec
        lda Cash
        sbc WageTab,y
        sta Cash
        bcs .noPay
        dec Cash+1
.noPay  jsr CapS
        jsr NoDown              ; it is gone, and so is its hand
        jsr RoadS
        lda #SND_STOCK
        jsr SfxNow
        jmp .info
.not2   cmp #3
        bne .not3
        ; ---- hire a hand, or let him go                                      (set_hand)
        jsr LotNow
        cpy #NO_KIND
        beq .toInfo2
        ; Let go, he stays on the books as a 1 until the season's costs are paid.
        lda ShWage
        bmi .letGo
        lda #$80
        bne .setHand
.letGo  lda #1
.setHand
        pha
        txa
        clc
        adc #LHAND
        tax
        pla
        jsr WrF
.toInfo2
        jmp .info
.not3   cmp #4
        bne .not4
        ; ---- borrow $500, or what credit is left                             (borrow)
        ldy Level
        sec
        lda CreditLo,y
        sbc Debt
        sta T0
        lda CreditHi,y
        sbc Debt+1
        bcc .toInfo2            ; over the limit already
        bne .b50                ; 256 tens or more left
        lda T0
        cmp #50
        bcc .bGot
.b50    lda #50
.bGot   sta T0
        clc
        adc Debt
        sta Debt
        bcc .b1
        inc Debt+1
.b1     lda T0
        clc
        adc Cash
        sta Cash
        bcc .b2
        inc Cash+1
.b2     jmp .info
.not4   cmp #5
        bne .not5
        ; ---- repay $500, or the debt, or the till, whichever is least        (repay)
        lda #50
        sta T0
        lda Debt+1
        bne .r1
        lda Debt
        cmp T0
        bcs .r1
        sta T0
.r1     lda Cash+1
        bne .r2
        lda Cash
        cmp T0
        bcs .r2
        sta T0
.r2     sec
        lda Debt
        sbc T0
        sta Debt
        bcs .r3
        dec Debt+1
.r3     sec
        lda Cash
        sbc T0
        sta Cash
        bcs .r4
        dec Cash+1
.r4     jmp .info
.not5   cmp #6
        bne .not6
        ; ---- the next kind that is out, or round to the first
        ldy ShKind
        iny
        cpy #6
        bcs .first
        lda Season
        lsr
        lsr
        cmp OutTab,y
        bcs .page
.first  ldy #0
.page   sty ShKind
        jmp .info
.not6   cmp #7
        bne .open
        ldy ShKind              ; ---- the kind before, or round to the newest
        dey
        bpl .page
        ldy #5
.older  lda Season
        lsr
        lsr
        cmp OutTab,y
        bcs .page
        dey
        bpl .older
.open   ldy #0                  ; ---- the page opens at the first kind
        beq .page
.sign   lda Signs               ; ---- a billboard                             (buy_sign)
        cmp #SIGNS_MAX
        bcs .toInfo3
        sec
        lda Cash
        sbc #SIGN_COST_T
        tay
        lda Cash+1
        sbc #0
        bcc .toInfo3
        sta Cash+1
        sty Cash
        lda Signs               ; for the report: when
        clc
        adc #V_BOARDS
        tax
        lda Season
        jsr WrF
        inc Signs
        bne .bought             ; always
.exit   lda Exit                ; ---- the town's sign on the bypass           (buy_exit)
        bne .toInfo3
        lda Season
        lsr
        lsr
        cmp #EXIT_YEAR
        bcc .toInfo3
        sec
        lda Cash
        sbc #<EXIT_COST_T
        tay
        lda Cash+1
        sbc #>EXIT_COST_T
        bcc .toInfo3
        sta Cash+1
        sty Cash
        inc Exit
        ldx #V_EXIT             ; for the report: when
        lda Season
        jsr WrF
.bought jsr RoadS
        lda #SND_BUILD
        jsr SfxNow
.toInfo3

        ; ---- step one: the cash, what kind of page, and the first number
.info   lda Cash
        sta T0
        lda Cash+1
        sta T1
        ldx #DispA
        jsr NumDisp
        ldx ShSlot
        lda #0
        sta ShType
        sta ShHand
        jsr LotNow
        cpy #NO_KIND
        bne .built
        lda ShKind              ; an empty lot: the catalogue's page
        sta ShShow
        bpl .first0
.built  sty ShShow
        inc ShType
        lda ShWage
        asl
        lda #0
        rol
        sta ShHand              ; 1: a hand serves here now
.first0 lda ShPage
        beq .notBooks
        lda Debt                ; the books: the debt
        sta T0
        lda Debt+1
        jmp .put0
.notBooks
        lda ShType
        bne .stock
        ldy ShShow              ; an empty lot: what the building costs
        lda CostLo,y
        sta T0
        lda CostHi,y
.put0   sta T1
        ldx #ShNum
        jsr NumDisp
        jmp .step9
.stock  jsr LotNow              ; a building: what it has left
        lda T2
        ldx #ShNum
        jsr Small
.step9  lda #9
        sta ShAct
        rts

        ; ---- step two
.infoB  lda ShPage
        beq .paysB
        jsr CostS               ; the books: the season's costs, and the takings
        ldx #ShNum+3
        jsr NumDisp
        lda Takings
        sta T0
        lda Takings+1
        sta T1
        ldx #ShNum+6
        jsr NumDisp
        lda #11
        bne .setAct
.paysB  ldy ShShow              ; what a car pays there, and a hand's wages
        lda PayTab,y
        sta T0
        lda #0
        sta T1
        ldx #ShNum+3
        jsr NumDisp
        ldy ShShow
        lda WageTab,y
        sta T0
        lda #0
        sta T1
        ldx #ShNum+6
        jsr NumDisp
        lda #0
        ldy ShType
        beq .setAct
        lda #11
.setAct sta ShAct
        rts

        ; ---- step three
.infoC  lda ShPage
        beq .sellC
        lda Name                ; the books: the town's name, 0 to 99
        ldy #100
        jsr Mul8
        ldx #ShNum+9
        jsr Small
        lda #12
        bne .setAct
.sellC  ldx ShSlot              ; a building: what pulling it down brings
        jsr LotNow
        lda ResaleLo,y
        sta T0
        lda ResaleHi,y
        sta T1
        lda ShWage              ; less the wages its hand has coming
        beq .clear
        sec
        lda T0
        sbc WageTab,y
        sta T0
        bcs .clear
        dec T1
.clear  ldx #ShNum+9
        jsr NumDisp
        lda #0
        beq .setAct

        ; ---- step four, the books: what the town is worth
.infoD  jsr Worth
        lda M1
        sta T0
        lda M2
        sta T1
        ldx #ShNum+12
        jsr NumDisp
        lda #0
        beq .setAct

; Sound A, if the sound is on.
SfxNow  ldy SndOff
        bne .quiet
        sta Snd
        lda #$FF
        sta SndT
.quiet  rts

; EndSums: the game is over. Work out the year, what the town is worth and
; its rank.
        SUBROUTINE
EndSums jsr Kinds
        lda Season
        lsr
        lsr
        clc
        adc #50
        ldx #ShNum
        jsr Small
        lda #0
        sta EKinds
        sta EFull
        ldx #LOTS-1
.k      ldy KindNow,x
        cpy #NO_KIND
        beq .kn
        lda EKinds
        ora BitTab,y
        sta EKinds
        inc EFull
.kn     dex
        bpl .k
        jsr Worth
        lda #5                  ; closed: the bank's
        ldy Over
        cpy #1
        beq .ranked
        lda #0                  ; still open, or sold: by what it is worth
        ldy M2
        bmi .ranked
        ldx #1                  ; not in the red: one rank up for each mark passed
.rank   lda M1
        cmp RankLo-1,x
        lda M2
        sbc RankHi-1,x
        bcc .got
        inx
        cpx #4
        bne .rank
.got    txa
        ldy Over                ; sold: the top rank is for a town kept the ten years
        cpy #3
        bne .ranked
        cmp #4
        bcc .ranked
        lda #3
.ranked sta ERank
        lda M1
        sta T0
        lda M2
        sta T1
        ldx #ShNum+12
        jsr NumDisp
        rts

        NOTES_SUMS

        TABLES_SUMS
        SLICE_END SL_SUMS

; ============================== slice 6: the pages, and the end screen
        SLICE_START SL_PAGES

; MenuCol: T2 = bright if menu line A is the one chosen, or dim.
        SUBROUTINE
MenuCol ldx #$06
        cmp ShSel
        bne .dim
        ldx #$1E
.dim    stx T2
        rts

; DrawPic: the building's picture, then its name.
        SUBROUTINE
DrawPic
        ldx ShShow
        lda ShopPicLo,x
        sta T48Ptr
        lda ShopPicHi,x
        sta T48Ptr+1
        sta WSYNC
        lda #$2A
        sta COLUP0
        ldx #6
.pp     dex
        bne .pp
        nop
        nop
        nop
        sta RESP0               ; about the middle of the screen
        ldy #ROW_H-1
.pic    sta WSYNC
        lda (T48Ptr),y
        sta GRP0
        sta WSYNC               ; each row twice
        dey
        bpl .pic
        sta WSYNC
        iny
        sty GRP0
        sta WSYNC
        lda #$2E
        sta T2
        lda #LINE_NAME0
        clc
        adc ShShow
        tax
        jmp ShLine

; ---- the pages. A push toward the buildings opens one for the lot the
; keeper stands at, and time stops. At an empty lot it says what can be
; built. At a building it hires a hand or pulls the place down. Both lead
; to the books, where the loan and the signs are. Up and down choose a
; line and fire does it.
        SUBROUTINE
Shop
        lda #0
        sta ShSel
        sta ShClose
        sta ShPage
        sta ShType
        sta AUDV0
        sta SndT
        lda #$FF                ; nothing counts as newly pressed on the way in
        sta ShPrev
        lda #8
        sta ShAct
        ldx #12                 ; no numbers until they are worked out
.blank  lda #22
        sta ShNum,x
        lda #$AA
        sta ShNum+1,x
        lda #10
        sta ShNum+2,x
        dex
        dex
        dex
        bpl .blank
        jmp ShIn
        ALIGN 16                ; keeps the wait inside one page
ShIn    OVERSCAN_END            ; see out the road's last frame
ShopLoop
        FRAME_START
        lda ShAct
        beq .read
        jmp .ask                ; still working the numbers out
.read   lda SWCHA               ; what is pressed now, a 1 for each
        eor #$FF
        and #$F0
        sta T0
        lda INPT4
        bmi .noFire
        inc T0                  ; bit 0: fire
.noFire lda ShPrev
        eor #$FF
        and T0
        sta T1                  ; newly pressed
        lda T0
        sta ShPrev
        ldy #2                  ; which menu: 0 an empty lot, 1 a building, 2 the books
        lda ShPage
        bne .menu
        ldy ShType
.menu   lda T1
        and #$10
        beq .noUp
        lda ShSel
        beq .noUp
        dec ShSel
.noUp   lda T1
        and #$20
        beq .noDown
        ldx ShSel
        inx
        txa
        cmp MenuLen,y
        bcs .noDown
        stx ShSel
.noDown tya                     ; the catalogue's pages, at an empty lot
        bne .noPage
        lda T1
        and #$C0
        beq .noPage
        ldx #7
        asl                     ; carry: right
        bcc .turn
        dex
.turn   stx ShAct
.noPage lda T1
        lsr
        bcc .ask
        lda MenuBase,y          ; fire: what the chosen line does
        clc
        adc ShSel
        tax
        lda MenuActs,x
        cmp #20
        bcs .mine
        sta ShAct
        bcc .ask
.mine   bne .not20
        inc ShPage              ; 20: to the books
        bne .turned
.not20  cmp #23
        bne .leave
        dec ShPage              ; 23: back from the books
.turned lda #0
        sta ShSel
        lda #10
        sta ShAct
        bne .ask
.leave  inc ShClose             ; 21: back to work
.ask    jsr DoOp                ; the sums, in slice SL_SUMS
        jmp OpBack
        ALIGN 8                 ; keeps the wait inside one page
OpBack
        VBLANK_END
        lda #227
        sta TIM64T
        lda ShPage
        beq .notBooks
        jmp Books
.notBooks
        lda ShType
        beq .shop
        jmp Maint

.shop   lda #$C2
        sta COLUBK
        TGAP 3
        lda #$0E
        sta T2
        ldx #LINE_BUILD
        jsr ShLine
        ldx #LAB_CASH
        ldy #DispA
        jsr ShLab
        jsr DrawPic
        lda #$0A
        sta T2
        sta WSYNC
        ldx #LAB_COST
        ldy #ShNum
        jsr ShLab
        ldx #LAB_PAYS
        ldy #ShNum+3
        jsr ShLab
        ldx #LAB_WAGES
        ldy #ShNum+6
        jsr ShLab
        TGAP 3
        lda #0
        jsr MenuCol
        ldx #LINE_BUILDIT
        jsr ShLine
        lda #1
        jsr MenuCol
        ldx #LINE_NEXT
        jsr ShLine
        lda #2
        jsr MenuCol
        ldx #LINE_SEEBOOKS
        jsr ShLine
        lda #3
        jsr MenuCol
        ldx #LINE_BACK
        jsr ShLine
        jmp ShWait

        SUBROUTINE
Maint   lda #$32
        sta COLUBK
        TGAP 2
        jsr DrawPic
        sta WSYNC
        lda #$0E
        sta T2
        ldx #LAB_CASH
        ldy #DispA
        jsr ShLab
        lda #$0A
        sta T2
        sta WSYNC
        ldx #LAB_STOCK
        ldy #ShNum
        jsr ShLab
        ldx #LAB_PAYS
        ldy #ShNum+3
        jsr ShLab
        ldx #LAB_WAGES
        ldy #ShNum+6
        jsr ShLab
        TGAP 4
        lda #0
        jsr MenuCol
        lda #LINE_HIRE
        clc
        adc ShHand
        tax
        jsr ShLine
        lda #1
        jsr MenuCol
        sta WSYNC
        ldx #LAB_SELL
        ldy #ShNum+9
        jsr ShLab
        lda #2
        jsr MenuCol
        ldx #LINE_SEEBOOKS
        jsr ShLine
        lda #3
        jsr MenuCol
        ldx #LINE_BACK
        jsr ShLine
        jmp ShWait

        SUBROUTINE
Books   lda #$62
        sta COLUBK
        TGAP 4
        lda #$0E
        sta T2
        ldx #LINE_BOOKS
        jsr ShLine
        TGAP 2
        lda #$0A
        sta T2
        ldx #LAB_CASH
        ldy #DispA
        jsr ShLab
        ldx #LAB_DEBT
        ldy #ShNum
        jsr ShLab
        ldx #LAB_COSTS
        ldy #ShNum+3
        jsr ShLab
        ldx #LAB_TAKEN
        ldy #ShNum+6
        jsr ShLab
        ldx #LAB_NAME
        ldy #ShNum+9
        jsr ShLab
        ldx #LAB_WORTH
        ldy #ShNum+12
        jsr ShLab
        TGAP 3
        lda #0
        jsr MenuCol
        ldx #LINE_BORROW
        jsr ShLine
        lda #1
        jsr MenuCol
        ldx #LINE_REPAY
        jsr ShLine
        lda #2
        jsr MenuCol
        lda #LINE_SIGN0
        clc
        adc Signs
        tax
        jsr ShLine
        lda Exit
        bne .up
        sta WSYNC
.up     lda #3
        jsr MenuCol
        ldx #LINE_EXIT2         ; the sign is up,
        lda Exit
        bne .exit
        ldx #LINE_EXIT1         ; or can be bought,
        lda Season
        cmp #EXIT_YEAR*4
        bcs .exit
        ldx #LINE_EXIT0         ; or there is no bypass yet
.exit   jsr ShLine
        lda #4
        jsr MenuCol
        ldx #LINE_GOBACK
        jsr ShLine
        lda #5
        jsr MenuCol
        lda Armed               ; chosen once: it asks, in another colour, to be chosen again
        beq .unsure
        lda #$3A
        sta T2
.unsure ldx #LINE_SELLUP
        jsr ShLine
        jmp ShWait

        SUBROUTINE
        ALIGN 16                ; keeps the waits inside one page
ShWait
.bottom bit TIMINT
        bpl .bottom
        sta WSYNC
        OVERSCAN_START
        lda ShClose
        beq .open
        lda #0
        sta ShopOpen
        jmp ShopBack            ; the last slice sees the frame out
.open   OVERSCAN_END
        jmp ShopLoop

MenuLen     .byte 4, 4, 6
MenuBase    .byte 0, 4, 8
MenuActs    .byte 1, 6, 20, 21          ; an empty lot: build, next kind, the books, back to work
            .byte 3, 2, 20, 21          ; a building: the hand, pull down, the books, back
            .byte 4, 5, 14, 15, 23, 13  ; the books: borrow, repay, billboard, exit sign, go back, sell the town

; EBadge: line X of the words, in colour T2, or thirteen empty lines if A is 0.
        SUBROUTINE
EBadge  bne .draw
        ldx #13
.gap    sta WSYNC
        dex
        bne .gap
        rts
.draw   jmp ShLine

; ---- the end screen: still open, closed or sold, the year, what the town
; is worth, a rank, a badge for each thing done well, and a menu: the report's
; code, or back to the title. RESET goes to the title too.
        SUBROUTINE
EndScreen
        lda #0
        sta AUDV0
        jmp EndIn
        ALIGN 16                ; keeps the waits inside one page
EndIn   OVERSCAN_END            ; see out the street's last frame
        FRAME_START
        jmp EndAgain            ; the sums, and the menu as it is on the way in
EndLoop
        FRAME_START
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
        and #$30                ; up or down: the other line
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
EnBack  lda #0                  ; the first line is chosen,
        sta ESel
        lda #$FF                ; and nothing counts as newly pressed
        sta EPrev
        jmp EnShow
        ALIGN 16                ; keeps the wait inside one page
EnShow
        VBLANK_END
        lda #227
        sta TIM64T
        ldx #$C0                ; green for a town still open, red for one that closed
        lda Over
        cmp #1
        bne .bk
        ldx #$40
.bk     stx COLUBK
        TGAP 8
        lda #$0E
        sta T2
        ldx #LINE_OPEN
        lda Over
        cmp #2
        beq .head
        ldx #LINE_SHUT
        bcc .head
        ldx #LINE_ESOLD
.head   jsr ShLine
        TGAP 6
        lda #$0A
        sta T2
        ldx #LAB_YEAR
        ldy #ShNum
        jsr ShLab
        ldx #LAB_WORTH
        ldy #ShNum+12
        jsr ShLab
        TGAP 6
        lda #$1E
        sta T2
        lda ERank
        clc
        adc #LINE_RANK0
        tax
        jsr ShLine
        TGAP 6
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
        ldx #LINE_FULLSTREET
        ldy #1
        lda EFull
        cmp #12
        bcs .b3
        dey
.b3     tya
        jsr EBadge
        ldx #LINE_EVERYKIND
        ldy #1
        lda EKinds
        cmp #$3F
        beq .b4
        dey
.b4     tya
        jsr EBadge
        TGAP 4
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

        INCLUDE "gen/tables7.inc"

        SLICE_END SL_PAGES

; ============================== slice 7: labels and numbers
        SLICE_START SL_LABELS

        INCLUDE "gen/tables5.inc"   ; first, where its pages waste least

; DrawLab: label X in colour T2, and beside it the number whose three bytes are at Y.
; Two of its cells are looked up while Text48 would be waiting for the beam, so that
; a line of a page is no more than two lines after the last.
        SUBROUTINE
DrawLab
        lda LabHi,x
        sta T48Ptr+1
        sta T48Ptr+3
        sta T48Ptr+5
        lda LabLo,x
        sta T48Ptr
        clc
        adc #5
        sta T48Ptr+2
        adc #5
        sta T48Ptr+4
        ldx $00,y
        lda NmSignLo,x
        sta T48Ptr+6
        lda NmSignHi,x
        sta T48Ptr+7
        jmp .show
        ALIGN 128               ; keeps the loop inside one page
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
        ldx $02,y               ; 19  the number's last cell,
        lda NmLastLo,x          ; 23
        sta T48Ptr+10           ; 26
        lda NmLastHi,x          ; 30
        sta T48Ptr+11           ; 33
        ldx $01,y               ; 37  and the one before it
        lda NmPairLo,x          ; 41
        sta T48Ptr+8            ; 44
        lda NmPairHi,x          ; 48
        sta T48Ptr+9            ; 51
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
            ECHO "a line of text's loop crosses a page"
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

; ============================== slice 8: words
        SLICE_START SL_WORDS

        INCLUDE "gen/tables6.inc"   ; first, where its pages waste least

; DrawLine: line X of the words, drawn in colour T2. Most of its cells are found, as
; DrawLab's are, while Text48 would be waiting. No line crosses a page.
        SUBROUTINE
DrawLine
        lda SLineHi,x
        sta T48Ptr+1
        sta T48Ptr+3
        sta T48Ptr+5
        sta T48Ptr+7
        sta T48Ptr+9
        sta T48Ptr+11
        lda SLineLo,x
        sta T48Ptr
        jmp .show
        ALIGN 128               ; keeps the loop inside one page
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
        lda T48Ptr              ; 18
        clc                     ; 20
        adc #5                  ; 22
        sta T48Ptr+2            ; 25
        adc #5                  ; 27
        sta T48Ptr+4            ; 30
        adc #5                  ; 32
        sta T48Ptr+6            ; 35
        adc #5                  ; 37
        sta T48Ptr+8            ; 40
        adc #5                  ; 42
        sta T48Ptr+10           ; 45
        nop                     ; 47
        nop                     ; 49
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
            ECHO "a line of text's loop crosses a page"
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

        SLICE_END SL_WORDS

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
        jsr WipeRam             ; for the next game. There is no time to spare in the frame that sets it up
        SLICE SL_TITLE
        jmp Title
TBack   jsr Dark                ; a new game, before the picture: clear all but the choices made
        ldx #KeepFrom-$80-1
        lda #0
.clear  sta $80,x
        dex
        bpl .clear
        lda #>AisleGfx
        sta G0+1
        sta G1+1
        sta C0+1
        sta C1+1
        SLICE SL_RULES
        jsr InitGame
        lda KX
        asl
        clc
        adc #MX-3
        sta AttX
        jsr PlanAll
        jsr DarkEnd
MainLoop
        FRAME_START
        inc Frame
        lda SWCHB               ; RESET: back to the title
        lsr
        bcs .play
        jmp ToTitle
.play   jsr VLogic              ; this frame's share of the rules
        jmp MVbl
        ALIGN 16                ; keeps the wait inside one page
MVbl    VBLANK_END
        lda #227                ; 191 lines and a little: the picture's length
        sta TIM64T
        lda #COL_LOTBK
        sta COLUBK
        lda #SL_STRIP
        sta $3F
        jmp Strip
SBack   lda #SL_ROAD
        sta $3F
        jmp Street

; LotPics: the pointers to the pictures of six lots, from lot X on, after the
; HMOVE that places them. It takes the rest of that line and two more. A building
; with nothing left to sell blinks: see LotLo.
LotPics sta WSYNC
        sta HMOVE               ; 3
        lda #RAM_TOWN
        sta $3E                 ; 8
.S      SET 0
        REPEAT 6
        lda SC_R+LSTOCK+.S,x
        cmp #1                  ; carry set: it has something to sell
        lda SC_R+LKIND+.S,x
        bcs *+4
        ora BlinkOr
        tay
        lda LotLo,y
        sta MPtr+.S*2
        lda LotHi,y
        sta MPtr+.S*2+1         ; 29 each, or 31
.S      SET .S+1
        REPEND
        lda #SL_ROAD
        sta $3F
        rts                     ; 205 at most

        ALIGN 8                 ; keeps the wait inside one page
Bottom
.bottom bit TIMINT
        bpl .bottom
        sta WSYNC
        OVERSCAN_START
        SLICE SL_RULES
        jsr ORules
        SAME_PAGE Bottom, Bottom+5
        lda Over                ; the game is over: after a moment, the end screen
        beq .going
        inc EFrames
        lda EFrames
        cmp #150
        bcs .end
.going  jsr PlanAll
        lda ShopOpen            ; a page has its own frames
        beq OWait
        SLICE SL_PAGES
        jmp Shop
.end    SLICE SL_PAGES
        jmp EndScreen
ShopBack                        ; from a page, part way through its last frame
        lda Frame               ; the page used the picture's memory: work out both sides again
        and #1
        eor #1
        tax
        jsr SideS
        jsr PlanAll
        jmp OWait
        ALIGN 16                ; keeps the wait inside one page
OWait
        OVERSCAN_END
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

; ToCode, EndAgain: from the end screen to the code's, and back. From the street it is EndAgain
; too: there is more time before the picture than after it.
ToCode  SLICE SL_CODE
        jmp CodeRoom
EndAgain
        SLICE SL_SUMS
        jsr EndSums
        SLICE SL_PAGES
        jmp EnBack
; DoOp: ShopOp, for the pages.
DoOp    SLICE SL_SUMS
        jsr ShopOp
        SLICE SL_PAGES
        rts
; CdDo: the work on the QR code, for as long as there is time. It ends in any of three slices.
CdDo    jsr CodeWork
        SLICE SL_CODE
        rts

; ShLine, ShLab: DrawLine and DrawLab, from any slice.
ShLine  lda #SL_WORDS
        sta $3F
        jsr DrawLine
        lda curslice
        sta $3F
        rts
ShLab   lda #SL_LABELS
        sta $3F
        jsr DrawLab
        lda curslice
        sta $3F
        rts

; RoadS, CostS: SetRoad and Costs, for the pages' sums.
RoadS   SLICE SL_RULES
        jsr SetRoad
.back   SLICE SL_SUMS
        rts
CostS   SLICE SL_RULES
        jsr Costs
        jmp .back

; ------------------------------------------------------------ the RAM, from a slice
; MapF: the lots' RAM in the window. Keeps A.
MapF    pha
        lda #RAM_TOWN
        sta $3E
        pla
        rts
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
; Byte X of the lots' bank, and of its second page. They keep X and Y, and
; the flags are A's.
RdF     lda #RAM_TOWN
        sta $3E
        lda SC_R,x
        jmp RBack
RdF1    lda #RAM_TOWN
        sta $3E
        lda SC_R+$100,x
RBack   pha
        lda curslice
        sta $3F
        pla
        rts
WrF     pha                     ; (MapF, but quicker: a new game writes many)
        lda #RAM_TOWN
        sta $3E
        pla
        sta SC_W,x
        jmp RBack
WrF1    jsr MapF
        sta SC_W+$100,x
        jmp RBack
; LotNow: lot X: Y = what stands there, T1 = how long the car at its door waits,
; T2 = its stock and ShWage = its hand. From a slice. Keeps X.
LotNow  jsr MapF
        lda SC_R+LWAIT,x
        sta T1
        lda SC_R+LSTOCK,x
        sta T2
        lda SC_R+LHAND,x
        sta ShWage
        ldy SC_R+LKIND,x
BackS   lda curslice
        sta $3F
        rts
; NewLot: a building of kind Y, with all its stock, on lot X. From a slice. Keeps X.
NewLot  jsr MapF
        tya
        sta SC_W+LKIND,x
        lda FullTab,y
        sta SC_W+LSTOCK,x
        lda #0
        sta SC_W+LWAIT,x
        sta SC_W+LSEC,x
        sta SC_W+LHAND,x
        beq BackS               ; always
; Kinds: KindNow = what stands on the twelve lots. From a slice.
Kinds   jsr MapF
        ldx #LOTS-1
.k      lda SC_R+LKIND,x
        sta KindNow,x
        dex
        bpl .k
        bmi BackS               ; always
; Standing: Y = how many buildings there are. From a slice.
Standing
        jsr MapF
        ldy #0
        ldx #LOTS-1
.count  lda SC_R+LKIND,x
        cmp #NO_KIND
        beq .none
        iny
.none   dex
        bpl .count
        bmi BackS               ; always
; LotCosts: T0, T1 = and the upkeep of every building, and its hand's wages. From a slice.
LotCosts
        jsr MapF
        ldx #LOTS-1
.lot    ldy SC_R+LKIND,x
        cpy #NO_KIND
        beq .nx
        lda UpTab,y
        clc
        adc T0
        sta T0
        bcc .up
        inc T1
.up     lda SC_R+LHAND,x
        beq .nx
        lda WageTab,y
        clc
        adc T0
        sta T0
        bcc .nx
        inc T1
.nx     dex
        bpl .lot
        jmp BackS
; AddT: A more in T0, T1.
AddT    clc
        adc T0
        sta T0
        bcc .r
        inc T1
.r      rts
; CapS: CapCash, from a slice. KeepServe: the keeper has served the car at lot X, if it is still there.
CapS    jsr CapCash
        jmp BackS
KeepServe
        jsr MapF
        lda SC_R+LWAIT,x
        beq .gone
        ldy RowOf,x             ; for the report: he did it himself
        RADD F_OWN
        jsr Served
.gone   jmp BackS

; WipeRam: that bank, all noughts.
        SUBROUTINE
WipeRam lda #RAM_TOWN
        sta $3E                 ; these two, one after the other, are how Stella and others know
        lda #0                  ; a cartridge of type 3E
        tax
.wipe   sta SC_W,x
        sta SC_W+$100,x
        sta SC_W+$200,x
        sta SC_W+$300,x
        inx
        bne .wipe
        rts

; ---- a frame's work before the picture
        SUBROUTINE
VLogic
        lda Over
        bne .rts
        lda Sub
        bne .v1
        SLICE SL_RULES
        jmp V0
.v1     jsr MapF
        cmp #2
        beq .v2
        bcs .v3
        ldx #0
        ldy #6
        jmp DoLots
.v2     ldx #6
        ldy #LOTS
        jmp DoLots
.v3     jsr Arrive
        SLICE SL_RULES
        jmp TickEnd
.rts    rts

; PlanAll: Plan. SideS: PlanSide, from there.
PlanAll SLICE SL_PLAN
        jmp Plan
SideS   jsr MapF
        jsr PlanSide
        jmp BackS

; PlanSide: side X's cars as a mask, and the marks under its buildings.
        SUBROUTINE
PlanSide
        stx T0
        txa
        asl
        asl
        sta T1                  ; where the side's four bytes are
        lda #0
        sta MaskA
        lda SideEnd,x
        tax
        ldy #5
.cm     lda SC_R+LWAIT,x
        cmp #URGENT
        bcs .bit                ; time in hand: seen
        cmp #1
        bcc .bit                ; no car
        lda Frame               ; about to give up: it blinks
        and #8
        cmp #8
.bit    rol MaskA
        dex
        dey
        bpl .cm
        ldx T0
        lda MaskA
        sta CarMask,x
        ; the stock, as a gauge of up to four dots
        lda SideBase,x
        tax
        jsr Lvl
        lda GM,y
        sta M1                  ; lot 1, in PF1
        inx
        jsr Lvl
        lda GL,y
        sta M2                  ; lots 2 and 3, in PF2
        inx
        jsr Lvl
        lda GLH,y
        ora M2
        sta M2
        inx
        jsr Lvl
        lda GLH,y
        sta ProdLo              ; lot 4, in PF0
        inx
        jsr Lvl
        lda GMH,y
        sta AisleCnt            ; lots 5 and 6, in PF1 again
        inx
        jsr Lvl
        lda GM,y
        ora AisleCnt
        ldy T1
        sta Gauge+3,y
        lda ProdLo
        sta Gauge+2,y
        lda M2
        sta Gauge+1,y
        lda M1
        sta Gauge,y
        ; the hands, two dots each
        ldy T0
        ldx SideBase,y
        lda #0
        sta M1
        sta M2
        sta ProdLo
        sta AisleCnt
        lda SC_R+LHAND,x
        bpl .h1
        lda #$06
        sta M1
.h1     lda SC_R+LHAND+1,x
        bpl .h2
        lda #$06
        sta M2
.h2     lda SC_R+LHAND+2,x
        bpl .h3
        lda M2
        ora #$60
        sta M2
.h3     lda SC_R+LHAND+3,x
        bpl .h4
        lda #$60
        sta ProdLo
.h4     lda SC_R+LHAND+4,x
        bpl .h5
        lda #$60
        sta AisleCnt
.h5     lda SC_R+LHAND+5,x
        bpl .h6
        lda AisleCnt
        ora #$06
        sta AisleCnt
.h6     ldy T1
        lda AisleCnt
        sta HandPF+3,y
        lda ProdLo
        sta HandPF+2,y
        lda M2
        sta HandPF+1,y
        lda M1
        sta HandPF,y
        rts

; Lvl: Y = how full lot X's stock is, 0 to 4. Keeps X.
Lvl     ldy SC_R+LKIND,x
        cpy #6
        bcs .zero
        lda StockBase,y
        clc
        adc SC_R+LSTOCK,x
        tay
        lda StockLvl,y
        tay
        rts
.zero   ldy #0
        rts

; ------------------------------------------------------------ the rules for a car
; Each routine is the Python method named beside it. These have the lots' RAM in the window.

; Rand8: the next random number in A. Keeps X and Y.          (rand8)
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

; Mul8: A times Y. The answer's high byte in A, low in ProdLo. Uses X.
Mul8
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

; Sfx: ask for sound A. A louder event wins over one still playing. Keeps X, Y.
Sfx
        pha
        lda SndOff
        bne .sfxDrop
        lda SndT
        beq .sfxTake
        pla
        cmp Snd
        bcc .sfxNo
        pha
.sfxTake
        pla
        sta Snd
        lda #$FF
        sta SndT
.sfxNo  rts
.sfxDrop
        pla
        rts

; NameDown: the town's name falls by A, and a car has been lost this week.
        SUBROUTINE
NameDown
        sta T0
        lda Name
        sec
        sbc T0
        bcs .ok
        lda #0
.ok     sta Name
        lda #1
        sta WkLost
        rts

; CapCash: the till holds no more than MONEY_MAX. What it has no room for is noted, for
; the report. Uses Y and T1.
        SUBROUTINE
CapCash
        lda Cash
        cmp #<MONEY_MAX_T
        lda Cash+1
        sbc #>MONEY_MAX_T
        bcc .rts
        lda #RAM_TOWN           ; from a slice this is reached too
        sta $3E
        sec
        lda Cash
        sbc #<MONEY_MAX_T
        tay
        lda Cash+1
        sbc #>MONEY_MAX_T
        sta T1
        tya
        clc
        adc SC_R+V_FULL
        sta SC_W+V_FULL
        lda T1
        adc SC_R+V_FULL+1
        bcc .fits
        lda #$FF                ; the most there is room to say
        sta SC_W+V_FULL
.fits   sta SC_W+V_FULL+1
        lda #<MONEY_MAX_T
        sta Cash
        lda #>MONEY_MAX_T
        sta Cash+1
.rts    rts

; Need: what a car wants, in A: a kind, drawn by the season.   (_need)
; Uses X, Y and M1.
        SUBROUTINE
Need
        jsr Rand8
        and #15
        sta M1
        lda Season
        and #3
        tay
        lda NeedBase,y
        tay
        ldx #0
.n      lda M1
        cmp NeedCum,y
        bcc .got
        iny
        inx
        cpx #5
        bne .n
.got    txa
        rts

; ---- the car at lot X has what it came for                  (_served)
; Keeps X.
        SUBROUTINE
Served
        stx LotIx
        ldy SC_R+LKIND,x
        sty T2
        lda PayTab,y
        sta T0
        clc
        adc Cash
        sta Cash
        bcc .c1
        inc Cash+1
.c1     jsr CapCash
        lda T0
        clc
        adc Takings
        sta Takings
        bcc .c3
        inc Takings+1
.c3     lda SC_R+LSTOCK,x
        sec
        sbc #1
        sta SC_W+LSTOCK,x
        lda #1
        sta WkServed
        lda #0
        sta SC_W+LWAIT,x
        lda #SND_SERVE
        jsr Sfx
        ldy RowOf,x             ; for the report
        RADD F_SERVED
        lda SC_R+LSEC,x
        beq .first
        RADD F_SECOND
        rts                     ; it has made its second stop
.first
        jsr Rand8
        cmp #CHAIN
        bcs .rts
        jsr Need
        cmp T2
        beq .rts
        sta T1                  ; what it wants next
        ldx LotIx
        ldy ColOf,x
        beq .noL
        dex                     ; next door, to the left
        jsr .try
        bcs .rts
.noL    ldx LotIx
        lda ColOf,x
        cmp #5
        beq .noR
        inx                     ; to the right
        jsr .try
        bcs .rts
.noR    ldx LotIx
        lda Across,x
        tax                     ; straight across the road
        jsr .try
.rts    ldx LotIx
        rts
.try    lda SC_R+LKIND,x
        cmp T1
        bne .no
        lda SC_R+LSTOCK,x
        beq .no
        lda SC_R+LWAIT,x
        bne .no
        lda #PATIENCE
        sta SC_W+LWAIT,x
        lda #1
        sta SC_W+LSEC,x
        sec
        rts
.no     clc
        rts

; ---- the cars waiting, lots X to Y-1                         (step, the loop)
        SUBROUTINE
DoLots
        sty M2
.lot    lda SC_R+LWAIT,x
        beq .next
        lda Job                 ; the car being served does not count the time
        cmp #1
        bne .count
        cpx JobLot
        beq .next
.count  lda SC_R+LWAIT,x
        sec
        sbc #1
        sta SC_W+LWAIT,x
        tay
        lda SC_R+LHAND,x
        bpl .noHand
        cpy #PATIENCE-HAND_TICKS+1
        bcs .next
        jsr Served              ; the hand has got to it
        jmp .next
.noHand tya
        bne .next
        lda #LOST_NAME          ; it gave up and drove off
        jsr NameDown
        ldy RowOf,x
        RADD F_GAVE
        lda #SND_LOST
        jsr Sfx
.next   inx
        cpx M2
        bne .lot
        rts

; ---- does a car turn off the road?                          (step, and _arrive)
        SUBROUTINE
Arrive
        jsr Rand8
        sta T0
        lda Road
        ldy Name
        jsr Mul8                ; the chance: the road times the town's name
        sta T1
        lda T0
        cmp T1
        bcs .rts
        jsr Need
        sta T1
        jsr Rand8
        and #15
        cmp #LOTS
        bcc .start
        sbc #LOTS
.start  tax
        lda #0
        sta T0                  ; bit 0: the town has one. bit 7: and one with stock
        ldy #LOTS
.look   lda SC_R+LKIND,x
        cmp T1
        bne .nx
        lda SC_R+LSTOCK,x
        beq .has
        lda SC_R+LWAIT,x
        bne .busy
        lda #PATIENCE           ; it pulls in
        sta SC_W+LWAIT,x
        lda #0
        sta SC_W+LSEC,x
        lda #SND_CAR
        jmp Sfx
.busy   lda #$81
        bne .mark
.has    lda #1
.mark   ora T0
        sta T0
.nx     inx
        cpx #LOTS
        bcc .w
        ldx #0
.w      dey
        bne .look
        ldx #6                  ; for the report: there is none in town,
        lda T0
        beq .note
        inx                     ; or they are all busy,
        cmp #1
        bne .note
        lda #SOLD_OUT_NAME      ; or every one in town is sold out
        jsr NameDown
        ldx T1
.note   jmp NoCar
.rts    rts

        NOTES_FIXED

        INCLUDE "gen/tables15.inc"
        SAME_PAGE LotLo, LotEnd

        IF * > $FFFC
            ECHO "the last slice is", [* - $FFFC]d, "bytes too long"
            ERR
        ENDIF
        ECHO "the last slice:", [$FFFC - *]d, "bytes free"
        ORG SL_FIXED*$800 + $7FC
        RORG $FFFC
        .word Start
        .word Start
