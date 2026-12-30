; line.asm: Junction.
;
; A 32K cartridge with RAM of its own (type 3E), 262 lines a frame.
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
;   V2 the train on track 4     O2 the clock, and the week
;   V3 the season's account,    O3 read the stick
;      the money for the strip
;
; The cartridge's 32K is sixteen slices of 2K. The last is always at $F800.
; One of the others, or one of 32 RAM banks of 1K, is in the window below it, at
; $F000: write a slice's number to $3F, or a RAM bank's to $3E. The RAM is read
; at $F000 and written at $F400. So code that works on the RAM directly has to
; be in the last slice, or go through one of its small routines (RdAt, WrAt).

        PROCESSOR 6502
        INCLUDE "tia.inc"
        INCLUDE "frame.inc"
T48_NO_PREP     = 1             ; the words here set the six pointers themselves
        INCLUDE "text48.inc"
        INCLUDE "numdisp.inc"

SL_FLOOR        = 0             ; the line's picture, and the sound
SL_RULES        = 1             ; the rules of a tick, and the season's account
SL_STRIP        = 2             ; the status strip
SL_TITLE        = 3
SL_PAGES        = 4             ; the office's screens, and the end screen
SL_LABELS       = 5             ; labels and numbers,
SL_WORDS        = 6             ; and lines of words, for those
SL_PRICES       = 7             ; what each place pays,
SL_GLUT         = 8             ; and what the glut takes off it
SL_SUMS         = 9             ; the office's sums, the end screen's, and a new game
SL_CODE         = 10            ; the report's QR code: its screen and its squares (shared/qr/code.inc),
SL_PACK         = 11            ; what it says (pack.inc),
SL_MESS         = 12            ; and that as the code's message (shared/qr/message.inc)
SL_FIXED        = 15            ; the last

RAM_LINE        = 0             ; the RAM bank with the line, and what has been counted
RAM_QR          = 1             ; the QR code's letters and message,
RAM_PIC         = 2             ; and its squares

; ---- RAM bank RAM_LINE. Never read the write addresses: a read there writes
; rubbish. So no INC, DEC or shifts on this memory: read, change, write.
SC_R            = $F000
SC_W            = $F400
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
; what the report needs: tools/report.py keeps the same (Recorded). Sums of money are in tens of dollars
N_SOLD          = 81            ; 25: what was sold, by place * 5 + good: the low bytes, and 25 high ones
N_DEAR          = 131           ; 5: what the glut took off, by place, and 5 high bytes
N_WAG           = 141           ; 5: wagons sold, by good, and 5 high bytes
N_OPEN          = 151           ; 4: the season each track was opened in, 1 to 40, or 0
N_NEW           = 155           ; 3: engines bought, by kind,
N_PART          = 158           ; 3: and sold
N_COAL          = 161           ; 2: the coal burned
N_SERV          = 163           ; 2: services
N_MEND          = 165           ; breakdowns mended,
N_CLEAR         = 166           ; and washouts
N_TRIPS         = 167           ; 4: by track
N_WAIT          = 171           ; 4: weeks stood at the platform, by track, and 4 high bytes,
N_STUCK         = 179           ; 4: and out on the line
N_PW            = 183           ; 4: and the ticks of the next week of the first,
N_PS            = 187           ; 4: and of the second
N_YB            = 191           ; 10: by year: breakdowns,
N_YW            = 201           ; 10: washouts mended,
N_YS            = 211           ; 10: weeks engines stood at the platforms
V_SHORTS        = 221           ; seasons the till could not pay in full,
V_FIRST         = 222           ; and the first of them, 1 to 40, or 0
; and in its second page
TAKES           = 0             ; 80: each season's takings, 40 low bytes and 40 high
FLEET           = 80            ; 40: the engines as each season ended: two bits a track, 0 for none, or the kind and 1
BOOKS           = 120           ; 40: as each year ended: the cash, 10 low bytes and 10 high, and the debt, the same

NO_LOAD         = 5
COL_STRIP       = $0E
COL_STRIP_BK    = $90
COL_PF          = $F0           ; rails, platforms, stations
COL_TRAIN       = $00
COL_MASTER      = $0E
COL_WASH        = $9C

        SEG.U ram
        ORG $80
; The report's code is made and shown in the first part, up to KeepEnd: see code_zp.inc
Frame           ds 1
Sub             ds 1            ; which of the tick's four frames
TickNo          ds 2            ; ticks played
Tick            ds 1            ; 0-63 in the week
Week            ds 1            ; 0-12; 13 until the season's account is done
LastTake        ds 2            ; last season's takings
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
KeepEnd
Season          ds 1            ; 0-39
Cash            ds 2            ; tens of dollars
Debt            ds 2
Takings         ds 2            ; this season
Short           ds 1            ; not 0: a season's costs once went on the debt
Broke           ds 1            ; not 0: an engine once broke down on the line
Over            ds 1            ; 0 running, 1 closed, 2 survived, 3 sold
Opened          ds 1            ; tracks open, 1-4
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
curslice        ds 1            ; the slice in the window: what a call to the last slice goes back to
RamEnd
rp              = PP            ; where RamRd and RamWr look
AtX             = T48Tmp        ; RdAt's and WrAt's
AtA             = T48Line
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

; RD n: A = byte n + X of the line's RAM. WR n: A to it. Both keep X, and WR
; keeps A; Y is lost, and the flags are A's.
        MAC RD
        lda #{1}
        jsr RdAt
        ENDM
        MAC WR
        ldy #{1}
        jsr WrAt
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

Floor                           ; from the strip, part way through its last line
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

; PlanSound: the sound of the next frame.
        SUBROUTINE
PlanSound
        lda SndT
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

; ============================== slice 1: the rules
        SLICE_START SL_RULES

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

; StartLeg: the train on track X sets off. Keeps X.           (_start_leg)
        SUBROUTINE
StartLeg
        RD TKIND
        tay
        lda TCond,x
        sec
        sbc Wear,y
        bcs .cond
        lda #0
.cond   sta TCond,x
        lda #0
        WR TFAIL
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
        WR TFAIL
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
        RD WASH         ; a washout within reach?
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
        RD TN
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

; Finish: the job is done: A = which.                         (_finish)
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
        WR WASH
        ldx #N_CLEAR
        jsr IncF
        lda #N_YW
        jsr IncYr
        lda #WASH_COST
        jmp Pay
.not4   pha                     ; a service or a repair: the condition comes back
        RD TFIX
        tay
        lda FixedConds,y
        sta TCond,x
        pla
        cmp #2
        bne .mend
        lda #1
        ldx #N_SERV
        ldy #N_SERV+1
        jsr AddW
        lda #SERVICE_COST
        jmp Pay
.mend   cpy #3                  ; each of the first three breakdowns ages it
        bcs .aged
        iny
        tya
        WR TFIX
.aged   lda TState,x
        and #$7F
        sta TState,x
        ldx #N_MEND
        jsr IncF
        lda #MEND_COST
        jmp Pay
.turn   jsr Unload
        RD ORDER
        cmp #NO_LOAD
        beq .loaded
        sta T1
        RD TKIND
        tay
        lda Wagons,y
        sta T0
        ldx T1
        RD YARD
        cmp T0
        bcs .n
        sta T0                  ; fewer in the yard than it can pull
.n      sec
        sbc T0
        WR YARD
        ldx JobT
        lda T0
        WR TN
        beq .loaded             ; none: it goes out empty
        lda T1
        WR TGOOD
.loaded RD TKIND
        tay
        lda Coal,y
        pha
        ldx #N_COAL
        ldy #N_COAL+1
        jsr AddW
        lda JobT
        clc
        adc #N_TRIPS
        tax
        jsr IncF
        pla
        jsr Pay
        ldx JobT
        lda #1
        sta TState,x
        lda #SND_DEPART
        jsr Sfx
        jmp StartLeg

; NoTrain: is the engine on track X standing, now that its part of the tick is done? Each
; track counts the ticks at its platform, and those stopped out on the line; 64 are a week.
        SUBROUTINE
NoTrain
        lda TState,x
        cmp #$FF
        beq .rts                ; no engine
        tay
        beq .in
        bmi .stuck              ; broken down
        cmp #2
        beq .rts                ; at the far station
        RD WASH
        beq .rts
        ldy TPos,x              ; is it the washout it comes to next?
        sty T0
        sec
        sbc T0
        ldy TState,x
        cpy #1
        bne .back
        cmp #1
        beq .stuck
.rts    rts
.back   cmp #$FF
        bne .rts
.stuck  lda #N_PS
        jsr .tick
        bne .rts
        txa
        clc
        adc #N_STUCK
        tax
        jmp IncF
.in     lda #N_PW
        jsr .tick
        bne .rts
        lda #N_YS
        stx T2
        jsr IncYr
        lda T2
        clc
        adc #N_WAIT
        tax
        adc #4                  ; carry is clear
        tay
        lda #1
        jmp AddW
.tick   sta T0                  ; one more tick; the zero flag set, and nought there, at 64
        jsr RdAt
        clc
        adc #1
        and #TICKS_PER_WEEK-1
        ldy T0
        jmp WrAt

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
        inc Week                ; if that is a season's thirteen, its account comes next frame
.tick   inc TickNo
        bne .rts
        inc TickNo+1
.rts    rts

; ---- a week: what is made and the gluts are in the last slice (WeekGoods). Then
; a washout?                                                  (_week)
        SUBROUTINE
DoWeek
        lda Season
        and #3
        sta T2                  ; the season of the year
        jsr WeekGoods
        lda Level
        asl
        asl
        ora T2
        tay
        jsr Rand8
        cmp WashChance,y
        bcs .dry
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
        RD WASH
        bne .dry
        RD TKIND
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
        WR WASH
        lda #SND_WASH
        jsr Sfx
.dry    rts

; ---- the season's account                                   (_season_end)
        SUBROUTINE
SeasonEnd
        lda #0
        sta Week
        lda #SND_SEASON
        jsr Sfx
        jsr FarCosts
        jsr PayT
        bcc .paid
        lda #1
        sta Short
        ldx #V_SHORTS           ; for the report: how many, and the first
        jsr IncF
        ldx #0
        RD V_FIRST
        bne .paid
        lda Season
        clc
        adc #1
        WR V_FIRST
.paid   lda Takings
        sta LastTake
        lda Takings+1
        sta LastTake+1
        jsr NoSeason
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

        INCLUDE "notes.inc"

; ReadStick: for the tick to come.
        SUBROUTINE
ReadStick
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
.done   rts

        SLICE_END SL_RULES

; ============================== slice 2: the strip
        SLICE_START SL_STRIP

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
        rts
SetLine SETLINE LineLo, LineHi
        rts

        INCLUDE "gen/tables2.inc"

        SLICE_END SL_STRIP

; ============================== slice 3: the title screen
        SLICE_START SL_TITLE

TestFlag3       .byte 0         ; not 0: no title screen. tools/compare.py sets it in a copy

; TBadge: line X of the words, or thirteen empty lines if A is 0.
        SUBROUTINE
TBadge  beq .none
        jmp ShLine
.none   ldx #13
TGap    sta WSYNC
        dex
        bne TGap
        rts

; ---- the title screen. Up and down choose a line, left and right change
; it, SELECT changes the level, fire starts. It goes on to TBack with Level,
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
.drawn  lda TFrames             ; the engine crosses the screen
        lsr
        and #$7F
        clc
        adc #12
        ldx #0
        jsr PosObject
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
        jsr ShLine
        lda #$0E
        sta T2
        ldx #LINE_BRANCH
        jsr ShLine
        ldx #18
        jsr TGap
        lda #0
        jsr .pick
        lda Level
        clc
        adc #LINE_EASY
        tax
        jsr ShLine
        lda #1
        jsr .pick
        lda SndOff
        clc
        adc #LINE_SOUNDON
        tax
        jsr ShLine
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

; ============================== slice 4: the office's screens, and the end screen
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
.op     jmp OpGo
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
        jmp OpGo
.screen cmp #23
        bne .page
        lda #1
        sta OClose
        jmp OpGo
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
        jmp OpGo
MenuLen .byte 5, 6, 4
PageBase .byte 0, 15, 21
Acts    .byte 6, 8, 21, 20, 23          ; no track yet
        .byte 4, 5, 8, 20, 23           ; no engine
        .byte 1, 2, 3, 20, 23           ; an engine
        .byte 7, 7, 7, 7, 21, 22        ; the yard
        .byte 8, 9, 22, 11              ; the books
PageCol .byte $F2, $B2, $62
OpGo    jsr DoOp
        jmp OpBack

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
        jsr ShLine
        lda OVar
        cmp #2
        bne .gap
        ldx Row                 ; the engine: read here, in place of an empty line
        RD TKIND
        sta Cnt
        ldx #2
        .byte $2C               ; (skips the next instruction)
.gap    ldx #3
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
.next   jsr ShLine
        MENU 1, LINE_BORROW
        MENU 2, LINE_BOOKS
        jmp TrackEnd

; ---- no engine: the catalogue
Draw1
        NUM LAB_CASH, 0
        ldx #3
        jsr Gap
        lda OKind
        jsr ShEng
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
        lda Cnt
        jsr ShEng
        NUM LAB_COND, 0
        NUM LAB_FIXES, 1
        ldx Row
        RD ORDER
        tax
        jsr ShLoad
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
        jsr ShLine
        ldx #3
        jsr Gap
        lda #$0A
        sta T2
        ldx #0
        jsr ShYard
        lda #0
        jsr MenuCol
        ldx #1
        jsr ShYard
        lda #1
        jsr MenuCol
        ldx #2
        jsr ShYard
        lda #2
        jsr MenuCol
        ldx #3
        jsr ShYard
        lda #3
        jsr MenuCol
        ldx #4
        jsr ShYard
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
        jsr ShLine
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
        jmp OfficeBack

; ---- the end screen: still open or closed, how long it lasted, what the
; line is worth, a rank, and a badge for each thing done well. Then a menu:
; the report's QR code, or back to the title. Up and down choose, fire goes.
        SUBROUTINE
EndScreen
        lda #0
        sta AUDV0
        sta ESel
        lda #$FF                ; nothing counts as newly pressed on the way in
        sta EPrev
        jmp EnIn
        ALIGN 16                ; keeps the wait inside one page
EnIn    OVERSCAN_END            ; the floor's last frame runs out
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
        ldx #$C0                ; green for a line still running, red for one that closed
        lda Over
        cmp #1
        bne .bk
        ldx #$40
.bk     stx COLUBK
        ldx #8
        jsr Gap
        lda #$0E
        sta T2
        lda Over                ; closed, still open, or sold
        clc
        adc #LINE_ESHUT-1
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
        lda ERank               ; 0 to 4 a rank, and from 5 the year it closed
        clc
        adc #LINE_RANK0
        tax
        jsr ShLine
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
        ldx #LINE_FOURTRACKS
        ldy #1
        lda Opened
        cmp #4
        beq .b3
        dey
.b3     tya
        jsr EBadge
        ldx #LINE_NOBREAK
        ldy #1
        lda Broke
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
        IF LINE_GONE0 != LINE_RANK0+5 || LINE_EOPEN != LINE_ESHUT+1 || LINE_ESOLD != LINE_ESHUT+2
            ECHO "the end screen's lines are not in the order it counts on"
            ERR
        ENDIF

; EBadge: line X of the words, in colour T2, or thirteen empty lines if A is 0.
        SUBROUTINE
EBadge  bne .draw
        ldx #13
        jmp Gap
.draw   jmp ShLine

        SLICE_END SL_PAGES

; ============================== slice 5: labels and numbers
        SLICE_START SL_LABELS

        INCLUDE "gen/tables5.inc"   ; first, where its pages waste least

; DrawLab: label X and the number at Y, as one line.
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
Show    sta WSYNC               ; the line the cells point at, in colour T2
        lda T2
        bit T2
        nop
        jmp Text48              ; reached at cycle 11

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

; YardLine: good X as the yard shows it: its name, how many wagons (Y), and
; whether it is kept or sold (T1).
        SUBROUTINE
YardLine
        lda YdCntLo,y
        sta T48Ptr+6
        lda YdCntHi,y
        sta T48Ptr+7
        ldy YdThree,x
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
        ldy #4                  ; mail is neither kept nor sold
        cpx #0
        beq .word
        ldy #2
        lda T1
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

YdThree .byte 0, 3, 6, 9, 12

        SLICE_END SL_LABELS

; ============================== slice 6: lines of words
        SLICE_START SL_WORDS
        INCLUDE "gen/tables6.inc"
        SLICE_END SL_WORDS

; ============================== slices 7 and 8: prices
        SLICE_START SL_PRICES
        INCLUDE "gen/tables7.inc"
        SLICE_END SL_PRICES

        SLICE_START SL_GLUT
        INCLUDE "gen/tables8.inc"
        SLICE_END SL_GLUT

; ============================== slice 9: the office's sums, the end's, and a new game
        SLICE_START SL_SUMS

Seed            .word 1         ; tools/compare.py changes these in a copy of the cartridge
TestMode        .byte 0, 1      ; not 0: no title screen; and the level to play

; ---- a new game                                             (__init__). The RAM is all noughts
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
        ldx #3
.track  lda #$FF
        sta TState,x
        WR TKIND
        lda #NO_LOAD
        WR TGOOD
        dex
        bpl .track
        ldx #4
.goods  lda YardStart,x
        WR YARD
        lda StockStart,x
        WR STOCK
        dex
        bpl .goods
        inx                     ; one small engine, in at the first platform
        stx TState
        txa
        WR TKIND
        lda #1                  ; the first season's, for the report
        WR N_OPEN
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
        WR TKIND
        lda DemoState,x
        sta TState,x
        lda DemoPos,x
        sta TPos,x
        lda #200
        sta TCond,x
        dex
        bpl .demo
        ldx #2
        lda #60
        WR WASH
        lda #1
        sta Row
        lda #40
        sta MX
        lda #2
        sta Season
        ENDIF
CashDisp                        ; the till, as the strip shows it
        lda Cash
        sta T0
        lda Cash+1
        sta T1
        ldx #DispA
        jmp NumDisp
        IFCONST DEMO
DemoKind        .byte 0, 1, 1, 1
DemoState       .byte 1, 3, 1, 1
DemoPos         .byte 40, 70, 59, 96
        ENDIF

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
.wages  RD TKIND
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

; ---- the office's work, one piece a frame. OAct says which:
;   1 change the load      2 service the engine     3 sell the engine
;   4 buy an engine        5 the catalogue's next   6 open the track
;   7 keep or sell a good  8 borrow                 9 repay
;  11 sell the line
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
.armed  rts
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
        rts
.notUp  ldx Row
        cmp #1
        bne .n1
        ; ---- the next load, leaving out what the far station makes  (set_order)
        stx T1
        inc T1
        RD ORDER
.next   clc
        adc #1
        cmp #6
        bcc .ok
        lda #0
.ok     cmp T1
        beq .next
        WR ORDER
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
        rts
.jDone  jmp OpDone
.n2     cmp #3
        bne .n3
        lda TState,x            ; ---- sell the engine: only when it is in      (sell_engine)
        bne .jDone
        jsr Unload
        RD TKIND
        tay
        lda Resale,y
        clc
        adc Cash
        sta Cash
        bcc .s1
        inc Cash+1
.s1     tya
        pha
        lda #$FF
        sta TState,x
        WR TKIND
        pla
        clc
        adc #N_PART
        tax
        jsr IncF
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
        WR TKIND
        lda #0
        sta TState,x
        sta TPos,x
        WR TFIX
        WR TDWELL
        WR TFAIL
        WR TACC
        WR TN
        lda #255
        sta TCond,x
        lda #NO_LOAD
        WR TGOOD
        lda OKind
        clc
        adc #N_NEW
        tax
        jsr IncF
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
        lda Season
        clc
        adc #1
        WR N_OPEN
.jDone2 jmp OpDone
.n6     cmp #7
        bne .n10
        ldx OSel                ; ---- keep a good, or sell it                  (set_keep)
        inx
        RD KEEP
        eor #1
        WR KEEP
        bne .jDone2
        RD YARD                 ; no longer kept: the yard's stock goes to the town
        beq .jDone2
        sta Cnt
        stx Pair
        lda #0
        WR YARD
        jsr SellMany
        jmp OpDone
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
        rts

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
.eng    RD TKIND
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
; and its rank, for the end screen.                           (rank)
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
        jmp NumDisp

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
        rts
.yard   lda OSel                ; ---- what the town pays for the good the bar is on
        cmp #4
        bcc .good
        lda #3
.good   clc
        adc #1
        sta Pair
        jsr PriceOf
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
        RD TFIX
        ldx #ShNum+3
        jsr Small
        ldx Row
        RD ORDER
        cmp #NO_LOAD
        bne .load
        lda #0
        beq .pays
.load   clc
        adc PlaceBy5,x
        sta Pair
        jsr PriceOf
.pays   ldx #ShNum+6
        jsr NumA
        ldx Row
        RD TKIND
        tay
        lda Resale,y
        ldx #ShNum+9
        jsr NumA
.done   lda #0
        sta OAct
        rts

        SLICE_END SL_SUMS

; ============================== slices 10 to 12: the report's QR code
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
        sta PL
        sta PFULL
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
        lda #>GfxPage
        sta G0+1
        sta G1+1
        lda #>ColPage
        sta C1+1
        jsr WipeRam
        SLICE SL_SUMS
        jsr InitGame
        jsr Plan
        dec Frame               ; the first is 0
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
        lda #1
        sta CTRLPF              ; a mirrored playfield
        SLICE SL_STRIP
        jsr Strip
        SLICE SL_FLOOR
        jmp Floor               ; and it comes back to Bottom
        ALIGN 8
Bottom  bit TIMINT
        bpl Bottom
        SAME_PAGE Bottom, Bottom+5
        sta WSYNC
        OVERSCAN_START
        jsr OLogic
        inc Sub                 ; here, not after the wait: the wait ends late in the frame's last line
        lda Sub
        and #3
        sta Sub
        jsr Plan
        SLICE SL_FLOOR
        jsr PlanSound
        lda Over                ; the game is over: after a moment, the end screen
        beq .going
        inc OverT
        lda OverT
        cmp #150
        bcc .going
        jsr DoSums
        jmp EndScreen
.going  lda OfficeOpen          ; the office has its own frames
        beq OWait
        SLICE SL_PAGES
        jmp Office
OfficeBack                      ; from the office, part way through its last frame
        jsr Plan
        jmp OWait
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

; ---- a frame's work before the picture
        SUBROUTINE
VLogic
        lda Over
        bne .rts
        SLICE SL_RULES
        ldx Sub
        bne .not0
        jmp DoMaster
.not0   cpx #3
        beq .money
        lda .which-1,x          ; frame 1: track 2. frame 2: track 4
.train  tax
        jsr DoTrain
        jmp NoTrain
.money  lda Week                ; a season is over: its account
        cmp #WEEKS
        bne .till
        jsr SeasonEnd
.till   SLICE SL_SUMS
        jmp CashDisp
.which  .byte 1, 3

; ---- and after it
OLogic
        lda Over
        bne .rts
        SLICE SL_RULES
        lda Sub
        cmp #2
        beq .clock
        bcs .stick
        asl                     ; frame 0: track 1. frame 1: track 3
        jmp .train
.clock  jmp DoClock
.stick  jmp ReadStick
.rts    rts

; ToCode, EndAgain: from the end screen to the code's, and back.
ToCode  SLICE SL_CODE
        jmp CodeRoom
EndAgain
        jsr DoSums
        jmp EnBack
; DoSums: the game is over: the report's last notes, and the end screen's sums.
DoSums  SLICE SL_RULES
        jsr NoLast
        SLICE SL_SUMS
        jsr EndSums
        SLICE SL_PAGES
        rts

; CdDo: the work on the QR code, for as long as there is time. It ends in any of three slices.
CdDo    jsr CodeWork
        SLICE SL_CODE
        rts
; DoOp: OfficeOp, for the office's screens. FarCosts: Costs, for the rules.
DoOp    SLICE SL_SUMS
        jsr OfficeOp
        SLICE SL_PAGES
        rts
FarCosts
        SLICE SL_SUMS
        jsr Costs
        SLICE SL_RULES
        rts

; ------------------------------------------------------------ words, from any slice
; ShLine: line X of the words, in colour T2.
ShLine  ldy #SL_WORDS
        sty $3F
        SETLINE SLineLo, SLineHi
        sta WSYNC
        nop
        lda T2                  ; three cycles: the text must be reached at cycle 11
        jsr Text48
        jmp BackS
; ShLab, ShEng, ShLoad, ShYard: DrawLab, EngLine, LoadLine and YardLine. The way back is
; written out in each: a line's cells take all but a cycle or two of the line before.
ShLab   lda #SL_LABELS
        sta $3F
        jsr DrawLab
        lda curslice
        sta $3F
        rts
ShEng   ldy #SL_LABELS
        sty $3F
        jsr EngLine
        lda curslice
        sta $3F
        rts
ShLoad  lda #SL_LABELS
        sta $3F
        jsr LoadLine
        lda curslice
        sta $3F
        rts
ShYard  lda #RAM_LINE
        sta $3E
        lda SC_R+KEEP,x
        sta T1
        ldy SC_R+YARD,x
        lda #SL_LABELS
        sta $3F
        jsr YardLine
BackS   lda curslice
        sta $3F
        rts

; ------------------------------------------------------------ the RAM, from a slice
; RdAt: A = byte A + X of the line's bank. WrAt: A to byte Y + X. They keep X, and
; WrAt keeps A; Y is lost, and the flags are A's.
RdAt    stx AtX
        clc
        adc AtX
        tay
        lda #RAM_LINE
        sta $3E
        lda SC_R,y
        jmp RBack
WrAt    sta AtA
        stx AtX
        tya
        clc
        adc AtX
        tay
        lda #RAM_LINE
        sta $3E
        lda AtA
        sta SC_W,y
        jmp RBack
; Byte X of it, and of its second page. They keep X and Y, and the flags are A's.
RdF     lda #RAM_LINE
        sta $3E
        lda SC_R,x
        jmp RBack
RdF1    lda #RAM_LINE
        sta $3E
        lda SC_R+$100,x
RBack   pha
        lda curslice
        sta $3F
        pla
        rts
WrF1    pha
        lda #RAM_LINE
        sta $3E
        pla
        sta SC_W+$100,x
        jmp RBack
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

; IncYr: one more in this year's byte of the ten from A. IncF: in byte X; 255 is the most.
        SUBROUTINE
IncYr   sta AtX
        lda Season
        lsr
        lsr
        clc
        adc AtX
        tax
IncF    lda #RAM_LINE
        sta $3E
        lda SC_R,x
        clc
        adc #1
        beq .full
        sta SC_W,x
.full   jmp BackS
; AddW: A more in the number with its low byte at X and its high one at Y.
AddW    pha
        lda #RAM_LINE
        sta $3E
        pla
        clc
        adc SC_R,x
        sta SC_W,x
        bcc .full
        lda SC_R,y
        adc #0                  ; carry is set
        sta SC_W,y
        jmp BackS

; WipeRam: the line's bank, all noughts.
        SUBROUTINE
WipeRam lda #RAM_LINE
        sta $3E
        lda #0
        tax
.wipe   sta SC_W,x
        sta SC_W+$100,x
        inx
        bne .wipe
        rts

; ------------------------------------------------------------ the rules that need the RAM at once
; ListP: what the place and good in Pair pay for a wagon in M1, before the glut, in tens
; of dollars; and the glut in M2. Then the slice with the glut's tables is in the window.
ListP   lda #SL_PRICES
        sta $3F
        ldy Level
        lda LevelBy25,y
        clc
        adc Pair
        tay
        lda RowLo,y
        sta PP
        lda RowHi,y
        sta PP+1
        lda RowSl,y
        sta $3F
        ldy Season
        lda (PP),y
        sta M1
        lda #RAM_LINE
        sta $3E
        ldy Pair
        lda SC_R+GLUT,y
        sta M2
        lda #SL_GLUT
        sta $3F
        rts

; PriceOf: what they pay for the next wagon, in A: the list price for the season, less a
; sixteenth for each wagon of glut; never less than ten dollars, unless the
; place does not buy the good at all. Both steps are tables.              (price)
PriceOf jsr ListP
        ldy M2
        jsr GRow
        jmp RBack
GRow    lda GRowLo,y            ; the glut's row of a table, read by the list price
        sta PP
        lda GRowHi,y
        sta PP+1
        ldy M1
        lda (PP),y
        rts

; SellMany: Cnt wagons, one or more, of the good and place in Pair are sold: they pay the
; till, and the glut there goes up one for each.              (_sell)
; And the report's notes: what they brought in, what the glut took off that, and how many.
; Keeps T2 only. (Not Nxt: the office is using it.)
        SUBROUTINE
SellMany
        jsr ListP
        lda #0
        sta T0                  ; T0, T1: what is paid
        sta T1
        sta ProdLo              ; ProdLo, AisleCnt: what is not
        sta AisleCnt
        ldx Cnt
.wagon  ldy M2
        lda GRowLo,y
        sta PP
        lda GRowHi,y
        sta PP+1
        cpy #GLUT_MAX
        bcs .full
        inc M2
.full   ldy M1
        lda (PP),y
        sta SfxNew
        clc
        adc T0
        sta T0
        bcc .t
        inc T1
.t      sec
        lda M1
        sbc SfxNew
        clc
        adc ProdLo
        sta ProdLo
        bcc .l
        inc AisleCnt
.l      dex
        bne .wagon
        clc
        lda T0
        adc Cash
        sta Cash
        lda T1
        adc Cash+1
        sta Cash+1
        clc
        lda T0
        adc Takings
        sta Takings
        lda T1
        adc Takings+1
        sta Takings+1
        lda #RAM_LINE
        sta $3E
        ldx Pair
        lda M2
        sta SC_W+GLUT,x
        clc
        lda T0
        adc SC_R+N_SOLD,x
        sta SC_W+N_SOLD,x
        lda T1
        adc SC_R+N_SOLD+25,x
        sta SC_W+N_SOLD+25,x
        txa                     ; X = the place, Y = the good
        ldx #0
.five   cmp #5
        bcc .good
        sbc #5
        inx
        bne .five
.good   tay
        clc
        lda ProdLo
        adc SC_R+N_DEAR,x
        sta SC_W+N_DEAR,x
        lda AisleCnt
        adc SC_R+N_DEAR+5,x
        sta SC_W+N_DEAR+5,x
        clc
        lda Cnt
        adc SC_R+N_WAG,y
        sta SC_W+N_WAG,y
        lda #0
        adc SC_R+N_WAG+5,y
        sta SC_W+N_WAG+5,y
        jmp BackS

; Unload: the load of the train on track X comes off at the junction: into
; the yard if the good is kept and there is room, to the town if not.
; Keeps X.                                                    (_unload)
        SUBROUTINE
Unload  stx T2
        lda #RAM_LINE
        sta $3E
        lda SC_R+TN,x
        beq .empty
        sta Cnt
        ldy SC_R+TGOOD,x
        sty Pair                ; the town is place 0
        lda SC_R+KEEP,y
        beq .sell
        lda #STOCK_MAX          ; the room there is
        sec
        sbc SC_R+YARD,y
        cmp Cnt
        bcc .some
        lda Cnt
.some   sta T0
        clc
        adc SC_R+YARD,y
        sta SC_W+YARD,y
        lda Cnt
        sec
        sbc T0
        sta Cnt
        beq .empty
.sell   jsr SellMany
.empty  ldx T2
        lda #RAM_LINE
        sta $3E
        lda #NO_LOAD
        sta SC_W+TGOOD,x
        lda #0
        sta SC_W+TN,x
        jmp BackS

; ---- a train: X = its track                                 (_train)
        SUBROUTINE
DoTrain
        lda TState,x
        beq .rts                ; in, at its platform
        bpl .on
.rts    rts                     ; broken down, or no engine
.on        tay
        lda #RAM_LINE
        sta $3E
        tya
        cmp #2
        bne .moving
        jmp .at
.moving ldy TPos,x
        cmp #1
        bne .back
        iny
        iny
.back   dey
        sty Nxt
        lda SC_R+WASH,x
        beq .go
        cmp Nxt
        beq .out                ; the track is out ahead: it waits
.go     ldy SC_R+TKIND,x
        lda SC_R+TACC,x
        clc
        adc Speed,y
        sta SC_W+TACC,x
        bcc .out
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
        stx T2
        lda #N_YB
        jsr IncYr               ; (and the rules are back in the window)
        ldx T2
        lda #SND_BREAK
        jmp Sfx
.out    jmp BackS
.runs   lda TState,x
        cmp #1
        bne .home
        lda TPos,x
        cmp Length,x
        bne .out
        ; ---- at the far station: the load is sold
        lda SC_R+TN,x
        beq .sold
        sta Cnt
        lda PlaceBy5,x          ; the place is the track + 1
        clc
        adc SC_R+TGOOD,x
        sta Pair
        stx T2
        jsr SellMany
        ldx T2
        lda #SND_SALE
        jsr Sfx
        lda #RAM_LINE
        sta $3E
.sold   lda #NO_LOAD
        sta SC_W+TGOOD,x
        lda #0
        sta SC_W+TN,x
        lda #2
        sta TState,x
        lda #DWELL
        sta SC_W+TDWELL,x
        bne .out
.home   lda TPos,x
        bne .out
        sta TState,x            ; in
        beq .out
.at     lda SC_R+TDWELL,x
        sec
        sbc #1
        sta SC_W+TDWELL,x
        beq .loads
        jmp BackS
.loads  ldy SC_R+TKIND,x        ; it loads what the station has, and starts back
        lda Wagons,y
        cmp SC_R+STOCK+1,x
        bcc .n
        lda SC_R+STOCK+1,x
.n      sta SC_W+TN,x
        sta T0
        tay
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
        jsr BackS
        jmp StartLeg

; WeekGoods: what every place makes in a week of season T2 of a year, and every glut eases.
        SUBROUTINE
WeekGoods
        lda #RAM_LINE
        sta $3E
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
        ldx #4                  ; every glut eases: five at a time, to save the cycles
        sec                     ; (and carry stays set)
.glut
.G      SET 0
        REPEAT 5
        lda SC_R+GLUT+.G,x
        beq .+7
        sbc #1
        sta SC_W+GLUT+.G,x
.G      SET .G+5
        REPEND
        dex
        bpl .glut
        jmp BackS

; Plan: what each band draws on the next frame.
        SUBROUTINE
Plan
        lda #RAM_LINE
        sta $3E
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
        bmi .done
        jmp .band
.done   jmp BackS

; MapX: a place along track X as a dot on the screen. Track 1 is drawn half as long again.
MapX    cpx #0
        bne .plain
        sta T0
        lsr
        clc
        adc T0
.plain  clc
        adc #X0
        rts

PlaceBy5
        .byte 5, 10, 15, 20
        INCLUDE "gen/tables1.inc"

        IF * > $FFFC
            ECHO "the last slice is", [* - $FFFC]d, "bytes too long"
            ERR
        ENDIF
        ECHO "the last slice:", [$FFFC - *]d, "bytes free"
        ORG SL_FIXED*$800 + $7FC
        RORG $FFFC
        .word Start
        .word Start
