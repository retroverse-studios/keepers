; line.asm: Junction.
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
Over            ds 1            ; 0 running, 1 closed, 2 survived, 3 sold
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
C1              ds 2            ; the colours of player 1 in a band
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
OfficeOpen      ds 1            ; not 0: the game is stopped and the office is on screen
Snd             ds 1            ; the sound playing
SndT            ds 1            ; frames it has left; $FF = just asked for
SfxNew          ds 1
KeepFrom                        ; a new game clears everything before this
Rand            ds 2
Level           ds 1            ; 0 easy, 1 normal, 2 hard
SndOff          ds 1
Armed           ds 1            ; not 0: sell the line has been chosen once, and waits for a second fire
RamEnd
T48_NO_PREP     = 1
; The office borrows the memory the floor's picture is planned in. Plan
; works it all out again on the way back.
ShNum           = P0X           ; 18: six numbers as a text line shows them, three bytes each
OPage           = P1C           ; 0 the track, 1 the yard, 2 the books
OSel            = P1C+1         ; the menu line chosen
OAct            = P1C+2         ; what to do this frame: see OfficeOp
OPrev           = P1C+3         ; buttons held last frame
OKind           = G0            ; the engine the catalogue shows
OVar            = G1            ; the track's screen: 0 no track yet, 1 no engine, 2 an engine
OClose          = Nxt           ; not 0: back to work
TSel            = Tick          ; the title screen borrows these
TPrev           = Week
TFrames         = TickNo
ERank           = P1C           ; and the end screen these
EFrames         = P1C+1
EPrev           = P1C+2
OverT           = StickNow      ; frames since the game ended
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
CallOffice      = $FF80         ; from bank 0: the office's screens, in bank 5
RetOffice       = $FF86
CallOp          = $FF8C         ; from bank 5: the office's sums, in bank 1
RetOp           = $FF92
CallT           = $FF98         ; the title screen, in bank 3
RetT            = $FF9E
CallSums        = $FFA4         ; from bank 0: the end's sums, in bank 1,
CallEnd         = $FFAA         ; which go on to the end screen, in bank 3,
RetEnd          = $FFB0         ; which leaves for the title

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
        lda $FFF9               ; CallOffice
        jmp Office
        lda $FFF4               ; RetOffice
        jmp OfficeBack
        lda $FFF5               ; CallOp
        jmp OfficeOp
        lda $FFF9               ; RetOp
        jmp OpBack
        lda $FFF7               ; CallT
        jmp Title
        lda $FFF4               ; RetT
        jmp TBack
        lda $FFF5               ; CallSums
        jmp EndSums
        lda $FFF7               ; CallEnd
        jmp EndScreen
        lda $FFF4               ; RetEnd
        jmp ToTitle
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
        jmp .start
        ALIGN 128               ; so that the loop below sits inside one page
.start  sta WSYNC               ; ---- a black line: everything off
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
        sta C1                  ; his colours, line by line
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
.line   sta WSYNC
        sta GRP0
        stx GRP1
        lda Pf0L{2},y
        sta PF0                 ; before the beam reaches the picture
        lda Pf1L{2},y
        sta PF1
        lda (C1),y
        sta COLUP1              ; by dot 16, where a track starts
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
        jmp .line
.out
        IF ((.line) / 256) != ((.out) / 256)
            ECHO "a band's loop crosses a page"
            ERR
        ENDIF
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

; ============================== bank 0: the picture
        SEG rom
        BANK_START 0

        INCLUDE "pos.inc"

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
        FRAME_START             ; its first frame's blank lines are spent setting up
        ldx #KeepFrom-$80-1
        lda #0
.clear  sta $80,x
        dex
        bpl .clear
        lda #>GfxPage
        sta G0+1
        sta G1+1
        lda #>ColPage
        sta C1+1
        jmp CallI               ; set the game up, in bank 1
IBack
        jsr Plan
        jmp VBack
MainLoop
        FRAME_START
        inc Frame
        lda SWCHB               ; RESET: back to the title
        lsr
        bcs .play
        jmp ToTitle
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
        lda Over                ; the game is over: after a moment, the end screen
        beq .going
        inc OverT
        lda OverT
        cmp #150
        bcc .going
        jmp CallSums
.going  lda OfficeOpen          ; the office has its own frames, in bank 5
        beq .floor
        jmp CallOffice
OfficeBack                      ; from the office, part way through its last frame
        jsr Plan
.floor  jmp OWait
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
        lda #<ColWash
        bne .setC1
.noWash cpx Row
        beq .master
        lda #<BlankGfx
        sta P1G,x
        lda #<ColWash           ; any colours: the pointer must stay in its page
        sta P1C,x
        lda #X0
        sta P1X,x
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
        lda #<ColMaster
.setC1  sta P1C,x
.next   dex
        bmi .sound
        jmp .band
.sound  lda SndT                ; ---- the sound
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
        cmp #1
        beq .turn
        pha
        lda #SND_FIX
        jsr Sfx
        pla
        cmp #4
        bne .not4
        lda #0
        sta SC_W+WASH,x
        lda #WASH_COST
        jmp Pay
.not4   pha                     ; a service or a repair: the condition comes back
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
        lda #SND_DEPART
        jsr Sfx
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
        lda #SND_BREAK
        jsr Sfx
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
        lda #SND_SALE
        jsr Sfx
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
        lda #SND_WASH
        jsr Sfx
.dry    rts

; Costs: a season's costs in T0, T1.                         (costs)
        SUBROUTINE
Costs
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
        rts

; ---- the season's account                                   (_season_end)
        SUBROUTINE
SeasonEnd
        lda #SND_SEASON
        jsr Sfx
        jsr Costs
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
        cpx #1                  ; the stick left at the platform end, nothing in hand: the office
        bne .done
        lda MX
        ora Busy
        bne .done
        sta StickNow
        sta FireNow
        lda #1
        sta OfficeOpen
.done   jmp RetO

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
        IFCONST DEMO            ; for the site's picture of a busy line: make demo
        lda #4
        sta Opened
        ldx #3
.demo   lda DemoKind,x
        sta SC_W+TKIND,x
        lda DemoState,x
        sta TState,x
        lda DemoPos,x
        sta TPos,x
        lda #200
        sta TCond,x
        dex
        bpl .demo
        lda #60
        sta SC_W+WASH+2
        lda #1
        sta Row
        lda #40
        sta MX
        lda #2
        sta Season
        ENDIF
        lda Cash
        sta T0
        lda Cash+1
        sta T1
        ldx #DispA
        jsr NumDisp
        jmp RetI
        IFCONST DEMO
DemoKind        .byte 0, 1, 1, 1
DemoState       .byte 1, 3, 1, 1
DemoPos         .byte 40, 70, 59, 96
        ENDIF

        INCLUDE "numdisp.inc"
NumDisp NUMDISP_BODY

; Mul8: A times Y. The answer's high byte in A, low in ProdLo. Uses X.
        SUBROUTINE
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

; Small: A, 0 to 99, as a plain number at X.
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
.put    sta $01,x
        lda #22                 ; no dollar sign
        sta $00,x
        lda #10
        sta $02,x
        rts

; ---- the office's work, one piece a frame. OAct says which:
;   1 change the load      2 service the engine     3 sell the engine
;   4 buy an engine        5 the catalogue's next   6 open the track
;   7 keep or sell a good  8 borrow                 9 repay
;  10 a good is being sold off, four wagons a frame   11 sell the line
;  30 work out the screen's numbers; 31 the rest of the books'
        SUBROUTINE
OfficeOp
        lda OAct
        bne .some
        lda OSel                ; the bar has left sell the line: it must be chosen twice again
        cmp #3
        beq .armed
        lda #0
        sta Armed
.armed  jmp RetOp
.some   cmp #30
        bcc .act
        jmp Numbers
.act    cmp #11
        bne .notUp
        lda Armed               ; ---- sell the line: chosen twice              (sell_up)
        bne .sold
        inc Armed
        jmp OpDone
.sold   lda #3
        sta Over
        lda #1
        sta OClose
        lda #0
        sta OAct
        sta Armed
        jmp RetOp
.notUp  ldx Row
        cmp #1
        bne .n1
        ; ---- the next load, leaving out what the far station makes  (set_order)
        stx T1
        inc T1
        lda SC_R+ORDER,x
.next   clc
        adc #1
        cmp #6
        bcc .ok
        lda #0
.ok     cmp T1
        beq .next
        sta SC_W+ORDER,x
        jmp OpDone
.n1     cmp #2
        bne .n2
        lda TState,x            ; ---- a service: only with the engine in       (service)
        bne .jDone
        lda #SERVICE_TICKS
        sta Busy
        lda #2
        sta Job
        stx JobT
        lda #1
        sta OClose
        lda #0
        sta OAct
        jmp RetOp
.jDone  jmp OpDone
.n2     cmp #3
        bne .n3
        lda TState,x            ; ---- sell the engine: only when it is in      (sell_engine)
        bne .jDone
        jsr Unload
        ldy SC_R+TKIND,x
        lda Resale,y
        clc
        adc Cash
        sta Cash
        bcc .s1
        inc Cash+1
.s1     lda #$FF
        sta TState,x
        sta SC_W+TKIND,x
        jmp OpDone
.n3     cmp #4
        bne .n4
        cpx Opened              ; ---- buy the engine shown                     (buy_engine)
        bcs .jDone
        lda TState,x
        cmp #$FF
        bne .jDone
        ldy OKind
        lda Season
        lsr
        lsr
        cmp EngOut,y
        bcc .jDone
        lda Cash
        cmp EngPriceLo,y
        lda Cash+1
        sbc EngPriceHi,y
        bcc .jDone
        sec
        lda Cash
        sbc EngPriceLo,y
        sta Cash
        lda Cash+1
        sbc EngPriceHi,y
        sta Cash+1
        tya
        sta SC_W+TKIND,x
        lda #0
        sta TState,x
        sta TPos,x
        sta SC_W+TFIX,x
        sta SC_W+TDWELL,x
        sta SC_W+TFAIL,x
        sta SC_W+TACC,x
        sta SC_W+TN,x
        lda #255
        sta TCond,x
        lda #NO_LOAD
        sta SC_W+TGOOD,x
        jmp OpDone
.n4     cmp #5
        bne .n5
        ldy OKind               ; ---- the next engine that is out
.nextK  iny
        cpy #3
        bcc .k
        ldy #0
.k      lda Season
        lsr
        lsr
        cmp EngOut,y
        bcc .nextK
        sty OKind
        jmp OpDone
.n5     cmp #6
        bne .n6
        cpx Opened              ; ---- open this track, if it is the next       (open_track)
        bne .jDone2
        lda Cash
        cmp OpenCostLo,x
        lda Cash+1
        sbc OpenCostHi,x
        bcc .jDone2
        sec
        lda Cash
        sbc OpenCostLo,x
        sta Cash
        lda Cash+1
        sbc OpenCostHi,x
        sta Cash+1
        inc Opened
.jDone2 jmp OpDone
.n6     cmp #7
        bne .n7
        ldy OSel                ; ---- keep a good, or sell it                  (set_keep)
        iny
        lda SC_R+KEEP,y
        eor #1
        sta SC_W+KEEP,y
        bne .jDone2
        lda #10                 ; no longer kept: the yard's stock goes to the town
        sta OAct
        jmp RetOp
.n7     cmp #10
        bne .n10
        lda #4
        sta T1
.off    ldy OSel
        iny
        lda SC_R+YARD,y
        beq .jDone2
        sec
        sbc #1
        sta SC_W+YARD,y
        sty Pair
        jsr SellOne
        dec T1
        bne .off
        jmp RetOp
.n10    cmp #8
        bne .n8
        ldy Level               ; ---- borrow $500, or what the bank will still lend  (borrow)
        sec
        lda CreditLo,y
        sbc Debt
        sta T0
        lda CreditHi,y
        sbc Debt+1
        bcc .jDone2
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
        bcc .jDone2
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
OpDone  lda #30
        sta OAct
        jmp RetOp

; Worth: what the line is worth, in T0, T1.                  (worth)
        SUBROUTINE
Worth
        sec
        lda Cash
        sbc Debt
        sta T0
        lda Cash+1
        sbc Debt+1
        sta T1
        ldx #3
.eng    lda SC_R+TKIND,x
        cmp #$FF
        beq .noEng
        tay
        lda Resale,y
        clc
        adc T0
        sta T0
        bcc .noEng
        inc T1
.noEng  dex
        bpl .eng
        ldy Opened
        lda TrackWorthLo,y
        clc
        adc T0
        sta T0
        lda TrackWorthHi,y
        adc T1
        sta T1
        rts

; EndSums: the game is over. The seasons it lasted, what the line is worth
; and its rank, then on to the end screen.                    (rank)
        SUBROUTINE
EndSums
        ldx Season
        inx
        txa
        ldx #ShNum
        jsr Small
        jsr Worth
        lda Season
        lsr
        lsr
        clc
        adc #5                  ; closed: ranked by the year
        ldy Over
        cpy #1
        beq .ranked
        lda #0                  ; still running: by what it is worth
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
        ldy Over                ; sold: the top rank is for a line that ran the ten years
        cpy #3
        bne .ranked
        cmp #4
        bcc .ranked
        lda #3
.ranked sta ERank
        ldx #ShNum+3
        jsr NumDisp
        jmp CallEnd

; Numbers: the numbers the screen shows.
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
        lda LastTake
        sta T0
        lda LastTake+1
        sta T1
        ldx #ShNum+12
        jsr NumDisp
        jsr Worth
        ldx #ShNum+15
        jsr NumDisp
        jmp .done
.first  lda OPage
        beq .track
        cmp #1
        beq .yard
        ldx #ShNum              ; ---- the books' first three
        jsr NumCash
        lda Debt
        sta T0
        lda Debt+1
        sta T1
        ldx #ShNum+3
        jsr NumDisp
        jsr Costs
        ldx #ShNum+6
        jsr NumDisp
        lda #31
        sta OAct
        jmp RetOp
.yard   lda OSel                ; ---- what the town pays for the good the bar is on
        cmp #4
        bcc .good
        lda #3
.good   clc
        adc #1
        sta Pair
        jsr FarPrice
        ldx #ShNum
        jsr NumA
        jmp .done
.track  ldx Row
        cpx Opened
        bcc .isOpen
        lda #0                  ; ---- no track yet: the till, and what opening it costs
        sta OVar
        lda OpenCostLo,x
        sta T0
        lda OpenCostHi,x
        sta T1
        ldx #ShNum+3
        jsr NumDisp
        ldx #ShNum
        jsr NumCash
        jmp .done
.isOpen lda TState,x
        cmp #$FF
        bne .engine
        lda #1                  ; ---- no engine: the till, and the catalogue
        sta OVar
        ldy OKind
        lda EngPriceLo,y
        sta T0
        lda EngPriceHi,y
        sta T1
        ldx #ShNum+3
        jsr NumDisp
        ldy OKind
        lda Wagons,y
        ldx #ShNum+6
        jsr Small
        ldx #ShNum
        jsr NumCash
        jmp .done
.engine lda #2                  ; ---- an engine: its state, and what its load pays
        sta OVar
        lda TCond,x
        ldy #100
        jsr Mul8                ; condition, as 0 to 99
        ldx #ShNum
        jsr Small
        ldx Row
        lda SC_R+TFIX,x
        ldx #ShNum+3
        jsr Small
        ldx Row
        lda #0
        ldy SC_R+ORDER,x
        cpy #NO_LOAD
        beq .pays
        tya
        clc
        adc PlaceBy5,x
        sta Pair
        jsr FarPrice
.pays   ldx #ShNum+6
        jsr NumA
        ldx Row
        ldy SC_R+TKIND,x
        lda Resale,y
        ldx #ShNum+9
        jsr NumA
.done   lda #0
        sta OAct
        jmp RetOp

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
        ldx Over
        dex
        jsr SetLine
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
        jmp RetS
SetLine SETLINE LineLo, LineHi

        INCLUDE "gen/tables2.inc"

        BANK_END 2

; ============================== bank 3: the title screen and the end screen
        BANK_START 3

TestFlag3       .byte 0         ; not 0: no title screen. tools/compare.py sets it in a copy
TText48 TEXT48_BODY
TSetLine SETLINE TLineLo, TLineHi

        SUBROUTINE
TDrawX  jsr TSetLine
TShow   sta WSYNC
        nop
        lda T2                  ; three cycles: the text must be reached at cycle 11
        jsr TText48
        rts
; TBadge: line X of the words, or thirteen empty lines if A is 0.
TBadge  bne TDrawX
        ldx #13
TGap    sta WSYNC
        dex
        bne TGap
        rts

        ALIGN 16                ; keeps its loop inside one page
TPosObj sec
        sta WSYNC
.div    sbc #15
        bcs .div
        IF ((.div) / 256) != ((.div+4) / 256)
            ECHO "TPosObj's loop crosses a page"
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

; ---- the title screen. Up and down choose a line, left and right change
; it, SELECT changes the level, fire starts. It leaves by RetT with Level,
; SndOff and the random seed set.
        SUBROUTINE
Title
        lda TestFlag3
        beq .show
        jmp RetT
.show   lda #0
        sta TSel
        lda #$FF                ; nothing counts as newly pressed on the way in
        sta TPrev
        jmp TitleLoop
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
.drawn  lda TFrames             ; the engine crosses the screen
        lsr
        and #$7F
        clc
        adc #12
        ldx #0
        jsr TPosObj
        sta WSYNC
        sta HMOVE
        VBLANK_END
        lda #227
        sta TIM64T
        lda #$84
        sta COLUBK
        lda #$00
        sta COLUP0
        lda #8
        sta REFP0
        lda #$F0
        sta COLUPF
        ldx #14
        jsr TGap
        ldy #7
.eng    lda TEng,y
        sta WSYNC
        sta GRP0
        dey
        bpl .eng
        sta WSYNC
        lda #0
        sta GRP0
        sta REFP0
        lda #$FF                ; the rail
        sta PF0
        sta PF1
        sta PF2
        sta WSYNC
        sta WSYNC
        lda #0
        sta PF0
        sta PF1
        sta PF2
        ldx #12
        jsr TGap
        lda #$2A
        sta T2
        ldx #LINE_KEEPERS
        jsr TDrawX
        lda #$0E
        sta T2
        ldx #LINE_BRANCH
        jsr TDrawX
        ldx #18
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
.go     jmp RetT

; ---- the end screen: still open or closed, how long it lasted, what the
; line is worth, a rank, and a badge for each thing done well. Fire goes
; to the title.
        SUBROUTINE
EndScreen
        lda #0
        sta AUDV0
        sta EFrames
        sta OClose
        lda #$FF
        sta EPrev
        jmp EWait
        ALIGN 16                ; keeps the waits inside one page
EWait
        OVERSCAN_END            ; the floor's last frame runs out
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
        sta OClose              ; fire, newly pressed: leave when this frame is done
.stay
        VBLANK_END
        lda #227
        sta TIM64T
        ldx #$C0                ; green for a line still running, red for one that closed
        lda Over
        cmp #1
        bne .bk
        ldx #$40
.bk     stx COLUBK
        ldx #8
        jsr TGap
        lda #$0E
        sta T2
        ldx #LINE_EOPEN
        lda Over
        cmp #2
        beq .head
        ldx #LINE_ESHUT
        bcc .head
        ldx #LINE_ESOLD
.head   jsr TDrawX
        ldx #6
        jsr TGap
        lda #$0A
        sta T2
        ldx #0
        ldy #ShNum
        jsr TLabelNum
        ldx #1
        ldy #ShNum+3
        jsr TLabelNum
        ldx #6
        jsr TGap
        lda #$1E
        sta T2
        lda ERank
        cmp #5
        bcs .gone
        adc #LINE_RANK0
        tax
        jsr TDrawX
        jmp .badges
.gone   ldx #LINE_GONE          ; "GONE IN 18" and the year
        jsr TSetLine
        ldy ERank
        lda TYearLo-5,y
        sta T48Ptr+10
        lda TYearHi-5,y
        sta T48Ptr+11
        jsr TShow
.badges ldx #6
        jsr TGap
        lda #$0C
        sta T2
        ldx #LINE_DEBTFREE
        ldy #1
        lda Debt
        ora Debt+1
        beq .b1
        dey
.b1     tya
        jsr TBadge
        ldx #LINE_NEVERSHORT
        ldy #1
        lda Short
        beq .b2
        dey
.b2     tya
        jsr TBadge
        ldx #LINE_FOURTRACKS
        ldy #1
        lda Opened
        cmp #4
        beq .b3
        dey
.b3     tya
        jsr TBadge
        ldx #LINE_NOBREAK
        ldy #1
        lda Broke
        beq .b4
        dey
.b4     tya
        jsr TBadge
        ldx #6
        jsr TGap
        ldx #LINE_FIRE
        lda EFrames
        and #$20
        jsr TBadge
        jmp EBottom
        ALIGN 32                ; keeps the waits inside one page
EBottom
.bottom bit TIMINT
        bpl .bottom
        sta WSYNC
        OVERSCAN_START
        OVERSCAN_END
        lda OClose
        bne .leave
        jmp EndLoop
.leave  jmp RetEnd

; TLabelNum: label X and the number at Y, as one line.
        SUBROUTINE
TLabelNum
        lda TLabHi,x
        sta T48Ptr+1
        sta T48Ptr+3
        sta T48Ptr+5
        lda TLabLo,x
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
        jmp TShow

        INCLUDE "gen/tables3.inc"

        BANK_END 3

; ============================== bank 4, empty for now
        BANK_START 4
        BANK_END 4

; ============================== bank 5: the office's screens
        BANK_START 5

        INCLUDE "gen/tables5.inc"   ; first, where its pages waste least

SText48 TEXT48_BODY

SSetLine SETLINE SLineLo, SLineHi

; DrawX: line X of the words, in colour T2. Show: the line the cells point at.
        SUBROUTINE
DrawX   jsr SSetLine
Show    sta WSYNC
        nop
        lda T2                  ; three cycles: the text must be reached at cycle 11
        jsr SText48
        rts

; DrawLN: label X and the number at Y, as one line.
        SUBROUTINE
DrawLN
        jsr SetLab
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
        jmp Show

; SetLab: label X in the line's first three cells. Keeps Y.
SetLab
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
        rts

; EngLine: the name of engine A, and "ENGINE".
        SUBROUTINE
EngLine
        clc
        adc #LAB_TANK
        tax
        jsr SetLab
        ldx #LAB_ENGINE
        lda SLabHi,x
        sta T48Ptr+7
        sta T48Ptr+9
        sta T48Ptr+11
        lda SLabLo,x
        sta T48Ptr+6
        clc
        adc #5
        sta T48Ptr+8
        adc #5
        sta T48Ptr+10
        jmp Show

; LoadLine: "LOADS" and the name of good X, or NONE for 5.
        SUBROUTINE
LoadLine
        stx T0
        txa
        asl
        adc T0
        tay
        lda YdLabLo,y
        sta T48Ptr+6
        lda YdLabHi,y
        sta T48Ptr+7
        lda YdLabLo+1,y
        sta T48Ptr+8
        lda YdLabHi+1,y
        sta T48Ptr+9
        lda YdLabLo+2,y
        sta T48Ptr+10
        lda YdLabHi+2,y
        sta T48Ptr+11
        ldx #LAB_LOADS
        jsr SetLab
        jmp Show

; YardLine: good X as the yard shows it: its name, how many wagons, and
; whether it is kept or sold.
        SUBROUTINE
YardLine
        stx T0
        txa
        asl
        adc T0
        tay
        lda YdLabLo,y
        sta T48Ptr
        lda YdLabHi,y
        sta T48Ptr+1
        lda YdLabLo+1,y
        sta T48Ptr+2
        lda YdLabHi+1,y
        sta T48Ptr+3
        lda YdLabLo+2,y
        sta T48Ptr+4
        lda YdLabHi+2,y
        sta T48Ptr+5
        ldy SC_R+YARD,x
        lda YdCntLo,y
        sta T48Ptr+6
        lda YdCntHi,y
        sta T48Ptr+7
        ldy #4                  ; mail is neither kept nor sold
        cpx #0
        beq .word
        ldy #2
        lda SC_R+KEEP,x
        beq .word
        ldy #0
.word   lda YdWordLo,y
        sta T48Ptr+8
        lda YdWordHi,y
        sta T48Ptr+9
        lda YdWordLo+1,y
        sta T48Ptr+10
        lda YdWordHi+1,y
        sta T48Ptr+11
        jmp Show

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
        jsr DrawX
        ENDM
; NUM label, slot: a label and the number in slot `slot`
        MAC NUM
        ldx #{1}
        ldy #ShNum+{2}*3
        jsr DrawLN
        ENDM

; ---- the office. Entered from the floor, late in a frame.
        SUBROUTINE
Office
        lda #0
        sta OPage
        sta OSel
        sta OKind
        sta OClose
        sta AUDV0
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
        jmp CallOp              ; a sum is in hand: no buttons until it is done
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
        ldx OPage
        ldy MenuLen,x
        lsr
        bcs .fire
        and #$18                ; now bit 3 up, bit 4 down
        beq .op
        and #$08
        bne .up
        inc OSel
        cpy OSel
        bne .moved
        lda #0
        sta OSel
        beq .moved
.up     dec OSel
        bpl .moved
        dey
        sty OSel
.moved  cpx #1                  ; in the yard the price shown follows the bar
        bne .op
        lda #30
        sta OAct
.op     jmp CallOp
.fire   lda PageBase,x          ; which action: by screen and line
        cpx #0
        bne .base
        lda OVar
        asl
        asl
        adc OVar
.base   clc
        adc OSel
        tax
        lda Acts,x
        cmp #20
        bcs .screen
        sta OAct
        jmp CallOp
.screen cmp #23
        bne .page
        lda #1
        sta OClose
        jmp CallOp
.page   sec
        sbc #19                 ; 20 the yard, 21 the books, 22 back to the track
        cmp #3
        bne .set
        lda #0
.set    sta OPage
        lda #0
        sta OSel
        lda #30
        sta OAct
        jmp CallOp
MenuLen .byte 5, 6, 4
PageBase .byte 0, 15, 21
Acts    .byte 6, 8, 21, 20, 23          ; no track yet
        .byte 4, 5, 8, 20, 23           ; no engine
        .byte 1, 2, 3, 20, 23           ; an engine
        .byte 7, 7, 7, 7, 21, 22        ; the yard
        .byte 8, 9, 22, 11              ; the books
PageCol .byte $F2, $B2, $62

        ALIGN 8                 ; keeps the wait inside one page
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
        beq .track
        cmp #1
        bne .books
        jmp DrawYard
.books  jmp DrawBooks
.track  lda Row                 ; the track's name
        clc
        adc #LINE_NAME0
        tax
        jsr DrawX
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

; ---- no track yet
Draw0
        NUM LAB_CASH, 0
        NUM LAB_COST, 1
        ldx #6
        jsr Gap
        lda #0
        jsr MenuCol
        ldx #LINE_OPEN
        lda Row
        cmp Opened
        beq .next
        ldx #LINE_NOTYET        ; tracks open in order
.next   jsr DrawX
        MENU 1, LINE_BORROW
        MENU 2, LINE_BOOKS
        jmp TrackEnd

; ---- no engine: the catalogue
Draw1
        NUM LAB_CASH, 0
        ldx #3
        jsr Gap
        lda OKind
        jsr EngLine
        NUM LAB_COST, 1
        NUM LAB_WAGONS, 2
        ldx #6
        jsr Gap
        MENU 0, LINE_BUY
        MENU 1, LINE_NEXT
        MENU 2, LINE_BORROW
        jmp TrackEnd

; ---- an engine
Draw2
        ldx Row
        lda SC_R+TKIND,x
        jsr EngLine
        NUM LAB_COND, 0
        NUM LAB_FIXES, 1
        ldx Row
        lda SC_R+ORDER,x
        tax
        jsr LoadLine
        NUM LAB_PAYS, 2
        ldx #6
        jsr Gap
        MENU 0, LINE_CHANGE
        MENU 1, LINE_SERVICE
        lda #2
        jsr MenuCol
        NUM LAB_SELL, 3
TrackEnd
        MENU 3, LINE_YARD
        MENU 4, LINE_BACK
        jmp OBottom

; ---- the yard
DrawYard
        ldx #LINE_YARD
        jsr DrawX
        ldx #3
        jsr Gap
        lda #$0A
        sta T2
        ldx #0
        jsr YardLine
        lda #0
        jsr MenuCol
        ldx #1
        jsr YardLine
        lda #1
        jsr MenuCol
        ldx #2
        jsr YardLine
        lda #2
        jsr MenuCol
        ldx #3
        jsr YardLine
        lda #3
        jsr MenuCol
        ldx #4
        jsr YardLine
        ldx #3
        jsr Gap
        lda #$0A
        sta T2
        NUM LAB_TOWN, 0
        ldx #6
        jsr Gap
        MENU 4, LINE_BOOKS
        MENU 5, LINE_GOBACK
        jmp OBottom

; ---- the books
DrawBooks
        ldx #8
        jsr Gap
        lda #$0A
        sta T2
        NUM LAB_CASH, 0
        NUM LAB_DEBT, 1
        NUM LAB_COST, 2
        NUM LAB_TAKEN, 3
        NUM LAB_LAST, 4
        NUM LAB_WORTH, 5
        ldx #6
        jsr Gap
        MENU 0, LINE_BORROW
        MENU 1, LINE_REPAY
        MENU 2, LINE_GOBACK
        lda #3
        jsr MenuCol
        lda Armed               ; chosen once: it asks, in another colour, to be chosen again
        beq .unsure
        lda #$3A
        sta T2
.unsure ldx #LINE_SELLUP
        jsr DrawX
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
        sta OfficeOpen
        jmp RetOffice

        BANK_END 5

; ============================== bank 6: prices
        BANK_START 6

; PriceOf: what the place and good in Pair pay for the next wagon, in tens
; of dollars, in A and in M2. The list price for the season, less a
; sixteenth for each wagon of glut; never less than ten dollars, unless the
; place does not buy the good at all. Both steps are tables: a train's
; whole load is sold in one spell of spare time.                         (price)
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
        ldy SC_R+GLUT,x         ; the glut's row of a table, read by the list price
        lda GRowLo,y
        sta PP
        lda GRowHi,y
        sta PP+1
        ldy M2
        lda (PP),y
        sta M2
.rts    rts

        INCLUDE "gen/tables6.inc"

        BANK_END 6

; ============================== bank 7, empty for now
        BANK_START 7
        BANK_END 7
