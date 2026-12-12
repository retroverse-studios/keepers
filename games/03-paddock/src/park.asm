; park.asm: Paddock.
;
; A 32K cartridge with a Superchip (type F4SC), 262 lines a frame.
;
; The rules are the Python version's, sims/park_model.py, and tools/compare.py
; holds this file to it tick by tick: same order of work, same random numbers.
; Change a rule there first, then here.
;
; A tick is four frames. Each frame has two spells of spare time, one before
; the picture (V) and one after (O), so a tick's work is cut into eight parts:
;
;   V0 the keeper                    O0 loose animals, the wardens
;   V1 the path: open, and scares    O1 nothing
;   V2 the week: the gate, the       O2 the clock: the season's account
;      park's name, the animals
;   V3 the money for the strip       O3 read the stick
;
; The week's work is done on the week's last tick, before the clock turns.

        PROCESSOR 6502
        INCLUDE "tia.inc"
        INCLUDE "frame.inc"

; ---- Superchip memory: 128 bytes. Write at $F000+n, read at $F080+n.
; Never read the write addresses: a read there writes rubbish. So no INC,
; DEC or shifts on this memory: read, change, write.
SC_W            = $F000
SC_R            = $F080
PGRADE          = 0             ; 5: each pen's fence: 0 wire, 1 timber, 2 steel
PSICK           = 5             ; 5: weeks its animal has been sick; 0: well
PPATH           = 10            ; 5: where its animal is on the path, when loose
PMOVE           = 15            ; 5: ticks until a loose animal moves
SC_RULES        = 20            ; a new game clears this much
K0X             = 20            ; 5 each, for the kernel, by band: the pen's animal: where,
K0G             = 25            ; its picture,
K0C             = 30            ; its colour;
K1X             = 35            ; the keeper, or a loose animal on the path: where,
K1G             = 40            ; its picture,
K1C             = 45            ; its colours,
K1N             = 50            ; its width;
KPF             = 55            ; and the colour of the gate and the fence

COL_STRIP       = $0E
COL_STRIP_BK    = $90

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
Escapes         ds 1            ; animals that have got out, ever
Over            ds 1            ; 0 running, 1 closed, 2 survived, 3 shut down
Built           ds 1            ; pens built, 1-5
Row             ds 1            ; the keeper: which pen,
MX              ds 1            ; and how far from its gate
Busy            ds 1
Job             ds 1            ; 0 none, 1 feeding, 2 mending, 3 darting
JobT            ds 1            ; the pen the job is for
StickNow        ds 1            ; 0 none, 1 left, 2 right, 3 up, 4 down
FireNow         ds 1
Price           ds 1            ; a ticket, 1-4 dollars
Name            ds 1            ; the park's good name
Hurt            ds 1            ; visitors hurt, ever
Cleared         ds 1            ; not 0: the visitors are in the shelters
WardenT         ds 1            ; ticks until the wardens have every animal back; 0: not called
Pending         ds 1            ; not 0: an animal has just got out, and the alarm page is due
OpenTicks       ds 1            ; ticks this week with the path open
Crowd           ds 1            ; last week's visitors, in tens
DrawNow         ds 1            ; the park's draw, as last worked out
PKind           ds 5            ; each pen's animal, 0-5, or NO_KIND
PState          ds 5            ; 0 in, 1 loose, 2 darted
PHunger         ds 5
PFence          ds 5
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
Nxt             ds 1
Cnt             ds 1
DispA           ds 1            ; the money as the strip shows it: sign and thousands,
DispB           ds 1            ; hundreds and tens,
DispC           ds 1            ; units (of ten dollars)
OfficeOpen      ds 1            ; not 0: the game is stopped and a page is on screen
Snd             ds 1            ; the sound playing
SndT            ds 1            ; frames it has left; $FF = just asked for
SfxNew          ds 1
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
        ORG {1}*$1000+$FFC
        RORG $FFFC
        .word Reset
        .word Reset
        ENDM

; ---- one pen's band of the picture: four lines to place its two sprites,
; then BAND_H lines. {1} = pen, {2} = the ground's colour.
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
        lda SC_R+K0X+{1}
        ldx #0
        jsr PosObject           ; a line: the pen's animal
        lda SC_R+K1X+{1}
        ldx #1
        jsr PosObject           ; a line: the keeper, or an animal on the path
        sta WSYNC
        sta HMOVE
        lda SC_R+K0G+{1}
        sta G0
        lda SC_R+K1G+{1}
        sta G1
        lda SC_R+K1C+{1}
        sta C1                  ; its colours, line by line
        lda SC_R+K1N+{1}
        sta NUSIZ1
        lda SC_R+K0C+{1}
        sta COLUP0
        lda SC_R+KPF+{1}
        sta COLUPF
        lda #{2}
        sta WSYNC
        sta COLUBK              ; the band's top line: bare ground
        ldy #BAND_H-2
        lda (G1),y
        tax
        lda (G0),y
.line   sta WSYNC
        sta GRP0
        stx GRP1
        lda Pf0L,y
        sta PF0                 ; before the beam reaches the picture
        lda Pf1L,y
        sta PF1
        lda (C1),y
        sta COLUP1              ; by dot 16, where a pen starts
        lda Pf2,y
        sta PF2
        lda Pf0R,y
        sta PF0                 ; after dot 15, before dot 144
        lda Pf1R,y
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
        lda SWCHB               ; RESET: a new game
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
        lda #5
        sta NUSIZ0              ; the animals are drawn twice as wide
        lda #0
        sta REFP0
        sta REFP1
        BAND 0, $E2
        BAND 1, $D2
        BAND 2, $C2
        BAND 3, $B2
        BAND 4, $A2
        sta WSYNC
        lda #0
        sta COLUBK
        sta PF0
        sta PF1
        sta PF2
        sta GRP0
        sta GRP1
        sta NUSIZ0
        sta NUSIZ1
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

; LooseHere: is an animal on the path beside pen X? Y = its pen, or
; negative if there is none. Keeps X.
        SUBROUTINE
LooseHere
        stx T0
        ldy #PENS-1
.q      lda PKind,y
        cmp #NO_KIND
        beq .n
        lda PState,y
        beq .n
        lda SC_R+PPATH,y
        cmp T0
        beq .found
.n      dey
        bpl .q
.found  tya
        rts

; Plan: what each band draws on the next frame.
        SUBROUTINE
Plan
        ldx #PENS-1
.band   lda HomeX,x             ; ---- the pen's own animal
        sta SC_W+K0X,x
        lda #<BlankGfx
        ldy PKind,x
        cpy #NO_KIND
        beq .set0
        ldy PState,x
        bne .set0               ; it is out
        ldy PKind,x
        lda AnimCol,y
        sta SC_W+K0C,x
        lda SC_R+PSICK,x        ; a sick animal blinks
        beq .well
        lda Frame
        and #$20
        beq .well
        lda #<BlankGfx
        bne .set0
.well   lda AnimLo,y
.set0   sta SC_W+K0G,x
        ; ---- the keeper, an animal on the path, or the two turn about
        jsr LooseHere
        cpx Row
        bne .other
        tya
        bmi .keeper
        lda Frame
        lsr
        bcs .animal
.keeper lda MX
        asl
        clc
        adc #X0
        sta SC_W+K1X,x
        ldy #<Keeper0
        lda Job                 ; at work: he moves on the spot
        beq .walks
        lda Frame
        and #8
        bne .setK
        beq .alt
.walks  lda MX
        and #2
        beq .setK
.alt    ldy #<Keeper1
.setK   tya
        sta SC_W+K1G,x
        lda #<ColKeeper
        sta SC_W+K1C,x
        lda #0
        sta SC_W+K1N,x
        jmp .fence
.other  tya
        bmi .blank
.animal lda PState,y            ; a darted animal blinks
        cmp #DARTED
        bne .show
        lda Frame
        and #8
        beq .blank
.show   lda PKind,y
        tay
        lda AnimLo,y
        sta SC_W+K1G,x
        lda AnimColLo,y
        sta SC_W+K1C,x
        lda #PATH_X
        sta SC_W+K1X,x
        lda #5
        sta SC_W+K1N,x
        bne .fence
.blank  lda #<BlankGfx
        sta SC_W+K1G,x
        lda #<ColKeeper         ; any colours: the pointer must stay in its page
        sta SC_W+K1C,x
        lda #X0
        sta SC_W+K1X,x
        lda #0
        sta SC_W+K1N,x
.fence  cpx Built               ; ---- the gate and the fence
        bcc .built
        lda Faint,x
        bne .setPf
.built  lda PFence,x
        cmp #WEAK
        bcs .holds
        lda Frame               ; about to give: it flashes red and white
        and #$10
        beq .red
        lda #$0E
        bne .setPf
.red    lda #$46
        bne .setPf
.holds  cmp #WEAK+32
        lda #$F8                ; sound
        bcs .setPf
        lda #$38                ; wearing thin
.setPf  sta SC_W+KPF,x
        dex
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

; LoseName: the park's name falls by A. Keeps X and Y.       (_lose_name)
        SUBROUTINE
LoseName
        sta T2
        lda Name
        sec
        sbc T2
        bcs .ok
        lda #0
.ok     sta Name
        rts

; Home: the animal of pen X is back in its pen, behind a fence roped
; shut. Keeps X.                                              (_home)
        SUBROUTINE
Home
        lda #IN
        sta PState,x
        lda #CAUGHT_FENCE
        sta PFence,x
        ldy #PENS-1
.any    lda PKind,y
        cmp #NO_KIND
        beq .next
        lda PState,y
        bne .rts                ; another is still out
.next   dey
        bpl .any
        lda #0
        sta Cleared
        sta WardenT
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
        jsr Finish
        lda #0
        sta Job
.rts    rts
.free   ldx Row
        lda FireNow
        beq .walk
        lda MX
        cmp #LENGTH-NEAR
        bcc .gate
        ldy #0                  ; at the fence: an animal on the path beside him?
.q      lda PKind,y
        cmp #NO_KIND
        beq .nq
        lda PState,y
        cmp #LOOSE
        bne .nq
        lda SC_R+PPATH,y
        cmp Row
        beq .dart
.nq     iny
        cpy #PENS
        bne .q
        cpx Built               ; none: a fence to mend?
        bcs .walk
        ldy SC_R+PGRADE,x
        lda PFence,x
        cmp FenceMax,y
        bcs .walk
        lda #MEND_TICKS
        ldy #2
        bne .start
.dart   lda #DARTED
        sta PState,y
        sty JobT
        lda #DART_TICKS
        sta Busy
        lda #3
        sta Job
        rts
.gate   lda MX                  ; at the gate: an animal to feed?
        bne .walk
        lda PKind,x
        cmp #NO_KIND
        beq .walk
        lda PState,x
        bne .walk
        lda PHunger,x
        cmp #FEED_AT
        bcc .walk
        lda #FEED_TICKS
        ldy #1
.start  sta Busy
        sty Job
        stx JobT
        rts
.walk   lda StickNow
        cmp #1
        bne .notL
        lda MX
        beq .rtsB
        dec MX
        rts
.notL   cmp #2
        bne .notR
        lda MX
        cmp #LENGTH
        bcs .rtsB
        inc MX
        rts
.notR   cmp #3
        bcc .rtsB
        ldy MX                  ; to the next pen, from either end of this one
        beq .ends
        cpy #LENGTH
        bne .rtsB
.ends   cmp #4
        beq .down
        dex
        bmi .rtsB
        bpl .moved
.rtsB   rts
.down   inx
        cpx #PENS
        bcs .rtsB
.moved  stx Row
        lda #ROW_TICKS
        sta Busy
        rts

; Finish: the job is done.                                    (_finish)
        SUBROUTINE
Finish
        ldx JobT
        lda Job
        cmp #2
        beq .mend
        bcs .dart
        lda PKind,x             ; fed, if it is still there
        cmp #NO_KIND
        beq .rts
        lda PState,x
        bne .rts
        ldy PKind,x
        lda KFeed,y
        jsr Pay
        lda #0
        sta PHunger,x
        lda #SND_FEED
        jmp Sfx
.mend   ldy SC_R+PGRADE,x
        lda MendCost,y
        jsr Pay
        ldy SC_R+PGRADE,x
        lda FenceMax,y
        sta PFence,x
        lda #SND_MEND
        jmp Sfx
.dart   jsr Home
        lda #SND_DART
        jmp Sfx
.rts    rts

; Roam: the animal of pen X, if it is loose, moves along the path.  (_roam)
        SUBROUTINE
Roam
        lda PKind,x
        cmp #NO_KIND
        beq .rts
        lda PState,x
        cmp #LOOSE
        bne .rts
        lda SC_R+PMOVE,x
        sec
        sbc #1
        sta SC_W+PMOVE,x
        bne .rts
        ldy PKind,x
        lda KMove,y
        sta SC_W+PMOVE,x
        lda SC_R+PPATH,x
        sta T0
        lda KMeat,y             ; a meat-eater keeps away from the keeper on the path
        beq .random
        lda MX
        cmp #LENGTH-NEAR
        bcc .random
        lda T0
        cmp Row
        beq .random
        bcs .plus
        bcc .minus
.random jsr Rand8
        and #1
        beq .minus
.plus   lda T0
        cmp #PENS-1
        bcc .up
.down   dec T0                  ; the end of the path: it turns back
        jmp .put
.minus  lda T0
        beq .up
        dec T0
        jmp .put
.up     inc T0
.put    lda T0
        sta SC_W+PPATH,x
.rts    rts

; ---- the wardens                                            (_wardens)
        SUBROUTINE
Wardens
        lda WardenT
        beq .rts
        dec WardenT
        bne .rts
        ldx #0
.pen    lda PKind,x
        cmp #NO_KIND
        beq .next
        lda PState,x
        beq .next
        jsr Home
.next   inx
        cpx #PENS
        bne .pen
.rts    rts

; ---- the path: a tick with visitors on it, and what they meet   (_scare)
        SUBROUTINE
Scare
        lda Cleared
        bne .rts
        inc OpenTicks
        lda Tick
        and #15
        bne .rts
        ldx #0
.pen    lda PKind,x
        cmp #NO_KIND
        beq .next
        lda PState,x
        cmp #LOOSE
        bne .next
        lda #NAME_SCARE
        jsr LoseName
        jsr Rand8
        ldy PKind,x
        cmp KDanger,y
        bcs .next
        inc Hurt                ; a visitor is hurt
        lda #NAME_HURT
        jsr LoseName
        lda #HURT_COST
        jsr Pay
        lda #SND_HURT
        jsr Sfx
        ldy Level
        lda Hurt
        cmp HurtMax,y
        bcc .next
        lda #3                  ; the county shuts the park
        sta Over
        rts
.next   inx
        cpx #PENS
        bne .pen
.rts    rts

; CalcDraw: how strongly the park pulls a crowd, in DrawNow.  (draw)
        SUBROUTINE
CalcDraw
        lda #0
        sta DrawNow
        ldx #PENS-1
.pen    lda PKind,x
        cmp #NO_KIND
        beq .next
        lda PState,x
        bne .next
        ldy PKind,x
        lda KDraw,y
        sta T0
        lda PHunger,x
        cmp #HUNGRY
        bcs .half
        lda SC_R+PSICK,x
        beq .add
.half   lsr T0
.add    lda DrawNow
        clc
        adc T0
        sta DrawNow
.next   dex
        bpl .pen
        rts

; CapCash: the till holds no more than MONEY_MAX.
        SUBROUTINE
CapCash
        lda #<MONEY_MAX
        cmp Cash
        lda #>MONEY_MAX
        sbc Cash+1
        bcs .ok
        lda #<MONEY_MAX
        sta Cash
        lda #>MONEY_MAX
        sta Cash+1
.ok     rts

; CrowdNow: tens of visitors in a whole week, as things stand, in A.  (crowd_now)
        SUBROUTINE
CrowdNow
        jsr CalcDraw
        ldy Level
        lda LevelBy40,y
        clc
        adc Season
        tay
        lda CrowdA,y
        ldy DrawNow
        jsr Mul8                ; ... times the draw, over 64
        asl ProdLo
        rol
        asl ProdLo
        rol
        ldy Name
        jsr Mul8                ; ... times the name, over 256
        ldx Price
        ldy PriceCrowd,x
        jsr Mul8                ; ... times the share who pay the price, over 16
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
        rts

; ---- the week, first part: the gate                         (_week)
        SUBROUTINE
WeekA
        jsr CrowdNow
        sta Crowd
        ldy OpenTicks
        jsr Mul8                ; for the ticks the path was open, of 64
        asl ProdLo
        rol
        asl ProdLo
        rol
        ldy Price
        jsr Mul8
        sta T1
        lda ProdLo
        sta T0
        clc
        adc Cash
        sta Cash
        lda Cash+1
        adc T1
        sta Cash+1
        jsr CapCash
        clc
        lda Takings
        adc T0
        sta Takings
        lda Takings+1
        adc T1
        sta Takings+1
        lda #0
        sta OpenTicks
        rts

; ---- the week, second part: the park's name, the animals, a storm
        SUBROUTINE
WeekB
        ldy #0                  ; Y = 1: something is wrong for the visitors to see
        ldx #PENS-1
.t      lda PKind,x
        cmp #NO_KIND
        beq .tn
        lda PState,x
        bne .yes
        lda PHunger,x
        cmp #HUNGRY
        bcs .yes
        lda SC_R+PSICK,x
        beq .tn
.yes    ldy #1
.tn     dex
        bpl .t
        lda DrawNow             ; the fair price: $1, and $1 more for each 64 of draw
        lsr
        lsr
        lsr
        lsr
        lsr
        lsr
        clc
        adc #1
        cmp Price
        bcs .fair
        lda #2
        jsr LoseName
        jmp .animals
.fair   tya
        beq .rise
        lda #1
        jsr LoseName
        jmp .animals
.rise   lda Name
        cmp #255
        beq .animals
        inc Name
.animals
        ldx #0
.pen    lda PKind,x
        cmp #NO_KIND
        beq .skip
        lda PState,x
        beq .here
.skip   jmp .next
.here   ldy PKind,x
        lda PHunger,x
        clc
        adc KAppetite,y
        bcc .h
        lda #255
.h      sta PHunger,x
        lda SC_R+PSICK,x
        beq .well
        clc
        adc #1
        sta SC_W+PSICK,x
        cmp #SICK_MAX+1
        bcc .fence
        lda #NO_KIND            ; it dies
        sta PKind,x
        lda #NAME_DEATH
        jsr LoseName
        jmp .next
.well   jsr Rand8
        sta T0
        lda #SICK_CHANCE
        ldy PHunger,x
        cpy #STARVING
        bcc .chance
        lda #STARVE_CHANCE
.chance cmp T0
        beq .fence
        bcc .fence
        lda #1
        sta SC_W+PSICK,x
.fence  ldy PKind,x
        lda KWear,y
        ldy PHunger,x
        cpy #HUNGRY
        bcc .wear
        asl
.wear   sta T0
        lda PFence,x
        sec
        sbc T0
        bcs .f
        lda #0
.f      sta PFence,x
        cmp #WEAK
        bcs .next
        lda SC_R+PSICK,x        ; a sick animal does not try its fence
        bne .next
        jsr Rand8
        sta T0
        lda #WEAK
        sec
        sbc PFence,x
        asl
        cmp T0
        beq .next
        bcc .next
        jsr Escape
.next   inx
        cpx #PENS
        beq .storm
        jmp .pen
.storm  ldy Level
        lda Season
        and #3
        clc
        adc LevelBy4,y
        tay
        jsr Rand8
        cmp Storm,y
        bcs .rts
        jsr Rand8
        and #31
        clc
        adc #24
        sta T0
        lda #SND_STORM
        jsr Sfx
        ldx Built
        dex
.s      lda PFence,x
        sec
        sbc T0
        bcs .sf
        lda #0
.sf     sta PFence,x
        dex
        bpl .s
.rts    rts

; Escape: the animal of pen X is out. Keeps X.               (_escape)
        SUBROUTINE
Escape
        lda #LOOSE
        sta PState,x
        txa
        sta SC_W+PPATH,x
        ldy PKind,x
        lda KMove,y
        sta SC_W+PMOVE,x
        inc Escapes
        bne .count
        dec Escapes
.count  lda #NAME_ESCAPE
        jsr LoseName
        lda #1
        sta Pending
        lda #SND_ESCAPE
        jmp Sfx

; ---- the clock                                              (step)
        SUBROUTINE
DoClock
        inc Tick
        lda Tick
        cmp #TICKS_PER_WEEK
        bcc .tick
        lda #0
        sta Tick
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
        lda Rates,y             ; the rates
        sta T0
        lda #0
        sta T1
        ldx #PENS-1             ; the hands' wages for each animal
.wages  ldy PKind,x
        cpy #NO_KIND
        beq .none
        clc
        lda T0
        adc KWagesLo,y
        sta T0
        lda T1
        adc KWagesHi,y
        sta T1
.none   dex
        bpl .wages
        ldx Built               ; the pens' upkeep
.pens   clc
        lda T0
        adc #PEN_UPKEEP
        sta T0
        bcc .p
        inc T1
.p      dex
        bne .pens
        lda Debt+1              ; interest: a thirty-second of the debt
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
        ldy Level               ; over the limit: the bank closes the park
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
        lda #0                  ; no alarm page yet: the park stays open
        sta Pending
        jsr DoKeeper
        jmp .done
.not0   cmp #1
        bne .not1
        jsr Scare
        jmp .done
.not1   cmp #2
        bne .money
        lda Tick
        cmp #TICKS_PER_WEEK-1
        bne .done
        jsr WeekA               ; both here: there is more spare time before the picture than after
        jsr WeekB
        jmp .done
.money  lda Cash
        sta T0
        lda Cash+1
        sta T1
        ldx #DispA
        jsr NumDisp
.done   jmp RetV

; ---- and after it
        SUBROUTINE
OLogic
        lda Over
        bne .done
        lda Sub
        bne .not0
        ldx #0
.roam   jsr Roam
        inx
        cpx #PENS
        bne .roam
        jsr Wardens
        jmp .done
.not0   cmp #1
        beq .done
        cmp #2
        bne .stick
        jsr DoClock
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
        ldx #SC_RULES-1
        lda #0
.clear  sta SC_W,x
        dex
        bpl .clear
        ldx #PENS-1
        lda #NO_KIND
.pen    sta PKind,x
        dex
        bpl .pen
        lda #0                  ; one iguanodon, behind a wire fence
        sta PKind
        lda FenceMax
        sta PFence
        lda #1
        sta Built
        sta Price
        lda #START_NAME
        sta Name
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

        BANK_START 3
        BANK_END 3
        BANK_START 4
        BANK_END 4
        BANK_START 5
        BANK_END 5
        BANK_START 6
        BANK_END 6
        BANK_START 7
        BANK_END 7
