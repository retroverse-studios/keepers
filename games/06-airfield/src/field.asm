; field.asm: Airfield.
;
; A 32K cartridge with a Superchip (type F4SC), 262 lines a frame.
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
; After every picture, Plan (bank 0) works out who is drawn where.

        PROCESSOR 6502
        INCLUDE "tia.inc"
        INCLUDE "frame.inc"
        INCLUDE "numdisp.inc"

; ---- Superchip memory: 128 bytes. Write at $F000+n, read at $F080+n.
; Never read the write addresses: a read there writes rubbish. So no INC,
; DEC or shifts on this memory: read, change, write.
SC_W            = $F000
SC_R            = $F080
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
Frame           ds 1
Sub             ds 1            ; which of the tick's four frames
TickNo          ds 2            ; ticks played
Tick            ds 1            ; 0-63 in the week
Week            ds 1            ; 0-12
Season          ds 1            ; 0-39; 0 is spring 1946
Cash            ds 2            ; tens of dollars
Debt            ds 2
Takings         ds 2            ; this season
Short           ds 1            ; not 0: a season's costs once went on the debt
Name            ds 1            ; the field's name among pilots, 0-255
Places          ds 1            ; parking places built, 2-6
Hangars         ds 1            ; the first so many places have a hangar
Runway          ds 1            ; 0 grass, 1 long grass, 2 paved
Rough           ds 1            ; how long the grass is
Tank            ds 1            ; 0-2
Fuel            ds 1
Parts           ds 1
Hand            ds 1            ; 0 none, 1 a hand is hired, 2 he leaves when the season ends
Air             ds 1            ; the kind of plane in the circuit, or 3
AirTicks        ds 1            ; ticks until it lands
Closed          ds 1            ; 1: fog this week
Show            ds 1            ; 1: an air show this week
Over            ds 1            ; 0 playing, 1 the bank took it, 2 ten years, 3 the lease sold
Side            ds 1            ; 0 on the runway, 1 on the apron
KX              ds 1            ; where the keeper is along it, 0-47
Busy            ds 1
Job             ds 1            ; 0 none, 1 fuelling, 2 mending, 3 mowing
JobAt           ds 1            ; the place
StickNow        ds 1            ; 0 none, 1 left, 2 right, 3 up, 4 down
FireNow         ds 1
PrevFire        ds 1            ; the button as it was a tick ago: a page opens on a new press only
AttX            ds 1            ; where the keeper is drawn
AirX            ds 1            ; and the plane in the sky
PathG           ds 1            ; the keeper's picture on the apron's path
SkyCol          ds 1
Gauge           ds 20           ; four playfield bytes: how long each parked plane has left. The pages use all twenty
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
DispA           ds 1            ; the money as the strip shows it: sign and thousands,
DispB           ds 1            ; hundreds and tens,
DispC           ds 1            ; units (of ten dollars)
PplBcd          ds 1            ; the parts, the name (hundreds, then the rest) and the fuel, in tens and units
FoodH           ds 1
FoodBcd         ds 1
MoodBcd         ds 1
StripNo         ds 1            ; 0: the strip at the top is next. 1: the one at the bottom
Snd             ds 1            ; the sound playing
SndT            ds 1            ; frames it has left; $FF = just asked for
ShopOpen        ds 1            ; not 0: the game is stopped and a page is on screen
KeepFrom                        ; a new game clears everything before this
Rand            ds 2
Level           ds 1            ; 0 easy, 1 normal, 2 hard
SndOff          ds 1
Armed           ds 1            ; not 0: sell has been chosen once, and waits for a second fire
RamEnd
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
; The end screen borrows these.
ERank           = MaskA         ; the rank, as tools/make_tables.py lists them
EPrev           = MaskB         ; fire held last frame
EFrames         = StickNow      ; frames since the game ended
T48Ptr          = MPtr          ; the strips borrow the pictures' pointers
T48Line         = TmpC0
T48Tmp          = TmpC1
T48_NO_PREP     = 1
        IF RamEnd > $F0
            ECHO "too little room left for the stack"
            ERR
        ENDIF

; ---- the apron: six parking places, a gauge under each, and the path below
; them, where the keeper walks.
;
; The six pictures of a line are written to the two players as the beam
; passes: each player is drawn three times and is given a new picture
; between its copies. That loop is exactly one line, 76 cycles, and must
; start 61 cycles into a line. It is under 64 bytes, so starting it on a
; multiple of 64 keeps it inside one page.
        MAC APRON
        lda #MX
        ldx #0
        jsr PosObject
        lda #MX+16
        ldx #1
        jsr PosObject
        sta WSYNC
        sta HMOVE               ; 3
        lda #COL_LAND           ; 5
        sta COLUBK              ; 8
        ; ---- first the signs: the same loop, with a sign for each place
.S      SET 0
        REPEAT 6
        lda SC_R+SSIGN+.S       ; 4 each
        sta MPtr+.S*2           ; 3
.S      SET .S+1
        REPEND                  ; 50
        ldy #SIGN_H-1           ; 52
        jmp .sgo                ; 55
        ALIGN 64
.sgo    bit Temp                ; 58
        bit Temp                ; 61
.sline  lda (MPtr+8),y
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
        bpl .sline
        IF ((.sgo) / 256) != ((. ) / 256)
            ECHO "the signs' loop crosses a page"
            ERR
        ENDIF
        ; ---- then the planes. A sign's last line is empty, so nothing shows on this one
        sta WSYNC
        lda #COL_SQ             ; 2
        sta COLUP0              ; 5
        sta COLUP1              ; 8
.S      SET 0
        REPEAT 6
        lda SC_R+SPIC+0+.S  ; 4 each
        sta MPtr+.S*2           ; 3
.S      SET .S+1
        REPEND                  ; 50
        ldy #ROW_H-1            ; 52
        jmp .go                 ; 55
        ALIGN 64
.go     bit Temp                ; 58
        bit Temp                ; 61
.line   lda (MPtr+8),y          ; fifth square, kept for later in the line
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
        IF ((.go) / 256) != ((. ) / 256)
            ECHO "the row's loop crosses a page"
            ERR
        ENDIF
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
        ENDM

; ---- every bank starts with 256 bytes left alone for the Superchip, and
; ends with the same few bytes, at the same addresses, in every bank. Reading
; $FFF4 switches to bank 0, $FFF5 to bank 1 and so on; the instruction after
; the read is then fetched from the new bank, which holds the same jump.
CallV           = $FFD0         ; from bank 0: run the rules' share before the picture
CallO           = $FFD6         ; and after it
CallI           = $FFDC         ; set a game up
RetV            = $FFE2         ; and the ways back
RetO            = $FFE8
RetI            = $FFEE         ; ends at $FFF3, the last byte before the switches
Reset           = $FFCA
CallSums        = $FF88         ; from bank 0: the end screen's sums, in bank 1,
CallEnd         = $FF8E         ; which go on to the end screen, in bank 6,
RetEnd          = $FF94         ; which leaves for the title
CallShop        = $FF9A         ; from bank 0: the pages, in bank 5
RetShop         = $FFA0
CallOp          = $FFA6         ; from bank 5: the pages' sums, in bank 1
RetOp           = $FFAC
CallT           = $FFB2         ; to the title screen, in bank 3
RetT            = $FFB8         ; and back to start a game
CallS           = $FFBE         ; from bank 0: draw a status strip, in bank 2
RetS            = $FFC4

        MAC BANK_START
        ORG {1}*$1000
        RORG $F000
        ds 256, 0
        ENDM

        MAC BANK_END
        ORG {1}*$1000+$F88
        RORG $FF88
        lda $FFF5               ; CallSums
        jmp EndSums
        lda $FFFA               ; CallEnd
        jmp EndScreen
        lda $FFF4               ; RetEnd
        jmp ToTitle
        lda $FFF9               ; CallShop
        jmp Shop
        lda $FFF4               ; RetShop
        jmp ShopBack
        lda $FFF5               ; CallOp
        jmp ShopOp
        lda $FFF9               ; RetOp
        jmp OpBack
        lda $FFF7               ; CallT
        jmp Title
        lda $FFF4               ; RetT
        jmp TBack
        lda $FFF6               ; CallS
        jmp Strip
        lda $FFF4               ; RetS
        jmp SBack
        lda $FFF4               ; Reset
        jmp Start
        lda $FFF5               ; CallV
        jmp VLogic
        lda $FFF5               ; CallO
        jmp OLogic
        lda $FFF5               ; CallI
        jmp InitGame
        lda $FFF4               ; RetV
        jmp VBack
        lda $FFF4               ; RetO
        jmp OBack
        lda $FFF4               ; RetI
        jmp IBack
        ORG {1}*$1000+$FFC
        RORG $FFFC
        .word Reset
        .word Reset
        ENDM

; ============================== bank 0
        SEG rom
        BANK_START 0

        INCLUDE "pos.inc"

; ------------------------------------------------------------ start
        SUBROUTINE
Start
        COLD_START
        lda #1
        sta Level
ToTitle
        ldx #$FF
        txs
        lda #0
        sta AUDV0
        jmp CallT               ; the title screen, in bank 3
TBack                           ; a new game: clear all but the choices made
        ldx #KeepFrom-$80-1
        lda #0
.clear  sta $80,x
        dex
        bpl .clear
        jmp CallI               ; set the game up, in bank 1
IBack
        lda KX
        asl
        clc
        adc #MX-4
        sta AttX
        jsr Plan
MainLoop
        FRAME_START
        inc Frame
        lda SWCHB               ; RESET: back to the title
        lsr
        bcs .play
        jmp ToTitle
.play
        jmp CallV               ; this frame's share of the rules, in bank 1
VBack
        VBLANK_END
        lda #227                ; 191 lines and a little: the picture's length
        sta TIM64T
        lda #0
        sta StripNo
        jmp CallS               ; the strip at the top, in bank 2
SBack
        lda StripNo
        beq .first
        jmp Bottom
.first  lda #>SqGfx             ; the strip borrowed the pictures' pointers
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

        APRON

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
        jmp CallS               ; the strip at the bottom

        ALIGN 32                ; keeps the two waits below inside one page
Bottom
.bottom bit TIMINT
        bpl .bottom
        sta WSYNC
        OVERSCAN_START
        jmp CallO
OBack
        jsr Plan
        lda Over                ; the game is over: after a moment, the end screen
        beq .going
        inc EFrames
        lda EFrames
        cmp #150
        bcc .going
        jmp CallSums
.going  lda ShopOpen            ; a page has its own frames, in bank 5
        beq .floor
        jmp CallShop
.floor
        jmp OWait
ShopBack                        ; from a page, part way through its last frame
        ldx #19                 ; the page used the gauges' memory
        lda #0
.wipe   sta Gauge,x
        dex
        bpl .wipe
        jsr Plan
        jmp OWait
        ALIGN 16                ; keeps the wait inside one page
OWait
        OVERSCAN_END
        jmp MainLoop

; Plan: who draws what on the next frame, and the sound. It runs after
; the picture.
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
        cpx #NO_PLANE0
        bne .flying
        ldx #0
        beq .phi                ; always
.flying lda #APPROACH0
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
        cmp #MOW0
        bcc .grass
        inx
        cmp #ROUGH_MAX0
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
        lda #>AisleGfx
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

        ; ---- the six parking places: pictures and gauges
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
        cpy #NO_PLANE0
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

PoseLo  .byte <GfxGov, <GfxWorking
PoseHi  .byte >KGovPage, >KWorkPage

; Sounds, by number. Mode: 0 one note, 1 rising, 2 falling, 3 warble.
SndLen  .byte 0,  8,  6, 12, 16, 20, 10, 24
SndC    .byte 0,  3,  4,  4, 12, 12,  8,  6
SndF    .byte 0, 20,  9,  6,  8, 14, 24, 20
SndV    .byte 0,  3,  5,  7,  8,  7,  5,  7
SndMode .byte 0,  3,  0,  1,  1,  2,  0,  2

        INCLUDE "gen/tables0.inc"

        BANK_END 0

; ============================== bank 1: the rules, and the pages' sums
        BANK_START 1

; ------------------------------------------------------------ the rules
; Each routine is the Python method named beside it.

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
.plane  ldy SC_R+PPLANE,x
        cpy #NO_PLANE
        beq .rts                ; it left while he worked: cannot happen, as its visit waits for him
        jmp Done
.free   lda FireNow
        beq .move
        jsr WorkHere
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
        jsr Earn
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
        jsr Earn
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
.noHand lda T2
        bne .nx
        lda SC_R+PWANT,x        ; its visit is over
        beq .ok
        lda #LOST_NAME          ; it leaves without what it came for
        jsr LoseName
        lda #SND_LOST
        jsr Sfx
        jmp .gone
.ok     cpx Hangars
        bcs .gone
        lda RentTab,y           ; it was under cover: it pays for that
        jsr Earn
.gone   lda #NO_PLANE
        sta SC_W+PPLANE,x
        lda #0
        sta SC_W+PWANT,x
.nx     inx
        cpx #PLACES
        bne .p
        rts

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
        lda FeeTab,y
        jmp Earn
.rts    rts
.none   lda Closed
        bne .rts
        jsr Rand8
        sta T2
        ldx Level
        lda Season
        clc
        adc SeasonBase,x
        tax
        lda TrafficTab,x
        ldy Show
        beq .usual
        asl                     ; an air show: twice the planes
.usual  ldy Name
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
        jmp LoseName
.lands  ldx Places
.free   dex
        bmi .rts                ; nowhere to park
        lda SC_R+PPLANE,x
        cmp #NO_PLANE
        bne .free
        sty Air
        lda #APPROACH
        sta AirTicks
        lda #SND_PLANE
        jmp Sfx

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
        lda SC_R+WkLost
        bne .noUp
        lda SC_R+WkServed
        beq .noUp
        lda Name
        cmp #255
        beq .noUp
        inc Name
.noUp   lda #0
        sta SC_W+WkLost
        sta SC_W+WkServed
        lda SC_R+FuelDue
        beq .noFuel
        sec
        sbc #1
        sta SC_W+FuelDue
        bne .noFuel
        ldx Tank                ; the tanker comes
        lda Fuel
        clc
        adc SC_R+FuelComing
        cmp TankTab,x
        bcc .fill
        lda TankTab,x
.fill   sta Fuel
.noFuel lda SC_R+PartsDue
        beq .noParts
        sec
        sbc #1
        sta SC_W+PartsDue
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
.paid   ldx Hand                ; a hand under notice has worked out his season
        cpx #LEAVING
        bne .stays
        lda #NO_HAND
        sta Hand
.stays  lda #0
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
        lda #1                  ; over the limit: the bank takes the field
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
        tax
        lda LeaseTab,x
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
        lda PlaceUp,x
        jsr .add
        ldx Hangars
        lda HangarUp,x
        jsr .add
        ldx Tank
        lda TankUp,x
        jsr .add
        ldx Runway
        lda RunwayUp,x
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

; ---- the money as the strip shows it: Cash to DispA, DispB, DispC
        SUBROUTINE
CashDisp
        lda Cash
        sta T0
        lda Cash+1
        sta T1
        ldx #DispA
NumDisp NUMDISP_BODY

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

; ---- the three ways in from bank 0
        SUBROUTINE
InitGame
        ldx #127
        lda #0
.wipe   sta SC_W,x
        dex
        bpl .wipe
        ldx #PLACES-1
.fill   lda #NO_PLANE
        sta SC_W+PPLANE,x
        lda #<SqBLANK
        sta SC_W+SPIC,x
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
        ldx #PLACES-1
.demo   lda DemoPlane,x
        sta SC_W+PPLANE,x
        lda DemoWant,x
        sta SC_W+PWANT,x
        lda DemoWait,x
        sta SC_W+PWAIT,x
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
        jmp RetI
        IFCONST DEMO
DemoPlane .byte 1, 0, 3, 0, 1, 0
DemoWant  .byte 0, 1, 0, 3, 0, 1
DemoWait  .byte 90, 120, 0, 100, 40, 70
        ENDIF

        SUBROUTINE
VLogic
        lda Over
        bne VEnd
        lda Sub
        bne .v1
        jsr DoKeeper
        jmp VEnd
.v1     cmp #1
        bne .v2
        jsr DoParked
        jmp VEnd
.v2     cmp #2
        bne .v3
        jsr DoSky
        jsr TickEnd
        jmp VEnd
.v3     lda Week
        cmp #WEEKS
        bcc VEnd
        lda #0
        sta Week
        jsr SeasonEnd
VEnd    jmp RetV

        SUBROUTINE
OLogic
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
        jsr WorkHere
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
        jmp RetO

Seed    .word 1                 ; tools/compare.py writes these three
TestMode .byte 0, 1             ; 1: skip the title. Then the level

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
.armed  jmp RetOp
.some   cmp #13
        bne .notUp
        lda Armed               ; ---- sell the lease: chosen twice              (sell_up)
        bne .sold
        inc Armed
        lda #0
        sta ShAct
        jmp RetOp
.sold   lda #3
        sta Over
        inc ShClose
        lda #0
        sta ShAct
        sta Armed
        jmp RetOp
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
.built  lda #SND_BUILD
        jsr SfxNow
.toInfo jmp .info
.not1   cmp #2
        bne .not2
        ; ---- order fuel: enough to fill the tank, paid for now           (order_fuel)
        lda SC_R+FuelDue
        bne .toInfo
        ldx Tank
        lda TankTab,x
        sec
        sbc Fuel
        beq .toInfo
        sta T0                  ; a unit costs ten dollars
        jsr .pay8
        bcc .toInfo
        lda T0
        sta SC_W+FuelComing
        lda #FUEL_WEEKS
        sta SC_W+FuelDue
        bne .toInfo             ; always
.not2   cmp #15
        bne .not15
        ; ---- order parts                                                 (order_parts)
        lda SC_R+PartsDue
        bne .toInfo
        lda Parts
        cmp #100-PARTS_LOT
        bcs .toInfo
        lda #PARTS_COST_T
        sta T0
        jsr .pay8
        bcc .toInfo
        lda #PARTS_WEEKS
        sta SC_W+PartsDue
        bne .toInfo             ; always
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
.info   lda Cash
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
        jmp RetOp

        ; ---- step two
.infoB  lda ShPage
        beq .shedB
        jsr Costs               ; the books: the season's costs, and what has come in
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
        lda TankTab,x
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
        lda TankTab,x
        bne .have               ; always
.h3     lda Runway
.have   ldx #ShNum+3
        jsr Small
        lda #0
.setAct sta ShAct
        jmp RetOp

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
; is worth and the rank, then go to the end screen.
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
        jmp CallEnd


; Stores: the parts and the fuel as the playfield shows them, under the apron.
        SUBROUTINE
Stores
        lda ShopOpen            ; a page has borrowed this memory
        beq .go
        rts
.go       ; parts: a dot each. Fuel: a bar of sixteen for a full tank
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
        lda SC_R+PartsDue
        bne .pOk
        lda Frame
        and #$10
        beq .pOk
        lda #$05
        sta Stock
        lda #$AA
        sta Stock+1
.pOk    lda #0
        tay
        ldx SC_R+PartsDue
        beq .pDue
        lda PaA+4               ; a lot of four is coming
        ldy PaB+4
.pDue   sta OnOrder
        sty OnOrder+1
        lda Fuel
        jsr FuelDots
        cpx #9                  ; half a tank or less and none ordered: the whole tank flashes, in dashes
        bcs .fOk
        lda SC_R+FuelDue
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
.fDue   ldx #0
        lda SC_R+FuelDue
        beq .none
        lda SC_R+FuelComing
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
; the tank there is now. A tank holds 24, 48 or 96.
        SUBROUTINE
FuelDots
        ldy Tank
.scale  cpy #2
        bcs .six
        asl
        iny
        bne .scale              ; always
.six    clc
        adc #5                  ; any fuel at all lights a dot
        ldx #0
.div    cmp #6
        bcc .done
        sbc #6
        inx
        bne .div                ; always
.done   cpx #17
        bcc .ok
        ldx #16
.ok     rts

        INCLUDE "gen/tables1.inc"

        BANK_END 1

; ============================== bank 2: words and numbers
        BANK_START 2

        INCLUDE "text48.inc"
Text48  TEXT48_BODY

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
        jmp RetS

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

SetLine SETLINE LineLo, LineHi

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

        INCLUDE "gen/tables2.inc"

        BANK_END 2

; ============================== bank 3: the title screen
        BANK_START 3

TText48 TEXT48_BODY

; TPos: put object X at x = A. As PosObject in pos.inc, which bank 0 has.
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
; it, SELECT changes the level, fire starts. It leaves by RetT with Level,
; SndOff and the random seed set.
        SUBROUTINE
Title
        lda TestFlag2
        beq .show
        jmp RetT                ; tools/compare.py: straight to the game
.show   lda #0
        sta TSel
        lda #$FF                ; nothing counts as newly pressed on the way in
        sta TPrev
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
        jmp RetT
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

        BANK_END 3

; ============================== bank 4, empty for now
        BANK_START 4
        BANK_END 4

; ============================== bank 5: the pages
        BANK_START 5

SText48 TEXT48_BODY
SSetLine SETLINE SLineLo, SLineHi

; LabelNum: a label and a number. X = the label, Y = where the number's
; three bytes are.
        SUBROUTINE
LabelNum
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
        ldx $01,y
        lda NmPairLo,x
        sta T48Ptr+8
        lda NmPairHi,x
        sta T48Ptr+9
        ldx $02,y
        lda NmLastLo,x
        sta T48Ptr+10
        lda NmLastHi,x
        sta T48Ptr+11
        rts

; DrawLab: a label and a number, as LabelNum, drawn in colour T2.
; DrawLine: line X of the words, drawn in colour T2.
        SUBROUTINE
DrawLab jsr LabelNum
        jmp Draw
DrawLine
        jsr SSetLine
Draw    sta WSYNC
        nop
        lda T2                  ; three cycles: the text must be reached at cycle 11
        jsr SText48
        rts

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
.ask    jmp CallOp              ; the sums, in bank 1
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
        TGAP 6
        lda #$0E
        sta T2
        ldx #LINE_BUILDHDR
        jsr DrawLine
        TGAP 3
        ldx #LAB_CASH
        ldy #DispA
        jsr DrawLab
        TGAP 6
        lda #$2E
        sta T2
        lda ShKind
        cmp #3
        bcc .named
        adc Runway              ; the runway's next step: carry is set, so 3 + 1 + how far it has got
        sbc #0
.named  clc
        adc #LINE_NAME0
        tax
        jsr DrawLine
        lda #$0A
        sta T2
        ldx #LAB_COST
        ldy #ShNum
        jsr DrawLab
        ldx #LAB_HAVE
        ldy #ShNum+3
        jsr DrawLab
        TGAP 8
        lda #0
        jsr MenuCol
        ldx #LINE_BUILDIT
        jsr DrawLine
        lda #1
        jsr MenuCol
        ldx #LINE_NEXT
        jsr DrawLine
        lda #2
        jsr MenuCol
        ldx #LINE_GOBACK
        jsr DrawLine
        jmp ShWait

        SUBROUTINE
Shed    lda #$32
        sta COLUBK
        TGAP 3
        lda #$0E
        sta T2
        ldx #LINE_SHED
        jsr DrawLine
        TGAP 2
        lda #$0A
        sta T2
        ldx #LAB_CASH
        ldy #DispA
        jsr DrawLab
        ldx #LAB_FUEL
        ldy #ShNum
        jsr DrawLab
        ldx #LAB_PARTS
        ldy #ShNum+6
        jsr DrawLab
        TGAP 4
        lda #0
        jsr MenuCol
        lda SC_R+FuelDue
        beq .fill
        ldx #LINE_FUELDUE
        jsr DrawLine
        jmp .parts
.fill   ldx #LAB_FILL
        ldy #ShNum+3
        jsr DrawLab
.parts  lda #1
        jsr MenuCol
        ldx #LINE_ORDERPARTS
        lda SC_R+PartsDue
        beq .order
        ldx #LINE_PARTSDUE
.order  jsr DrawLine
        lda #2
        jsr MenuCol
        lda #LINE_HIRE
        clc
        adc Hand
        tax
        jsr DrawLine
        lda #3
        jsr MenuCol
        ldx #LINE_BUILD
        jsr DrawLine
        lda #4
        jsr MenuCol
        ldx #LINE_SEEBOOKS
        jsr DrawLine
        lda #5
        jsr MenuCol
        ldx #LINE_BACK
        jsr DrawLine
        jmp ShWait

        SUBROUTINE
Books   lda #$62
        sta COLUBK
        TGAP 3
        lda #$0E
        sta T2
        ldx #LINE_BOOKS
        jsr DrawLine
        TGAP 2
        lda #$0A
        sta T2
        ldx #LAB_CASH
        ldy #DispA
        jsr DrawLab
        ldx #LAB_DEBT
        ldy #ShNum
        jsr DrawLab
        ldx #LAB_COSTS
        ldy #ShNum+3
        jsr DrawLab
        ldx #LAB_TAKEN
        ldy #ShNum+6
        jsr DrawLab
        ldx #LAB_WORTH
        ldy #ShNum+9
        jsr DrawLab
        TGAP 5
        lda #0
        jsr MenuCol
        ldx #LINE_BORROW
        jsr DrawLine
        lda #1
        jsr MenuCol
        ldx #LINE_REPAY
        jsr DrawLine
        lda #2
        jsr MenuCol
        ldx #LINE_GOBACK
        jsr DrawLine
        lda #3
        jsr MenuCol
        lda Armed               ; chosen once: it asks, in another colour, to be chosen again
        beq .unsure
        lda #$3A
        sta T2
.unsure ldx #LINE_SELLUP
        jsr DrawLine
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
        jmp RetShop             ; bank 0 sees the frame out
.open   OVERSCAN_END
        jmp ShopLoop

MenuLen     .byte 3, 6, 4
MenuBase    .byte 0, 3, 9
MenuActs    .byte 1, 6, 24                  ; the list: build, the next thing, back to the shed
            .byte 2, 15, 3, 25, 20, 21      ; the shed: fuel, parts, the hand, the list, the books, back to work
            .byte 4, 5, 23, 13              ; the books: borrow, repay, go back, sell the lease

        INCLUDE "gen/tables5.inc"

        BANK_END 5

; ============================== bank 6: the end screen
        BANK_START 6

EText48 TEXT48_BODY
ESetLine SETLINE ELineLo, ELineHi

; ELabelNum: a label and a number, as LabelNum in bank 5.
        SUBROUTINE
ELabelNum
        lda ELabHi,x
        sta T48Ptr+1
        sta T48Ptr+3
        sta T48Ptr+5
        lda ELabLo,x
        sta T48Ptr
        clc
        adc #5
        sta T48Ptr+2
        adc #5
        sta T48Ptr+4
        ldx $00,y
        lda EnSignLo,x
        sta T48Ptr+6
        lda EnSignHi,x
        sta T48Ptr+7
        ldx $01,y
        lda EnPairLo,x
        sta T48Ptr+8
        lda EnPairHi,x
        sta T48Ptr+9
        ldx $02,y
        lda EnLastLo,x
        sta T48Ptr+10
        lda EnLastHi,x
        sta T48Ptr+11
        rts

; EDraw: line X of the words, in colour T2, or thirteen empty lines if A is 0.
        SUBROUTINE
EBadge  bne EDraw
        ldx #13
.gap    sta WSYNC
        dex
        bne .gap
        rts
EDraw   jsr ESetLine
EShow   sta WSYNC
        nop
        lda T2                  ; three cycles: the text must be reached at cycle 11
        jsr EText48
        rts

; ---- the end screen: still open, closed or sold, the year, what the field
; is worth, a rank, and a badge for each thing done well. Fire goes to the
; title.
        SUBROUTINE
EndScreen
        lda #0
        sta AUDV0
        sta EFrames
        lda #$FF
        sta EPrev
        jmp EndIn
        ALIGN 16                ; keeps the waits inside one page
EndIn   OVERSCAN_END            ; see out the field's last frame
EndLoop
        FRAME_START
        inc EFrames
        ldx #0
        lda INPT4
        bmi .noFire
        inx
.noFire txa
        tay
        eor EPrev
        and #1
        sty EPrev
        beq .stay
        tya
        beq .stay
        jmp RetEnd              ; fire, newly pressed
.stay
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
.head   jsr EDraw
        TGAP 4
        lda #$0A
        sta T2
        ldx #ELAB_YEAR
        ldy #ShNum
        jsr ELabelNum
        jsr EShow
        ldx #ELAB_PLACES
        ldy #ShNum+3
        jsr ELabelNum
        jsr EShow
        ldx #ELAB_WORTH
        ldy #ShNum+12
        jsr ELabelNum
        jsr EShow
        TGAP 4
        lda #$1E
        sta T2
        ldx ERank
        jsr EDraw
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
        ldx #LINE_AGAIN
        lda EFrames
        and #$20
        jsr EBadge
        jmp EWait
        ALIGN 16                ; keeps the waits inside one page
EWait
.bottom bit TIMINT
        bpl .bottom
        sta WSYNC
        OVERSCAN_START
        OVERSCAN_END
        jmp EndLoop

        INCLUDE "gen/tables6.inc"

        BANK_END 6

; ============================== bank 7, empty for now
        BANK_START 7
        BANK_END 7
