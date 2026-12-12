; arcade.asm: The Arcade.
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
MKIND           = 0             ; 18: kind 0-7, or 8 for none; +16 costs 50c; +128 broken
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
Rep             ds 1            ; the arcade's name
Rate            ds 1            ; chance in 256 a tick that a child arrives
Over            ds 1            ; 0 open, 1 closed, 2 survived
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
KeepFrom                        ; a new game clears everything before this
Rand            ds 2
Level           ds 1            ; 0 easy, 1 normal, 2 hard
SndOff          ds 1
RamEnd
TSel            = Tick          ; the title screen borrows these
TPrev           = Day
TFrames         = TickNo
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
; $FFF4 switches to bank 0 and $FFF5 to bank 1; the instruction after the
; read is then fetched from the new bank, which holds the same jump.
CallV           = $FFD0         ; from bank 0: run the rules' share before the picture
CallO           = $FFD6         ; and after it
CallI           = $FFDC         ; set a game up
RetV            = $FFE2         ; and the ways back
RetO            = $FFE8
RetI            = $FFEE         ; ends at $FFF3, the last byte before the switches
Reset           = $FFCA
CallT           = $FFB2         ; to the title screen, in bank 2
RetT            = $FFB8         ; and back to start a game
CallS           = $FFBE         ; from bank 0: draw the status strip, in bank 2
RetS            = $FFC4

        MAC BANK_START
        ORG {1}*$1000
        RORG $F000
        ds 256, 0
        ENDM

        MAC BANK_END
        ORG {1}*$1000+$FB2
        RORG $FFB2
        lda $FFF6               ; CallT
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
        ; Planned here, for the next frame: the spell before the picture is
        ; kept clear for the child who is choosing a machine.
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

        jmp OWait
        ALIGN 16                ; keeps the wait inside one page
OWait
        OVERSCAN_END
        jmp MainLoop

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
        lda SC_R+MKIND,x        ; fixed
        and #$7F
        sta SC_W+MKIND,x
        lda #FIXED_COND
        sta SC_W+MCOND,x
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
        sbc #4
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
.paid   lda #SND_MONTH
        jsr Sfx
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
.floor  lda SC_R+MKIND,x
        bmi .skip
        and #$0F
        cmp #8
        beq .skip
        tay
        lda (PullPtr),y
        clc
        adc T0
        sta T0
.skip   dex
        bpl .floor
        lda T0
        lsr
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
        ldy #0
        lda Cash
        sta T0
        lda Cash+1
        sta T1
        bpl .abs
        ldy #11                 ; below zero: the minus sign
        sec
        lda #0
        sbc T0
        sta T0
        lda #0
        sbc T1
        sta T1
.abs    sty DispA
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
        sta DispC               ; units
        stx T0                  ; tens
        lda M1
        bne .lead
        lda #10                 ; no thousands: a space
.lead   clc
        adc DispA
        sta DispA
        lda M2
        asl
        asl
        asl
        asl
        ora T0                  ; hundreds and tens as two digits
        ldy M1
        bne .pair
        ldy M2
        bne .pair
        lda T0                  ; no hundreds either: one digit, or none
        ora #$A0
        cmp #$A0
        bne .pair
        lda #$AA
.pair   sta DispB
        rts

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
        ldx #17
.fill   lda StartKinds,x
        sta SC_W+MKIND,x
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
        bne OEnd
        lda Sub
        bne .o1
        jsr Spawn
        ldx #0
.before cpx Chooser
        bcs OEnd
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
TestMode .byte 0, 1             ; not 0: skip the title; then the level

        INCLUDE "gen/tables1.inc"

        BANK_END 1

; ============================== bank 2: words and numbers
        BANK_START 2

        INCLUDE "text48.inc"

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

; SetLine: point the six cells at line X of the words in tables2.inc.
        SUBROUTINE
SetLine
        lda LineHi,x
        sta T48Ptr+1
        sta T48Ptr+3
        sta T48Ptr+5
        sta T48Ptr+7
        sta T48Ptr+9
        sta T48Ptr+11
        lda LineLo,x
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

; ---- the title screen. Up and down choose a line, left and right change
; it, SELECT changes the level, fire starts. It leaves by RetT with Level,
; SndOff and the random seed set.
; TLINE colour-variable: draw the line SetLine has pointed at.
        MAC TLINE
        sta WSYNC
        nop
        lda {1}                 ; three cycles: Text48 must be reached at cycle 11
        jsr Text48
        ENDM

; TGAP n: n blank lines
        MAC TGAP
        ldx #{1}
.gap    sta WSYNC
        dex
        bne .gap
        ENDM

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
        and #$30                ; up or down: the other line
        beq .noLine
        lda TSel
        eor #1
        sta TSel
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
.stay
        VBLANK_END
        lda #227
        sta TIM64T
        lda #$80
        sta COLUBK
        TGAP 24
        ldx #LINE_KEEPERS
        jsr SetLine
        lda TFrames
        lsr
        lsr
        and #$F0
        ora #$0A
        sta T2
        TLINE T2
        TGAP 6
        ldx #LINE_ARCADE
        jsr SetLine
        lda #$0E
        sta T2
        TLINE T2
        TGAP 28
        lda #LINE_EASY
        clc
        adc Level
        tax
        jsr SetLine
        ldx #$06
        lda TSel
        bne .dim1
        ldx #$1E
.dim1   stx T2
        TLINE T2
        TGAP 6
        lda #LINE_SOUND_ON
        clc
        adc SndOff
        tax
        jsr SetLine
        ldx #$06
        lda TSel
        beq .dim2
        ldx #$1E
.dim2   stx T2
        TLINE T2
        TGAP 28
        ldx #LINE_FIRE
        jsr SetLine
        lda TFrames
        and #$20
        beq .lit
        lda #$80                ; the same as the background: unseen
        bne .fireCol
.lit    lda #$0E
.fireCol
        sta T2
        TLINE T2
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

        INCLUDE "gen/tables2.inc"

        BANK_END 2

; ============================== banks 3 to 7, empty for now
BANKN   SET 3
        REPEAT 5
        BANK_START BANKN
        BANK_END BANKN
BANKN   SET BANKN+1
        REPEND
