; line.asm: Branch Line.
;
; A 32K cartridge with a Superchip (type F4SC), 262 lines a frame.
;
; The rules are the Python version's, sims/line_model.py, and tools/compare.py
; holds this file to it tick by tick: same order of work, same random numbers.
; Change a rule there first, then here.
;
; A tick is four frames. Each frame has two spells of spare time, one before
; the picture (V) and one after (O), so a tick's work is cut into eight parts:
;
;   V0 the stationmaster        O0 the train on track 1
;   V1 the train on track 2     O1 the train on track 3
;   V2 the train on track 4     O2 the clock: the week, the season's account
;   V3 the money for the strip  O3 read the stick

        PROCESSOR 6502
        INCLUDE "tia.inc"
        INCLUDE "frame.inc"

; ---- Superchip memory: 128 bytes. Write at $F000+n, read at $F080+n.
; Never read the write addresses: a read there writes rubbish. So no INC,
; DEC or shifts on this memory: read, change, write.
SC_W            = $F000
SC_R            = $F080
TKIND           = 0             ; 4: the engine on each track, 0-2, or $FF for none
TFIX            = 4             ; 4: breakdowns behind it, 3 at most
TDWELL          = 8             ; 4: ticks left at the far station
TFAIL           = 12            ; 4: dots until it breaks down; 0: it will not
TACC            = 16            ; 4: the part of a dot it has moved
TGOOD           = 20            ; 4: what it carries, 0-4, or 5 for nothing
TN              = 24            ; 4: wagons loaded
GLUT            = 28            ; 25: place * 5 + good
YARD            = 53            ; 5: wagons of each good at the junction
STOCK           = 58            ; 5: wagons waiting at each far station, by place
MADE            = 63            ; 5: eighths of a wagon, by place
ORDER           = 68            ; 4: what each track's train loads; 5 nothing
KEEP            = 72            ; 5: not 0: the yard keeps this good
WASH            = 77            ; 4: where a track is washed out; 0: it is not
SC_USED         = 81

NO_LOAD         = 5
COL_STRIP       = $0E
COL_STRIP_BK    = $90
COL_PF          = $F0           ; rails, platforms, stations
COL_TRAIN       = $00
COL_MASTER      = $0E
COL_WASH        = $9C

        SEG.U ram
        ORG $80
Frame           ds 1
Sub             ds 1            ; which of the tick's four frames
TickNo          ds 2            ; ticks played
Tick            ds 1            ; 0-63 in the week
Week            ds 1            ; 0-12
Season          ds 1            ; 0-39
Cash            ds 2            ; tens of dollars
Debt            ds 2
Takings         ds 2            ; this season
LastTake        ds 2            ; and last season
Short           ds 1            ; not 0: a season's costs once went on the debt
Broke           ds 1            ; not 0: an engine once broke down on the line
Over            ds 1            ; 0 running, 1 closed, 2 survived
Opened          ds 1            ; tracks open, 1-4
Row             ds 1            ; the stationmaster: which platform,
MX              ds 1            ; and how far along its track
Busy            ds 1
Job             ds 1            ; 0 none, 1 turning a train, 2 service, 3 mending, 4 the track
JobT            ds 1
StickNow        ds 1            ; 0 none, 1 left, 2 right, 3 up, 4 down
FireNow         ds 1
TState          ds 4            ; 0 in, 1 out, 2 at the far station, 3 back; +$80 broken down; $FF no engine
TPos            ds 4
TCond           ds 4
P0X             ds 4            ; for the kernel, by band: where the train is drawn,
P0G             ds 4            ; its picture,
P0Ref           ds 4            ; and which way it faces
P1X             ds 4            ; the stationmaster or a washout
P1G             ds 4
P1C             ds 4
G0              ds 2
G1              ds 2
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
Pair            ds 1            ; place * 5 + good, for a price
PP              ds 2            ; a pointer to a row of prices
Nxt             ds 1
Cnt             ds 1
DispA           ds 1            ; the money as the strip shows it: sign and thousands,
DispB           ds 1            ; hundreds and tens,
DispC           ds 1            ; units (of ten dollars)
KeepFrom                        ; a new game clears everything before this
Rand            ds 2
Level           ds 1            ; 0 easy, 1 normal, 2 hard
SndOff          ds 1
RamEnd
T48_NO_PREP     = 1
        IF RamEnd > $F0
            ECHO "too little room left for the stack"
            ERR
        ENDIF

; ---- the stubs: the same bytes at the same place in every bank
CallV           = $FF40         ; from bank 0: a frame's work before the picture, in bank 1
CallO           = $FF46         ; and after it
CallI           = $FF4C         ; a new game
RetV            = $FF52
RetO            = $FF58
RetI            = $FF5E
CallS           = $FF64         ; the strip, in bank 2
RetS            = $FF6A
Reset           = $FF70
FarPrice        = $FF76         ; from bank 1, as a subroutine: PriceOf, in bank 6

        MAC BANK_START
        ORG {1}*$1000
        RORG $F000
        ds 256, 0
        ENDM

        MAC BANK_END
        ORG {1}*$1000+$F40
        RORG $FF40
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
        lda $FFF6               ; CallS
        jmp Strip
        lda $FFF4               ; RetS
        jmp SBack
        lda $FFF4               ; Reset
        jmp Start
        bit $FFFA               ; FarPrice
        jsr PriceOf
        bit $FFF5
        rts
        ORG {1}*$1000+$FFC
        RORG $FFFC
        .word Reset
        .word Reset
        ENDM

; ---- one track's band of the picture: four lines to place its two
; sprites, then BAND_H lines. {1} = track, {2} = A or B, the playfield's
; shape, {3} = the ground's colour.
;
; The playfield is mirrored. A line stores PF0 and PF1 twice: once for its
; left half and once, after the beam has drawn that, for its right half.
        MAC BAND
        sta WSYNC               ; ---- a black line: everything off
        lda #0
        sta COLUBK
        sta PF0
        sta PF1
        sta PF2
        sta GRP0
        sta GRP1
        lda P0X+{1}
        ldx #0
        jsr PosObject           ; a line: the train
        lda P1X+{1}
        ldx #1
        jsr PosObject           ; a line: the stationmaster, or a washout
        sta WSYNC
        sta HMOVE
        lda P0G+{1}
        sta G0
        lda P1G+{1}
        sta G1
        lda P1C+{1}
        sta COLUP1
        lda P0Ref+{1}
        sta REFP0
        lda #COL_PF
        ldx Opened
        cpx #{1}+1
        bcs .open
        lda #{3}-2              ; a track not yet open: a faint plan of it
.open   sta COLUPF
        lda #{3}
        sta WSYNC
        sta COLUBK              ; the band's top line: bare ground
        ldy #BAND_H-2
        lda (G1),y
        tax
        lda (G0),y
        sta WSYNC
        jmp .line
.line   sta GRP0
        stx GRP1
        lda Pf0L{2},y
        sta PF0                 ; before the beam reaches the picture
        lda Pf1L{2},y
        sta PF1
        lda Pf2{2},y
        sta PF2
        lda Pf0R{2},y
        sta PF0                 ; after dot 15, before dot 144
        lda Pf1R{2},y
        sta PF1                 ; after dot 47, before dot 112
        dey
        bmi .out
        lda (G1),y
        tax
        lda (G0),y
        sta WSYNC
        jmp .line
.out
        IF ((.line) / 256) != ((.out) / 256)
            ECHO "a band's loop crosses a page"
            ERR
        ENDIF
        ENDM

; ============================== bank 0: the picture
        SEG rom
        BANK_START 0

        INCLUDE "pos.inc"

        SUBROUTINE
Start
        COLD_START
        lda #1
        sta Level
NewGame
        ldx #KeepFrom-$80-1
        lda #0
.clear  sta $80,x
        dex
        bpl .clear
        lda #>GfxPage
        sta G0+1
        sta G1+1
        jmp CallI               ; set the game up, in bank 1
IBack
        jsr Plan
MainLoop
        FRAME_START
        inc Frame
        lda SWCHB               ; RESET: a new game
        lsr
        bcs .play
        jmp NewGame
.play   jmp CallV               ; this frame's share of the rules, in bank 1
VBack
        VBLANK_END
        lda #227                ; 191 lines and a little: the picture's length
        sta TIM64T
        lda #1
        sta CTRLPF              ; a mirrored playfield
        jmp CallS               ; the status strip, in bank 2
SBack
        lda #COL_TRAIN
        sta COLUP0
        BAND 0, A, $E4
        BAND 1, A, $D4
        BAND 2, A, $C4
        BAND 3, B, $B4
        sta WSYNC
        lda #0
        sta COLUBK
        sta PF0
        sta PF1
        sta PF2
        sta GRP0
        sta GRP1
        sta REFP0
        jmp Bottom
        ALIGN 32                ; keeps the two waits below inside one page
Bottom
.bottom bit TIMINT
        bpl .bottom
        sta WSYNC
        OVERSCAN_START
        jmp CallO
OBack
        inc Sub                 ; here, not after the wait: the wait ends late in the frame's last line
        lda Sub
        and #3
        sta Sub
        jsr Plan
        jmp OWait
        ALIGN 16                ; keeps the wait inside one page
OWait
        OVERSCAN_END
        jmp MainLoop

; Plan: what each band draws on the next frame.
        SUBROUTINE
Plan
        ldx #3
.band   lda TState,x            ; ---- the train
        cmp #$FF
        beq .none
        and #$80
        beq .show
        lda Frame               ; broken down: it blinks
        and #$10
        beq .show
.none   lda #<BlankGfx
        jmp .setG0
.show   ldy SC_R+TKIND,x
        lda TrainLo,y
.setG0  sta P0G,x
        lda TPos,x
        jsr MapX
        sta P0X,x
        ldy #8                  ; drawn facing left; turned round on the way out
        lda TState,x
        and #3
        cmp #3
        bne .face
        ldy #0
.face   sty P0Ref,x
        ; ---- the stationmaster, a washout, or the two turn about
        lda SC_R+WASH,x
        beq .noWash
        cpx Row
        bne .wash
        lda Frame
        lsr
        bcc .master
.wash   lda SC_R+WASH,x
        jsr MapX
        sta P1X,x
        lda #<WashGfx
        sta P1G,x
        lda #COL_WASH
        bne .setC1
.noWash cpx Row
        beq .master
        lda #<BlankGfx
        sta P1G,x
        jmp .next
.master lda MX
        jsr MapX
        sta P1X,x
        ldy #<Master0
        lda Job                 ; at work: he moves on the spot
        beq .walks
        lda Frame
        and #8
        bne .setM
        beq .alt
.walks  lda MX
        and #4
        beq .setM
.alt    ldy #<Master1
.setM   sty P1G,x
        lda #COL_MASTER
.setC1  sta P1C,x
.next   dex
        bmi .done
        jmp .band
.done   rts

; MapX: a place along track X as a dot on the screen. Uses Y.
MapX
        cpx #0
        bne .plain
        tay
        lda Map0,y
.plain  clc
        adc #X0
        rts

        INCLUDE "gen/tables0.inc"
        IF (GfxEnd - 1) / 256 != GfxPage / 256
            ECHO "the pictures do not fit their page"
            ERR
        ENDIF
        IF <BlankGfx != 0
            ECHO "BlankGfx must start its page"
            ERR
        ENDIF

        BANK_END 0

; ============================== bank 1: the rules
        BANK_START 1

Seed            .word 1         ; tools/compare.py changes these in a copy of the cartridge
TestMode        .byte 0, 1      ; not 0: no title screen; and the level to play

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

; Pay: a running cost of A tens of dollars. What the till cannot
; pay goes on the debt. Keeps X.                              (_pay)
        SUBROUTINE
Pay
        sta T0
        lda #0
        sta T1
PayT                            ; the same, for the sum in T0, T1. C set on return: the till was short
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

; SellOne: one wagon of the good and place in Pair is sold.   (_sell)
; Keeps nothing.
        SUBROUTINE
SellOne
        jsr FarPrice            ; A = the price, in tens
        clc
        adc Cash
        sta Cash
        bcc .c1
        inc Cash+1
.c1     jsr FarPriceA           ; the same price again, for the takings
        clc
        adc Takings
        sta Takings
        bcc .c2
        inc Takings+1
.c2     ldx Pair
        lda SC_R+GLUT,x
        cmp #GLUT_MAX
        bcs .full
        adc #1
        sta SC_W+GLUT,x
.full   rts
FarPriceA
        lda M2                  ; PriceOf leaves its answer here too
        rts

; Unload: the load of the train on track X comes off at the junction: into
; the yard if the good is kept and there is room, to the town if not.
; Keeps X.                                                    (_unload)
        SUBROUTINE
Unload
        stx T2
        lda SC_R+TN,x
        sta Cnt
        beq .empty
.wagon  ldx T2
        ldy SC_R+TGOOD,x
        lda SC_R+KEEP,y
        beq .sell
        lda SC_R+YARD,y
        cmp #STOCK_MAX
        bcs .sell
        adc #1
        sta SC_W+YARD,y
        bne .nextW
.sell   sty Pair                ; the town is place 0
        jsr SellOne
.nextW  dec Cnt
        bne .wagon
.empty  ldx T2
        lda #NO_LOAD
        sta SC_W+TGOOD,x
        lda #0
        sta SC_W+TN,x
        rts

; StartLeg: the train on track X sets off. Keeps X.           (_start_leg)
        SUBROUTINE
StartLeg
        ldy SC_R+TKIND,x
        lda TCond,x
        sec
        sbc Wear,y
        bcs .cond
        lda #0
.cond   sta TCond,x
        lda #0
        sta SC_W+TFAIL,x
        lda TCond,x
        bmi .sound
        asl
        sta T0
        jsr Rand8
        cmp T0
        bcc .sound
        jsr Rand8
        and SpotMask,x
        clc
        adc SpotBase,x
        sta SC_W+TFAIL,x
.sound  rts

; ---- the stationmaster                                      (_master)
        SUBROUTINE
DoMaster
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
        beq .walk
        lda TState,x            ; a broken-down engine within reach?
        cmp #$FF
        beq .tryWash
        and #$80
        beq .tryWash
        lda MX
        sec
        sbc TPos,x
        bcs .d1
        eor #$FF
        adc #1
.d1     cmp #NEAR+1
        bcs .tryWash
        lda #MEND_TICKS
        ldy #3
        bne .start
.tryWash
        lda SC_R+WASH,x         ; a washout within reach?
        beq .tryTurn
        sta T0
        lda MX
        sec
        sbc T0
        bcs .d2
        eor #$FF
        adc #1
.d2     cmp #NEAR+1
        bcs .tryTurn
        lda #WASH_TICKS
        ldy #4
        bne .start
.tryTurn
        lda MX                  ; a train in at this platform?
        bne .walk
        lda TState,x
        bne .walk
        lda SC_R+TN,x
        asl
        asl
        clc
        adc #TURN_TICKS
        ldy #1
.start  sta Busy
        sty Job
        stx JobT
        rts
.walk   lda StickNow
        cmp #1
        bne .notL
        lda MX
        beq .rts
        dec MX
        rts
.notL   cmp #2
        bne .notR
        cpx Opened
        bcs .rts                ; no track here yet
        lda MX
        cmp Length,x
        bcs .rts
        inc MX
        rts
.notR   cmp #3
        bcc .rtsB
        ldy MX
        bne .rtsB
        cmp #4
        beq .down
        dex
        bmi .rtsB
        bpl .moved
.rtsB   rts
.down   inx
        cpx #4
        bcs .rtsB
.moved  stx Row
        lda #ROW_TICKS
        sta Busy
        rts

; Finish: the job is done.                                    (_finish)
        SUBROUTINE
Finish
        ldx JobT
        cmp #4
        bne .not4
        lda #0
        sta SC_W+WASH,x
        lda #WASH_COST
        jmp Pay
.not4   cmp #1
        beq .turn
        pha                     ; a service or a repair: the condition comes back
        ldy SC_R+TFIX,x
        lda FixedConds,y
        sta TCond,x
        pla
        cmp #2
        bne .mend
        lda #SERVICE_COST
        jmp Pay
.mend   cpy #3                  ; each of the first three breakdowns ages it
        bcs .aged
        iny
        tya
        sta SC_W+TFIX,x
.aged   lda TState,x
        and #$7F
        sta TState,x
        lda #MEND_COST
        jmp Pay
.turn   jsr Unload
        ldy SC_R+ORDER,x
        cpy #NO_LOAD
        beq .loaded
        sty T1
        ldy SC_R+TKIND,x
        lda Wagons,y
        ldy T1
        cmp SC_R+YARD,y
        bcc .n
        lda SC_R+YARD,y         ; fewer in the yard than it can pull
.n      sta SC_W+TN,x
        sta T0
        beq .loaded             ; none: it goes out empty
        tya
        sta SC_W+TGOOD,x
        lda SC_R+YARD,y
        sec
        sbc T0
        sta SC_W+YARD,y
.loaded ldy SC_R+TKIND,x
        lda Coal,y
        jsr Pay
        lda #1
        sta TState,x
        jmp StartLeg

; ---- a train: X = its track                                 (_train)
        SUBROUTINE
DoTrain
        lda TState,x
        beq .rts                ; in, at its platform
        bmi .rts                ; broken down, or no engine
        cmp #2
        bne .moving
        jmp .at
.moving
        ldy TPos,x
        cmp #1
        bne .back
        iny
        iny
.back   dey
        sty Nxt
        lda SC_R+WASH,x
        beq .go
        cmp Nxt
        beq .rts                ; the track is out ahead: it waits
.go     ldy SC_R+TKIND,x
        lda SC_R+TACC,x
        clc
        adc Speed,y
        sta SC_W+TACC,x
        bcc .rts
        lda Nxt
        sta TPos,x
        lda SC_R+TFAIL,x
        beq .runs
        sec
        sbc #1
        sta SC_W+TFAIL,x
        bne .runs
        lda TState,x            ; it breaks down here
        ora #$80
        sta TState,x
        lda #1
        sta Broke
.rts    rts
.runs   lda TState,x
        cmp #1
        bne .home
        lda TPos,x
        cmp Length,x
        bne .rts2
        ; ---- at the far station: the load is sold
        stx T2
        lda SC_R+TN,x
        sta Cnt
        beq .sold
        lda PlaceBy5,x          ; the place is the track + 1
        clc
        adc SC_R+TGOOD,x
        sta Pair
.wagon  jsr SellOne
        dec Cnt
        bne .wagon
        ldx T2
.sold   lda #NO_LOAD
        sta SC_W+TGOOD,x
        lda #0
        sta SC_W+TN,x
        lda #2
        sta TState,x
        lda #DWELL
        sta SC_W+TDWELL,x
        rts
.home   lda TPos,x
        bne .rts2
        sta TState,x            ; in
.rts2   rts
.at     lda SC_R+TDWELL,x
        sec
        sbc #1
        sta SC_W+TDWELL,x
        bne .rts2
        ldy SC_R+TKIND,x        ; it loads what the station has, and starts back
        lda Wagons,y
        cmp SC_R+STOCK+1,x
        bcc .n
        lda SC_R+STOCK+1,x
.n      sta SC_W+TN,x
        sta T0
        beq .bare
        txa
        clc
        adc #1
        sta SC_W+TGOOD,x
        lda SC_R+STOCK+1,x
        sec
        sbc T0
        sta SC_W+STOCK+1,x
.bare   lda #3
        sta TState,x
        jmp StartLeg
PlaceBy5
        .byte 5, 10, 15, 20

; ---- the clock                                              (the end of step)
        SUBROUTINE
DoClock
        inc Tick
        lda Tick
        cmp #TICKS_PER_WEEK
        bcc .tick
        lda #0
        sta Tick
        jsr DoWeek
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

; ---- a week                                                 (_week)
        SUBROUTINE
DoWeek
        lda Season
        and #3
        sta T2                  ; the season of the year
        ldx #4
.place  txa
        asl
        asl
        ora T2
        tay
        lda SC_R+MADE,x
        clc
        adc Makes,y
.more   cmp #8
        bcc .made
        sbc #8
        pha
        cpx #0
        bne .far
        lda SC_R+YARD           ; the town's mail goes straight to the yard
        cmp #STOCK_MAX
        bcs .lost
        adc #1
        sta SC_W+YARD
        bcc .lost
.far    lda SC_R+STOCK,x
        cmp #STOCK_MAX
        bcs .lost
        adc #1
        sta SC_W+STOCK,x
.lost   pla
        jmp .more
.made   sta SC_W+MADE,x
        dex
        bpl .place
        ldx #24                 ; every glut eases
.glut   lda SC_R+GLUT,x
        beq .none
        sec
        sbc #1
        sta SC_W+GLUT,x
.none   dex
        bpl .glut
        ; ---- a washout?
        lda Level
        asl
        asl
        ora T2
        tay
        jsr Rand8
        cmp WashChance,y
        bcc .roll
        rts
.roll
        jsr Rand8
        and #3
        tax
        jsr Rand8
        and SpotMask,x
        clc
        adc SpotBase,x
        sta T0
        cpx Opened
        bcs .dry
        lda SC_R+WASH,x
        bne .dry
        lda SC_R+TKIND,x
        cmp #$FF
        beq .wash
        lda TPos,x              ; not under a train
        sec
        sbc T0
        bcs .d
        eor #$FF
        adc #1
.d      cmp #NEAR+1
        bcc .dry
.wash   lda T0
        sta SC_W+WASH,x
.dry    rts

; ---- the season's account                                   (_season_end)
        SUBROUTINE
SeasonEnd
        lda Season
        lsr
        lsr
        ldy Level
        clc
        adc LevelBy10,y
        tay
        lda Dues,y              ; the dues on the junction
        sta T0
        lda #0
        sta T1
        ldx #3                  ; wages for each engine
.wages  lda SC_R+TKIND,x
        cmp #$FF
        beq .noEng
        lda T0
        clc
        adc #WAGES
        sta T0
        bcc .noEng
        inc T1
.noEng  dex
        bpl .wages
        ldy Opened              ; the track
        lda UpkeepSum,y
        clc
        adc T0
        sta T0
        bcc .u
        inc T1
.u      lda Debt+1              ; interest: a thirty-second of the debt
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
        jsr PayT
        bcc .paid
        lda #1
        sta Short
.paid   lda Takings
        sta LastTake
        lda Takings+1
        sta LastTake+1
        lda #0
        sta Takings
        sta Takings+1
        ldy Level               ; over the limit: the bank closes the line
        lda CreditLo,y
        cmp Debt
        lda CreditHi,y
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

; ---- a frame's work before the picture
        SUBROUTINE
VLogic
        lda Over
        bne .done
        lda Sub
        bne .not0
        jsr DoMaster
        jmp .done
.not0   cmp #3
        beq .money
        tax                     ; frame 1: track 2. frame 2: track 4
        lda .which-1,x
        tax
        jsr DoTrain
        jmp .done
.money  lda Cash
        sta T0
        lda Cash+1
        sta T1
        ldx #DispA
        jsr NumDisp
.done   jmp RetV
.which  .byte 1, 3

; ---- and after it
        SUBROUTINE
OLogic
        lda Over
        bne .done
        lda Sub
        cmp #3
        beq .stick
        cmp #2
        beq .clock
        asl                     ; frame 0: track 1. frame 1: track 3
        tax
        jsr DoTrain
        jmp .done
.clock  jsr DoClock
        jmp .done
.stick  ldx #0                  ; read the stick, for the tick to come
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
.done   jmp RetO

; ---- a new game                                             (__init__)
        SUBROUTINE
InitGame
        lda TestMode
        beq .level
        lda TestMode+1
        sta Level
.level  lda Seed
        sta Rand
        lda Seed+1
        sta Rand+1
        ldx #SC_USED-1
        lda #0
.clear  sta SC_W,x
        dex
        bpl .clear
        ldx #3
.track  lda #$FF
        sta TState,x
        sta SC_W+TKIND,x
        lda #NO_LOAD
        sta SC_W+TGOOD,x
        dex
        bpl .track
        ldx #4
.goods  lda YardStart,x
        sta SC_W+YARD,x
        lda StockStart,x
        sta SC_W+STOCK,x
        dex
        bpl .goods
        lda #0                  ; one small engine, in at the first platform
        sta TState
        sta SC_W+TKIND
        lda #255
        sta TCond
        lda #1
        sta Opened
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
        jsr NumDisp
        jmp RetI

        INCLUDE "numdisp.inc"
NumDisp NUMDISP_BODY

        INCLUDE "gen/tables1.inc"

        BANK_END 1

; ============================== bank 2: words and numbers
        BANK_START 2

        INCLUDE "text48.inc"
Text48  TEXT48_BODY

        SUBROUTINE
Strip
        ; "SPR 90 $1000": six cells of two characters.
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
        lda #COL_STRIP_BK
        sta WSYNC
        sta COLUBK              ; three cycles: Text48 must be reached at cycle 11
        lda #COL_STRIP
        jsr Text48
        jmp RetS

        INCLUDE "gen/tables2.inc"

        BANK_END 2

; ============================== banks 3, 4 and 5, empty for now
BANKN   SET 3
        REPEAT 3
        BANK_START BANKN
        BANK_END BANKN
BANKN   SET BANKN+1
        REPEND

; ============================== bank 6: prices
        BANK_START 6

; PriceOf: what the place and good in Pair pay for the next wagon, in tens
; of dollars, in A and in M2. The list price for the season, less a
; sixteenth for each wagon of glut; never less than ten dollars, unless the
; place does not buy the good at all.                         (price)
        SUBROUTINE
PriceOf
        ldy Level
        lda LevelBy25,y
        clc
        adc Pair
        tay
        lda RowLo,y
        sta PP
        lda RowHi,y
        sta PP+1
        ldy Season
        lda (PP),y
        sta M2
        beq .rts
        ldx Pair
        lda #16
        sec
        sbc SC_R+GLUT,x
        tay                     ; sixteenths left: 4 to 16
        lda #0
        sta M1
        clc
.times  adc M2
        bcc .nc
        inc M1
        clc
.nc     dey
        bne .times
        lsr M1
        ror
        lsr M1
        ror
        lsr M1
        ror
        lsr M1
        ror
        bne .some
        lda #1
.some   sta M2
.rts    rts

        INCLUDE "gen/tables6.inc"

        BANK_END 6

; ============================== bank 7, empty for now
        BANK_START 7
        BANK_END 7
