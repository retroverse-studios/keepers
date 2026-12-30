; arcade.asm: Arcade.
;
; A 32K cartridge with a Superchip (type F4SC), 262 lines a frame.
;
; The rules are the Python version's, sims/arcade_model.py, and tools/compare.py
; holds this file to it tick by tick: same order of work, same random numbers.
; Change a rule there first, then here.
;
; There is no shop yet. The floor starts furnished from sims/scenario.py.
;
; A tick is four frames. Each frame has two spells of spare time, one before
; the picture (V) and one after (O), so a tick's work is cut into eight parts:
;
;   V0 the attendant, the troublemaker      O0 a new child; children before the looker
;   V1 the child whose turn it is to look   O1 children after the looker
;   V2 the clock, and the month's account   O2 a new day: how many will come
;   V3 a new day: a troublemaker?           O3 who is drawn where; read the stick

        PROCESSOR 6502
        INCLUDE "tia.inc"
        INCLUDE "frame.inc"

; ---- Superchip memory: 128 bytes. Write at $F000+n, read at $F080+n.
; Never read the write addresses: a read there writes rubbish. So no INC,
; DEC or shifts on this memory: read, change, write.
SC_W            = $F000
SC_R            = $F080
MKIND           = 0             ; 18: kind 0-7, or 8 for none; +16 costs 50c; +32 a repair (3 at most); +128 broken
MCOND           = 18            ; 18: condition, 255 new
MBOX            = 36            ; 18: quarters in the coin box
MUSER           = 54            ; 18: 0 free, 1-9 a child (its number + 1), $80 the troublemaker
KSTATE          = 72            ; 9: 0 none, 1 waiting, 2 walking, 3 playing
KSLOT           = 81            ; 9: the machine walked to or played
KTIMER          = 90            ; 9
KCOINS          = 99            ; 9: quarters brought * 16 + quarters left
WEIGHT          = 108           ; 18: scratch for choosing a machine

COL_ROW0        = $9C
COL_ROW1        = $CA
COL_ROW2        = $3A
COL_FLOOR       = $00
COL_AISLE       = $02
COL_STRIP       = $0E
COL_STRIP_BK    = $90

SND_COIN        = 1             ; a child pays
SND_EMPTY       = 2             ; a coin box into the till
SND_FIX         = 3
SND_MONTH       = 4
SND_PEST        = 5
SND_BREAK       = 6             ; later numbers win over earlier ones

        SEG.U ram
        ORG $80
Frame           ds 1
Sub             ds 1            ; which of the tick's four frames
TickNo          ds 2            ; ticks played
Tick            ds 1            ; 0-31 in the day
Day             ds 1            ; 0-27
Dow             ds 1            ; 0-6; 5 and 6 are the weekend
Month           ds 1            ; 0-35
Cash            ds 2            ; tens of dollars, signed
Debt            ds 2
Takings         ds 2            ; this month
LastTake        ds 2            ; and last month
Short           ds 1            ; not 0: a month's costs once went on the debt
Kinds           ds 1            ; a bit for each kind of machine ever bought
Rep             ds 1            ; the arcade's name
Rate            ds 1            ; chance in 256 a tick that a child arrives
Over            ds 1            ; 0 open, 1 closed, 2 survived, 3 sold
ACol            ds 1            ; the attendant: 0 left passage, 1-6 places, 7 right passage
AttRow          ds 1
ABusy           ds 1
AJob            ds 1            ; 0 none, 1 fixing, 2 emptying
AJobSlot        ds 1
PestSlot        ds 1            ; $FF none
PestTimer       ds 1
Chooser         ds 1            ; the child whose turn it is to look, 0-8
DayDue          ds 1
StickNow        ds 1            ; 0 none, 1 left, 2 right, 3 up, 4 down
FireNow         ds 1
PullPtr         ds 2            ; this month's row of PullTab
AttX            ds 1
BlinkAnd        ds 1
KidMask         ds 3            ; per aisle: bit n set = someone at place n
AX0             ds 3            ; per aisle, for the kernel: x of player 0
AX1             ds 3
ANu0            ds 3            ; NUSIZ of player 0
ANu1            ds 3
AG0             ds 3            ; picture of player 0: 0 none, 1 attendant, 2 child
AG1             ds 3
MPtr            ds 12           ; six pointers to machine pictures
TmpC0           ds 1
TmpC1           ds 1
G0              ds 2            ; aisle pointers: pictures and colours
G1              ds 2
C0              ds 2
C1              ds 2
Temp            ds 1
MaskA           ds 1
MaskB           ds 1
KidIx           ds 1
Coins           ds 1
Total           ds 1
KindT           ds 1
AisleCnt        ds 3
T0              ds 1
T1              ds 1
T2              ds 1
M1              ds 1
M2              ds 1
ProdLo          ds 1
DispA           ds 1            ; the money as the strip shows it: sign and thousands,
DispB           ds 1            ; hundreds and tens,
DispC           ds 1            ; units (of ten dollars)
Snd             ds 1            ; the sound playing
SndT            ds 1            ; frames it has left; $FF = just asked for
FullOr          ds 1
ShopOpen        ds 1            ; not 0: the game is stopped and the shop is on screen
KeepFrom                        ; a new game clears everything before this
Rand            ds 2
Level           ds 1            ; 0 easy, 1 normal, 2 hard
SndOff          ds 1
Armed           ds 1            ; not 0: sell the arcade has been chosen once, and waits for a second fire
RamEnd
TSel            = Tick          ; the title screen borrows these
TPrev           = Day
TFrames         = TickNo
; The shop borrows memory the floor's picture and the choosing sum use.
; The picture's is worked out again on the way back (Plan).
ShNum           = AX0           ; 15: five numbers as the strip shows them, three bytes each
ShSel           = AG1           ; the menu line chosen
ShAct           = AG1+1         ; what to do this frame: see ShopOp
ShClose         = AG1+2
ShSlot          = KidIx         ; the place the shop is open for
ShType          = Coins         ; 0 an empty place: the shop. 1 a machine: maintenance
ShPrev          = Total         ; buttons held last frame
ShKind          = KindT         ; the catalogue's page
ShShow          = MaskA         ; the kind named on screen
ShPrice         = MaskB         ; 0 the machine costs 25c a play, 1 50c
ShPage          = Temp          ; 1: the books are on screen
ShBroken        = AisleCnt+2    ; not 0: the machine is broken
; The end screen borrows these.
ERank           = KindT         ; the rank, as tools/make_tables.py lists them
EFrames         = StickNow      ; frames since the game ended
EPrev           = Total         ; fire held last frame
T48Ptr          = MPtr          ; the strip borrows the machines' pointers
T48Line         = TmpC0
T48Tmp          = TmpC1
T48_NO_PREP     = 1
        IF RamEnd > $F0
            ECHO "too little room left for the stack"
            ERR
        ENDIF

; ---- one row of the floor: six machines, then the aisle under them.
; {1} = row, {2} = the row's colour
        MAC FLOOR_ROW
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
        lda #COL_FLOOR
        sta COLUBK
.S      SET 0
        REPEAT 6
        lda SC_R+MBOX+{1}*6+.S
        cmp #BOX_MAX-1          ; carry set: the coin box is full
        lda SC_R+MKIND+{1}*6+.S
        and BlinkAnd            ; a broken machine blinks: see MachineLo
        bcc *+4
        ora FullOr              ; a full one flashes the coin sign
        tax
        lda MachineLo,x
        sta MPtr+.S*2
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
        ldy #ROW_H-1
        bit Temp
.line   lda (MPtr+8),y          ; fifth machine, kept for later in the line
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

        ; the aisle
        lda AX0+{1}
        ldx #0
        jsr PosObject
        lda AX1+{1}
        ldx #1
        jsr PosObject
        sta WSYNC
        sta HMOVE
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
        lda #COL_AISLE
        sta COLUBK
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
; $FFF4 switches to bank 0, $FFF5 to bank 1 and so on to $FFF7 for bank 3; the instruction after the
; read is then fetched from the new bank, which holds the same jump.
CallV           = $FFD0         ; from bank 0: run the rules' share before the picture
CallO           = $FFD6         ; and after it
CallI           = $FFDC         ; set a game up
RetV            = $FFE2         ; and the ways back
RetO            = $FFE8
RetI            = $FFEE         ; ends at $FFF3, the last byte before the switches
Reset           = $FFCA
CallSums        = $FF88         ; from bank 0: the end screen's sums, in bank 4,
CallEnd         = $FF8E         ; which go on to the end screen, in bank 6,
RetEnd          = $FF94         ; which leaves for the title
CallShop        = $FF9A         ; from bank 0: the shop's screens, in bank 5
RetShop         = $FFA0
CallOp          = $FFA6         ; from bank 5: the shop's sums, in bank 4
RetOp           = $FFAC
CallT           = $FFB2         ; to the title screen, in bank 3
RetT            = $FFB8         ; and back to start a game
CallS           = $FFBE         ; from bank 0: draw the status strip, in bank 2
RetS            = $FFC4

; NUMDISP_BODY: the number in T0, T1 (tens of dollars, signed) as three
; bytes for a text line, written at address X: sign and thousands, hundreds
; and tens, units. See number_cells in tools/make_tables.py. A macro, so
; the rules' bank and the shop's bank can each have one.
        MAC NUMDISP_BODY
        stx ProdLo
        ldy #0
        lda T1
        bpl .abs
        ldy #11                 ; below zero: the minus sign
        sec
        lda #0
        sbc T0
        sta T0
        lda #0
        sbc T1
        sta T1
.abs    sty AisleCnt
        lda T0                  ; the strip has four digits
        cmp #<10000
        lda T1
        sbc #>10000
        bcc .fits
        lda #<9999
        sta T0
        lda #>9999
        sta T1
.fits   ldx #0
.thou   sec
        lda T0
        sbc #<1000
        tay
        lda T1
        sbc #>1000
        bcc .thouDone
        sta T1
        sty T0
        inx
        bne .thou
.thouDone
        stx M1                  ; thousands
        ldx #0
.hund   sec
        lda T0
        sbc #100
        tay
        lda T1
        sbc #0
        bcc .hundDone
        sta T1
        sty T0
        inx
        bne .hund
.hundDone
        stx M2                  ; hundreds
        ldx #0
        lda T0
.tens   cmp #10
        bcc .tensDone
        sbc #10
        inx
        bne .tens
.tensDone
        stx T0                  ; tens
        tay
        ora T0
        ora M1
        ora M2
        bne .some
        ldy #11                 ; nought is one digit, not "00"
.some   tya
        ldy ProdLo
        sta $0002,y             ; units
        lda M1
        bne .lead
        lda #10                 ; no thousands: a space
.lead   clc
        adc AisleCnt
        sta $0000,y
        lda M2
        asl
        asl
        asl
        asl
        ora T0                  ; hundreds and tens as two digits
        ldx M1
        bne .pair
        ldx M2
        bne .pair
        lda T0                  ; no hundreds either: one digit, or none
        ora #$A0
        cmp #$A0
        bne .pair
        lda #$AA
.pair   sta $0001,y
        rts

        ENDM

        MAC BANK_START
        ORG {1}*$1000
        RORG $F000
        ds 256, 0
        ENDM

        MAC BANK_END
        ORG {1}*$1000+$F88
        RORG $FF88
        lda $FFF8               ; CallSums
        jmp EndSums
        lda $FFFA               ; CallEnd
        jmp EndScreen
        lda $FFF4               ; RetEnd
        jmp ToTitle
        lda $FFF9               ; CallShop
        jmp Shop
        lda $FFF4               ; RetShop
        jmp ShopBack
        lda $FFF8               ; CallOp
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
        jmp CallT               ; the title screen, in bank 2
TBack                           ; a new game: clear all but the choices made
        ldx #KeepFrom-$80-1
        lda #0
.clear  sta $80,x
        dex
        bpl .clear
        lda #>MachineGfx
        ldx #10
.hi     sta MPtr+1,x
        dex
        dex
        bpl .hi
        lda #>AisleGfx
        sta G0+1
        sta G1+1
        sta C0+1
        sta C1+1
        lda ColX
        sta AttX
        jmp CallI               ; set the game up, in bank 1
IBack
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
        lda #COL_FLOOR
        sta COLUBK
        jmp CallS               ; the status strip, in bank 2
SBack
        lda #>MachineGfx        ; give the pointers back to the machines
        sta MPtr+1
        sta MPtr+3
        sta MPtr+5
        sta MPtr+7
        sta MPtr+9
        sta MPtr+11
        sta WSYNC

        FLOOR_ROW 0, COL_ROW0
        FLOOR_ROW 1, COL_ROW1
        FLOOR_ROW 2, COL_ROW2

        lda #$06
        sta COLUBK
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
.going  lda ShopOpen            ; the shop has its own frames, in bank 5
        beq .floor
        jmp CallShop
.floor
        jmp OWait
ShopBack                        ; from the shop, part way through its last frame
        jsr Plan
        jmp OWait
        ALIGN 16                ; keeps the wait inside one page
OWait
        OVERSCAN_END
        jmp MainLoop

; Plan: who draws what on the next frame, and the sound. It runs after
; the picture: the spell before it is kept clear for the child who is
; choosing a machine.
        SUBROUTINE
Plan
        ; ---- the attendant glides to the place the rules put him
        ldx ACol
        lda AttX
        cmp ColX,x
        beq .there
        bcc .right
        sbc #2
        bcs .glide
.right  adc #2
.glide  sta AttX
.there  ldx #$0F                ; broken machines vanish 16 frames in 32
        lda Frame
        and #$10
        beq .steady
        ldx #$8F
.steady stx BlinkAnd
        lda Frame               ; full coin boxes flash the coin sign
        asl
        asl
        and #$20
        sta FullOr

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

        ; ---- who draws what in each aisle
        ldx #2
.plan   ldy KidMask,x
        lda SplitA,y
        sta MaskA               ; what one player can draw
        eor KidMask,x
        sta MaskB               ; what is left over
        cpx AttRow
        bne .twoFree
        ; The attendant has player 0. Player 1 draws everyone else if it
        ; can. If not, it draws part A and part B on alternate frames.
        lda AttX
        sta AX0,x
        lda #0
        sta ANu0,x
        ldy #1
        lda AJob                ; at work: wave the arms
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
        ; No attendant here: player 0 draws part A, player 1 part B.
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
SndLen  .byte 0,  3, 10, 14, 20, 28, 22
SndC    .byte 0,  4,  4, 12, 12,  3,  8
SndF    .byte 0,  9,  6,  8, 14, 10, 18
SndV    .byte 0,  3,  8,  8,  7,  8,  9
SndMode .byte 0,  0,  1,  1,  2,  3,  0

        INCLUDE "gen/tables0.inc"

        BANK_END 0

; ============================== bank 1: the rules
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

; Mod8: A modulo M1 (not zero), answer in A. Uses X and M2. Eight turns,
; however small the divisor: taking it away over and over could need 255.
Mod8
        sta M2
        lda #0
        ldx #8
.div    asl M2
        rol
        bcs .take
        cmp M1
        bcc .keep
.take   sbc M1
.keep   dex
        bne .div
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

RepDown2
        lda Rep
        sec
        sbc #2
        bcs .repOk
        lda #0
.repOk  sta Rep
        rts

; ---- the attendant                                          (_attendant)
        SUBROUTINE
DoAttendant
        lda ABusy
        beq .free
        dec ABusy
        bne .rts
        lda AJob
        beq .rts
        tay                     ; Y = the job just finished
        lda #0
        sta AJob
        ldx AJobSlot
        lda SC_R+MKIND,x
        and #$0F
        cmp #8
        beq .rts                ; the machine has gone
        cpy #1
        bne .empty
        lda SC_R+MKIND,x        ; fixed. Bits 5 and 6 count its repairs:
        and #$7F
        pha
        lsr
        lsr
        lsr
        lsr
        lsr
        and #3
        tay
        lda FixedConds,y        ; each restores less than the last
        sta SC_W+MCOND,x
        pla
        cmp #$60
        bcs .worn               ; three is as far as the count goes
        adc #$20
.worn   sta SC_W+MKIND,x
        lda #SND_FIX
        jsr Sfx
        sec
        lda Cash
        sbc #FIX_COST_T
        sta Cash
        bcs .rts
        dec Cash+1
.rts    rts
.empty  lda SC_R+MBOX,x         ; the coin box into the till
        clc
        adc Cash
        sta Cash
        bcc .noC1
        inc Cash+1
.noC1   lda SC_R+MBOX,x
        clc
        adc Takings
        sta Takings
        bcc .noC2
        inc Takings+1
.noC2   lda #0
        sta SC_W+MBOX,x
        lda #SND_EMPTY
        jmp Sfx
.free   ldx ACol
        beq .move               ; in a passage
        cpx #7
        bcs .move
        lda FireNow
        beq .move
        ldy AttRow
        lda RowBase,y
        clc
        adc ACol
        tax
        dex                     ; X = the place stood under
        lda SC_R+MKIND,x
        and #$0F
        cmp #8
        beq .rts
        lda SC_R+MKIND,x
        bpl .box
        lda #FIX_TICKS
        sta ABusy
        lda #1
        bne .job
.box    lda SC_R+MBOX,x
        beq .rts
        lda #EMPTY_TICKS
        sta ABusy
        lda #2
.job    sta AJob
        stx AJobSlot
        rts
.move   lda StickNow
        cmp #1
        bne .notL
        lda ACol
        beq .rts2
        dec ACol
        bpl .stepped
.notL   cmp #2
        bne .notR
        lda ACol
        cmp #7
        bcs .rts2
        inc ACol
.stepped
        lda #STEP_BUSY
        sta ABusy
.rts2   rts
.notR   cmp #3
        bcc .rts2               ; no push
        ldx ACol                ; up and down only in a passage
        beq .climb
        cpx #7
        bcc .rts2
.climb  cmp #3
        bne .down
        lda AttRow
        beq .rts2
        dec AttRow
        bpl .climbed
.down   lda AttRow
        cmp #2
        bcs .rts2
        inc AttRow
.climbed
        lda #AISLE_BUSY
        sta ABusy
        rts

; ---- the troublemaker                                       (_pest)
        SUBROUTINE
DoPest
        ldx PestSlot
        bmi .rts
        ldy #0                  ; Y = 1 if the attendant is standing there
        lda ACol
        beq .seen
        cmp #7
        bcs .seen
        ldy AttRow
        lda RowBase,y
        ldy #0
        clc
        adc ACol
        sbc #0                  ; carry is clear, so this takes one off
        cmp PestSlot
        bne .seen
        iny
.seen   dec PestTimer
        tya
        bne .leave
        lda SC_R+MCOND,x
        sec
        sbc #PEST_HARM
        bcs .harm
        lda #0
.harm   sta SC_W+MCOND,x
        bne .alive
        lda SC_R+MKIND,x        ; kicked to bits
        ora #$80
        sta SC_W+MKIND,x
        lda #SND_BREAK
        jsr Sfx
        jmp .unseen
.alive  lda PestTimer
        bne .rts
.unseen jsr RepDown2
.leave  lda #0
        sta SC_W+MUSER,x
        lda #$FF
        sta PestSlot
.rts    rts

; ---- a child arrives                                        (_kids, first part)
        SUBROUTINE
Spawn
        ldx #MAX_KIDS-1
        ldy #$FF
.find   lda SC_R+KSTATE,x
        bne .taken
        txa
        tay                     ; ends as the lowest free place
.taken  dex
        bpl .find
        cpy #$FF
        beq .rts                ; full: no random number is drawn
        jsr Rand8
        cmp Rate
        bcs .rts
        jsr Rand8
        and #3
        clc
        adc #3
        sta T0
        jsr Rand8
        and #1
        clc
        adc T0
        sta T0                  ; 3 to 7 quarters
        asl
        asl
        asl
        asl
        ora T0
        sta SC_W+KCOINS,y
        lda #1
        sta SC_W+KSTATE,y
        lda #PATIENCE
        sta SC_W+KTIMER,y
.rts    rts

; ---- one child, X = which                                   (_kids, the loop)
        SUBROUTINE
ProcKid
        stx KidIx
        lda SC_R+KSTATE,x
        bne .live
        rts
.live   cmp #2
        beq .walk
        bcc .wait
        jmp .play
.wait   cpx Chooser
        bne .tickDown
        jsr Choose              ; carry clear: Y = the machine chosen
        ldx KidIx
        bcs .tickDown
        tya
        sta SC_W+KSLOT,x
        lda #2
        sta SC_W+KSTATE,x
        lda WalkTab,y
        sta SC_W+KTIMER,x
        inx
        txa
        sta SC_W+MUSER,y
        rts
.tickDown
        lda SC_R+KTIMER,x
        sec
        sbc #1
        sta SC_W+KTIMER,x
        bne .rts
        jmp Leave
.rts    rts
.walk   lda SC_R+KTIMER,x
        sec
        sbc #1
        sta SC_W+KTIMER,x
        bne .rts
        ldy SC_R+KSLOT,x        ; arrived: pay
        ldx #1
        lda SC_R+MKIND,y
        and #$10
        beq .paid
        inx
.paid   stx T0                  ; the price
        ldx KidIx
        lda SC_R+KCOINS,x
        sec
        sbc T0
        sta SC_W+KCOINS,x
        lda SC_R+MBOX,y
        clc
        adc T0
        sta SC_W+MBOX,y
        lda #3
        sta SC_W+KSTATE,x
        lda #PLAY_TICKS
        sta SC_W+KTIMER,x
        lda #SND_COIN
        jmp Sfx
.play   lda SC_R+KTIMER,x
        sec
        sbc #1
        sta SC_W+KTIMER,x
        bne .rts
        ldy SC_R+KSLOT,x        ; the game is over: wear the machine
        lda SC_R+MKIND,y
        and #$0F
        tax
        lda SC_R+MCOND,y
        sec
        sbc WearTab,x
        bcs .worn
        lda #0
.worn   sta SC_W+MCOND,y
        eor #$FF
        lsr
        lsr
        sta T0                  ; the chance it breaks
        jsr Rand8
        cmp T0
        bcs .holds
        lda SC_R+MKIND,y
        ora #$80
        sta SC_W+MKIND,y
        lda #SND_BREAK
        jsr Sfx
.holds  lda #0
        sta SC_W+MUSER,y
        ldx KidIx
        lda SC_R+KCOINS,x
        and #$0F
        beq Leave
        lda #1
        sta SC_W+KSTATE,x
        lda #PATIENCE
        sta SC_W+KTIMER,x
        rts

; a child goes home, X = which                                (_leave)
Leave
        lda SC_R+KCOINS,x
        and #$0F
        asl
        sta T0                  ; twice what is left
        lda SC_R+KCOINS,x
        lsr
        lsr
        lsr
        lsr
        sta T1                  ; what was brought
        lda T0
        cmp T1
        bcc .happy
        jsr RepDown2
        jmp .gone
.happy  jsr Rand8
        cmp #64
        bcs .gone
        inc Rep
        bne .gone
        dec Rep                 ; stays at 255
.gone   ldx KidIx
        lda #0
        sta SC_W+KSTATE,x
        rts

; ---- which machine? Kid in KidIx. Carry clear and Y = place, or carry set.
;                                                             (_choose)
        SUBROUTINE
Choose
        lda #0
        sta AisleCnt
        sta AisleCnt+1
        sta AisleCnt+2
        sta Total
        ldx #MAX_KIDS-1
.count  lda SC_R+KSTATE,x
        cmp #2
        bcc .notIn
        lda SC_R+KSLOT,x
        tay
        lda RowOf,y
        tay
        lda AisleCnt,y
        clc
        adc #1
        sta AisleCnt,y
.notIn  dex
        bpl .count
        ldx KidIx
        lda SC_R+KCOINS,x
        and #$0F
        sta Coins
        ldx #0
.slot   lda SC_R+MKIND,x
        bmi .zero               ; broken
        tay
        and #$0F
        cmp #8
        beq .zero               ; no machine
        sta KindT
        lda SC_R+MUSER,x
        bne .zero               ; in use
        tya
        and #$10
        beq .cheap
        lda Coins               ; a 50c machine
        cmp #2
        bcc .zero
        lda SC_R+MBOX,x
        cmp #BOX_MAX-1
        bcs .zero
        ldy RowOf,x
        lda AisleCnt,y
        cmp #AISLE_KIDS
        bcs .zero
        ldy KindT
        lda (PullPtr),y
        sec
        sbc #DEAR
        bcs .set
.zero   lda #0
        beq .set
.cheap  lda SC_R+MBOX,x
        cmp #BOX_MAX
        bcs .zero
        ldy RowOf,x
        lda AisleCnt,y
        cmp #AISLE_KIDS
        bcs .zero
        ldy KindT
        lda (PullPtr),y
.set    sta SC_W+WEIGHT,x
        clc
        adc Total
        sta Total
        inx
        cpx #18
        bne .slot
        lda Total
        bne .some
        sec
        rts
.some   sta M1
        jsr Rand8
        jsr Mod8
        ldy #0
.walk   cmp SC_R+WEIGHT,y
        bcc .found
        sbc SC_R+WEIGHT,y
        iny
        bne .walk
.found  clc
        rts

; ---- the clock                                              (end of step)
        SUBROUTINE
TickEnd
        inc Chooser
        lda Chooser
        cmp #MAX_KIDS
        bcc .c
        lda #0
        sta Chooser
.c      inc Tick
        lda Tick
        cmp #TICKS_PER_DAY
        bcc .rts
        lda #0
        sta Tick
        inc Dow
        lda Dow
        cmp #7
        bcc .d
        lda #0
        sta Dow
.d      inc Day
        lda Day
        cmp #DAYS_PER_MONTH
        bcc .due
        lda #0
        sta Day
        jsr MonthEnd
        lda Over
        bne .rts
.due    lda #1
        sta DayDue
.rts    rts

; ---- the month's account                                    (_month_end)
        SUBROUTINE
MonthEnd
        ldx #17
        ldy #0
.count  lda SC_R+MKIND,x
        and #$0F
        cmp #8
        beq .none
        iny
.none   dex
        bpl .count
        sty T0
        ldx Level
        lda LevelBase,x
        clc
        adc Month
        tax
        lda T0
        asl                     ; power, $20 a machine
        clc
        adc RentTab,x
        sta T0
        lda Debt                ; interest: the debt over 64
        asl
        sta T1
        lda Debt+1
        rol
        asl T1
        rol
        clc
        adc T0
        sta T0
        sec
        lda Cash
        sbc T0
        sta Cash
        lda Cash+1
        sbc #0
        sta Cash+1
        bpl .paid
        sec                     ; the till is short: it goes on the debt
        lda Debt
        sbc Cash
        sta Debt
        lda Debt+1
        sbc Cash+1
        sta Debt+1
        lda #0
        sta Cash
        sta Cash+1
        lda #1
        sta Short
.paid   lda #SND_MONTH
        jsr Sfx
        lda Takings
        sta LastTake
        lda Takings+1
        sta LastTake+1
        lda #0
        sta Takings
        sta Takings+1
        ldx Level
        lda CreditLo,x
        cmp Debt
        lda CreditHi,x
        sbc Debt+1
        bcs .open
        lda #1                  ; over the limit: closed
        sta Over
        rts
.open   inc Month
        lda Month
        cmp #MONTHS
        bcc .next
        lda #MONTHS-1
        sta Month
        lda #2                  ; survived
        sta Over
        rts
.next   clc
        lda PullPtr
        adc #8
        sta PullPtr
        bcc .rts
        inc PullPtr+1
.rts    rts

; ---- a new day                                              (_day_start)
        SUBROUTINE
DayStart
        lda #0
        sta T0
        ldx #17
.floor  lda SC_R+MKIND,x        ; each working machine's pull above DRAW_OVER,
        bmi .skip
        and #$10                ; and DEAR less at 50c
        beq .cheap
        lda #<(-DEAR)
.cheap  sta T1
        lda SC_R+MKIND,x
        and #$0F
        cmp #8
        beq .skip
        tay
        lda (PullPtr),y
        clc
        adc T1
        sec
        sbc #DRAW_OVER
        bmi .skip
        clc
        adc T0
        sta T0
.skip   dex
        bpl .floor
        lda T0
        lsr
        clc
        adc #2
        cmp #16
        bcc .att
        lda #16
.att    sta T1                  ; how much the floor attracts, 2 to 16
        ldx Month
        lda DemandTab,x
        ldy Dow
        cpy #5
        bcc .week
        asl                     ; the weekend
.week   sta T0
        ldy Rep                 ; times (name + 128) over 256
        jsr Mul8
        sta M2                  ; high byte
        lda T0
        lsr
        tax
        lda #0
        ror
        clc
        adc ProdLo
        txa
        adc M2
        ldy T1                  ; times the floor over 16
        jsr Mul8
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
        sta Rate
        rts

; the second half of a new day, in its own spell of time: a troublemaker?
NewPest
        lda PestSlot
        bpl .rts
        jsr Rand8
        ldx Level
        cmp PestChance,x
        bcs .rts
        ldx #17
        ldy #0
.count  lda SC_R+MKIND,x
        bmi .not
        and #$0F
        cmp #8
        beq .not
        lda SC_R+MUSER,x
        bne .not
        iny
.not    dex
        bpl .count
        sty M1
        tya
        beq .rts
        jsr Rand8
        jsr Mod8
        tay
        ldx #$FF
.walk   inx
        lda SC_R+MKIND,x
        bmi .walk
        and #$0F
        cmp #8
        beq .walk
        lda SC_R+MUSER,x
        bne .walk
        dey
        bpl .walk
        stx PestSlot
        lda #PEST_TICKS
        sta PestTimer
        lda #$80
        sta SC_W+MUSER,x
        lda #SND_PEST
        jsr Sfx
.rts    rts

; ---- the money as the strip shows it: Cash to DispA, DispB, DispC
        SUBROUTINE
CashDisp
        lda Cash
        sta T0
        lda Cash+1
        sta T1
        ldx #DispA
NumDisp NUMDISP_BODY

; ---- who stands where, for the picture
        SUBROUTINE
BuildMasks
        lda #0
        sta KidMask
        sta KidMask+1
        sta KidMask+2
        ldx #MAX_KIDS-1
.kid    lda SC_R+KSTATE,x
        cmp #3
        bne .next
        ldy SC_R+KSLOT,x
        jsr .add
.next   dex
        bpl .kid
        ldy PestSlot
        bmi .rts
.add    lda ColBit,y
        sta T0
        lda RowOf,y
        tay
        lda KidMask,y
        ora T0
        sta KidMask,y
.rts    rts

; ---- the three ways in from bank 0
        SUBROUTINE
InitGame
        ldx #127
        lda #0
.wipe   sta SC_W,x
        dex
        bpl .wipe
        ldx #17                 ; an empty room,
.fill   lda #8
        ldy TestMode
        cpy #2
        bne .place
        lda StartKinds,x        ; or, for a test, the furnished one
.place  sta SC_W+MKIND,x
        cmp #8
        beq .bare
        lda #255
        sta SC_W+MCOND,x
.bare   dex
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
        lda #128
        sta Rep
        lda #2
        sta AttRow
        lda #$FF
        sta PestSlot
        lda #<PullTab
        sta PullPtr
        lda #>PullTab
        sta PullPtr+1
        jsr DayStart
        jsr NewPest
        jsr CashDisp
        jmp RetI

        SUBROUTINE
VLogic
        lda Over
        bne VEnd
        lda Sub
        bne .v1
        jsr DoAttendant
        jsr DoPest
        jmp VEnd
.v1     cmp #1
        bne .v2
        ldx Chooser
        jsr ProcKid
        jmp VEnd
.v2     cmp #2
        bne .v3
        jsr TickEnd
        jmp VEnd
.v3     lda DayDue
        beq .money
        lda #0
        sta DayDue
        jsr NewPest
.money  jsr CashDisp
VEnd    jmp RetV

        SUBROUTINE
OLogic
        lda Over
        beq .run
.toEnd  jmp OEnd
.run    lda Sub
        bne .o1
        jsr Spawn
        ldx #0
.before cpx Chooser
        bcs .toEnd
        jsr ProcKid
        ldx KidIx
        inx
        bne .before
.o1     cmp #1
        bne .o2
        ldx Chooser
.after  inx
        cpx #MAX_KIDS
        bcs OEnd
        jsr ProcKid
        ldx KidIx
        bpl .after
.o2     cmp #2
        bne .o3
        lda DayDue
        beq OEnd
        jsr DayStart            ; DayDue stays set for NewPest, in V3
        jmp OEnd
.o3     jsr BuildMasks
        ; read the stick for the tick to come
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
        ; Down, under a place, with nothing in hand: the shop. The tick to
        ; come is then played with the stick at rest.
        lda StickNow
        cmp #4
        bne .noShop
        lda ABusy
        bne .noShop
        ldx ACol
        beq .noShop
        cpx #7
        bcs .noShop
        ldy AttRow
        lda RowBase,y
        clc
        adc ACol
        sbc #0                  ; carry is clear, so this takes one off
        sta ShSlot
        lda #1
        sta ShopOpen
        lda #0
        sta StickNow
        sta FireNow
.noShop
        inc TickNo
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
TestMode .byte 0, 1             ; 1: skip the title; 2: and furnish the floor. Then the level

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
        ; The status strip, "JAN81 $ 3500": six cells of two characters.
        ldx Month
        ldy MonOf,x
        lda StMonALo,y
        sta T48Ptr
        lda StMonAHi,y
        sta T48Ptr+1
        lda StMonBLo,y
        sta T48Ptr+2
        lda StMonBHi,y
        sta T48Ptr+3
        ldy YearOf,x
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

; MENUCOL n: bright if menu line n is the one chosen
        MAC MENUCOL
        ldx #$06
        lda ShSel
        cmp #{1}
        bne .dim
        ldx #$1E
.dim    stx T2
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
        ldx #LINE_ARCADE
        jsr TSetLine
        lda #$0E
        sta T2
        TLINE T2, TText48
        TGAP 3
        ; ---- a row of machines, two kinds turn about, changing every two seconds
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
        lda #$3A
        sta COLUP0
        lda #$1A
        sta COLUP1
        ldy #ROW_H-1
.mach   sta WSYNC
        lda (T48Ptr),y
        sta GRP0
        lda (T48Ptr+2),y
        sta GRP1
        dey
        bpl .mach
        sta WSYNC
        iny
        sty GRP0
        sty GRP1
        sty NUSIZ0
        sty NUSIZ1
        lda #$04
        sta COLUBK
        sta HMCLR
        ; ---- and the attendant, walking the aisle below them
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
        TGAP 20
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

; ============================== bank 4: the shop's sums
        BANK_START 4

        SUBROUTINE
NumDisp4 NUMDISP_BODY

; ShopOp. ShAct says what was asked for:
;   1 buy   2 sell   3 change the price   4 borrow   5 repay
;   6 the catalogue's next page   7 the page before   8 the shop has just opened
;   10 nothing, but the screen has changed
; Each is the Python method of the same name. The numbers on screen are
; then worked out again, a few a frame, so no frame runs long:
;   9, 11, 12 are the later steps of that.
        SUBROUTINE
ShopOp
        lda ShAct
        bne .some
        lda ShSel               ; the bar has left sell the arcade: it must be chosen twice again
        cmp #3
        beq .armed
        lda #0
        sta Armed
.armed  jmp RetOp
.some   cmp #13
        bne .notUp
        lda Armed               ; ---- sell the arcade: chosen twice           (sell_up)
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
        beq .jb
        cmp #11
        beq .jc
        cmp #12
        beq .jd
        jmp .info               ; 10
.jb     jmp .infoB
.jc     jmp .infoC
.jd     jmp .infoD
.act    cmp #1
        bne .not1
        ; ---- buy
        lda SC_R+MKIND,x
        and #$0F
        cmp #8
        bne .toInfo             ; the place is taken
        ldy ShKind
        lda Month
        cmp OutTab,y
        bcc .toInfo             ; not out yet
        jsr .cost
        sec
        lda Cash
        sbc T2
        tay
        lda Cash+1
        sbc M1
        bmi .toInfo             ; cannot pay
        sta Cash+1
        sty Cash
        ldy ShKind
        lda Kinds
        ora Bit4,y
        sta Kinds
        tya
        sta SC_W+MKIND,x
        lda #255
        sta SC_W+MCOND,x
        lda #0
        sta SC_W+MBOX,x
        sta SC_W+MUSER,x
        lda #SND_EMPTY
        jsr .sfx
.toInfo jmp .info
.not1   cmp #2
        bne .not2
        ; ---- sell
        lda SC_R+MKIND,x
        and #$0F
        cmp #8
        beq .toInfo
        tay
        lda SC_R+MUSER,x
        bne .toInfo             ; someone is at it
        jsr .resale
        clc
        adc Cash
        sta Cash
        bcc .s1
        inc Cash+1
.s1     lda SC_R+MBOX,x         ; and what is in its coin box
        clc
        adc Cash
        sta Cash
        bcc .s2
        inc Cash+1
.s2     lda #8
        sta SC_W+MKIND,x
        lda #0
        sta SC_W+MCOND,x
        sta SC_W+MBOX,x
        lda #SND_EMPTY
        jsr .sfx
        jmp .info
.not2   cmp #3
        bne .not3
        ; ---- 25c or 50c
        lda SC_R+MKIND,x
        and #$0F
        cmp #8
        beq .toInfo
        lda SC_R+MUSER,x
        bne .toInfo
        lda SC_R+MKIND,x
        eor #$10
        sta SC_W+MKIND,x
        jmp .info
.not3   cmp #4
        bne .not4
        ; ---- borrow $500, or what credit is left
        ldy Level
        sec
        lda Credit4Lo,y
        sbc Debt
        sta T0
        lda Credit4Hi,y
        sbc Debt+1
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
        ; ---- repay $500, or the debt, or the till, whichever is least
        lda Cash+1
        bpl .rCan
        jmp .info               ; nothing in the till
.rCan   lda #50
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
        bcs .info
        dec Cash+1
        jmp .info
.not5   cmp #6
        bne .not6
        ; ---- the next kind that is out, or round to the first
        ldy ShKind
        iny
        cpy #8
        bcs .first
        lda Month
        cmp OutTab,y
        bcs .page
.first  ldy #0
.page   sty ShKind
        jmp .info
.not6   cmp #7
        bne .newest
        ldy ShKind              ; ---- the kind before, or round to the newest
        dey
        bpl .page
.newest ldy #7                  ; ---- the shop opens at the newest kind
.older  lda Month
        cmp OutTab,y
        bcs .page
        dey
        bpl .older

        ; ---- step one: the cash, what kind of screen, and the first number
.info   lda Cash
        sta T0
        lda Cash+1
        sta T1
        ldx #DispA
        jsr NumDisp4
        ldx ShSlot
        lda #0
        sta ShPrice
        sta ShType
        sta ShBroken
        lda SC_R+MKIND,x
        and #$0F
        cmp #8
        bne .machine
        lda ShKind              ; an empty place: the catalogue's page
        sta ShShow
        bpl .first0
.machine
        sta ShShow
        inc ShType
        lda SC_R+MKIND,x
        bpl .works
        inc ShBroken
.works  and #$10
        beq .first0
        inc ShPrice
.first0 lda ShPage
        beq .notBooks
        lda Debt                ; the books: the debt
        sta T0
        lda Debt+1
        jmp .put0
.notBooks
        lda ShType
        bne .coins
        ldy ShShow              ; the shop: what it costs
        jsr .cost
        lda T2
        sta T0
        lda M1
        jmp .put0
.coins  lda SC_R+MBOX,x         ; maintenance: the coins in its box
        sta T0
        lda #0
.put0   sta T1
        ldx #ShNum
        jsr NumDisp4
        lda #9
        sta ShAct
        jmp RetOp

        ; ---- step two
.infoB  lda ShPage
        beq .pullB
        ldx Level               ; the books: this month's rent, and the takings
        lda LevelBase4,x
        clc
        adc Month
        tax
        lda Rent4,x
        sta T0
        lda #0
        sta T1
        ldx #ShNum+3
        jsr NumDisp4
        lda Takings
        sta T0
        lda Takings+1
        sta T1
        ldx #ShNum+6
        jsr NumDisp4
        lda #11
        bne .setAct
.pullB  ldy ShShow              ; its pull this month
        lda (PullPtr),y
        ldx #ShNum+3
        jsr .small
        lda ShType
        bne .condB
        ldy #0                  ; the shop: how many of this kind are on the floor
        ldx #17
.own    lda SC_R+MKIND,x
        and #$0F
        cmp ShShow
        bne .other
        iny
.other  dex
        bpl .own
        tya
        ldx #ShNum+6
        jsr .small
        lda #0
        beq .setAct
.condB  ldx ShSlot              ; maintenance: its condition, 0 to 99,
        lda SC_R+MCOND,x
        sta T0
        lda #100
        sta T1
        lda #0
        ldy #8
.mul    lsr T1
        bcc .mskip
        clc
        adc T0
.mskip  ror
        dey
        bne .mul                ; condition x 100 / 256
        ldx #ShNum+6
        jsr .small
        ldx ShSlot              ; and how many times it has been repaired
        lda SC_R+MKIND,x
        lsr
        lsr
        lsr
        lsr
        lsr
        and #3
        ldx #ShNum+9
        jsr .small
        lda #11
.setAct sta ShAct
        jmp RetOp

        ; ---- step three
.infoC  lda ShPage
        beq .sellC
        lda LastTake            ; the books: last month's takings
        sta T0
        lda LastTake+1
        sta T1
        ldx #ShNum+9
        jsr NumDisp4
        lda #12
        bne .setAct
.sellC  ldx ShSlot              ; maintenance: what it would sell for
        lda SC_R+MKIND,x
        and #$0F
        tay
        jsr .resale
        sta T0
        lda #0
        sta T1
        ldx #ShNum+12
        jsr NumDisp4
        lda #0
        beq .setAct

        ; ---- step four, the books: what the place is worth. The cash, less
        ; the debt, and every machine at its second-hand price with its coins.
.infoD  jsr .sum
        lda M1
        sta T0
        lda M2
        sta T1
        ldx #ShNum+12
        jsr NumDisp4
        lda #0
        jmp .setAct

; M1, M2 = what the arcade is worth, in tens of dollars.
.sum    sec
        lda Cash
        sbc Debt
        sta M1
        lda Cash+1
        sbc Debt+1
        sta M2
        ldy #0
        jsr .raw                ; T0, T1 point at this month's prices
        ldx #17
.worth  lda SC_R+MKIND,x
        and #$0F
        cmp #8
        beq .bare
        tay
        lda (T0),y
        clc
        adc M1
        sta M1
        bcc .w1
        inc M2
.w1     lda SC_R+MBOX,x
        clc
        adc M1
        sta M1
        bcc .bare
        inc M2
.bare   dex
        bpl .worth
        rts

; EndSums: the game is over. Work out the months it lasted, what the place
; is worth and its rank, then go to the end screen.
EndSums
        ldx Month
        inx
        txa
        ldx #ShNum
        jsr .small
        jsr .sum
        ldx Month
        lda YearOf4,x
        clc
        adc #5                  ; closed: ranked by the year
        ldy Over
        cpy #1
        beq .ranked
        lda #0                  ; still open, or sold: by what it is worth
        ldy M2
        bmi .ranked
        ldx #1                  ; not in the red: one rank up for each mark passed
.rank   lda M1
        cmp Rank4Lo-1,x
        lda M2
        sbc Rank4Hi-1,x
        bcc .got
        inx
        cpx #4
        bne .rank
.got    txa
        ldy Over                ; sold: the top rank is for an arcade that lasted the three years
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
        jsr NumDisp4
        jmp CallEnd

; A = what a machine of kind Y sells for this month, in tens of dollars.
.raw    clc
        lda PullPtr
        adc #<(Resale4-Pull4)
        sta T0
        lda PullPtr+1
        adc #>(Resale4-Pull4)
        sta T1
        lda (T0),y
        rts
; A = what the machine at place X, of kind Y, sells for. Half if broken.
.resale jsr .raw
        ldy SC_R+MKIND,x
        bpl .whole
        lsr
.whole  rts
; T2, M1 = what a machine of kind Y costs in the shop: twice that.
.cost   jsr .raw
        asl
        sta T2
        lda #0
        rol
        sta M1
        rts
; A number from 0 to 99, A, as the three bytes at address X, with no dollar sign.
.small  stx ProdLo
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
; Sound A, if the sound is on.
.sfx    ldy SndOff
        bne .quiet
        sta Snd
        lda #$FF
        sta SndT
.quiet  rts

        ; The pull table sits where bank 1 has it, so PullPtr serves here too.
        IF * > PullTab
            ECHO "bank 4: the shop's sums run into the pull table"
            ERR
        ENDIF
        ORG 4*$1000 + (PullTab & $0FFF)
        RORG PullTab
        INCLUDE "gen/tables4.inc"

        BANK_END 4

; ============================== bank 5: the shop's screens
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

; DrawPic: the machine's picture, then its name.
        SUBROUTINE
DrawPic
        lda #LINE_NAME0         ; the machine's picture, then its name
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

; ---- the shop. Pulling down under a place opens it for that place, and
; time stops. Under an empty place it is the shop: a catalogue to buy from.
; Under a machine it is maintenance: sell it, change its price, or have the
; attendant empty or fix it. Both lead to the books, where the loan is.
; Up and down choose a line and fire does it.
        SUBROUTINE
Shop
        lda #0
        sta ShSel
        sta ShClose
        sta ShPage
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
ShIn    OVERSCAN_END            ; see out the floor's last frame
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
        ldy #2                  ; which menu: 0 the shop, 1 maintenance, 2 the books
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
.noDown tya                     ; the catalogue's pages, in the shop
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
        cmp #22
        bne .ask
        lda #1                  ; 22: and do the job, as fire on the floor would
        sta FireNow
.ask    jmp CallOp              ; the sums, in bank 4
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

.shop   lda #$C0
        sta COLUBK
        TGAP 2
        lda #$0E
        sta T2
        ldx #LINE_SHOP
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
        ldx #LAB_PULL
        ldy #ShNum+3
        jsr DrawLab
        ldx #LAB_OWNED
        ldy #ShNum+6
        jsr DrawLab
        TGAP 3
        lda #0
        jsr MenuCol
        ldx #LINE_BUY
        jsr DrawLine
        lda #1
        jsr MenuCol
        ldx #LINE_NEXT
        jsr DrawLine
        lda #2
        jsr MenuCol
        ldx #LINE_BORROW
        jsr DrawLine
        lda #3
        jsr MenuCol
        ldx #LINE_SEEBOOKS
        jsr DrawLine
        lda #4
        jsr MenuCol
        ldx #LINE_BACK
        jsr DrawLine
        jmp ShWait

        SUBROUTINE
Maint   lda #$32
        sta COLUBK
        TGAP 1
        lda #$0E
        sta T2
        ldx #LINE_MAINT
        jsr DrawLine
        jsr DrawPic
        lda #$0A
        sta T2
        ldx #LAB_COINS
        ldy #ShNum
        jsr DrawLab
        ldx #LAB_PULL
        ldy #ShNum+3
        jsr DrawLab
        ldx #LAB_COND
        ldy #ShNum+6
        jsr DrawLab
        ldx #LAB_FIXES
        ldy #ShNum+9
        jsr DrawLab
        TGAP 2
        lda #0
        jsr MenuCol
        ldx #LAB_SELL
        ldy #ShNum+12
        jsr DrawLab
        lda #1
        jsr MenuCol
        lda #LINE_PLAY25
        clc
        adc ShPrice
        tax
        jsr DrawLine
        lda #2
        jsr MenuCol
        ldx #LINE_EMPTY
        lda ShBroken
        beq .box
        ldx #LINE_FIX
.box    jsr SSetLine
        TLINE T2, SText48
        lda #3
        jsr MenuCol
        ldx #LINE_SEEBOOKS
        jsr DrawLine
        lda #4
        jsr MenuCol
        ldx #LINE_BACK
        jsr DrawLine
        jmp ShWait

        SUBROUTINE
Books   lda #$62
        sta COLUBK
        TGAP 6
        lda #$0E
        sta T2
        ldx #LINE_BOOKS
        jsr DrawLine
        TGAP 4
        lda #$0A
        sta T2
        ldx #LAB_CASH
        ldy #DispA
        jsr DrawLab
        ldx #LAB_DEBT
        ldy #ShNum
        jsr DrawLab
        ldx #LAB_RENT
        ldy #ShNum+3
        jsr DrawLab
        ldx #LAB_TAKEN
        ldy #ShNum+6
        jsr DrawLab
        ldx #LAB_LAST
        ldy #ShNum+9
        jsr DrawLab
        ldx #LAB_WORTH
        ldy #ShNum+12
        jsr DrawLab
        TGAP 6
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

MenuLen     .byte 5, 5, 4
MenuBase    .byte 0, 5, 10
MenuActs    .byte 1, 6, 4, 20, 21       ; the shop: buy, next page, borrow, the books, back to work
            .byte 2, 3, 22, 20, 21      ; maintenance: sell, price, empty or fix, the books, back
            .byte 4, 5, 23, 13          ; the books: borrow, repay, go back, sell the arcade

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

; ---- the end screen: still open or closed, how long it lasted, what the
; place is worth, a rank, and a badge for each thing done well. Fire goes
; to the title.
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
        ldx #$C0                ; green for an arcade still open, red for one that closed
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
        ldx #0
        ldy #ShNum
        jsr ELabelNum
        jsr EShow
        ldx #1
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
        ldx #LINE_GOODNAME
        ldy #1
        lda Rep
        cmp #GOOD_NAME
        bcs .b3
        dey
.b3     tya
        jsr EBadge
        ldx #LINE_EVERYKIND
        ldy #1
        lda Kinds
        cmp #ALL_KINDS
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
BANKN   SET 7
        REPEAT 1
        BANK_START BANKN
        BANK_END BANKN
BANKN   SET BANKN+1
        REPEND
