; island.asm: Island.
;
; A 32K cartridge with a Superchip (type F4SC), 262 lines a frame.
;
; The rules are the Python version's, sims/island_model.py, and tools/compare.py
; holds this file to it tick by tick: same order of work, same random numbers.
; Change a rule there first, then here.
;
; A tick is four frames. Each frame has two spells of spare time, one before
; the picture (V) and one after (O), so a tick's work is cut into parts:
;
;   V0 the governor                         O1 the money, as the strip shows it
;   V1 one row's farms, boats and workshops O2 the people, food and mood
;   V2 the cloud; the clock and the week
;   V3 the season's account                 O3 read the stick; open a page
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
SKIND           = 0             ; 30: what stands on each square, 0-5, or 6 for nothing
SGROW           = 30            ; 30: what it has made so far; READY and over, it waits to be gathered
SFLAG           = 60            ; 30: bit 0 a hired hand, bit 1 broken
SPIC            = 90            ; 30: for the kernel: the low byte of the square's picture

COL_SQ          = $1E
COL_LAND        = $C2
COL_PATH        = $F0
COL_GAUGE       = $0E
COL_RAIN        = $AE
COL_STORM       = $08
COL_STRIP       = $0E
COL_STRIP_BK    = $90
COL_STRIP2_BK   = $D2

SND_RAIN        = 1             ; a cloud comes
SND_GATHER      = 2
SND_MEND        = 3
SND_BUILD       = 4
SND_SEASON      = 5
SND_WRECK       = 6             ; later numbers win over earlier ones
SND_HUNGRY      = 7

        SEG.U ram
        ORG $80
Frame           ds 1
Sub             ds 1            ; which of the tick's four frames
TickNo          ds 2            ; ticks played
Tick            ds 1            ; 0-63 in the week
Week            ds 1            ; 0-12
Season          ds 1            ; 0-39; 0 is spring 1720
Cash            ds 2            ; tens of dollars
Debt            ds 2
Takings         ds 2            ; this season
Short           ds 1            ; not 0: a season's costs once went on the debt
Hungry          ds 1            ; not 0: the stores once ran short
People          ds 1
Food            ds 2
Mood            ds 1            ; 0-99
Tax             ds 1            ; 0-3: this season's rate
NextTax         ds 1            ; and the one that starts with the next
Turn            ds 1            ; the row whose turn it is
Dry             ds 1            ; this year, a farm grows on this many of its turns in four
Over            ds 1            ; 0 playing, 1 recalled, 2 ten years, 3 resigned, 4 sent home
Sq              ds 1            ; the square the governor stands at
Busy            ds 1
Job             ds 1            ; 0 none, 1 gathering, 2 mending
JobSq           ds 1
Cloud           ds 1            ; 0 none, 1 rain, 2 storm
CloudRow        ds 1
CloudCol        ds 1
CloudDir        ds 1            ; 1 or $FF
CloudTicks      ds 1
StickNow        ds 1            ; 0 none, 1 left, 2 right, 3 up, 4 down
FireNow         ds 1
PrevFire        ds 1            ; the button as it was a tick ago: a page opens on a new press only
AttX            ds 1            ; where the governor is drawn
CldX            ds 1            ; and the cloud
GovRow          ds 1            ; the band the governor is drawn in
GovGfx          ds 1            ; his picture
CldBand         ds 1            ; the band the cloud is drawn in, or $FF
CldGfx          ds 1
CldCol          ds 1
PlanRow         ds 1            ; the row Plan saw to last
Gauge           ds 20           ; per row, four playfield bytes: what each square has made
MPtr            ds 12           ; six pointers to the squares' pictures
TmpC0           ds 1
TmpC1           ds 1
G0              ds 2            ; the path's pointers: pictures and the governor's colours
G1              ds 2
C0              ds 2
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
PplBcd          ds 1            ; the people, the food (hundreds, then the rest) and the mood, in tens and units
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
Armed           ds 1            ; not 0: resign has been chosen once, and waits for a second fire
RamEnd
TSel            = Tick          ; the title screen borrows these
TPrev           = Week
TFrames         = TickNo
; The pages borrow memory the picture uses. It is worked out again on the
; way back (Plan).
ShNum           = Gauge         ; 15: five numbers as the strip shows them, three bytes each
ShSel           = Gauge+15      ; the menu line chosen
ShAct           = Gauge+16      ; what to do this frame: see ShopOp
ShClose         = Gauge+17
ShType          = Gauge+18      ; 0 an empty square: what to build. 1 a building
ShPrev          = Gauge+19      ; buttons held last frame
ShKind          = GovRow        ; the catalogue's page
ShShow          = GovGfx        ; the kind named on screen
ShPage          = CldGfx        ; 1: the books are on screen
ShHand          = CldCol        ; 1: the building has a hand
ShSlot          = LotIx         ; the square the page is open for
; The end screen borrows these.
ERank           = MaskA         ; the rank, as tools/make_tables.py lists them
EPrev           = MaskB         ; fire held last frame
EKinds          = LotIx         ; a bit for each kind of building standing
EFull           = Temp
EFrames         = StickNow      ; frames since the game ended
T48Ptr          = MPtr          ; the strips borrow the pictures' pointers
T48Line         = TmpC0
T48Tmp          = TmpC1
T48_NO_PREP     = 1
        IF RamEnd > $F0
            ECHO "too little room left for the stack"
            ERR
        ENDIF

; ---- one band of the island: six squares, a gauge under each, and the path
; below them, where the governor walks and the weather passes. {1} = the row.
;
; The six pictures of a line are written to the two players as the beam
; passes: each player is drawn three times and is given a new picture
; between its copies. That loop is exactly one line, 76 cycles, and must
; start 61 cycles into a line. It is under 64 bytes, so starting it on a
; multiple of 64 keeps it inside one page.
        MAC BAND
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
.S      SET 0
        REPEAT 6
        lda SC_R+SPIC+{1}*6+.S  ; 4 each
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
        lda Gauge+{1}*4         ; 8
        sta PF1                 ; 11  square 1
        lda Gauge+{1}*4+1       ; 14
        sta PF2                 ; 17  squares 2 and 3
        lda #0                  ; 19
        sta GRP0                ; 22  the squares are done: before the first is reached
        sta GRP1                ; 25
        lda Gauge+{1}*4+2       ; 28
        sta PF0                 ; 31  square 4: after the left PF0 is drawn, before the right
        lda Gauge+{1}*4+3       ; 34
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
        lda AttX
        ldx #0
        jsr PosObject
        lda CldX                ; as PosObject, but here in the line: far to the right, the
        ldx #1                  ; governor's strobe leaves no time for a call before the line ends
        sec
        sta WSYNC
.div    sbc #15
        bcs .div
        IF ((.div) / 256) != ((.div+4) / 256)
            ECHO "a band's positioning loop crosses a page"
            ERR
        ENDIF
        eor #7
        asl
        asl
        asl
        asl
        sta.wx HMP0,x
        sta RESP0,x
        sta WSYNC
        sta HMOVE               ; 3
        lda #COL_PATH
        sta COLUBK              ; 8
        lda #0
        sta NUSIZ0
        lda #5                  ; the cloud is twice as wide
        sta NUSIZ1
        lda #<GfxNone
        ldy GovRow
        cpy #{1}
        bne .ng
        lda GovGfx
.ng     sta G0
        lda #<GfxNone
        ldy CldBand
        cpy #{1}
        bne .nc
        lda CldGfx
.nc     sta G1
        lda CldCol
        sta COLUP1
        ldy #AISLE_H-1
.aisle  sta WSYNC
        lda (G0),y
        sta GRP0
        lda (G1),y
        sta GRP1
        lda (C0),y
        sta COLUP0
        dey
        bpl .aisle
        ; The last line of every path picture is empty, so the players can
        ; be made ready for the next band's squares here and now.
        lda #6                  ; three copies of each player, 32 pixels apart
        sta NUSIZ0
        sta NUSIZ1
        lda #COL_SQ
        sta COLUP0
        sta COLUP1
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
        lda #>AisleGfx
        sta G0+1
        sta G1+1
        sta C0+1
        lda #<ColGov
        sta C0
        lda #$FF
        sta CldBand
        jmp CallI               ; set the game up, in bank 1
IBack
        ldx Sq
        ldy ColOf,x
        lda SqX,y
        sta AttX
        sta CldX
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
        lda #6
        sta NUSIZ0
        sta NUSIZ1
        lda #COL_SQ
        sta COLUP0
        sta COLUP1

        BAND 0
        BAND 1
        BAND 2
        BAND 3
        BAND 4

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
        ldx #19                 ; the page used the gauges' memory: Plan fills them again, a row a frame
        lda #0
.wipe   sta Gauge,x
        dex
        bpl .wipe
        lda #$FF
        sta CldBand
        jsr Plan
        jmp OWait
        ALIGN 16                ; keeps the wait inside one page
OWait
        OVERSCAN_END
        jmp MainLoop

SPOILING        = 80            ; what a square has made, at which its picture begins to blink

; Plan: who draws what on the next frame, and the sound. It runs after
; the picture.
        SUBROUTINE
Plan
        ; ---- the governor glides to the square the rules put him at
        ldx Sq
        lda RowOf,x
        sta GovRow
        ldy ColOf,x
        lda SqX,y
        sta T0
        lda AttX
        cmp T0
        beq .there
        bcc .right
        sbc #1
        bcs .glide
.right  adc #1
.glide  sta AttX
.there  ldy #<GfxGov
        lda Job                 ; at work: wave the arms
        beq .pose
        lda Frame
        and #8
        beq .pose
        ldy #<GfxWorking
.pose   sty GovGfx

        ; ---- the cloud drifts to the square it is over
        ldx Cloud
        bne .cloud
        lda #$FF
        sta CldBand
        bne .sound              ; always
.cloud  lda CloudLo,x
        sta CldGfx
        lda #COL_RAIN
        cpx #2
        bne .ccol
        lda Frame               ; a storm flickers
        and #4
        asl
        ora #$06
.ccol   sta CldCol
        ldy CloudCol
        lda CloudX+1,y
        sta T0
        lda CldBand             ; a new cloud starts where the rules put it
        cmp #$FF
        beq .jump
        lda Frame
        and #3
        bne .drifted
        lda CldX
        cmp T0
        beq .drifted
        bcc .cr
        sbc #1
        bcs .cset
.cr     adc #1
        bne .cset               ; always
.jump   lda T0
.cset   sta CldX
.drifted
        lda CloudRow
        sta CldBand

        ; ---- the sound
.sound  ldx Snd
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

        ; ---- one row's pictures and gauges: a row a frame, turn about
        ldx PlanRow
        inx
        cpx #5
        bcc .row
        ldx #0
.row    stx PlanRow
        lda Row4,x
        sta T1                  ; where the row's four bytes are
        lda RowBase,x
        tax
        jsr SqPlan
        lda GM,y
        sta M1                  ; square 1, in PF1
        inx
        jsr SqPlan
        lda GL,y
        sta M2                  ; squares 2 and 3, in PF2
        inx
        jsr SqPlan
        lda GLH,y
        ora M2
        sta M2
        inx
        jsr SqPlan
        lda GLH,y
        sta ProdLo              ; square 4, in PF0
        inx
        jsr SqPlan
        lda GMH,y
        sta AisleCnt            ; squares 5 and 6, in PF1 again
        inx
        jsr SqPlan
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
        rts

; SqPlan: choose square X's picture, and leave in Y how much it has made,
; 0 to 4. Keeps X.
        SUBROUTINE
SqPlan
        ldy SC_R+SKIND,x
        cpy #6
        bcc .built
        ldy ColOf,x             ; nothing here: land or shore
        lda EmptyLo,y
        bne .none               ; always
.built  lda SC_R+SFLAG,x
        and #2
        beq .whole
        lda #<SqRUBBLE
        bne .none               ; always
.whole  lda SC_R+SFLAG,x
        and #1
        beq .noHand
        tya
        ora #8
        tay
.noHand lda PicLo,y
        sta T2
        ldy SC_R+SKIND,x
        lda Makes,y
        beq .plain
        lda SC_R+SGROW,x
        cmp #SPOILING
        bcc .steady
        lda Frame               ; about to spoil: it blinks
        and #$10
        beq .steady
        lda #<SqBLANK
        sta T2
.steady lda SC_R+SGROW,x
        lsr
        lsr
        lsr
        lsr
        cmp #5
        bcc .lvl
        lda #4
.lvl    tay
        lda T2
        sta SC_W+SPIC,x
        rts
.plain  lda T2
.none   sta SC_W+SPIC,x
        ldy #0
        rts

; Sounds, by number. Mode: 0 one note, 1 rising, 2 falling, 3 warble.
SndLen  .byte 0,  6,  6, 12, 16, 20, 18, 24
SndC    .byte 0,  8,  4,  4, 12, 12,  8,  6
SndF    .byte 0, 28,  9,  6,  8, 14, 18, 20
SndV    .byte 0,  2,  5,  7,  8,  7,  8,  7
SndMode .byte 0,  0,  0,  1,  1,  2,  0,  2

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

; MoodDown, MoodUp: the mood falls or rises by A, and stays from 0 to 99.  (_mood)
        SUBROUTINE
MoodDown
        sta T0
        lda Mood
        sec
        sbc T0
        bcs .set
        lda #0
.set    sta Mood
        rts
MoodUp
        clc
        adc Mood
        cmp #MOOD_MAX+1
        bcc .set
        lda #MOOD_MAX
        bne .set                ; always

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

; WorkHere: what fire would do at square X. A = 0 nothing, 1 gather, 2 mend,
; with the flags set by it. Keeps X.                           (work_here)
        SUBROUTINE
WorkHere
        ldy SC_R+SKIND,x
        cpy #NO_KIND
        beq .none
        lda SC_R+SFLAG,x
        and #2
        beq .whole
        lda #2
        rts
.whole  lda MakesTab,y
        beq .none
        lda SC_R+SGROW,x
        cmp #READY
        bcc .none
        lda #1
        rts
.none   lda #0
        rts

; ---- the governor                                           (_governor)
        SUBROUTINE
DoGov
        lda Busy
        beq .free
        dec Busy
        bne .rts
        lda Job
        beq .rts
        ldx JobSq
        ldy #0
        sty Job
        cmp #1
        bne .mended
        jmp Gather
.mended lda SC_R+SFLAG,x
        and #$FD
        sta SC_W+SFLAG,x
.rts    rts
.free   ldx Sq
        lda FireNow
        beq .move
        jsr WorkHere
        beq .rts                ; nothing to do here: he stands
        cmp #2
        bne .gather
        ldy SC_R+SKIND,x        ; mend: paid for now, on the debt if the till is empty
        sec
        lda Cash
        sbc MendTab,y
        sta Cash
        bcs .paid
        dec Cash+1
.paid   jsr Owe
        lda #SND_MEND
        jsr Sfx
        lda #MEND_TICKS
        sta Busy
        lda #2
        bne .job                ; always
.gather lda #GATHER_TICKS
        sta Busy
        lda #1
.job    sta Job
        stx JobSq
        rts
.move   lda StickNow
        beq .rts
        ldy ColOf1,x
        cmp #1
        bne .notL
        cpy #0
        beq .rts
        dex
        bpl .walk               ; always
.notL   cmp #2
        bne .notR
        cpy #COLS-1
        beq .rts
        inx
        bne .walk               ; always
.notR   cmp #3
        bne .notU
        cpx #COLS
        bcc .rts
        txa
        sbc #COLS
        tax
        bpl .walk               ; always
.notU   cpx #SQUARES-COLS
        bcs .rts
        txa
        adc #COLS
        tax
.walk   stx Sq
        lda #ROW_TICKS
        sta Busy
        rts

; ---- take in what square X has made                         (_gather)
; Keeps X.
        SUBROUTINE
Gather
        ldy SC_R+SKIND,x
        cpy #NO_KIND
        beq .rts
        lda SC_R+SFLAG,x
        and #2
        bne .rts                ; a storm got there first
        lda SC_R+SGROW,x
        cmp #READY
        bcc .rts
        lda #0
        sta SC_W+SGROW,x
        lda #SND_GATHER
        jsr Sfx
        lda MakesTab,y
        cmp #1
        bne .money
        clc
        lda Food
        adc MuchTab,y
        sta Food
        bcc .cap
        inc Food+1
.cap    lda Food
        cmp #<FOOD_MAX
        lda Food+1
        sbc #>FOOD_MAX
        bcc .rts
        lda #<FOOD_MAX
        sta Food
        lda #>FOOD_MAX
        sta Food+1
.rts    rts
.money  lda MuchTab,y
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
        bcc .rts
        inc Takings+1
        rts

; ---- one row has its turn                                   (_row)
        SUBROUTINE
DoRow
        ldx Turn
        lda RowBase1+1,x
        sta M2                  ; where the row ends
        lda RowBase1,x
        inx
        cpx #ROWS
        bcc .t
        ldx #0
.t      stx Turn
        tax
.sq     ldy SC_R+SKIND,x
        cpy #NO_KIND
        beq .next
        lda SC_R+SFLAG,x
        and #2
        bne .next
        lda MakesTab,y
        beq .next
        lda SC_R+SGROW,x
        cmp #READY
        bcs .ready
        cpy #FARM
        bne .one
        lda Tick                ; a farm: in a dry year, only on some of its turns
        and #3
        cmp Dry
        bcs .next
        lda Season              ; and not in winter
        and #3
        tay
        lda FarmGrows,y
        beq .next
.one    lda SC_R+SGROW,x
        clc
        adc #1
        sta SC_W+SGROW,x
        bne .next               ; always
.ready  lda Job
        beq .free
        cpx JobSq
        beq .next               ; the governor is gathering it
.free   lda SC_R+SFLAG,x
        and #1
        beq .waits
        lda Mood
        cmp #RESTLESS
        bcc .waits
        jsr Gather              ; a hand gathers it
        jmp .next
.waits  lda SC_R+SGROW,x        ; it waits, and spoils
        clc
        adc #1
        cmp #SPOIL
        bcc .keep
        lda #0
.keep   sta SC_W+SGROW,x
.next   inx
        cpx M2
        bne .sq
        rts

; ---- the cloud                                              (_cloud, _under)
        SUBROUTINE
DoCloud
        lda Cloud
        beq .rts
        dec CloudTicks
        bne .rts
        clc
        lda CloudCol
        adc CloudDir
        sta CloudCol
        cmp #COLS
        bcc .over
        lda #0                  ; it has passed
        sta Cloud
.rts    rts
.over   lda #CLOUD_TICKS
        sta CloudTicks
Under
        ldx CloudRow
        lda RowBase1,x
        clc
        adc CloudCol
        tax
        ldy SC_R+SKIND,x
        lda Cloud
        cmp #1
        bne .storm
        cpy #FARM               ; rain: it brings a farm on
        bne .rts
        lda SC_R+SFLAG,x
        and #2
        bne .rts
        lda SC_R+SGROW,x
        clc
        adc #RAIN
        cmp #READY
        bcc .wet
        lda #READY
.wet    sta SC_W+SGROW,x
        rts
.storm  cpy #NO_KIND
        beq .rts
        lda SC_R+SFLAG,x
        and #2
        bne .rts
        cpy #WALL
        bne .hit
        lda SC_R+SFLAG,x        ; a sea wall stops the storm, and is broken by it
        ora #2
        sta SC_W+SFLAG,x
        lda #0
        sta Cloud
        lda #SND_WRECK
        jmp Sfx
.hit    cpy #BOAT
        beq .wreck              ; a boat is always lost to it
        jsr Fresh8
        cmp #STORM_HIT
        bcs .rts
.wreck  lda SC_R+SFLAG,x
        ora #2
        sta SC_W+SFLAG,x
        lda #0
        sta SC_W+SGROW,x
        lda #SND_WRECK
        jmp Sfx

; ---- once a week, under a clear sky: perhaps a new cloud    (_weather)
        SUBROUTINE
Weather
        lda Cloud
        bne .rts
        ldx Level
        lda SeasonBase,x
        clc
        adc Season
        tax
        jsr Fresh8
        cmp StormTab,x
        bcs .rain
        lda #2
        bne .make               ; always
.rain   cmp WetTab,x
        bcs .rts
        lda #1
.make   sta Cloud
        jsr Fresh8
        sta T0
        and #$7F
        ldy #ROWS
        jsr Mul8                ; (r & 127) * 5 / 128: the row
        asl ProdLo
        rol
        sta CloudRow
        ldx #1                  ; from the west
        ldy #0
        lda T0
        bmi .side
        ldx #$FF                ; from the east
        ldy #COLS-1
.side   stx CloudDir
        sty CloudCol
        lda #CLOUD_TICKS
        sta CloudTicks
        lda #SND_RAIN
        jsr Sfx
        jmp Under
.rts    rts

; Room: A and M1 = how many people the island holds. T1 = not 0: there is a
; clinic.                                                      (room)
        SUBROUTINE
Room
        lda #0
        sta T1
        lda #CAMP_ROOM
        sta M1
        ldx #SQUARES-1
.sq     ldy SC_R+SKIND,x
        cpy #HOUSES
        beq .count
        cpy #CLINIC
        bne .next
.count  lda SC_R+SFLAG,x
        and #2
        bne .next               ; broken: it holds nobody
        cpy #CLINIC
        bne .house
        inc T1
        bne .next               ; always
.house  lda M1
        clc
        adc #HOUSE_ROOM
        cmp #PEOPLE_MAX+1
        bcc .put
        lda #PEOPLE_MAX
.put    sta M1
.next   dex
        bpl .sq
        lda M1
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
        sta Temp                ; not 0: crowded
        lda #1
        sta T2                  ; not 0: fed
        lda People
        lsr
        lsr
        sta T0                  ; a week's food
        sec
        lda Food
        sbc T0
        tay
        lda Food+1
        sbc #0
        bcc .short
        sta Food+1
        sty Food
        bcs .housed             ; always
.short  lda #0
        sta Food
        sta Food+1
        sta T2
        lda #1
        sta Hungry
        lda #HUNGRY_MOOD
        jsr MoodDown
        lda #SND_HUNGRY
        jsr Sfx
        lda People
        cmp #2
        bcc .housed
        dec People              ; one leaves
.housed jsr Room
        cmp People
        bcs .roomy
        lda #1                  ; more people than room
        sta Temp
        jsr MoodDown
.roomy  ldx Tax                 ; the tax, a good week and the clinic
        lda TaxMood,x
        sta M2
        lda T2
        beq .noGood
        lda Temp
        bne .noGood
        inc M2
.noGood lda T1
        beq .noClin
        inc M2
.noClin lda M2
        bmi .down
        jsr MoodUp
        jmp .grow
.down   eor #$FF
        clc
        adc #1
        jsr MoodDown
.grow   lda T2
        beq .end
        lda People
        cmp M1
        bcs .end
        lda Mood
        cmp #GROW_MOOD
        bcc .end
        jsr Rand8
        cmp #GROW_CHANCE
        bcs .end
        inc People              ; one more comes
.end    lda Mood
        bne .stays
        lda #4                  ; the people send the governor home
        sta Over
        rts
.stays  jsr Weather
        inc Week                ; at WEEKS, the season's account is next: see VLogic
        rts

; ---- the season's account                                   (_season_end)
        SUBROUTINE
SeasonEnd
        ldx Tax                 ; the tax comes in
        ldy TaxTab,x
        lda People
        jsr Mul8
        sta T1
        lda ProdLo
        sta T0
        clc
        adc Cash
        sta Cash
        lda T1
        adc Cash+1
        sta Cash+1
        jsr CapCash
        clc
        lda T0
        adc Takings
        sta Takings
        lda T1
        adc Takings+1
        sta Takings+1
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
.paid   lda #0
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
        lda #1                  ; over the limit: recalled
        sta Over
        rts
.open   lda NextTax             ; the rate chosen since the last pay day starts now
        sta Tax
        inc Season
        lda Season
        cmp #SEASONS
        bcc SetDry
        lda #SEASONS-1
        sta Season
        lda #2                  ; ten years
        sta Over
        rts
; SetDry: how the farms do this year.
SetDry  lda Season
        lsr
        lsr
        ldx Level
        clc
        adc LevelBase10,x
        tax
        lda DryTab,x
        sta Dry
        rts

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
        lda DueTab,x
        sta T0
        lda #0
        sta T1
        ldx #SQUARES-1
.sq     ldy SC_R+SKIND,x
        cpy #NO_KIND
        beq .nx
        lda UpTab,y
        jsr .add
        lda SC_R+SFLAG,x
        and #1
        beq .nx
        lda WageTab,y
        jsr .add
.nx     dex
        bpl .sq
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

; ---- the people, the food and the mood as the second strip shows them
        SUBROUTINE
PplDisp
        lda People
        jsr Bcd
        sta PplBcd
        lda Mood
        jsr Bcd
        sta MoodBcd
        lda Food
        sta T1
        lda Food+1
        sta T2
        ldy #0
.h      lda T1                  ; the hundreds
        sec
        sbc #100
        tax
        lda T2
        sbc #0
        bcc .rest
        sta T2
        stx T1
        iny
        bne .h
.rest   sty FoodH
        lda T1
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

; Worth: M1, M2 = what the island is worth, in tens of dollars.  (worth)
        SUBROUTINE
Worth
        sec
        lda Cash
        sbc Debt
        sta M1
        lda Cash+1
        sbc Debt+1
        sta M2
        ldx #SQUARES-1
.w      ldy SC_R+SKIND,x
        cpy #NO_KIND
        beq .n
        lda SC_R+SFLAG,x
        and #2
        bne .n                  ; a broken building is worth nothing
        clc
        lda ResaleLo,y
        adc M1
        sta M1
        lda ResaleHi,y
        adc M2
        sta M2
.n      dex
        bpl .w
        rts

; ---- the three ways in from bank 0
        SUBROUTINE
InitGame
        ldx #127
        lda #0
.wipe   sta SC_W,x
        dex
        bpl .wipe
        ldx #SQUARES-1
.fill   lda #NO_KIND
        sta SC_W+SKIND,x
        lda #<SqBLANK
        sta SC_W+SPIC,x
        dex
        bpl .fill
        lda #HOUSES
        sta SC_W+SKIND+START_HOUSES
        lda #FARM
        sta SC_W+SKIND+START_FARM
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
        lda #START_PEOPLE
        sta People
        lda #START_FOOD
        sta Food
        lda #START_MOOD
        sta Mood
        lda #START_TAX
        sta Tax
        sta NextTax
        lda #START_AT
        sta Sq
        lda #1                  ; the button that started the game is not a new press
        sta PrevFire
        IFCONST DEMO            ; a built-up island, for the site's pictures
        ldx #SQUARES-1
.demo   lda DemoKinds,x
        sta SC_W+SKIND,x
        lda DemoGrow,x
        sta SC_W+SGROW,x
        lda DemoFlags,x
        sta SC_W+SFLAG,x
        dex
        bpl .demo
        lda #18
        sta Season
        lda #<864
        sta Cash
        lda #>864
        sta Cash+1
        lda #57
        sta People
        lda #212
        sta Food
        lda #88
        sta Mood
        lda #1
        sta Cloud
        lda #3
        sta CloudRow
        lda #2
        sta CloudCol
        lda #1
        sta CloudDir
        lda #CLOUD_TICKS
        sta CloudTicks
        ENDIF
        jsr SetDry
        jsr CashDisp
        jsr PplDisp
        jmp RetI
        IFCONST DEMO
DemoKinds .byte 1, 0, 2, 0, 6, 4,  6, 2, 0, 3, 2, 1,  4, 2, 2, 0, 0, 1,  1, 0, 5, 2, 6, 6,  6, 6, 0, 6, 6, 1
DemoGrow  .byte 30, 50, 0, 64, 0, 0,  0, 0, 20, 40, 0, 64,  0, 0, 0, 70, 10, 33,  48, 16, 0, 0, 0, 0,  0, 0, 60, 0, 0, 5
DemoFlags .byte 1, 1, 0, 0, 0, 0,  0, 0, 1, 1, 0, 0,  0, 0, 0, 0, 1, 2,  0, 1, 0, 0, 0, 0,  0, 0, 0, 0, 0, 1
        ENDIF

        SUBROUTINE
VLogic
        lda Over
        bne VEnd
        lda Sub
        bne .v1
        jsr DoGov
        jmp VEnd
.v1     cmp #1
        bne .v2
        jsr DoRow
        jmp VEnd
.v2     cmp #2
        bne .v3
        jsr DoCloud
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
        jsr PplDisp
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
        ; waiting at the square: its page. The tick to come is then played
        ; with the stick at rest.
        tya
        beq .noShop
        lda PrevFire
        bne .noShop             ; held since the last tick: not a new press
        lda Busy
        bne .noShop
        ldx Sq
        jsr WorkHere
        bne .noShop
        stx ShSlot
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
;   1 build   2 pull down   3 hire the hand or let him go   4 borrow   5 repay
;   6 the next kind   7 the kind before   8 the page has just opened
;   10 nothing, but the screen has changed
;   13 resign   14 the next rate of tax
; Each is the Python method of the same name. The numbers on screen are
; then worked out again, a few a frame, so no frame runs long:
;   9, 11, 12 are the later steps of that.
        SUBROUTINE
ShopOp
        lda ShAct
        bne .some
        lda ShPage              ; the bar has left resign: it must be chosen twice again
        beq .disarm
        lda ShSel
        cmp #4
        beq .armed
.disarm lda #0
        sta Armed
.armed  jmp RetOp
.some   cmp #13
        bne .notUp
        lda Armed               ; ---- resign: chosen twice                    (resign)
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
        lda NextTax             ; ---- the next rate of tax, and round: from next season (set_tax)
        clc
        adc #1
        and #3
        sta NextTax
.n14    jmp .info
.act    cmp #1
        bne .not1
        ; ---- build                                                           (build)
        lda SC_R+SKIND,x
        cmp #NO_KIND
        bne .toInfo             ; the square is taken
        ldy ShKind
        jsr .fits
        bcc .toInfo             ; not on sale yet, or not for this square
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
        sta SC_W+SKIND,x
        lda #0
        sta SC_W+SGROW,x
        sta SC_W+SFLAG,x
        lda #SND_BUILD
        jsr SfxNow
.toInfo jmp .info
.not1   cmp #2
        bne .not2
        ; ---- pull down: half the cost back, or nothing if it is broken       (pull_down)
        ldy SC_R+SKIND,x
        cpy #NO_KIND
        beq .toInfo
        lda SC_R+SFLAG,x
        and #2
        bne .gone
        clc
        lda Cash
        adc ResaleLo,y
        sta Cash
        lda Cash+1
        adc ResaleHi,y
        sta Cash+1
        jsr CapCash
.gone   lda #NO_KIND
        sta SC_W+SKIND,x
        lda #0
        sta SC_W+SGROW,x
        sta SC_W+SFLAG,x
        lda #SND_MEND
        jsr SfxNow
        jmp .info
.not2   cmp #3
        bne .not3
        ; ---- hire a hand, or let him go                                      (set_hand)
        ldy SC_R+SKIND,x
        cpy #NO_KIND
        beq .toInfo2
        lda MakesTab,y
        beq .toInfo2            ; nothing to gather here
        lda SC_R+SFLAG,x
        and #1
        bne .letGo
        jsr .spare
        beq .toInfo2            ; no one to hire
        ldx ShSlot
        ldy SC_R+SKIND,x        ; a season's wage on hiring, on the debt if the till is empty
        sec
        lda Cash
        sbc WageTab,y
        sta Cash
        bcs .waged
        dec Cash+1
.waged  jsr Owe
        lda SC_R+SFLAG,x
        ora #1
        bne .hand               ; always
.letGo  lda SC_R+SFLAG,x
        and #$FE
.hand   sta SC_W+SFLAG,x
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
        ; ---- the next kind that is on sale and can stand here, and round
        ldy ShKind
.up     iny
        cpy #6
        bcc .upOk
        ldy #0
.upOk   jsr .fits
        bcc .up
        bcs .page               ; always
.not6   cmp #7
        bne .open
        ldy ShKind              ; ---- the kind before
.down   dey
        bpl .dnOk
        ldy #5
.dnOk   jsr .fits
        bcc .down
        bcs .page               ; always
.open   ldy #5                  ; ---- the page opens at the first kind that can stand here
        bne .up                 ; always
.page   sty ShKind
        jmp .info

; .fits: carry set if kind Y is on sale and can stand on square X. Keeps X, Y.
.fits   lda Season
        lsr
        lsr
        cmp OutTab,y
        bcc .no
        lda ColOf1,x
        beq .shore
        cmp #COLS-1
        beq .shore
        lda ShoreTab,y
        bne .no
        sec
        rts
.shore  lda ShoreTab,y
        beq .no
        sec
        rts
.no     clc
        rts

; .spare: A = the hands that can still be hired: one for every eight
; people, less those hired.                                    (hands_allowed, hands)
.spare  lda People
        lsr
        lsr
        lsr
        sta T0
        ldx #SQUARES-1
.sp     lda SC_R+SFLAG,x
        and #1
        beq .spn
        lda T0
        beq .sp0                ; more hired than the people now allow
        dec T0
.spn    dex
        bpl .sp
.sp0    lda T0
        rts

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
        ldy SC_R+SKIND,x
        cpy #NO_KIND
        bne .built
        lda ShKind              ; an empty square: the catalogue's page
        sta ShShow
        bpl .first0
.built  sty ShShow
        inc ShType
        lda #2                  ; no hand works at houses, a wall or a clinic
        sta ShHand
        lda MakesTab,y
        beq .first0
        lda SC_R+SFLAG,x
        and #1
        sta ShHand
.first0 lda ShPage
        beq .notBooks
        lda Debt                ; the books: the debt
        sta T0
        lda Debt+1
        jmp .put0
.notBooks
        lda ShType
        bne .made
        ldy ShShow              ; an empty square: what the building costs
        lda CostLo,y
        sta T0
        lda CostHi,y
.put0   sta T1
        ldx #ShNum
        jsr NumDisp
        jmp .step9
.made   lda SC_R+SGROW,x        ; a building: how near it is to ready, of a hundred
        cmp #READY
        bcc .part
        lda #READY-1
.part   ldy #100
        jsr Mul8
        asl ProdLo
        rol
        asl ProdLo
        rol
        ldx #ShNum
        jsr Small
.step9  lda #9
        sta ShAct
        jmp RetOp

        ; ---- step two
.infoB  lda ShPage
        beq .makesB
        jsr Costs               ; the books: the season's costs, and the tax to come
        ldx #ShNum+3
        jsr NumDisp
        ldx Tax
        ldy TaxTab,x
        lda People
        jsr Mul8
        sta T1
        lda ProdLo
        sta T0
        ldx #ShNum+6
        jsr NumDisp
        lda #11
        bne .setAct
.makesB ldy ShShow              ; what it makes, and a hand's wages
        lda MakesTab,y
        cmp #2
        beq .cashB
        lda MuchTab,y           ; food, or nothing
        ldx MakesTab,y
        bne .foodB
        lda #0
.foodB  ldx #ShNum+3
        jsr Small
        jmp .wageB
.cashB  lda MuchTab,y
        sta T0
        lda #0
        sta T1
        ldx #ShNum+3
        jsr NumDisp
.wageB  ldy ShShow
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
        jsr .spare              ; the books: the hands still to be hired
        ldx #ShNum+9
        jsr Small
        lda #12
        bne .setAct
.sellC  ldy ShShow              ; a building: what pulling it down brings
        lda #0
        sta T0
        sta T1
        ldx ShSlot
        lda SC_R+SFLAG,x
        and #2
        bne .sellN
        lda ResaleLo,y
        sta T0
        lda ResaleHi,y
        sta T1
.sellN  ldx #ShNum+9
        jsr NumDisp
        lda #0
        beq .setAct

        ; ---- step four, the books: what the island is worth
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

; EndSums: the game is over. Work out the year, the people, what the island
; is worth and the rank, then go to the end screen.
        SUBROUTINE
EndSums
        lda Season
        lsr
        lsr
        clc
        adc #20
        ldx #ShNum
        jsr Small
        lda People
        ldx #ShNum+3
        jsr Small
        lda #0
        sta EKinds
        ldx #SQUARES-1
.k      ldy SC_R+SKIND,x
        cpy #NO_KIND
        beq .kn
        lda SC_R+SFLAG,x
        and #2
        bne .kn
        lda EKinds
        ora BitTab,y
        sta EKinds
.kn     dex
        bpl .k
        jsr Worth
        lda M1
        sta T0
        lda M2
        sta T1
        ; the rank first: showing the number uses M1 and M2
        lda #5                  ; recalled by the Company
        ldy Over
        cpy #1
        beq .ranked
        lda #6                  ; sent home by the people
        cpy #4
        beq .ranked
        lda Cash                ; owing more than the till holds: in the red
        cmp Debt
        lda Cash+1
        sbc Debt+1
        lda #0
        bcc .ranked
        ldx #1                  ; one rank up for each mark passed
.rank   lda People
        cmp RankPeople-1,x
        bcc .got
        lda M1                  ; and what the island is worth: a rank needs both
        cmp RankWorthLo-1,x
        lda M2
        sbc RankWorthHi-1,x
        bcc .got
        inx
        cpx #4
        bne .rank
.got    txa
        cpy #3                  ; resigned: the top rank is for ten years served
        bne .ranked
        cmp #4
        bcc .ranked
        lda #3
.ranked pha
        ldx #ShNum+12
        jsr NumDisp
        pla
        sta ERank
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
        lda #LINE_RECALLED-1
        clc
        adc Over
        tax
        jsr SetLine
        jmp .draw
.status lda StripNo
        beq .money
        ; The strip at the bottom, "P16 F400 M60": the people, the food and the mood.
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
        ; The strip at the top, "SPR 20$1500": six cells of two characters.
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
        ldx #LAB_MAKES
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
        ldx #LAB_READY
        ldy #ShNum
        jsr DrawLab
        ldx #LAB_MAKES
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
        TGAP 1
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
        ldx #LAB_TAXES
        ldy #ShNum+6
        jsr DrawLab
        ldx #LAB_HANDS
        ldy #ShNum+9
        jsr DrawLab
        ldx #LAB_WORTH
        ldy #ShNum+12
        jsr DrawLab
        TGAP 1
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
        lda #LINE_TAX0          ; the rate chosen
        clc
        adc NextTax
        tax
        jsr DrawLine
        lda NextTax             ; and under it, if it is not this season's, when it starts
        cmp Tax
        beq .same
        lda #$3A
        sta T2
        lda Season
        and #3
        clc
        adc #LINE_FROM0
        tax
        jsr DrawLine
        jmp .taxed
.same   ldx #14                 ; as many lines as the words take
.gapT   sta WSYNC
        dex
        bne .gapT
.taxed
        lda #3
        jsr MenuCol
        ldx #LINE_GOBACK
        jsr DrawLine
        lda #4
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

MenuLen     .byte 4, 4, 5
MenuBase    .byte 0, 4, 8
MenuActs    .byte 1, 6, 20, 21          ; an empty square: build, next kind, the books, back to work
            .byte 3, 2, 20, 21          ; a building: the hand, pull down, the books, back
            .byte 4, 5, 14, 23, 13      ; the books: borrow, repay, the tax, go back, resign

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
        ldx #$40                ; red for a governor removed, green for the rest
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
        ldx #ELAB_PEOPLE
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
        ldx #LINE_NEVERHUNGRY
        ldy #1
        lda Hungry
        beq .b2
        dey
.b2     tya
        jsr EBadge
        ldx #LINE_CONTENT
        ldy #1
        lda Mood
        cmp #CONTENT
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
