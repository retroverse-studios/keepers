; field.asm: Airfield.
;
; A 32K cartridge with RAM of its own (type 3E), 262 lines a frame.
;
; The rules are the Python version's, sims/field_model.py, and tools/compare.py
; holds this file to it tick by tick: same order of work, same random numbers.
; Change a rule there first, then here.
;
; A tick is four frames. Each frame has two spells of spare time, one before
; the picture (V) and one after (O), so a tick's work is cut into parts:
;
;   V0 the keeper                           O1 the money, as the strip shows it
;   V1 the six parking places               O2 the parts, the name and the fuel
;   V2 the sky; the clock and the week
;   V3 the season's account                 O3 read the stick; open the shed's page
;
; After every picture, Plan (slice 1) and PlanPl (the last) work out who is drawn where.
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

SL_SKY          = 0             ; the sky and the runway
SL_APRON        = 1             ; the apron, the path and the stores; and Plan
SL_RULES        = 2             ; the rules, but for those of a plane, which are in the last
SL_STRIP        = 3             ; the status strips
SL_TITLE        = 4
SL_SUMS         = 5             ; the pages' sums, and the end screen's
SL_PAGES        = 6             ; the pages, and the end screen
SL_LABELS       = 7             ; labels and numbers,
SL_WORDS        = 8             ; and lines of words, for those
SL_CODE         = 9             ; the report's QR code: its screen and its squares (shared/qr/code.inc),
SL_PACK         = 10            ; what it says (pack.inc),
SL_MESS         = 11            ; and that as the code's message (shared/qr/message.inc)
SL_FIXED        = 15            ; the last

RAM_FLOOR       = 0             ; the RAM bank with the parking places, and the report's notes
RAM_QR          = 2             ; the QR code's letters and message,
RAM_PIC         = 3             ; and its squares

; ---- RAM bank RAM_FLOOR. Never read the write addresses: a read there writes
; rubbish. So no INC, DEC or shifts on this memory: read, change, write.
SC_R            = $F000
SC_W            = $F400
PPLANE          = 0             ; 6: the kind of plane at each parking place, or 3 for none
PWANT           = 6             ; 6: bit 0 it wants fuel, bit 1 it must be mended first
PWAIT           = 12            ; 6: ticks of its visit left
SPIC            = 18            ; 6: for the kernel: the low byte of the place's picture
SSIGN           = 29            ; 6: and of the sign over it
FuelDue         = 24            ; weeks until the fuel ordered comes; 0, none is ordered
PartsDue        = 25
FuelComing      = 26            ; how much fuel is on its way
WkServed        = 27            ; not 0: a plane was seen to this week
WkLost          = 28            ; not 0: one was let down
; the report's notes (notes.inc). Two bytes each, low then high, or six low and six high
V_KINDS         = 36            ; 3 low, 3 high: planes that landed, by kind
V_SOLD          = 42            ; units of fuel sold,
V_HAND          = 44            ; how many of those the hand sold,
V_BOUGHT        = 46            ; and units ordered
V_REP           = 48            ; what repairs paid, in fifties of dollars
V_LOTS          = 50            ; 1: boxes of parts ordered
V_WHY           = 51            ; 3: planes that left without: no parts, no fuel, nobody came. 63 at most
V_FULLS         = 54            ; planes that flew on because every place was taken
V_NIL           = 56            ; always 0
V_SHORTS        = 57            ; seasons the till could not pay in full,
V_FIRST         = 58            ; and the first of them, from 1
V_BUILT         = 59            ; how many things have been built,
BUILT           = 60            ; 14: and each: the season * 4, and which: a place, a hangar, a tank, a runway
V_SHEDS         = 74            ; what the hangar over each place took, in tens of dollars
V_SPOTS         = 86            ; and all that the planes at each place paid
V_YEARS         = 98            ; 4 times 10: by year, 255 at most:
Y_LANDED        = 0             ; planes that landed,
Y_FULL          = 10            ; that found every place taken,
Y_GRASS         = 20            ; and the grass too long,
Y_LOST          = 30            ; and that left without what they came for
; and in its second page
TAKES           = 0             ; 80: each season's takings, 40 low bytes and 40 high
BOOKS           = 80            ; 40: as each year ended: the cash, 10 low bytes and 10 high, and the debt, the same
HELPED          = 120           ; 40: not 0: there was a hand that season

COL_SQ          = $0E
COL_LAND        = $C4
COL_PATH        = $F2
COL_GAUGE       = $1E
COL_SIGN        = $1E           ; what a plane wants, over it
COL_PARTS       = $0C           ; the stores: parts in stock, and on order
COL_PARTS_DUE   = $06
COL_FUEL        = $3A           ; fuel in the tank, and on order
COL_FUEL_DUE    = $34
SHED_X          = 8
COL_RAIN        = $9E           ; the title's second colour
COL_SKY         = $98
COL_FOG         = $08
COL_PLANE       = $0E
COL_STRIP       = $0E
COL_STRIP_BK    = $90
COL_STRIP2_BK   = $D2

SND_PLANE       = 1             ; a plane joins the circuit
SND_FUEL        = 2
SND_MEND        = 3
SND_BUILD       = 4
SND_SEASON      = 5
SND_MOW         = 6             ; later numbers win over earlier ones
SND_LOST        = 7

        SEG.U ram
        ORG $80
; The report's code is made and shown in the first part, up to KeepEnd: see code_zp.inc
Frame           ds 1
Sub             ds 1            ; which of the tick's four frames
TickNo          ds 2            ; ticks played
Tick            ds 1            ; 0-63 in the week
Week            ds 1            ; 0-12
Closed          ds 1            ; 1: fog this week
Show            ds 1            ; 1: an air show this week
Side            ds 1            ; 0 on the runway, 1 on the apron
KX              ds 1            ; where the keeper is along it, 0-47
Busy            ds 1
Job             ds 1            ; 0 none, 1 fuelling, 2 mending, 3 mowing
JobAt           ds 1            ; the place
StickNow        ds 1            ; 0 none, 1 left, 2 right, 3 up, 4 down
FireNow         ds 1
PrevFire        ds 1            ; the button as it was a tick ago: a page opens on a new press only
Air             ds 1            ; the kind of plane in the circuit, or 3
AirTicks        ds 1            ; ticks until it lands
Rough           ds 1            ; how long the grass is
Fuel            ds 1
Parts           ds 1
Hand            ds 1            ; 0 none, 1 a hand is hired, 2 he leaves when the season ends
AttX            ds 1            ; where the keeper is drawn
AirX            ds 1            ; and the plane in the sky
PathG           ds 1            ; the keeper's picture on the apron's path
SkyCol          ds 1
Gauge           ds 20           ; four playfield bytes: how long each parked plane has left. The pages use all twenty
DispA           ds 1            ; the money as the strip shows it: sign and thousands,
DispB           ds 1            ; hundreds and tens,
DispC           ds 1            ; units (of ten dollars)
PplBcd          ds 1            ; the parts, the name (hundreds, then the rest) and the fuel, in tens and units
FoodH           ds 1
FoodBcd         ds 1
MoodBcd         ds 1
Snd             ds 1            ; the sound playing
SndT            ds 1            ; frames it has left; $FF = just asked for
ShopOpen        ds 1            ; not 0: the game is stopped and a page is on screen
KeepEnd
Season          ds 1            ; 0-39; 0 is spring 1946
Cash            ds 2            ; tens of dollars
Debt            ds 2
Takings         ds 2            ; this season
Short           ds 1            ; not 0: a season's costs once went on the debt
Name            ds 1            ; the field's name among pilots, 0-255
Places          ds 1            ; parking places built, 2-6
Hangars         ds 1            ; the first so many places have a hangar
Runway          ds 1            ; 0 grass, 1 long grass, 2 paved
Tank            ds 1            ; 0-2
Over            ds 1            ; 0 playing, 1 the bank took it, 2 ten years, 3 the lease sold
MPtr            ds 12           ; six pointers to the parked planes' pictures
TmpC0           ds 1
TmpC1           ds 1
G0              ds 2            ; the keeper on the runway, or on the path
G1              ds 2            ; the plane in the sky
C0              ds 2            ; the keeper's colours
RwPtr           ds 2            ; the runway's colours
Temp            ds 1
MaskA           ds 1
MaskB           ds 1
T0              ds 1
T1              ds 1
T2              ds 1
M1              ds 1
M2              ds 1
ProdLo          ds 1
AisleCnt        ds 1            ; scratch for the numbers
StripNo         ds 1            ; 0: the strip at the top is next. 1: the one at the bottom
KeepFrom                        ; a new game clears everything before this
Rand            ds 2
Level           ds 1            ; 0 easy, 1 normal, 2 hard
SndOff          ds 1
Armed           ds 1            ; not 0: sell has been chosen once, and waits for a second fire
curslice        ds 1            ; the slice in the window: what a call to the last slice goes back to
RamEnd
rp              = RwPtr         ; where RamRd and RamWr look (the kernel's, only while the picture is drawn)
TSel            = Tick          ; the title screen borrows these
TPrev           = Week
TFrames         = TickNo
; The pages borrow memory the picture uses. It is worked out again on the
; way back (Plan).
Stock           = Gauge+4       ; five playfield bytes: parts (two), then fuel (three)
OnOrder         = Gauge+9       ; and five for what is on order
ShNum           = Gauge         ; 15: five numbers as the strip shows them, three bytes each
ShSel           = Gauge+15      ; the menu line chosen
ShAct           = Gauge+16      ; what to do this frame: see ShopOp
ShClose         = Gauge+17
ShType          = Gauge+18      ; 1 the shed. 0 the list of things to build
ShPrev          = Gauge+19      ; buttons held last frame
ShKind          = MaskA         ; the thing to build that is on screen, 0-3
ShPage          = MaskB         ; 1: the books are on screen
ShFuelDue       = ShNum+12      ; the shed's page: weeks until the fuel ordered comes,
ShPartsDue      = ShNum+13      ; and the parts
; The end screen borrows these.
ERank           = MaskA         ; the rank, as tools/make_tables.py lists them
EPrev           = MaskB         ; buttons held last frame
EFrames         = StickNow      ; frames since the game ended
ESel            = ShSel         ; the line of the menu chosen: 0 the report's code, 1 back to the title
T48Ptr          = MPtr          ; the strips borrow the pictures' pointers
T48Line         = TmpC0
T48Tmp          = TmpC1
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

; Costs is needed in two slices: a macro, so that it is written once. {1} is the slice's
; letter, which starts the names of its own copies of the tables.
;
; Costs: T0, T1 = a season's costs, in tens of dollars.        (costs)
        MAC COSTS_BODY
        lda Season
        lsr
        lsr
        tax
        lda {1}LeaseTab,x
        sta T0
        lda #0
        sta T1
        lda Hand                ; the hand's wage for the season to come, if there is one
        cmp #HIRED
        bne .noHand
        lda Season
        cmp #SEASONS-1
        beq .noHand
        lda #HAND_WAGE_T
        jsr .add
.noHand ldx Places
        lda {1}PlaceUp,x
        jsr .add
        ldx Hangars
        lda {1}HangarUp,x
        jsr .add
        ldx Tank
        lda {1}TankUp,x
        jsr .add
        ldx Runway
        lda {1}RunwayUp,x
        jsr .add
        lda Debt+1              ; interest: the debt over 32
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
.add    clc
        adc T0
        sta T0
        bcc .r
        inc T1
.r      rts
        ENDM

; ============================== slice 0: the sky and the runway
        SEG rom
        SLICE_START SL_SKY

        INCLUDE "gen/tables0.inc"

        ALIGN 256
Sky     lda #>SqGfx             ; the strip borrowed the pictures' pointers
        sta MPtr+1
        sta MPtr+3
        sta MPtr+5
        sta MPtr+7
        sta MPtr+9
        sta MPtr+11
        ; ---- the sky and the runway: one plane, and the keeper when he is out there
        lda AirX
        ldx #1
        jsr PosObject
        lda AttX
        ldx #0
        jsr PosObject
        sta WSYNC
        sta HMOVE
        lda SkyCol
        sta COLUBK
        lda #5                  ; the plane is drawn twice as wide
        sta NUSIZ1
        lda #0
        sta NUSIZ0
        lda #COL_PLANE
        sta COLUP1
        ldy #FIELD_H-1
.sky    sta WSYNC
        lda (C0),y
        sta COLUP0
        lda (G0),y
        sta GRP0
        lda (G1),y
        sta GRP1
        dey
        cpy #RW_H
        bcs .sky
.rw     sta WSYNC
        lda (RwPtr),y
        sta COLUBK              ; 8
        lda (C0),y
        sta COLUP0              ; 16
        lda (G0),y
        sta GRP0                ; 24
        lda (G1),y
        sta GRP1                ; 32
        dey
        bpl .rw
        sta WSYNC
        lda #COL_LAND
        sta COLUBK
        lda #0
        sta GRP0
        sta GRP1
        lda PathG               ; the keeper's pointers, for the path
        sta G0
        lda #<ColGov
        sta C0
        lda #>AisleGfx
        sta G0+1
        sta C0+1
        lda #6                  ; three copies of each player, 32 pixels apart
        sta NUSIZ0
        sta NUSIZ1
        lda #COL_SIGN
        sta COLUP0
        sta COLUP1
        sta WSYNC
        jmp ToApron

        SLICE_END SL_SKY

; ============================== slice 1: the apron
        SLICE_START SL_APRON

        INCLUDE "gen/tables4.inc"

; The apron: six parking places, a gauge under each, and the path below
; them, where the keeper walks.
;
; The six pictures of a line are written to the two players as the beam
; passes: each player is drawn three times and is given a new picture
; between its copies. That loop is exactly one line, 76 cycles, and must
; start 61 cycles into a line. SignsGo and PlanesGo, in the last slice, read
; where the pictures are from the RAM, and come in at that cycle.
Apron   lda #MX
        ldx #0
        jsr PosObject
        lda #MX+16
        ldx #1
        jsr PosObject
        jmp SignsGo

        ALIGN 64                ; keeps the loops inside one page
SignLoop
        lda (MPtr+8),y
        sta TmpC0
        lda (MPtr+10),y
        sta TmpC1
        lda (MPtr),y
        sta GRP0
        lda (MPtr+2),y
        sta GRP1
        lda (MPtr+6),y
        tax
        lda (MPtr+4),y
        nop
        nop
        nop
        bit Temp
        sta GRP0                ; 41
        stx GRP1                ; 44
        lda TmpC0
        sta GRP0                ; 50
        lda TmpC1
        sta GRP1                ; 56
        dey
        bpl SignLoop
        jmp PlanesGo            ; 63
SignEnd SAME_PAGE SignLoop, SignEnd
PlaneLoop
        lda (MPtr+8),y          ; fifth square, kept for later in the line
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
        bpl PlaneLoop
PlaneEnd SAME_PAGE PlaneLoop, PlaneEnd
        SUBROUTINE
        ; ---- the gauge: two lines of playfield. A square is four playfield
        ; dots wide. The playfield is drawn twice across the screen, so each
        ; register is written twice a line: once for each half.
        lda #COL_GAUGE          ; 62
        sta COLUPF              ; 65
        ldx #2                  ; 67
.g      sta WSYNC
        lda #0                  ; 2
        sta PF0                 ; 5
        lda Gauge+0         ; 8
        sta PF1                 ; 11  square 1
        lda Gauge+0+1       ; 14
        sta PF2                 ; 17  squares 2 and 3
        lda #0                  ; 19
        sta GRP0                ; 22  the squares are done: before the first is reached
        sta GRP1                ; 25
        lda Gauge+0+2       ; 28
        sta PF0                 ; 31  square 4: after the left PF0 is drawn, before the right
        lda Gauge+0+3       ; 34
        nop
        nop                     ; 38
        sta PF1                 ; 41  squares 5 and 6
        lda #0                  ; 43
        nop
        nop
        nop                     ; 49
        sta PF2                 ; 52
        sta PF0                 ; 55  after the right PF0
        nop
        nop
        nop
        nop                     ; 63
        sta PF1                 ; 66  after the right PF1
        dex                     ; 68
        bne .g                  ; 71
        ; ---- the path
        lda #SHED_X
        ldx #1
        jsr PosObject
        lda AttX
        ldx #0
        jsr PosObject
        sta WSYNC
        sta HMOVE               ; 3
        lda #COL_PATH
        sta COLUBK              ; 8
        lda #0
        sta NUSIZ0
        lda #5                  ; the shed is drawn twice as wide
        sta NUSIZ1
        ldy #AISLE_H-1
.aisle  sta WSYNC
        lda ShedGfx,y           ; the shed first: it is at the left edge
        sta GRP1                ; 7
        lda ShedCol,y
        sta COLUP1              ; 14
        lda (C0),y
        sta COLUP0              ; 22
        lda (G0),y
        sta GRP0                ; 30: he is never further left than cycle 32
        dey
        bpl .aisle
        sta WSYNC               ; the last line of every path picture is empty
        lda #COL_LAND
        sta COLUBK
        ; ---- the stores: parts in stock as dots on the left, fuel as a bar on
        ; the right, and under each a thinner line for what is on order. The
        ; left half of the playfield takes player 0's colour and the right
        ; half player 1's.
        lda #0
        sta GRP1
        lda #2
        sta CTRLPF
        lda #COL_PARTS
        sta COLUP0
        lda #COL_FUEL
        sta COLUP1
        sta WSYNC
        ldx #3
.st     sta WSYNC
        lda #0                  ; 2
        sta PF0                 ; 5
        lda Stock               ; 8
        sta PF1                 ; 11  parts
        lda Stock+1             ; 14
        sta PF2                 ; 17
        lda Stock+2             ; 20
        nop
        nop
        nop
        nop                     ; 28
        sta PF0                 ; 31  fuel: after the left PF0, before the right
        lda Stock+3             ; 34
        nop
        nop                     ; 38
        sta PF1                 ; 41
        lda Stock+4             ; 44
        nop
        nop
        nop                     ; 50
        sta PF2                 ; 53
        lda #0                  ; 55
        sta PF0                 ; 58  after the right PF0
        nop
        nop
        nop                     ; 64
        sta PF1                 ; 67  after the right PF1
        dex                     ; 69
        bne .st                 ; 72
        sta WSYNC
        lda #0
        sta PF2
        lda #COL_PARTS_DUE
        sta COLUP0
        lda #COL_FUEL_DUE
        sta COLUP1
        ldx #2
.du     sta WSYNC
        lda #0                  ; 2
        sta PF0                 ; 5
        lda OnOrder             ; 8
        sta PF1                 ; 11
        lda OnOrder+1           ; 14
        sta PF2                 ; 17
        lda OnOrder+2           ; 20
        nop
        nop
        nop
        nop                     ; 28
        sta PF0                 ; 31
        lda OnOrder+3           ; 34
        nop
        nop                     ; 38
        sta PF1                 ; 41
        lda OnOrder+4           ; 44
        nop
        nop
        nop                     ; 50
        sta PF2                 ; 53
        lda #0                  ; 55
        sta PF0                 ; 58
        nop
        nop
        nop                     ; 64
        sta PF1                 ; 67
        dex                     ; 69
        bne .du                 ; 72
        sta WSYNC
        lda #0
        sta PF2
        sta CTRLPF
        sta WSYNC
        sta WSYNC
        inc StripNo
        jmp ToStrip             ; the strip at the bottom

; Plan: who draws what on the next frame, and the sound. It runs after
; the picture, and then PlanPl, in the last slice, does the parking places.
        SUBROUTINE
Plan
        ; ---- the keeper glides to where the rules put him
        lda KX
        asl
        clc
        adc #MX-4
        sta T0
        lda AttX
        cmp T0
        beq .there
        bcc .right
        sbc #1
        bcs .glide
.right  adc #1
.glide  sta AttX
.there  ldx #0                  ; at work: wave the arms
        lda Job
        beq .pose
        lda Frame
        and #8
        beq .pose
        inx
.pose   lda #<GfxNone
        sta PathG
        lda #0                  ; the empty lines at the start of his page
        sta G0
        lda Side
        beq .out
        lda PoseLo,x            ; on the apron: he is drawn on its path
        sta PathG
        bne .kset               ; always
.out    lda #KPAD-KEEP_B        ; on the runway
        sta G0
.kset   lda PoseHi,x
        sta G0+1
        lda G0
        sta C0
        lda #>KColPage
        sta C0+1

        ; ---- the plane in the circuit comes down across the sky to the runway
        lda #0
        sta G1
        ldx Air
        cpx #NO_PLANE
        bne .flying
        ldx #0
        beq .phi                ; always
.flying lda #APPROACH
        sec
        sbc AirTicks
        asl
        asl
        ora Sub
        sta T0                  ; 0 to 63: how far through its approach
        lsr
        sta T1
        lda #140
        sec
        sbc T0
        sec
        sbc T1
        sta AirX
        lda #KPAD-74            ; its picture starts 74 lines up and comes down a line a frame
        clc
        adc T0
        sta G1
.phi    lda PlaneHi,x
        sta G1+1

        ; ---- the sky, and the runway's colours
        lda #COL_SKY
        ldx Closed
        beq .clear
        lda #COL_FOG
.clear  sta SkyCol
        ldx #0                  ; how long the grass is: 0 mown, 1 grown, 2 too long
        lda Rough
        cmp #MOW
        bcc .grass
        inx
        cmp #ROUGH_MAX
        bcc .grass
        lda Frame               ; too long: it blinks
        and #$10
        beq .grass
        inx
.grass  stx T0
        lda Runway
        asl
        adc Runway
        adc T0
        tax
        lda RwLo,x
        sta RwPtr
        lda #>RwPage
        sta RwPtr+1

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
        rts

PoseLo  .byte <GfxGov, <GfxWorking
PoseHi  .byte >KGovPage, >KWorkPage

; Sounds, by number. Mode: 0 one note, 1 rising, 2 falling, 3 warble.
SndLen  .byte 0,  8,  6, 12, 16, 20, 10, 24
SndC    .byte 0,  3,  4,  4, 12, 12,  8,  6
SndF    .byte 0, 20,  9,  6,  8, 14, 24, 20
SndV    .byte 0,  3,  5,  7,  8,  7,  5,  7
SndMode .byte 0,  3,  0,  1,  1,  2,  0,  2

        SLICE_END SL_APRON

; ============================== slice 2: the rules
        SLICE_START SL_RULES

Seed    .word 1                 ; tools/compare.py writes these three
TestMode .byte 0, 1             ; 1: skip the title. Then the level

; Each routine is the Python method named beside it. The rules for a plane are in the
; last slice, where the RAM the parking places are in can be reached at once.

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

; ---- the keeper                                             (_keeper)
        SUBROUTINE
DoKeeper
        lda Busy
        beq .free
        dec Busy
        bne .rts
        lda Job
        beq .rts
        ldx JobAt
        ldy #0
        sty Job
        cmp #3
        bne .plane
        lda Rough               ; the mowing is done
        sec
        sbc #MOW
        bcs .mown
        lda #0
.mown   sta Rough
        lda #SND_MOW
        jmp Sfx
.plane  jmp GoDone
.free   lda FireNow
        beq .move
        jsr GoWork
        beq .rts                ; nothing to do here: he stands
        sta Job
        stx JobAt
        tay
        lda JobTicks,y
        sta Busy
.rts    rts
.move   lda StickNow
        beq .rts
        cmp #1
        bne .notL
        lda KX
        beq .rts
        dec KX
        rts
.notL   cmp #2
        bne .notR
        lda KX
        cmp #LENGTH-1
        bcs .rts
        inc KX
        rts
.notR   cmp #3
        bne .notU
        lda Side                ; up: from the apron to the runway
        beq .rts
        bne .cross              ; always
.notU   lda Side                ; down: back to the apron
        bne .rts
.cross  lda Side
        eor #1
        sta Side
        lda #ROW_TICKS
        sta Busy
        rts

; SkyNow: T1 = how busy the sky is, for DoSky.                  (traffic)
        SUBROUTINE
SkyNow  ldx Level
        lda Season
        clc
        adc SeasonBase,x
        tax
        lda TrafficTab,x
        ldy Show
        beq .usual
        asl                     ; an air show: twice the planes
.usual  sta T1
        rts

; ---- the clock, and the week                                (end of step, _week)
        SUBROUTINE
TickEnd
        inc Tick
        lda Tick
        cmp #TICKS_PER_WEEK
        bcs .week
        rts
.week   lda #0
        sta Tick
        ldx #WkLost
        jsr RdF
        bne .noUp
        ldx #WkServed
        jsr RdF
        beq .noUp
        lda Name
        cmp #255
        beq .noUp
        inc Name
.noUp   lda #0
        ldx #WkLost
        jsr WrF
        ldx #WkServed
        jsr WrF
        ldx #FuelDue
        jsr RdF
        beq .noFuel
        sec
        sbc #1
        jsr WrF
        bne .noFuel
        ldx #FuelComing         ; the tanker comes
        jsr RdF
        ldx Tank
        clc
        adc Fuel
        cmp RTankTab,x
        bcc .fill
        lda RTankTab,x
.fill   sta Fuel
.noFuel ldx #PartsDue
        jsr RdF
        beq .noParts
        sec
        sbc #1
        jsr WrF
        bne .noParts
        lda Parts
        clc
        adc #PARTS_LOT
        sta Parts
.noParts
        lda Season
        and #3
        sta T2
        lda Runway              ; the grass grows, and a storm roughens it more
        cmp #2
        bcs .paved
        jsr Fresh8
        cmp #STORM
        lda #0
        bcs .calm
        lda #STORM_ROUGH
.calm   ldx T2
        clc
        adc GrassTab,x
        clc
        adc Rough
        bcc .rough
        lda #255
.rough  sta Rough
.paved  jsr Fresh8              ; fog shuts the field for the week
        ldx T2
        cmp FogTab,x
        lda #0
        bcs .noFog
        lda #1
.noFog  sta Closed
        lda #0
        sta Show
        cpx #1                  ; in summer, perhaps an air show
        bne .noShow
        jsr Fresh8
        cmp #SHOW
        bcs .noShow
        inc Show
.noShow inc Week                ; at WEEKS, the season's account is next: see VLogic
        rts

; ---- the season's account                                   (_season_end)
        SUBROUTINE
SeasonEnd
        jsr Costs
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
        jsr NoShort
.paid   ldx Hand                ; a hand under notice has worked out his season
        cpx #LEAVING
        bne .stays
        lda #NO_HAND
        sta Hand
.stays  jsr NoSeason            ; the report's notes, before the takings start again
        lda #0
        sta Takings
        sta Takings+1
        lda #SND_SEASON
        jsr Sfx
        ldx Level
        lda RCreditLo,x
        cmp Debt
        lda RCreditHi,x
        sbc Debt+1
        bcs .open
        lda #1                  ; over the limit: the bank takes the field
        sta Over
        rts
.open   inc Season
        lda Season
        cmp #SEASONS
        bcc .next
        lda #SEASONS-1
        sta Season
        lda #2                  ; ten years
        sta Over
.rts    rts
.next   lda Hand                ; is he there for the season that begins?
        beq .rts
        jmp NoHelp

        SUBROUTINE
Costs   COSTS_BODY R

; ---- the money as the strip shows it: Cash to DispA, DispB, DispC
        SUBROUTINE
CashDisp
        lda Cash
        sta T0
        lda Cash+1
        sta T1
        ldx #DispA
        NUMDISP_BODY

; Bcd: A, 0 to 99, as tens and units in A. Uses X and T0.
        SUBROUTINE
Bcd     ldx #0
.s10    cmp #10
        bcc .sd
        sbc #10
        inx
        bne .s10
.sd     sta T0
        txa
        asl
        asl
        asl
        asl
        ora T0
        rts

; ---- the parts, the name and the fuel as the second strip shows them
        SUBROUTINE
StatDisp
        lda Parts
        jsr Bcd
        sta PplBcd
        lda Fuel
        jsr Bcd
        sta MoodBcd
        ldy #0
        lda Name
.h      cmp #100
        bcc .rest
        sbc #100
        iny
        bne .h
.rest   sty FoodH
        jsr Bcd
        sta FoodBcd
        rts

; ---- a new game
        SUBROUTINE
InitGame
        ldx #PLACES-1
        lda #NO_PLANE
.fill   jsr WrF                 ; PPLANE is the first of the bank
        dex
        bpl .fill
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
        lda #START_PLACES
        sta Places
        lda #START_FUEL
        sta Fuel
        lda #START_PARTS
        sta Parts
        lda #NO_PLANE
        sta Air
        lda #START_KX
        sta KX
        lda #1                  ; he starts on the apron
        sta Side
        sta PrevFire            ; the button that started the game is not a new press
        IFCONST DEMO            ; a busy field, for the site's pictures
        ldx #3*PLACES-1
.demo   lda DemoPlane,x         ; PPLANE, PWANT and PWAIT
        jsr WrF
        dex
        bpl .demo
        lda #6
        sta Places
        lda #3
        sta Hangars
        lda #1
        sta Runway
        sta Tank
        sta Hand
        sta Air
        lda #12
        sta AirTicks
        lda #40
        sta Rough
        lda #18
        sta Season
        lda #<314
        sta Cash
        lda #>314
        sta Cash+1
        lda #36
        sta Fuel
        lda #5
        sta Parts
        lda #212
        sta Name
        lda #36
        sta KX
        ENDIF
        jsr CashDisp
        jsr StatDisp
        rts
        IFCONST DEMO
DemoPlane .byte 1, 0, 3, 0, 1, 0
DemoWant  .byte 0, 1, 0, 3, 0, 1
DemoWait  .byte 90, 120, 0, 100, 40, 70
        ENDIF

; ---- after the picture: the strips' numbers, the stick, and which quarter of the tick is next
        SUBROUTINE
ORules
        lda Over
        beq .run
        jmp OEnd
.run    lda Sub
        cmp #1
        bne .o2
        jsr CashDisp
        jmp OEnd
.o2     cmp #2
        bne .o3
        jsr StatDisp
        jsr Stores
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
        ldy #0
        lda INPT4
        bmi .noFire
        iny
.noFire sty FireNow
        ; A new press of the button, with nothing in hand and no work
        ; waiting where he stands: the shed's page. The tick to come is then played
        ; with the stick at rest.
        tya
        beq .noShop
        lda PrevFire
        bne .noShop             ; held since the last tick: not a new press
        lda Busy
        bne .noShop
        jsr GoWork
        bne .noShop
        lda #1
        sta ShopOpen
        sta PrevFire
        lda #0
        sta StickNow
        sta FireNow
        beq .tick               ; always
.noShop lda FireNow
        sta PrevFire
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

; Stores: the parts and the fuel as the playfield shows them, under the apron.
        SUBROUTINE
Stores
        lda ShopOpen            ; a page has borrowed this memory
        beq .go
        rts
.go     jsr DueNow              ; what is on its way
        ; parts: a dot each. Fuel: a bar of sixteen for a full tank
        ldx Parts
        cpx #7
        bcc .parts
        ldx #6
.parts  lda PaA,x
        sta Stock
        lda PaB,x
        sta Stock+1
        cpx #2                  ; one or none and none ordered: the row shimmers
        bcs .pOk
        lda T2
        bne .pOk
        lda Frame
        and #$10
        beq .pOk
        lda #$05
        sta Stock
        lda #$AA
        sta Stock+1
.pOk    ldy #0
        lda T2
        beq .pDue
        lda PaA+4               ; a lot of four is coming
        ldy PaB+4
.pDue   sta OnOrder
        sty OnOrder+1
        lda Fuel
        jsr FuelDots
        cpx #9                  ; half a tank or less and none ordered: the whole tank flashes, in dashes
        bcs .fOk
        lda T1
        bne .fOk
        lda Frame
        and #$10
        beq .fOk
        lda #$50
        sta Stock+2
        lda #$AA
        sta Stock+3
        lda #$05
        sta Stock+4
        bne .fDue               ; always
.fOk    lda FuA,x
        sta Stock+2
        lda FuB,x
        sta Stock+3
        lda FuC,x
        sta Stock+4
.fDue   ldx T1
        beq .none
        lda M1
        jsr FuelDots
.none   lda FuA,x               ; what is coming: the same length, in dashes
        and #$50
        sta OnOrder+2
        lda FuB,x
        and #$AA
        sta OnOrder+3
        lda FuC,x
        and #$05
        sta OnOrder+4
        rts

; FuelDots: X = how many of the bar's sixteen dots A units of fuel light, for
; the tank there is now. A tank holds 24, 48 or 96, and fuel comes and goes in fours.
        SUBROUTINE
FuelDots
        ldy Tank
.scale  cpy #2
        bcs .six
        asl
        iny
        bne .scale              ; always
.six    lsr
        lsr
        tax
        lda DotsTab,x           ; any fuel at all lights a dot
        tax
        rts

        NOTES_RULES

        TABLES_RULES
        TABLES_BOTH R
        SLICE_END SL_RULES

; ============================== slice 3: the status strips
        SLICE_START SL_STRIP

        INCLUDE "gen/tables2.inc"    ; first, where its pages waste least

        SUBROUTINE
Strip
        lda Over                ; the game is over: say so, turn about with the money
        beq .status
        lda Frame
        and #$40
        beq .status
        lda #LINE_RECALLED-1
        clc
        adc Over
        tax
        jsr SetLine
        jmp .draw
.status lda StripNo
        beq .money
        ; The strip at the bottom, "P02 N128 F24": the parts, the name and the fuel.
        lda PplBcd
        lsr
        lsr
        lsr
        lsr
        tay
        lda StPLo,y
        sta T48Ptr
        lda StPHi,y
        sta T48Ptr+1
        lda PplBcd
        and #15
        tay
        lda StDLo,y
        sta T48Ptr+2
        lda StDHi,y
        sta T48Ptr+3
        ldy FoodH
        lda StFLo,y
        sta T48Ptr+4
        lda StFHi,y
        sta T48Ptr+5
        ldy FoodBcd
        lda StPairLo,y
        sta T48Ptr+6
        lda StPairHi,y
        sta T48Ptr+7
        lda StMLo
        sta T48Ptr+8
        lda StMHi
        sta T48Ptr+9
        ldy MoodBcd
        lda StPairLo,y
        sta T48Ptr+10
        lda StPairHi,y
        sta T48Ptr+11
        lda #COL_STRIP2_BK
        bne .draw2              ; always
.money
        ; The strip at the top, "SPR 46$1500": six cells of two characters.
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
.draw2  sta WSYNC
        sta COLUBK              ; three cycles: Text48 must be reached at cycle 11
        lda #COL_STRIP
        jsr Text48
        lda #COL_LAND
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
        ; ---- a row of planes, two kinds turn about, changing every two seconds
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
        lda #COL_SQ
        sta COLUP0
        lda #COL_RAIN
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
        lda #COL_PATH
        sta COLUBK
        sta HMCLR
        ; ---- and the keeper, walking the apron below them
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

        SUBROUTINE
SCosts  COSTS_BODY S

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

; Worth: M1, M2 = what the field is worth, in tens of dollars: the till, less
; the debt, plus half of what was built.                        (worth)
        SUBROUTINE
Worth
        sec
        lda Cash
        sbc Debt
        sta M1
        lda Cash+1
        sbc Debt+1
        sta M2
        ldx Places
        lda PlaceWLo,x
        ldy PlaceWHi,x
        jsr .add
        ldx Hangars
        lda HangarWLo,x
        ldy HangarWHi,x
        jsr .add
        ldx Tank
        lda TankWLo,x
        ldy TankWHi,x
        jsr .add
        ldx Runway
        lda RunwayWLo,x
        ldy RunwayWHi,x
        jsr .add
        lda M2
        bmi .rts
        lda M1
        cmp #<MONEY_MAX_T
        lda M2
        sbc #>MONEY_MAX_T
        bcc .rts
        lda #<MONEY_MAX_T
        sta M1
        lda #>MONEY_MAX_T
        sta M2
.rts    rts
.add    clc
        adc M1
        sta M1
        tya
        adc M2
        sta M2
        rts

; ------------------------------------------------------------ the pages' sums
; ShopOp. ShAct says what was asked for:
;   1 build   2 order fuel   3 hire the hand, let him go or keep him   4 borrow   5 repay
;   6 the next thing to build   7 the one before   8 the page has just opened
;   10 nothing, but the screen has changed
;   13 sell the lease   15 order parts
; Each is the Python method of the same name. The numbers on screen are
; then worked out again, a few a frame, so no frame runs long:
;   9 and 11 are the later steps of that.
        SUBROUTINE
ShopOp
        lda ShAct
        bne .some
        lda ShPage              ; the bar has left the last line: it must be chosen twice again
        beq .disarm
        lda ShSel
        cmp #3
        beq .armed
.disarm lda #0
        sta Armed
.armed  rts
.some   cmp #13
        bne .notUp
        lda Armed               ; ---- sell the lease: chosen twice              (sell_up)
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
.notUp  cmp #9
        bne .n9
        jmp .infoB
.n9     cmp #11
        bne .n11
        jmp .infoC
.n11    cmp #1
        bne .not1
        ; ---- build the thing on screen                 (build_place, _hangar, _tank, _runway)
        jsr .cost
        bcc .toInfo             ; there is no more of it to build
        sec
        lda Cash
        sbc T0
        tax
        lda Cash+1
        sbc T1
        bcc .toInfo             ; cannot pay
        sta Cash+1
        stx Cash
        ldx ShKind
        bne .k1
        inc Places
        bne .built              ; always
.k1     dex
        bne .k2
        inc Hangars
        bne .built              ; always
.k2     dex
        bne .k3
        inc Tank
        bne .built              ; always
.k3     inc Runway
        lda Runway
        cmp #2
        bcc .built
        lda #0                  ; paved: no more grass
        sta Rough
.built  jsr NoBuilt             ; for the report
        lda #SND_BUILD
        jsr SfxNow
.toInfo jmp .info
.not1   cmp #2
        bne .not2
        ; ---- order fuel: enough to fill the tank, paid for now           (order_fuel)
        ldx #FuelDue
        jsr RdF
        bne .toInfo
        ldx Tank
        lda STankTab,x
        sec
        sbc Fuel
        beq .toInfo
        sta T0                  ; a unit costs ten dollars
        jsr .pay8
        bcc .toInfo
        lda T0
        ldx #FuelComing
        jsr WrF
        lda #FUEL_WEEKS
        ldx #FuelDue
        jsr WrF
        jsr NoFuel              ; for the report
        jmp .info
.not2   cmp #15
        bne .not15
        ; ---- order parts                                                 (order_parts)
        ldx #PartsDue
        jsr RdF
        bne .toInfo2
        lda Parts
        cmp #100-PARTS_LOT
        bcs .toInfo2
        lda #PARTS_COST_T
        sta T0
        jsr .pay8
        bcc .toInfo2
        lda #PARTS_WEEKS
        ldx #PartsDue
        jsr WrF
        ldx #V_LOTS             ; for the report
        jsr RdF
        clc
        adc #1
        jsr WrF
        jmp .info
.not15  cmp #3
        bne .not3
        ; ---- hire the hand: a season's wage, paid now. Then give him notice,
        ; or ask him to stay after all, which cost nothing              (set_hand)
        lda Hand
        bne .notice
        lda #HAND_WAGE_T
        sta T0
        jsr .pay8
        bcc .toInfo2
        lda #LEAVING
.notice eor #HIRED^LEAVING      ; 1 and 2 change places; a new hand is 1
        sta Hand
        jsr NoHelp
.toInfo2
        jmp .info
.not3   cmp #4
        bne .not4
        ; ---- borrow $500, or what credit is left                             (borrow)
        ldy Level
        sec
        lda SCreditLo,y
        sbc Debt
        sta T0
        lda SCreditHi,y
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
        ldx ShKind              ; ---- the next thing to build, and round
        inx
        cpx #4
        bcc .kind
        ldx #0
        beq .kind               ; always
.not6   cmp #7
        bne .info
        ldx ShKind              ; ---- the one before
        dex
        bpl .kind
        ldx #3
.kind   stx ShKind
        jmp .info

; .pay8: pay T0 tens of dollars from the till. Carry clear, and nothing paid, if it is not there.
.pay8   lda Cash+1
        bne .can
        lda Cash
        cmp T0
        bcc .cannot
.can    sec
        lda Cash
        sbc T0
        sta Cash
        bcs .paid
        dec Cash+1
.paid   sec
.cannot rts

; .cost: T0, T1 = what the thing on screen costs. Carry clear if there is no more of it to build.
.cost   lda #0
        sta T1
        ldx ShKind
        bne .c1
        lda Places
        cmp #PLACES
        bcs .no
        lda #PLACE_COST_T
        bne .yes8               ; always
.c1     dex
        bne .c2
        lda Hangars
        cmp Places
        bcs .no
        lda #HANGAR_COST_T
.yes8   sta T0
        sec
        rts
.c2     dex
        bne .c3
        ldx Tank
        cpx #2
        bcs .no
        lda TankCostLo,x
        sta T0
        lda TankCostHi,x
        sta T1
        sec
        rts
.c3     ldx Runway
        cpx #2
        bcs .no
        lda RunwayCostLo,x
        sta T0
        lda RunwayCostHi,x
        sta T1
        sec
        rts
.no     clc
        rts

        ; ---- step one: the cash and the first number
.info   ldx #FuelDue            ; what is on its way, for the shed's page
        jsr RdF
        sta ShFuelDue
        inx                     ; PartsDue
        jsr RdF
        sta ShPartsDue
        lda Cash
        sta T0
        lda Cash+1
        sta T1
        ldx #DispA
        jsr NumDisp
        lda ShPage
        beq .notBooks
        lda Debt                ; the books: the debt
        sta T0
        lda Debt+1
        sta T1
        jmp .put0
.notBooks
        lda ShType
        beq .list
        lda Fuel                ; the shed: the fuel in the tank
        ldx #ShNum
        jsr Small
        jmp .step9
.list   jsr .cost               ; the list: what the thing costs, or nothing if there is no more to build
        bcs .put0
        lda #22
        sta ShNum
        lda #$AA
        sta ShNum+1
        lda #10
        sta ShNum+2
        bne .step9              ; always
.put0   ldx #ShNum
        jsr NumDisp
.step9  lda #9
        sta ShAct
        rts

        ; ---- step two
.infoB  lda ShPage
        beq .shedB
        jsr SCosts              ; the books: the season's costs, and what has come in
        ldx #ShNum+3
        jsr NumDisp
        lda Takings
        sta T0
        lda Takings+1
        sta T1
        ldx #ShNum+6
        jsr NumDisp
        lda #11
        bne .setAct             ; always
.shedB  lda ShType
        beq .listB
        ldx Tank                ; the shed: what filling the tank costs, and the parts
        lda STankTab,x
        sec
        sbc Fuel
        sta T0
        lda #0
        sta T1
        ldx #ShNum+3
        jsr NumDisp
        lda Parts
        ldx #ShNum+6
        jsr Small
        lda #0
        beq .setAct             ; always
.listB  ldx ShKind              ; the list: how much of it the field has
        bne .h1
        lda Places
        bne .have               ; always
.h1     dex
        bne .h2
        lda Hangars
        jmp .have
.h2     dex
        bne .h3
        ldx Tank
        lda STankTab,x
        bne .have               ; always
.h3     lda Runway
.have   ldx #ShNum+3
        jsr Small
        lda #0
.setAct sta ShAct
        rts

        ; ---- step three, the books: what the field is worth
.infoC  jsr Worth
        lda M1
        sta T0
        lda M2
        sta T1
        ldx #ShNum+9
        jsr NumDisp
        lda #0
        beq .setAct             ; always

; Sound A, if the sound is on.
SfxNow  ldy SndOff
        bne .quiet
        sta Snd
        lda #$FF
        sta SndT
.quiet  rts

; EndSums: the game is over. Work out the year, the places, what the field
; is worth and the rank.
        SUBROUTINE
EndSums
        lda Season
        lsr
        lsr
        clc
        adc #FIRST_YEAR2
        ldx #ShNum
        jsr Small
        lda Places
        ldx #ShNum+3
        jsr Small
        jsr Worth
        lda M1
        sta T0
        lda M2
        sta T1
        ldx #ShNum+12
        jsr NumDisp
        jsr Worth               ; again: the number's sums used the same memory
        lda #5                  ; the bank took it
        ldy Over
        cpy #1
        beq .ranked
        lda #0                  ; worth less than nothing: in the red
        ldx M2
        bmi .ranked
        ldx #0                  ; one rank up for each mark passed
.rank   lda M1
        cmp RankLo,x
        lda M2
        sbc RankHi,x
        bcc .got
        inx
        cpx #3
        bne .rank
.got    inx
        txa
        cpy #3                  ; sold: the two top ranks are for ten years served
        bne .ranked
        cmp #SOLD_RANK
        bcc .ranked
        lda #SOLD_RANK
.ranked sta ERank
        rts

        NOTES_SUMS

        TABLES_SUMS
        TABLES_BOTH S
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

; ---- the pages. A new press of the button where there is no work opens
; the shed, and time stops. From the shed fuel and parts are ordered and the
; hand is hired, and it leads to the list of things to build and to the
; books. Up and down choose a line and fire does it.
        SUBROUTINE
Shop
        lda #0
        sta ShSel
        sta ShClose
        sta ShPage
        sta ShKind
        sta AUDV0
        sta SndT
        lda #1
        sta ShType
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
ShIn    OVERSCAN_END            ; see out the field's last frame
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
        ldy #2                  ; which menu: 0 the list, 1 the shed, 2 the books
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
.noDown tya                     ; left and right turn the list's pages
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
        bcc .ask                ; always
.mine   bne .not20
        inc ShPage              ; 20: to the books
        bne .turned             ; always
.not20  cmp #23
        bne .not23
        dec ShPage              ; 23: back from the books
        beq .turned             ; always
.not23  cmp #24
        bne .not24
        lda #1                  ; 24: back from the list to the shed
        sta ShType
        bne .turned             ; always
.not24  cmp #25
        bne .leave
        lda #0                  ; 25: to the list
        sta ShType
        sta ShKind
.turned lda #0
        sta ShSel
        lda #10
        sta ShAct
        bne .ask                ; always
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
        beq .list
        jmp Shed

        ; ---- the list of things to build
.list   lda #$C2
        sta COLUBK
        TGAP 7
        lda #$0E
        sta T2
        ldx #LINE_BUILDHDR
        jsr ShLine
        TGAP 3
        ldx #LAB_CASH
        ldy #DispA
        jsr ShLab
        TGAP 6
        lda #$2E
        sta T2
        nop                     ; for any of them, the line after next
        nop
        nop
        lda ShKind
        cmp #3
        bcc .named
        adc Runway              ; the runway's next step: carry is set, so 3 + 1 + how far it has got
        sbc #0
.named  clc
        adc #LINE_NAME0
        tax
        jsr ShLine
        sta WSYNC
        lda #$0A
        sta T2
        ldx #LAB_COST
        ldy #ShNum
        jsr ShLab
        ldx #LAB_HAVE
        ldy #ShNum+3
        jsr ShLab
        TGAP 8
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
        ldx #LINE_GOBACK
        jsr ShLine
        jmp ShWait

        SUBROUTINE
Shed    lda #$32
        sta COLUBK
        TGAP 4
        lda #$0E
        sta T2
        ldx #LINE_SHED
        jsr ShLine
        TGAP 2
        lda #$0A
        sta T2
        ldx #LAB_CASH
        ldy #DispA
        jsr ShLab
        ldx #LAB_FUEL
        ldy #ShNum
        jsr ShLab
        ldx #LAB_PARTS
        ldy #ShNum+6
        jsr ShLab
        TGAP 4
        lda #0
        jsr MenuCol
        lda ShFuelDue
        beq .fill
        ldx #LINE_FUELDUE
        jsr ShLine
        jmp .parts
.fill   lda ShSel               ; with the bar on it this line stands one lower
        bne .up
        sta WSYNC
.up     ldx #LAB_FILL
        ldy #ShNum+3
        jsr ShLab
.parts  lda #1
        jsr MenuCol
        ldx #LINE_ORDERPARTS
        lda ShPartsDue
        beq .order
        ldx #LINE_PARTSDUE
.order  jsr ShLine
        lda #2
        jsr MenuCol
        lda #LINE_HIRE
        clc
        adc Hand
        tax
        jsr ShLine
        lda #3
        jsr MenuCol
        ldx #LINE_BUILD
        jsr ShLine
        lda #4
        jsr MenuCol
        ldx #LINE_SEEBOOKS
        jsr ShLine
        lda #5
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
        ldx #LAB_WORTH
        ldy #ShNum+9
        jsr ShLab
        TGAP 5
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
        ldx #LINE_GOBACK
        jsr ShLine
        lda #3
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

MenuLen     .byte 3, 6, 4
MenuBase    .byte 0, 3, 9
MenuActs    .byte 1, 6, 24                  ; the list: build, the next thing, back to the shed
            .byte 2, 15, 3, 25, 20, 21      ; the shed: fuel, parts, the hand, the list, the books, back to work
            .byte 4, 5, 23, 13              ; the books: borrow, repay, go back, sell the lease

; EBadge: line X of the words, in colour T2, or thirteen empty lines if A is 0.
        SUBROUTINE
EBadge  bne .draw
        ldx #13
.gap    sta WSYNC
        dex
        bne .gap
        rts
.draw   jmp ShLine

; ---- the end screen: still open, closed or sold, the year, what the field
; is worth, a rank, a badge for each thing done well, and a menu: the report's
; code, or back to the title. RESET goes to the title too.
        SUBROUTINE
EndScreen
        lda #0
        sta AUDV0
        sta ESel
        lda #$FF                ; nothing counts as newly pressed on the way in
        sta EPrev
        jmp EndIn
        ALIGN 16                ; keeps the waits inside one page
EndIn   OVERSCAN_END            ; see out the field's last frame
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
        ldx #$40                ; red for a field the bank took, green for the rest
        lda Over
        cmp #1
        beq .bk
        cmp #4
        beq .bk
        ldx #$C0
.bk     stx COLUBK
        TGAP 8
        lda #$0E
        sta T2
        ldx #LINE_OPEN
        lda Over
        cmp #2
        beq .head
        ldx #LINE_ESOLD
        cmp #3
        beq .head
        ldx #LINE_SHUT
.head   jsr ShLine
        TGAP 4
        lda #$0A
        sta T2
        ldx #LAB_YEAR
        ldy #ShNum
        jsr ShLab
        ldx #LAB_PLACES
        ldy #ShNum+3
        jsr ShLab
        ldx #LAB_WORTH
        ldy #ShNum+12
        jsr ShLab
        TGAP 5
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
        ldx #LINE_FULLAPRON
        ldy #1
        lda Places
        cmp #6
        bcs .b3
        dey
.b3     tya
        jsr EBadge
        ldx #LINE_PAVED
        ldy #1
        lda Runway
        cmp #2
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
        SLICE SL_TITLE
        jmp Title
TBack   jsr Dark                ; a new game, before the picture: clear all but the choices made
        ldx #KeepFrom-$80-1
        lda #0
.clear  sta $80,x
        dex
        bpl .clear
        jsr WipeRam
        SLICE SL_RULES
        jsr InitGame
        lda KX
        asl
        clc
        adc #MX-4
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
        lda #0
        sta StripNo
ToStrip lda #SL_STRIP           ; the strip at the top, or the one at the bottom
        sta $3F
        jmp Strip
SBack   lda StripNo
        bne Bottom
        lda #SL_SKY
        sta $3F
        jmp Sky
ToApron SLICE SL_APRON
        jmp Apron

; SignsGo: the pictures of the signs over the six places, from the RAM, and into the
; loop that draws them, in slice SL_APRON, at cycle 61 of a line. PlanesGo: and
; those of the planes. It is reached at cycle 63 of the signs' last line, which is
; empty, so nothing shows on the line it takes.
SignsGo lda #RAM_FLOOR
        sta $3E
        sta WSYNC
        sta HMOVE               ; 3
        lda #COL_LAND           ; 5
        sta COLUBK              ; 8
.S      SET 0
        REPEAT 6
        lda SC_R+SSIGN+.S       ; 4 each
        sta MPtr+.S*2           ; 3
.S      SET .S+1
        REPEND                  ; 50
        ldy #SIGN_H-1           ; 52
        lda #SL_APRON           ; 54
        sta.w $3F               ; 58
        jmp SignLoop            ; 61
PlanesGo
        lda #RAM_FLOOR          ; 65
        sta $3E                 ; 68
        sta WSYNC               ; 71
        lda #COL_SQ             ; 2
        sta COLUP0              ; 5
        sta COLUP1              ; 8
.S      SET 0
        REPEAT 6
        lda SC_R+SPIC+.S        ; 4 each
        sta MPtr+.S*2           ; 3
.S      SET .S+1
        REPEND                  ; 50
        ldy #ROW_H-1            ; 52
        lda #SL_APRON           ; 54
        sta.w $3F               ; 58
        jmp PlaneLoop           ; 61

        ALIGN 8                 ; keeps the wait inside one page
Bottom
.bottom bit TIMINT
        bpl .bottom
        sta WSYNC
        OVERSCAN_START
        SLICE SL_RULES
        jsr ORules
        jsr PlanAll
        IFCONST SLACK           ; a test build: time thrown away, to see how much is to spare
        ldy #SLACK*13
.burn   dey
        bne .burn
        ENDIF
        SAME_PAGE Bottom, Bottom+5
        lda Over                ; the game is over: after a moment, the end screen
        beq .going
        inc EFrames
        lda EFrames
        cmp #150
        bcc .going
        jsr DoSums
        jmp EndScreen
.going  lda ShopOpen            ; a page has its own frames
        beq OWait
        SLICE SL_PAGES
        jmp Shop
ShopBack                        ; from a page, part way through its last frame
        ldx #19                 ; the page used the gauges' memory
        lda #0
.wipe   sta Gauge,x
        dex
        bpl .wipe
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

; ToCode, EndAgain: from the end screen to the code's, and back. DoSums: EndSums, for the end screen.
ToCode  SLICE SL_CODE
        jmp CodeRoom
EndAgain
        jsr DoSums
        jmp EnBack
DoSums  SLICE SL_SUMS
        jsr EndSums
        SLICE SL_PAGES
        rts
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

; ------------------------------------------------------------ the RAM, from a slice
; MapF: the parking places' RAM in the window. Keeps A.
MapF    pha
        lda #RAM_FLOOR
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
; Byte X of the parking places' bank, and of its second page. They keep X and Y, and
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
; DueNow: T1 = weeks until the fuel comes, T2 = the parts, M1 = how much fuel. From a slice.
DueNow  jsr MapF
        lda SC_R+FuelDue
        sta T1
        lda SC_R+PartsDue
        sta T2
        lda SC_R+FuelComing
        sta M1
        jmp RBack
; GoWork: WorkHere, from a slice. GoDone: Done, on the plane at place X.
GoWork  jsr MapF
        jsr WorkHere
        jmp RBack
GoDone  jsr MapF
        ldy SC_R+PPLANE,x
        cpy #NO_PLANE
        beq RBack               ; it left while he worked: cannot happen, as its visit waits for him
        jsr Done
        jmp RBack

; WipeRam: that bank, all noughts.
        SUBROUTINE
WipeRam lda #RAM_FLOOR
        sta $3E                 ; these two, one after the other, are how Stella and others know
        lda #0                  ; a cartridge of type 3E
        tax
.wipe   sta SC_W,x
        sta SC_W+$100,x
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
        jmp DoKeeper
.v1     cmp #1
        bne .v2
        jsr MapF
        jmp DoParked
.v2     cmp #2
        bne .v3
        SLICE SL_RULES
        jsr SkyNow
        jsr MapF
        jsr DoSky
        SLICE SL_RULES
        jmp TickEnd
.v3     lda Week
        cmp #WEEKS
        bcc .rts
        lda #0
        sta Week
        SLICE SL_RULES
        jmp SeasonEnd
.rts    rts

; ------------------------------------------------------------ the picture's plan
; PlanAll: Plan, and then the six parking places' pictures and gauges.
        SUBROUTINE
PlanAll SLICE SL_APRON
        jsr Plan
        jsr MapF
        ldx #0
        jsr PlPlan
        lda GM,y
        sta M1                  ; place 1, in PF1
        inx
        jsr PlPlan
        lda GL,y
        sta M2                  ; places 2 and 3, in PF2
        inx
        jsr PlPlan
        lda GLH,y
        ora M2
        sta M2
        inx
        jsr PlPlan
        lda GLH,y
        sta ProdLo              ; place 4, in PF0
        inx
        jsr PlPlan
        lda GMH,y
        sta AisleCnt            ; places 5 and 6, in PF1 again
        inx
        jsr PlPlan
        lda GM,y
        ora AisleCnt
        sta Gauge+3
        lda ProdLo
        sta Gauge+2
        lda M2
        sta Gauge+1
        lda M1
        sta Gauge

        rts

; PlPlan: choose place X's picture, and leave in Y how much of its visit the
; plane there has left, 0 to 4. Keeps X.
        SUBROUTINE
PlPlan
        cpx Places
        bcc .built
        lda #<SqBLANK
        bne .none               ; always
.built  ldy SC_R+PPLANE,x
        cpy #NO_PLANE
        bne .plane
        lda #<SqPLACE
        cpx Hangars
        bcs .none
        lda #<SqHANGAR
.none   sta SC_W+SPIC,x
        lda #<SgNONE
        sta SC_W+SSIGN,x
        ldy #0
        rts
.plane  tya
        asl
        asl
        sta T2
        lda SC_R+PWANT,x
        and #2
        ora T2
        cpx Hangars
        bcs .open
        ora #1
.open   tay
        lda PicLo,y
        sta SC_W+SPIC,x
        ldy SC_R+PWANT,x        ; the sign over it: what it still wants
        cpy #3
        bne .sign
        ldy #2                  ; both: mending comes first, and the drop shows now and then
        lda Frame
        and #$30
        bne .sign
        dey
.sign   lda SignLo,y
        sta SC_W+SSIGN,x
        lda SC_R+PWAIT,x
        clc
        adc #31
        lsr
        lsr
        lsr
        lsr
        lsr
        tay
        rts

; ------------------------------------------------------------ the rules for a plane
; Each routine is the Python method named beside it. These have the parking
; places' RAM in the window, but for the first few, which any slice can call.

; Fresh8: a random number that owes nothing to the last one: seven
; steps of the generator (FRESH). One step only moves the bits along.
; Keeps X and Y.                                              (fresh8)
Fresh8
        REPEAT FRESH-1
        jsr Rand8
        REPEND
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

; CapCash: the till holds no more than MONEY_MAX.
        SUBROUTINE
CapCash
        lda Cash
        cmp #<MONEY_MAX_T
        lda Cash+1
        sbc #>MONEY_MAX_T
        bcc .rts
        lda #<MONEY_MAX_T
        sta Cash
        lda #>MONEY_MAX_T
        sta Cash+1
.rts    rts

; Earn: A tens of dollars come in. Keeps X and Y.               (_earn)
        SUBROUTINE
Earn    sta T0
        clc
        adc Cash
        sta Cash
        bcc .c
        inc Cash+1
.c      jsr CapCash
        clc
        lda T0
        adc Takings
        sta Takings
        bcc .t
        inc Takings+1
.t      lda Takings
        cmp #<MONEY_MAX_T
        lda Takings+1
        sbc #>MONEY_MAX_T
        bcc .rts
        lda #<MONEY_MAX_T
        sta Takings
        lda #>MONEY_MAX_T
        sta Takings+1
.rts    rts

; LoseName: the field's name falls by A. Keeps X and Y.         (_lose_name)
        SUBROUTINE
LoseName
        sta T0
        lda Name
        sec
        sbc T0
        bcs .set
        lda #0
.set    sta Name
        lda #1
        sta SC_W+WkLost
        rts

; WorkHere: what fire would do where the keeper stands. A = 0 nothing,
; 1 fuel, 2 mend, 3 mow, with the flags set by it. X = the place, or 0.  (work_here)
        SUBROUTINE
WorkHere
        ldx #0
        lda Side
        bne .apron
        lda Runway
        cmp #2
        bcs .none
        lda Rough
        beq .none
        lda #3
        rts
.apron  lda KX
        lsr
        lsr
        lsr
        tax
        ldy SC_R+PPLANE,x
        cpy #NO_PLANE
        beq .none
        lda SC_R+PWANT,x
        and #WANT_MEND
        beq .fuel
        lda Parts
        beq .none
        lda #2
        rts
.fuel   lda SC_R+PWANT,x
        and #WANT_FUEL
        beq .none
        lda Fuel
        cmp TakesTab,y
        bcc .none
        lda #1
        rts
.none   lda #0
        rts

; Done: job A (1 fuel, 2 mend) is finished on the plane at place X, of kind Y.
; Keeps X and Y.                                                (_done)
        SUBROUTINE
Done
        cmp #2
        bne .fuel
        lda SC_R+PWANT,x
        and #WANT_MEND
        beq .rts
        lda Parts
        beq .rts
        dec Parts
        lda RepairTab,y
        jsr EarnAt
        lda RepairNote,y
        NADD V_REP
        lda #SND_MEND
        jsr Sfx
        lda SC_R+PWANT,x
        and #$FF-WANT_MEND
        jmp .set
.fuel   lda SC_R+PWANT,x
        and #WANT_FUEL
        beq .rts
        lda Fuel
        cmp TakesTab,y
        bcc .rts
        sbc TakesTab,y
        sta Fuel
        lda FuelPayTab,y
        jsr EarnAt
        lda TakesTab,y
        NADD V_SOLD
        lda #SND_FUEL
        jsr Sfx
        lda SC_R+PWANT,x
        and #$FF-WANT_FUEL
.set    sta SC_W+PWANT,x
        bne .rts
        lda #1                  ; it has all it came for
        sta SC_W+WkServed
.rts    rts

; ---- the six parking places                                  (_parked)
        SUBROUTINE
DoParked
        ldx #0
        beq .p                  ; always
.nx     inx
        cpx #PLACES
        bne .p
        rts
.p      ldy SC_R+PPLANE,x
        cpy #NO_PLANE
        beq .nx
        lda Job                 ; the keeper is at work on it: its visit waits
        beq .wait
        cmp #3
        beq .wait
        cpx JobAt
        beq .nx
.wait   lda SC_R+PWAIT,x
        sec
        sbc #1
        sta SC_W+PWAIT,x
        sta T2
        lda Hand                ; the hand fuels a plane that wants nothing else
        beq .noHand
        lda SC_R+PWANT,x
        cmp #WANT_FUEL
        bne .noHand
        lda T2
        cmp #STAY-HAND_TICKS+1
        bcs .noHand
        lda Fuel
        cmp TakesTab,y
        bcc .noHand
        lda #1
        jsr Done
        lda TakesTab,y          ; for the report: the hand sold so much
        NADD V_HAND
.noHand lda T2
        bne .nx
        lda SC_R+PWANT,x        ; its visit is over
        beq .ok
        jsr NoLost              ; for the report: why
        lda #LOST_NAME          ; it leaves without what it came for
        jsr LoseName
        lda #SND_LOST
        jsr Sfx
        jmp .gone
.ok     cpx Hangars
        bcs .gone
        lda RentTab,y           ; it was under cover: it pays for that
        jsr EarnAt
        PADD V_SHEDS
.gone   lda #NO_PLANE
        sta SC_W+PPLANE,x
        lda #0
        sta SC_W+PWANT,x
        jmp .nx

; ---- the sky                                                 (_sky)
        SUBROUTINE
DoSky
        ldy Air
        cpy #NO_PLANE
        beq .none
        dec AirTicks
        bne .rts
        ldx #0                  ; it lands, and parks at the first free place
.find   lda SC_R+PPLANE,x
        cmp #NO_PLANE
        beq .got
        inx
        cpx #PLACES-1
        bne .find
.got    tya
        sta SC_W+PPLANE,x
        lda #STAY
        sta SC_W+PWAIT,x
        lda #NO_PLANE
        sta Air
        jsr Fresh8              ; not one step on from the draw that brought it
        cmp TroubleTab,y
        lda #WANT_FUEL
        bcs .want
        lda #WANT_FUEL|WANT_MEND
.want   sta SC_W+PWANT,x
        lda SC_R+V_KINDS,y      ; for the report: one more of its kind,
        clc
        adc #1
        sta SC_W+V_KINDS,y
        bcc .kind1
        lda SC_R+V_KINDS+3,y
        adc #0
        sta SC_W+V_KINDS+3,y
.kind1  lda FeeTab,y
        jsr EarnAt
        lda #Y_LANDED           ; and in this year
        jmp NoYear
.rts    rts
.none   lda Closed
        bne .rts
        jsr Rand8
        sta T2
        lda T1                  ; from SkyNow
        ldy Name
        jsr Mul8
        sta T1
        lda T2
        cmp T1
        bcs .rts
        lda Rand+1              ; which kind: the generator's other byte
        and #15
        ldx Runway
        ldy #0
        cmp MixA,x
        bcc .kind
        iny
        cmp MixB,x
        bcc .kind
        iny
.kind   cpx #2
        bcs .lands
        lda Rough
        cmp #ROUGH_MAX
        bcc .lands
        lda #AWAY_NAME          ; the grass is too long: it flies on
        jsr LoseName
        lda #Y_GRASS
        jmp NoYear
.lands  ldx Places
.free   dex
        bmi .full               ; nowhere to park
        lda SC_R+PPLANE,x
        cmp #NO_PLANE
        bne .free
        sty Air
        lda #APPROACH
        sta AirTicks
        lda #SND_PLANE
        jmp Sfx
.full   lda #1
        NADD V_FULLS
        lda #Y_FULL
        jmp NoYear

        NOTES_FIXED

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
