; road.asm: Roadside.
;
; A 32K cartridge with a Superchip (type F4SC), 262 lines a frame.
;
; The rules are the Python version's, sims/road_model.py, and tools/compare.py
; holds this file to it tick by tick: same order of work, same random numbers.
; Change a rule there first, then here.
;
; A tick is four frames. Each frame has two spells of spare time, one before
; the picture (V) and one after (O), so a tick's work is cut into parts:
;
;   V0 the keeper                           O1 the money, as the strip shows it
;   V1 the far side's lots, and their cars
;   V2 the near side's
;   V3 a new car; the clock, week and season   O3 read the stick; open a page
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
LKIND           = 0             ; 12: what stands on each lot, 0-5, or 6 for nothing
LSTOCK          = 12            ; 12: what it has left to sell
LWAIT           = 24            ; 12: not 0: a car is at the door, and waits this many ticks more
LSEC            = 36            ; 12: that car has been served once already, next door
LHAND           = 48            ; 12: $80: a hired hand serves here. 1: one was let go this season, and is still to be paid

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
Frame           ds 1
Sub             ds 1            ; which of the tick's four frames
TickNo          ds 2            ; ticks played
Tick            ds 1            ; 0-63 in the week
Week            ds 1            ; 0-12
Season          ds 1            ; 0-39; 0 is spring 1950
Cash            ds 2            ; tens of dollars
Debt            ds 2
Takings         ds 2            ; this season
Short           ds 1            ; not 0: a season's costs once went on the debt
Name            ds 1            ; the town's name
Signs           ds 1            ; billboards, 0-3
Exit            ds 1            ; 1: the town's sign is on the bypass
Holiday         ds 1            ; 1: a holiday week
Over            ds 1            ; 0 open, 1 closed, 2 survived, 3 sold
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
RamEnd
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
T48Ptr          = MPtr          ; the strip borrows the buildings' pointers
T48Line         = TmpC0
T48Tmp          = TmpC1
T48_NO_PREP     = 1
        IF RamEnd > $F0
            ECHO "too little room left for the stack"
            ERR
        ENDIF

; ---- six buildings in a row. {1} = side, {2} = their colour
        MAC LOT_ROW
        lda #MX
        ldx #0
        jsr PosObject
        lda #MX+16
        ldx #1
        jsr PosObject
        sta WSYNC
        sta HMOVE
        lda #6                  ; three copies of each player, 32 pixels apart
        sta NUSIZ0
        sta NUSIZ1
        lda #{2}
        sta COLUP0
        sta COLUP1
.S      SET 0
        REPEAT 6
        lda SC_R+LSTOCK+{1}*6+.S
        cmp #1                  ; carry set: it has something to sell
        lda SC_R+LKIND+{1}*6+.S
        bcs *+4
        ora BlinkOr             ; sold out: it blinks. See LotLo
        tax
        lda LotLo,x
        sta MPtr+.S*2
        lda LotHi,x
        sta MPtr+.S*2+1
.S      SET .S+1
        REPEND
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
CallS           = $FFBE         ; from bank 0: draw the status strip, in bank 2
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
        lda #>AisleGfx
        sta G0+1
        sta G1+1
        sta C0+1
        sta C1+1
        jmp CallI               ; set the game up, in bank 1
IBack
        lda KX
        asl
        clc
        adc #MX-3
        sta AttX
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
        lda #COL_LOTBK
        sta COLUBK
        jmp CallS               ; the status strip, in bank 2
SBack
        ldx #TOP_GAP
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
        lda Frame               ; the page used the picture's memory: work out both sides again
        and #1
        eor #1
        tax
        jsr PlanSide
        jsr Plan
        jmp OWait
        ALIGN 16                ; keeps the wait inside one page
OWait
        OVERSCAN_END
        jmp MainLoop

TOP_GAP         = 1
URGENT          = 24            ; ticks left at which a waiting car begins to blink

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
        jsr PlanSide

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

; Sounds, by number. Mode: 0 one note, 1 rising, 2 falling, 3 warble.
SndLen  .byte 0,  4,  6, 12, 16, 20, 18
SndC    .byte 0, 12,  4,  4, 12, 12,  8
SndF    .byte 0, 20,  9,  6,  8, 14, 18
SndV    .byte 0,  3,  5,  7,  8,  7,  8
SndMode .byte 0,  0,  0,  1,  1,  2,  0

        INCLUDE "gen/tables0.inc"

        BANK_END 0

; ============================== bank 1: the rules, and the pages' sums
        BANK_START 1

; ------------------------------------------------------------ the rules
; Each routine is the Python method named beside it.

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
        lda SC_R+LWAIT,x
        beq .rts
        jmp Served
.restock
        ldy SC_R+LKIND,x
        cpy #NO_KIND
        beq .rts
        lda FullTab,y
        sec
        sbc SC_R+LSTOCK,x
        sta T0                  ; cars served since it was last filled
        lda FullTab,y
        sta SC_W+LSTOCK,x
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
.paid   jsr Owe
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
        ldy SC_R+LKIND,x
        cpy #NO_KIND
        beq .move
        lda SC_R+LWAIT,x
        beq .noCar
        lda #SERVE_TICKS
        sta Busy
        lda #1
        bne .job
.noCar  lda SC_R+LSTOCK,x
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
        lda SC_R+LSEC,x
        bne .rts                ; it has made its second stop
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
        lda T0
        cmp #1
        bne .rts
        lda #SOLD_OUT_NAME      ; every one in town is sold out
        jsr NameDown
.rts    rts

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
        jsr SeasonEnd
.road   jmp SetRoad
.rts    rts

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
.paid   ldx #LOTS-1             ; the hands let go this season have been paid, and are off the books
.gone   lda SC_R+LHAND,x
        and #$80
        sta SC_W+LHAND,x
        dex
        bpl .gone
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
        ldx #LOTS-1
.lot    ldy SC_R+LKIND,x
        cpy #NO_KIND
        beq .nx
        lda UpTab,y
        jsr .add
        lda SC_R+LHAND,x
        beq .nx
        lda WageTab,y
        jsr .add
.nx     dex
        bpl .lot
        ldy Signs
        beq .int
.sg     lda #SIGN_UPKEEP_T
        jsr .add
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
.add    clc
        adc T0
        sta T0
        bcc .r
        inc T1
.r      rts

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
        ldy #0
        ldx #LOTS-1
.count  lda SC_R+LKIND,x
        cmp #NO_KIND
        beq .none
        iny
.none   dex
        bpl .count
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
Worth
        sec
        lda Cash
        sbc Debt
        sta M1
        lda Cash+1
        sbc Debt+1
        sta M2
        ldx #LOTS-1
.w      ldy SC_R+LKIND,x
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

; ---- the three ways in from bank 0
        SUBROUTINE
InitGame
        ldx #127
        lda #0
.wipe   sta SC_W,x
        dex
        bpl .wipe
        ldx #LOTS-1
        lda #NO_KIND
.fill   sta SC_W+LKIND,x
        dex
        bpl .fill
        lda #0                  ; one gas station
        sta SC_W+LKIND+START_LOT
        lda FullTab
        sta SC_W+LSTOCK+START_LOT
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
        sta SC_W+LKIND,x
        lda DemoStock,x
        sta SC_W+LSTOCK,x
        lda DemoHands,x
        sta SC_W+LHAND,x
        lda DemoWait,x
        sta SC_W+LWAIT,x
        dex
        bpl .demo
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
        jmp RetI
        IFCONST DEMO
DemoKinds .byte 4, 1, 2, 5, 0, 6,  3, 1, 0, 2, 4, 6
DemoStock .byte 9, 10, 3, 16, 12, 0,  6, 0, 5, 8, 12, 0
DemoHands .byte $80, $80, $80, 0, $80, 0,  $80, 0, 0, $80, $80, 0
DemoWait  .byte 0, 200, 0, 0, 200, 0,  0, 0, 200, 0, 0, 0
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
        ldx #0
        ldy #6
        jsr DoLots
        jmp VEnd
.v2     cmp #2
        bne .v3
        ldx #6
        ldy #LOTS
        jsr DoLots
        jmp VEnd
.v3     jsr Arrive
        jsr TickEnd
VEnd    jmp RetV

        SUBROUTINE
OLogic
        lda Over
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
        jmp RetO

Seed    .word 1                 ; tools/compare.py writes these three
TestMode .byte 0, 1             ; 1: skip the title. Then the level

; ------------------------------------------------------------ the pages' sums
; ShopOp. ShAct says what was asked for:
;   1 build   2 pull down   3 hire the hand or let him go   4 borrow   5 repay
;   6 the next kind   7 the kind before   8 the page has just opened
;   10 nothing, but the screen has changed
;   13 sell the town   14 a billboard   15 the exit sign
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
.armed  jmp RetOp
.some   cmp #13
        bne .notUp
        lda Armed               ; ---- sell the town: chosen twice             (sell_up)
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
.n15    jmp .info
.act    cmp #1
        bne .not1
        ; ---- build                                                           (build)
        lda SC_R+LKIND,x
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
        tya
        sta SC_W+LKIND,x
        lda FullTab,y
        sta SC_W+LSTOCK,x
        lda #0
        sta SC_W+LWAIT,x
        sta SC_W+LSEC,x
        sta SC_W+LHAND,x
        jsr SetRoad             ; a longer street may draw more
        lda #SND_BUILD
        jsr SfxNow
.toInfo jmp .info
.not1   cmp #2
        bne .not2
        ; ---- pull down: half the cost back, less a hand's wages              (pull_down)
        ldy SC_R+LKIND,x
        cpy #NO_KIND
        beq .toInfo
        lda SC_R+LWAIT,x
        bne .toInfo             ; a car is at the door
        lda #0
        sta T1
        ldx #LOTS-1
.cnt    lda SC_R+LKIND,x
        cmp #NO_KIND
        beq .c0
        inc T1
.c0     dex
        bpl .cnt
        ldx ShSlot
        lda T1
        cmp #2
        bcc .toInfo             ; the last building stays
        clc
        lda Cash
        adc ResaleLo,y
        sta Cash
        lda Cash+1
        adc ResaleHi,y
        sta Cash+1
        lda SC_R+LHAND,x
        beq .noPay
        sec
        lda Cash
        sbc WageTab,y
        sta Cash
        bcs .noPay
        dec Cash+1
.noPay  jsr CapCash
        lda #NO_KIND
        sta SC_W+LKIND,x
        lda #0
        sta SC_W+LHAND,x
        jsr SetRoad
        lda #SND_STOCK
        jsr SfxNow
        jmp .info
.not2   cmp #3
        bne .not3
        ; ---- hire a hand, or let him go                                      (set_hand)
        lda SC_R+LKIND,x
        cmp #NO_KIND
        beq .toInfo2
        ; Let go, he stays on the books as a 1 until the season's costs are paid.
        lda SC_R+LHAND,x
        bmi .letGo
        lda #$80
        bne .setHand
.letGo  lda #1
.setHand
        sta SC_W+LHAND,x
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
        inc Signs
        bne .bought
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
.bought jsr SetRoad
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
        lda SC_R+LKIND,x
        cmp #NO_KIND
        bne .built
        lda ShKind              ; an empty lot: the catalogue's page
        sta ShShow
        bpl .first0
.built  sta ShShow
        inc ShType
        lda SC_R+LHAND,x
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
.stock  lda SC_R+LSTOCK,x       ; a building: what it has left
        ldx #ShNum
        jsr Small
.step9  lda #9
        sta ShAct
        jmp RetOp

        ; ---- step two
.infoB  lda ShPage
        beq .paysB
        jsr Costs               ; the books: the season's costs, and the takings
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
        jmp RetOp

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
.sellC  ldy ShShow              ; a building: what pulling it down brings
        lda ResaleLo,y
        sta T0
        lda ResaleHi,y
        sta T1
        lda SC_R+LHAND,x        ; less the wages its hand has coming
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
; its rank, then go to the end screen.
        SUBROUTINE
EndSums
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
.k      ldy SC_R+LKIND,x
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
        jmp CallEnd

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

; DrawPic: the building's picture, then its name.
        SUBROUTINE
DrawPic
        lda #LINE_NAME0
        clc
        adc ShShow
        pha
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
        pla
        tax
        lda #$2E
        sta T2
        jmp DrawLine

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
        beq .shop
        jmp Maint

.shop   lda #$C2
        sta COLUBK
        TGAP 2
        lda #$0E
        sta T2
        ldx #LINE_BUILD
        jsr DrawLine
        ldx #LAB_CASH
        ldy #DispA
        jsr DrawLab
        jsr DrawPic
        lda #$0A
        sta T2
        ldx #LAB_COST
        ldy #ShNum
        jsr DrawLab
        ldx #LAB_PAYS
        ldy #ShNum+3
        jsr DrawLab
        ldx #LAB_WAGES
        ldy #ShNum+6
        jsr DrawLab
        TGAP 3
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
        ldx #LINE_SEEBOOKS
        jsr DrawLine
        lda #3
        jsr MenuCol
        ldx #LINE_BACK
        jsr DrawLine
        jmp ShWait

        SUBROUTINE
Maint   lda #$32
        sta COLUBK
        TGAP 2
        jsr DrawPic
        lda #$0E
        sta T2
        ldx #LAB_CASH
        ldy #DispA
        jsr DrawLab
        lda #$0A
        sta T2
        ldx #LAB_STOCK
        ldy #ShNum
        jsr DrawLab
        ldx #LAB_PAYS
        ldy #ShNum+3
        jsr DrawLab
        ldx #LAB_WAGES
        ldy #ShNum+6
        jsr DrawLab
        TGAP 4
        lda #0
        jsr MenuCol
        lda #LINE_HIRE
        clc
        adc ShHand
        tax
        jsr DrawLine
        lda #1
        jsr MenuCol
        ldx #LAB_SELL
        ldy #ShNum+9
        jsr DrawLab
        lda #2
        jsr MenuCol
        ldx #LINE_SEEBOOKS
        jsr DrawLine
        lda #3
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
        ldx #LAB_NAME
        ldy #ShNum+9
        jsr DrawLab
        ldx #LAB_WORTH
        ldy #ShNum+12
        jsr DrawLab
        TGAP 3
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
        lda #LINE_SIGN0
        clc
        adc Signs
        tax
        jsr DrawLine
        lda #3
        jsr MenuCol
        ldx #LINE_EXIT2         ; the sign is up,
        lda Exit
        bne .exit
        ldx #LINE_EXIT1         ; or can be bought,
        lda Season
        cmp #EXIT_YEAR*4
        bcs .exit
        ldx #LINE_EXIT0         ; or there is no bypass yet
.exit   jsr DrawLine
        lda #4
        jsr MenuCol
        ldx #LINE_GOBACK
        jsr DrawLine
        lda #5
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

MenuLen     .byte 4, 4, 6
MenuBase    .byte 0, 4, 8
MenuActs    .byte 1, 6, 20, 21          ; an empty lot: build, next kind, the books, back to work
            .byte 3, 2, 20, 21          ; a building: the hand, pull down, the books, back
            .byte 4, 5, 14, 15, 23, 13  ; the books: borrow, repay, billboard, exit sign, go back, sell the town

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

; ---- the end screen: still open, closed or sold, the year, what the town
; is worth, a rank, and a badge for each thing done well. Fire goes to the
; title.
        SUBROUTINE
EndScreen
        lda #0
        sta AUDV0
        sta EFrames
        lda #$FF
        sta EPrev
        jmp EndLoop
        ALIGN 8                 ; keeps the waits inside one page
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
.head   jsr EDraw
        TGAP 6
        lda #$0A
        sta T2
        ldx #ELAB_YEAR
        ldy #ShNum
        jsr ELabelNum
        jsr EShow
        ldx #ELAB_WORTH
        ldy #ShNum+12
        jsr ELabelNum
        jsr EShow
        TGAP 6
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
        TGAP 8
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
