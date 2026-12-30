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
;   V1 the path: open, and scares;   O1 the week's stalls money
;      the week's gate money
;   V2 the week: the park's name,    O2 the clock: the season's account
;      the animals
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
KRAIL           = 60            ; the fence's rails: a table in RailPage
K0R             = 70            ; REFP0: which way the animal faces
K0N             = 65            ; NUSIZ0
KHC             = 76            ; the health dashes at the top of the pen: their colour,
KHD             = 81            ; and which of the four are lit
ARMED           = 75            ; not 0: sell the park has been chosen once, and waits for a second fire: the gate post is wide for a fed animal, thin for a hungry one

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
Stalls          ds 2            ; and the stalls' part of them
Short           ds 1            ; not 0: a season's costs once went on the debt
Escapes         ds 1            ; animals that have got out, ever
Over            ds 1            ; 0 running, 1 closed, 2 survived, 3 shut down, 4 sold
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
Msg             ds 1            ; a word for the top line: which in bits 0-2, how long yet in bits 3-7
LeftWas         ds 1            ; the stick as last read: a page opens on a new push left, not a held one
KeepFrom                        ; a new game clears everything before this
Rand            ds 2
Level           ds 1            ; 0 easy, 1 normal, 2 hard
SndOff          ds 1
ShNum           ds 18           ; six numbers as a page shows them, three bytes each
OPage           ds 1            ; 0 the pen's page, 1 the books, 2 the alarm
OSel            ds 1            ; the menu line chosen
OAct            ds 1            ; what to do this frame: see OfficeOp
OPrev           ds 1            ; buttons held last frame
OVar            ds 1            ; the pen's page: 0 not built, 1 no animal, 2 an animal
RamEnd
OClose          = Nxt           ; not 0: back to work
OKind           = Cnt           ; the animal the catalogue shows
TSel            = Tick          ; the title screen borrows these
TPrev           = Week
TFrames         = TickNo
ERank           = OSel          ; and the end screen these
EFrames         = OPage
EPrev           = OPrev
OverT           = StickNow      ; frames since the game ended
T48_NO_PREP     = 1
        IF RamEnd > $F8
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
CallOffice      = $FF76         ; from bank 0: the pages, in bank 5
RetOffice       = $FF7C
CallOp          = $FF82         ; from bank 5: a page's sums, in bank 1
RetOp           = $FF88
CallT           = $FF8E         ; the title screen, in bank 3
RetT            = $FF94
CallSums        = $FF9A         ; from bank 0: the end's sums, in bank 1,
CallEnd         = $FFA0         ; which go on to the end screen, in bank 3,
RetEnd          = $FFA6         ; which leaves for the title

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
        sta ENAM0
        lda SC_R+K0R+{1}
        sta REFP0
        lda SC_R+K1N+{1}
        sta NUSIZ1
        lda SC_R+K0N+{1}
        sta NUSIZ0
        lda SC_R+K0X+{1}
        ldx #0
        jsr PosObject           ; a line: the pen's animal
        lda SC_R+K1X+{1}
        ldx #1
        jsr PosObject           ; a line: the keeper, or an animal on the path
        ; ---- the animal's health: four dashes at the gate end, on this line
        ; and the next. The playfield is mirrored, so the dashes are taken
        ; away again before the beam reaches the other side.
        sta WSYNC
        sta HMOVE               ; 3
        lda SC_R+KHC+{1}        ; 7
        sta COLUPF              ; 10
        lda SC_R+KHD+{1}        ; 14
        sta PF1                 ; 17  before dot 16
        lda SC_R+K0G+{1}
        sta G0                  ; 24
        lda SC_R+K1G+{1}
        sta G1                  ; 31
        lda SC_R+K1C+{1}
        sta C1                  ; 38  its colours, line by line
        lda #0                  ; 40
        sta PF1                 ; 43  after dot 47, before dot 112
        lda SC_R+KRAIL+{1}
        sta T48Ptr              ; 50  the fence's rails (the words' pointers are free here)
        lda SC_R+K0C+{1}
        sta COLUP0              ; 57
        lda #{2}                ; 59
        sta WSYNC
        sta COLUBK              ; 3   the band's top line: bare ground
        lda SC_R+KHD+{1}        ; 7
        sta PF1                 ; 10
        ldx #2                  ; 12
        stx ENAM0               ; 15  the gate post, in the animal's colour
        ldy #BAND_H-2           ; 17
        lda (G1),y              ; 22
        tax                     ; 24
        pha
        pla
        pha
        pla                     ; 38
        lda #0                  ; 40
        sta PF1                 ; 43
        lda SC_R+KPF+{1}        ; 47
        sta COLUPF              ; 50  the fence's colour, for the lines below
        lda (G0),y              ; 55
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
        lda (T48Ptr),y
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
        lda #GATE_X+1           ; the gate posts are missile 0, set in its place once
        ldx #2
        jsr PosObject
        sta WSYNC
        sta HMOVE
        sta WSYNC
        sta HMCLR
        jsr Pace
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
        lda #>RailPage
        sta T48Ptr+1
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
        sta ENAM0
        sta REFP0               ; the last animal may have been facing the other way
        ; ---- the queue at the gate: more people for a bigger crowd, and
        ; none when the path is cleared
        lda #20
        ldx #0
        jsr PosObject
        lda #68
        ldx #1
        jsr PosObject
        sta WSYNC
        sta HMOVE
        ldy #0
        lda Over
        ora Cleared
        bne .queue
        lda Crowd
        beq .queue
        lsr
        lsr
        lsr
        tay
        iny
        cpy #7
        bcc .queue
        ldy #6
.queue  lda QCopies0,y
        sta NUSIZ0
        lda QCopies1,y
        sta NUSIZ1
        lda QShow0,y
        sta T0
        lda QShow1,y
        sta T1
        ldy #7
.person sta WSYNC
        lda VisCol,y
        sta COLUP0
        sta COLUP1
        lda VisGfx,y
        and T0
        sta GRP0
        lda VisGfx,y
        and T1
        sta GRP1
        dey
        bpl .person
        sta WSYNC
        lda #0
        sta GRP1
        sta GRP0
        sta GRP1                ; twice: the first leaves a copy the top line's words would show
        sta NUSIZ0
        sta NUSIZ1
        jmp Bottom
PacePhase .byte 0, 23, 41, 12, 52  ; so the five do not walk in step
HealthDots .byte $AA, $AA, $A8, $A0, $80   ; by the weeks it has been sick
HealthCol  .byte $C8, $48, $48, $48, $48
; by how many are queueing, 0 to 6: one, two or three of each player
QCopies0 .byte 0, 0, 1, 3, 3, 3, 3
QCopies1 .byte 0, 0, 0, 0, 0, 1, 3
QShow0  .byte 0, $FF, $FF, $FF, $FF, $FF, $FF
QShow1  .byte 0, 0, 0, 0, $FF, $FF, $FF
        ALIGN 32                ; keeps the two waits below inside one page
Bottom
.bottom bit TIMINT
        bpl .bottom
        sta WSYNC
        OVERSCAN_START
        jmp CallO
OBack
        IFCONST SLACK           ; a test build: time thrown away, to see how much is to spare
        ldy #SLACK*13
.burn   dey
        bne .burn
        ENDIF
        lda OfficeOpen          ; a page is about to open: it needs no plan
        bne .noPlan
        lda Sub                 ; the picture is planned on the second and fourth frames of
        beq .noPlan             ; a tick's four. The first has the loose animals to move,
        cmp #2                  ; which can take most of the time there is; the third
        beq .pace               ; places the animals in their pens
        cmp #1
        bne .plan
        lda Tick                ; the second frame of a week's last tick counts the stalls'
        cmp #TICKS_PER_WEEK-1   ; money, and has no time left
        beq .noPlan
.plan   jsr Plan
        jmp .planned
.pace   lda Tick                ; (nor has the frame of the season's account)
        ora Week
        beq .noPlan
        jsr Pace
        jmp .planned
.noPlan jsr PlanSound
.planned
        inc Sub                 ; here, not after the wait: the wait ends late in the frame's last line
        lda Sub
        and #3
        sta Sub
        lda Over                ; the game is over: after a moment, the end screen
        beq .going
        inc OverT
        lda OverT
        cmp #150
        bcc .going
        jmp CallSums
.going  lda OfficeOpen          ; a page has its own frames, in bank 5
        beq .floor
        jmp CallOffice
OfficeBack                      ; from a page, late in its last frame: the picture's plan from
.floor  jmp OWait               ; before the page will do for one frame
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

; Pace: where each pen's animal stands and which way it faces. This is for show:
; the rules do not know where an animal stands. Once a tick, on the frame that
; does not plan the picture.
        SUBROUTINE
Pace
        ldx #PENS-1
.pen    lda PKind,x
        cmp #NO_KIND
        beq .home
        lda PState,x
        bne .home
        lda SC_R+PSICK,x
        bne .next               ; sick: it stands where it is
        lda PFence,x
        cmp #WEAK
        bcs .holds
        lda Frame               ; the fence may go: it is at it, pushing
        lsr
        lsr
        lsr
        and #1
        clc
        adc #98
        ldy #8
        bne .set
.holds  lda PHunger,x
        cmp #HUNGRY
        bcc .paces
        lda #22                 ; hungry: it waits at the gate
        ldy #0
        beq .set
.paces  lda TickNo              ; it walks up and down its pen
        lsr
        clc
        adc PacePhase,x
        and #63
        ldy #8                  ; going out, facing the fence
        cmp #32
        bcc .step
        eor #63                 ; coming back, facing the gate
        ldy #0
.step   clc
        adc #40
        bne .set
.home   lda HomeX,x
        ldy #0
.set    sta SC_W+K0X,x
        tya
        sta SC_W+K0R,x
.next   dex
        bpl .pen
        jmp PlanSound

; Plan: what each band draws on the next frame.
        SUBROUTINE
Plan
        ldx #PENS-1
.band   lda #$F8                ; ---- the pen's own animal. An empty pen's gate post: plain, or faint if not built
        cpx Built
        bcc .post
        lda Faint,x
.post   sta SC_W+K0C,x
        lda #$25                ; the gate post: four dots, unless an animal says otherwise
        sta SC_W+K0N,x
        ldy PKind,x
        cpy #NO_KIND
        beq .none
        ldy PState,x
        beq .isIn
.none   lda #<BlankGfx          ; no animal, or it is out
        jmp .set0
.isIn   ldy PKind,x
        lda PHunger,x           ; the gate post is a gauge: eight dots wide for a full
        cmp #FEED_AT            ; animal, then four, two and one as it gets hungrier
        lda #$35
        bcc .wide
        lda PHunger,x
        cmp #HUNGRY
        lda #$25
        bcc .wide
        lda PHunger,x
        cmp #STARVING
        lda #$15
        bcc .wide
        lda #$05
.wide   sta SC_W+K0N,x
        lda PHunger,x           ; a hungry animal loses its colour: grey, then dark
        cmp #HUNGRY
        lda AnimCol,y
        bcc .fed
        lda PHunger,x
        cmp #STARVING
        lda #$0A
        bcc .fed
        lda #$04
.fed    sta SC_W+K0C,x
        lda SC_R+PSICK,x        ; a sick animal blinks
        beq .well
        lda Frame
        and #$20
        beq .well
        lda #<BlankGfx
        bne .set0
.well   lda AnimLo,y
.set0   sta SC_W+K0G,x
        ; ---- its health: four green dashes when it is well. Sick, they are red,
        ; and one goes each week until the vet comes or it dies
        lda #0
        ldy PKind,x
        cpy #NO_KIND
        beq .dash
        ldy PState,x
        bne .dash               ; out of its pen
        ldy SC_R+PSICK,x
        cpy #5
        bcc .weeks
        ldy #4
.weeks  lda HealthCol,y
        sta SC_W+KHC,x
        lda HealthDots,y
.dash   sta SC_W+KHD,x
        ; ---- the keeper, an animal on the path, or the two turn about
        jsr LooseHere
        cpx Row
        bne .other
        tya
        bmi .keeper
        lda Sub                 ; turn about, each time the picture is planned
        lsr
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
.fence  ldy #4                  ; ---- the fence: four rails when sound, fewer as it wears
        cpx Built
        bcs .rails
        lda PFence,x
        cmp #WEAK+64
        bcs .rails
        dey
        cmp #WEAK+40
        bcs .rails
        dey
        cmp #WEAK+16
        bcs .rails
        dey
        cmp #WEAK
        bcs .rails
        dey
.rails  lda RailLo,y
        sta SC_W+KRAIL,x
        cpx Built               ; its colour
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
        bmi PlanSound
        jmp .band
PlanSound
        lda SndT                ; ---- the sound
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
        bcs .nothing
        ldy SC_R+PGRADE,x
        lda PFence,x
        cmp FenceMax,y
        lda #MSG_FENCEOK
        bcs .say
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
        beq .atGate
        lda #MSG_GOTOEND
        bne .say
.atGate lda PKind,x
        cmp #NO_KIND
        beq .nothing
        lda PState,x
        bne .nothing
        lda PHunger,x
        cmp #FEED_AT
        lda #MSG_NOTHUNGRY
        bcc .say
        lda #FEED_TICKS
        ldy #1
.start  sta Busy
        sty Job
        stx JobT
        rts
.nothing
        lda #MSG_NOTHING
.say    ora #$F8                ; fire did nothing: say why, for about a second
        sta Msg
        lda #SND_NO
        jsr Sfx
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
        lda #MSG_FED+$F8
        sta Msg
        lda #SND_FEED
        jmp Sfx
.mend   ldy SC_R+PGRADE,x
        lda MendCost,y
        jsr Pay
        ldy SC_R+PGRADE,x
        lda FenceMax,y
        sta PFence,x
        lda #MSG_MENDED+$F8
        sta Msg
        lda #SND_MEND
        jmp Sfx
.dart   jsr Home
        lda #MSG_DARTED+$F8
        sta Msg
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
        bcs .hides
        lda SC_R+PSICK,x
        beq .add
.hides  lda T0                  ; it hides: a quarter less
        lsr
        lsr
        eor #$FF
        sec
        adc T0
        sta T0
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
        rts                     ; OpenTicks is cleared by WeekB, which needs it for the stalls

; ---- the week's stalls money, between the two parts
        SUBROUTINE
WeekS
        lda Crowd               ; the stalls: a sixteenth of a dollar from each visitor who
        ldy OpenTicks           ; came, for each animal worth seeing
        jsr Mul8
        asl ProdLo
        rol
        asl ProdLo
        rol
        sta T2                  ; the visitors who came, in tens
        lda #0
        sta OpenTicks
        tay
        ldx #PENS-1
.seen   lda PKind,x
        cmp #NO_KIND
        beq .not
        lda PState,x
        bne .not
        lda PHunger,x
        cmp #HUNGRY
        bcs .not
        lda SC_R+PSICK,x
        bne .not
        iny
.not    dex
        bpl .seen
        lda T2
        jsr Mul8
        lsr
        ror ProdLo
        lsr
        ror ProdLo
        lsr
        ror ProdLo
        lsr ProdLo              ; (the high byte is used up: at most five times 255)
        lda ProdLo
        clc
        adc Stalls
        sta Stalls
        bcc .s1
        inc Stalls+1
.s1     lda ProdLo
        clc
        adc Takings
        sta Takings
        bcc .s2
        inc Takings+1
.s2     lda ProdLo
        clc
        adc Cash
        sta Cash
        bcc .s3
        inc Cash+1
.s3     jmp CapCash

; ---- the week, second part: the park's name, the animals, a storm
        SUBROUTINE
WeekB
        ldy #0                  ; Y = 2: something is wrong for the visitors to see;
        ldx #PENS-1             ; 1: an animal is hungry, no more
.t      lda PKind,x
        cmp #NO_KIND
        beq .tn
        lda PState,x
        bne .yes
        lda SC_R+PSICK,x
        bne .yes
        lda PHunger,x
        cmp #STARVING
        bcs .yes
        cmp #HUNGRY
        bcc .tn
        cpy #0
        bne .tn
        ldy #1
        bne .tn
.yes    ldy #2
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
        cpy #2
        bcc .animals            ; hungry: the name holds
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
        lda #SND_SICK
        jsr Sfx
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
.paid   lda #0
        sta Stalls
        sta Stalls+1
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
        jsr DoKeeper
        jmp .done
.not0   cmp #1
        bne .not1
        jsr Scare
        lda Tick                ; no scare falls on a week's last tick, so there is time
        cmp #TICKS_PER_WEEK-1
        bne .done
        jsr WeekA
        jmp .done
.not1   cmp #2
        bne .money
        lda Tick
        cmp #TICKS_PER_WEEK-1
        bne .done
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
        bne .not1
        lda Tick
        cmp #TICKS_PER_WEEK-1
        bne .done
        jsr WeekS
        jmp .done
.not1   cmp #2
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
        ldy LeftWas
        stx LeftWas
        lda Pending             ; an animal is out: the alarm page, before anything else
        beq .calm
        lda #2
        sta OfficeOpen
        bne .done
.calm   cpx #1                  ; the stick pushed left at a gate, nothing in hand: the pen's
        bne .done               ; page. Not if it was held there from the walk to the gate
        cpy #1
        beq .done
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
        IFCONST DEMO            ; a full park with the tyrannosaur out, for the site's pictures
        ldx #PENS-1
.demo   lda .dKind,x
        sta PKind,x
        lda .dFence,x
        sta PFence,x
        lda .dHunger,x
        sta PHunger,x
        lda #1
        sta SC_W+PGRADE,x
        dex
        bpl .demo
        lda #PENS
        sta Built
        lda #2
        sta Price
        lda #28
        sta Crowd
        lda #14
        sta Season
        lda #1
        sta Row
        lda #20
        sta MX
        IF DEMO > 1
        ldx #3
        jsr Escape
        lda #2
        sta SC_W+PPATH+3
        ENDIF
        jmp .demoEnd
.dKind  .byte 0, 2, 3, 5, 1
.dFence .byte 200, 150, 120, 90, 180
.dHunger .byte 10, 60, 140, 30, 90
.demoEnd
        ENDIF
        IFCONST ENDTEST         ; a build for looking at the end screen: see the Makefile
        lda #ENDTEST
        sta Over
        lda #22
        IF ENDTEST = 2
        lda #SEASONS-1
        ENDIF
        sta Season
        ENDIF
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

; ---- a page's work, one piece a frame. OAct says which:
;   1 the vet              2 a better fence         3 sell the animal
;   4 buy an animal        5 the catalogue's next   6 build the pen
;   7 the ticket's price   8 borrow                 9 repay
;  10 sell the park
;  11 stay open           12 clear the path        13 call the wardens
;  30 work out the page's numbers; 31 the rest of the books'
        SUBROUTINE
OfficeOp
        lda OAct
        bne .some
        lda OClose              ; leaving: the books borrowed the top line's money for the stalls
        beq .idle
.leave  ldx #DispA
        jsr NumCash
        jmp RetOp
.idle   lda OSel                ; the bar has left sell the park: it must be chosen twice again
        cmp #4
        beq .ret
        lda #0
        sta SC_W+ARMED
.ret    jmp RetOp
.some   cmp #30
        bcc .act
        jmp Numbers
.act    cmp #10
        bne .notS
        lda SC_R+ARMED          ; ---- sell the park: chosen twice             (sell_park)
        bne .sold
        lda #1
        sta SC_W+ARMED
        jmp OpDone
.sold   lda #4
        sta Over
        lda #1
        sta OClose
        lda #0
        sta OAct
        beq .leave
.notS   ldx Row
        cmp #1
        bne .n1
        lda PKind,x             ; ---- the vet                                  (vet)
        cmp #NO_KIND
        beq .jDone
        lda SC_R+PSICK,x
        beq .jDone
        lda #VET
        jsr Pay
        lda #0
        sta SC_W+PSICK,x
.jDone  jmp OpDone
.n1     cmp #2
        bne .n2
        cpx Built               ; ---- a better fence                           (better_fence)
        bcs .jDone
        ldy SC_R+PGRADE,x
        iny
        cpy #3
        bcs .jDone
        lda Cash
        cmp FenceCostLo,y
        lda Cash+1
        sbc FenceCostHi,y
        bcc .poor
        sec
        lda Cash
        sbc FenceCostLo,y
        sta Cash
        lda Cash+1
        sbc FenceCostHi,y
        sta Cash+1
        tya
        sta SC_W+PGRADE,x
        lda FenceMax,y
        sta PFence,x
        jmp OpDone
.poor   lda #$FF                ; the till cannot pay: the page says so for a second
        sta Msg
        jmp OpDone
.n2     cmp #3
        bne .n3
        lda PKind,x             ; ---- sell the animal: in its pen, and well    (sell_animal)
        cmp #NO_KIND
        beq .jDone
        tay
        lda PState,x
        bne .jDone
        lda SC_R+PSICK,x
        bne .jDone
        clc
        lda Cash
        adc KResaleLo,y
        sta Cash
        lda Cash+1
        adc KResaleHi,y
        sta Cash+1
        jsr CapCash
        lda #NO_KIND
        sta PKind,x
        jmp OpDone
.n3     cmp #4
        bne .n4
        cpx Built               ; ---- buy the animal shown                     (buy_animal)
        bcs .jDone2
        lda PKind,x
        cmp #NO_KIND
        bne .jDone2
        ldy #PENS-1             ; one of each kind
        lda OKind
.own    cmp PKind,y
        beq .jDone2
        dey
        bpl .own
        tay
        lda Season
        lsr
        lsr
        cmp KOut,y
        bcc .jDone2
        lda Cash
        cmp KPriceLo,y
        lda Cash+1
        sbc KPriceHi,y
        bcc .poor
        sec
        lda Cash
        sbc KPriceLo,y
        sta Cash
        lda Cash+1
        sbc KPriceHi,y
        sta Cash+1
        sty PKind,x
        lda #0
        sta PState,x
        sta PHunger,x
        sta SC_W+PSICK,x
.jDone2 jmp OpDone
.n4     cmp #5
        bne .n5
        ldy OKind               ; ---- the next animal that is for sale yet
.nextK  iny
        cpy #KINDS
        bcc .k
        ldy #0
.k      lda Season
        lsr
        lsr
        cmp KOut,y
        bcc .nextK
        sty OKind
        jmp OpDone
.n5     cmp #6
        bne .n6
        cpx Built               ; ---- build this pen, if it is the next        (build_pen)
        bne .jDone2
        lda Cash
        cmp PenCostLo,x
        lda Cash+1
        sbc PenCostHi,x
        bcc .poor2
        sec
        lda Cash
        sbc PenCostLo,x
        sta Cash
        lda Cash+1
        sbc PenCostHi,x
        sta Cash+1
        lda FenceMax
        sta PFence,x
        lda #0
        sta SC_W+PGRADE,x
        inc Built
        jmp OpDone
.poor2  lda #$FF
        sta Msg
        jmp OpDone
.n6     cmp #7
        bne .n7
        ldy Price               ; ---- the ticket: a dollar more, and round again  (set_price)
        iny
        cpy #PRICE_MAX+1
        bcc .p
        ldy #1
.p      sty Price
        jmp OpDone
.n7     cmp #11
        bcc .loan
        cmp #12                 ; ---- the answer to the alarm                  (alarm)
        bcc .answered
        ldy #1
        sty Cleared
        cmp #13
        bcc .answered
        lda WardenT
        bne .answered
        lda #WARDEN_FEE
        jsr Pay
        lda #WARDEN_TICKS
        sta WardenT
.answered
        lda #0
        sta Pending
        sta OAct
        lda #1
        sta OClose
        jmp RetOp
.loan   cmp #8
        bne .n8
        ldy Level               ; ---- borrow $500, or what the bank will still lend  (borrow)
        sec
        lda CreditLo,y
        sbc Debt
        sta T0
        lda CreditHi,y
        sbc Debt+1
        bcc .jDone3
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
        bcc .jDone3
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
.jDone3 jmp OpDone

; Worth: what the park is worth, in T0, T1.                  (worth)
        SUBROUTINE
Worth
        sec
        lda Cash
        sbc Debt
        sta T0
        lda Cash+1
        sbc Debt+1
        sta T1
        ldx #PENS-1
.pen    ldy PKind,x
        cpy #NO_KIND
        beq .none
        clc
        lda T0
        adc KResaleLo,y
        sta T0
        lda T1
        adc KResaleHi,y
        sta T1
.none   dex
        bpl .pen
        ldy Built
        clc
        lda T0
        adc HalfPensLo,y
        sta T0
        lda T1
        adc HalfPensHi,y
        sta T1
        bmi .rts                ; below nothing
        lda #<MONEY_MAX         ; and counted as no more than the till can hold
        cmp T0
        lda #>MONEY_MAX
        sbc T1
        bcs .rts
        lda #<MONEY_MAX
        sta T0
        lda #>MONEY_MAX
        sta T1
.rts    rts

; EndSums: the game is over. The seasons it lasted, what the park is worth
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
        adc #5                  ; closed or shut: ranked by the year
        ldy Over
        cpy #2
        beq .worth
        cpy #4
        bne .ranked
.worth  lda #0                  ; still open: by what it is worth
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
        cmp #4                  ; the top rank is for a park that lasted the ten years, and is full
        bcc .ranked
        ldy Over
        cpy #4
        beq .third
        ldx #PENS-1
.full   ldy PKind,x
        cpy #NO_KIND
        beq .third
        dex
        bpl .full
        bmi .ranked
.third  lda #3
.ranked sta ERank
        ldx #ShNum+3
        jsr NumDisp
        jmp CallEnd

; Pct: A, 0 to 255, as 0 to 99 at X.
        SUBROUTINE
Pct
        stx T2
        ldy #100
        jsr Mul8
        ldx T2
        jmp Small

; Numbers: the numbers the page shows.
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
        jsr Worth
        ldx #ShNum+12
        jsr NumDisp
        lda Name
        ldx #ShNum+15
        jsr Pct
        lda Stalls
        sta T0
        lda Stalls+1
        sta T1
        ldx #DispA
        jsr NumDisp
        jmp .done
.first  lda OPage
        beq .pen
        cmp #1
        beq .books
        jmp .done               ; the alarm has no numbers
.books  ldx #ShNum              ; ---- the books' first three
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
        jsr CalcDraw            ; for the fair price
        lda #31
        sta OAct
        jmp RetOp
.pen    ldx Row
        cpx Built
        bcc .isBuilt
        lda #0                  ; ---- not built: the till, and what building it costs
        sta OVar
        lda PenCostLo,x
        sta T0
        lda PenCostHi,x
        sta T1
        ldx #ShNum+3
        jsr NumDisp
        ldx #ShNum
        jsr NumCash
        jmp .done
.isBuilt
        lda PKind,x
        cmp #NO_KIND
        bne .animal
        lda #1                  ; ---- no animal: the till, and the catalogue
        sta OVar
        ldy OKind
        lda KPriceLo,y
        sta T0
        lda KPriceHi,y
        sta T1
        ldx #ShNum+3
        jsr NumDisp
        ldy OKind
        lda KDraw,y
        ldx #ShNum+6
        jsr Small
        ldy OKind
        lda KWagesLo,y
        sta T0
        lda KWagesHi,y
        sta T1
        ldx #ShNum+9
        jsr NumDisp
        ldx #ShNum
        jsr NumCash
        jmp .done
.animal lda #2                  ; ---- an animal: how it is, and its fence
        sta OVar
        lda PHunger,x
        ldx #ShNum
        jsr Pct
        ldx Row
        lda PFence,x
        ldx #ShNum+3
        jsr Pct
        ldx Row
        ldy PKind,x
        lda KResaleLo,y
        sta T0
        lda KResaleHi,y
        sta T1
        ldx #ShNum+6
        jsr NumDisp
        ldx Row
        ldy SC_R+PGRADE,x
        cpy #2
        bcs .done
        lda FenceCostLo+1,y
        sta T0
        lda FenceCostHi+1,y
        sta T1
        ldx #ShNum+9
        jsr NumDisp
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
        lda Over
        bne .turn
        lda Msg                 ; what the keeper just did, or why he could not
        beq .turn
        and #7
        clc
        adc #LINE_MSG1-1
        tax
        lda Frame
        lsr
        bcc .news               ; it counts down every other frame
        lda Msg
        sbc #8
        cmp #8
        bcs .keep
        lda #0
.keep   sta Msg
        jmp .news
.turn   lda Frame               ; news, turn about with the money
        and #$40
        beq .status
        ldx Over                ; the game is over
        dex
        bpl .news
        lda Cleared             ; the path is cleared: that, every other time
        beq .need
        ldx #LINE_SALARM
        lda Frame
        bmi .news
.need   ldy Row                 ; what the pen he stands in needs most
        ldx #LINE_NNOTBUILT
        cpy Built
        bcs .news
        ldx #LINE_NEMPTY
        lda PKind,y
        cmp #NO_KIND
        beq .news
        ldx #LINE_NLOOSE
        lda PState,y
        bne .news
        ldx #LINE_NMEND
        lda PFence,y
        cmp #WEAK+32
        bcc .news
        ldx #LINE_NVET
        lda SC_R+PSICK,y
        bne .news
        ldx #LINE_NFEED
        lda PHunger,y
        cmp #HUNGRY
        bcs .news
        ldx #LINE_NWELL
.news   jsr SetLine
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
.drawn  lda TFrames             ; the tyrannosaur crosses the screen
        lsr
        lsr
        and #$7F
        eor #$7F
        clc
        adc #4
        ldx #0
        jsr TPosObj
        sta WSYNC
        sta HMOVE
        VBLANK_END
        lda #227
        sta TIM64T
        lda #$D2
        sta COLUBK
        lda #$46
        sta COLUP0
        lda #5                  ; twice as wide, as in the park
        sta NUSIZ0
        lda #$F4
        sta COLUPF
        ldx #6
        jsr TGap
        ldy #TDINO_H-1
.dino   lda TDino,y
        sta WSYNC
        sta GRP0
        sta WSYNC
        dey
        bpl .dino
        sta WSYNC
        lda #0
        sta GRP0
        sta NUSIZ0
        lda #$FF                ; the ground
        sta PF0
        sta PF1
        sta PF2
        sta WSYNC
        sta WSYNC
        lda #0
        sta PF0
        sta PF1
        sta PF2
        ldx #6
        jsr TGap
        lda #$2A
        sta T2
        ldx #LINE_KEEPERS
        jsr TDrawX
        lda #$0E
        sta T2
        ldx #LINE_PADDOCK
        jsr TDrawX
        ldx #10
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
; park is worth, a rank, and a badge for each thing done well. Fire goes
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
        ldx #$40                ; green for a park still open, red for one that is not
        lda Over
        lsr
        bcs .bk                 ; (closed and shut down are the odd ones)
        ldx #$C0
.bk     stx COLUBK
        ldx #8
        jsr TGap
        lda #$0E
        sta T2
        lda Over                ; closed by the bank, still open, or shut down
        clc
        adc #LINE_ECLOSED-1
        tax
        jsr TDrawX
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
.gone   ldx #LINE_GONE          ; "GONE IN 19" and the year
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
        ldx #LINE_FULLPARK
        ldy #1
        lda #NO_KIND
        cmp PKind
        beq .no3
        cmp PKind+1
        beq .no3
        cmp PKind+2
        beq .no3
        cmp PKind+3
        beq .no3
        cmp PKind+4
        bne .b3
.no3    dey
.b3     tya
        jsr TBadge
        ldx #LINE_NOESCAPE
        ldy #1
        lda Escapes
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
        BANK_START 4
        BANK_END 4
; ============================== bank 5: the pages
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

; PriceLine: label X and a price of Y dollars.
        SUBROUTINE
PriceLine
        jsr SetLab
        lda DollarLo,y
        sta T48Ptr+8
        lda DollarHi,y
        sta T48Ptr+9
        lda DollarLo
        sta T48Ptr+6
        sta T48Ptr+10
        lda DollarHi
        sta T48Ptr+7
        sta T48Ptr+11
        jmp Show

; ---- a page. Entered from the park, late in a frame.
        SUBROUTINE
Office
        lda #0
        sta Msg
        sta OSel
        sta OKind
        sta OClose
        sta AUDV0
        ldx OfficeOpen          ; 1 the pen's page, 2 the alarm
        dex
        beq .which
        ldx #2
.which  stx OPage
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
        ldx OPage               ; which menu: the pen's three, the books, the alarm
        beq .pens
        inx
        inx
        bne .menu
.pens   ldx OVar
.menu   ldy MenuLen,x
        lsr
        bcs .fire
        and #$18                ; now bit 3 up, bit 4 down
        beq .op
        and #$08
        bne .up
        inc OSel
        cpy OSel
        bne .op
        lda #0
        sta OSel
        beq .op
.up     dec OSel
        bpl .op
        dey
        sty OSel
.op     jmp CallOp
.fire   lda PageBase,x          ; which action: by menu and line
        clc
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
        sbc #21                 ; 21 the books, 22 back to the pen
        eor #1
        sta OPage
        lda #0
        sta OSel
        lda #30
        sta OAct
        jmp CallOp
Acts    .byte 6, 8, 21, 23              ; a pen not built
        .byte 4, 5, 8, 21, 23           ; no animal
        .byte 1, 2, 3, 21, 23           ; an animal
        .byte 7, 8, 9, 22, 10           ; the books
        .byte 11, 12, 13                ; the alarm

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
        beq .title
        cmp #1
        bne .alarm
        jmp DrawBooks
.alarm  jmp DrawAlarm
.title  lda Row                 ; the pen's number, or that the till cannot pay
        clc
        adc #LINE_PEN0
        tax
        lda Msg
        beq .named
        sbc #4                  ; (the carry is clear: five at a time)
        bcs .count
        lda #0
.count  sta Msg
        ldx #LAB_CASH           ; "CASH   SHORT"
        jsr SetLab
        lda SLabHi+LAB_SHORT
        sta T48Ptr+7
        sta T48Ptr+9
        sta T48Ptr+11
        lda SLabLo+LAB_SHORT
        sta T48Ptr+6
        clc
        adc #5
        sta T48Ptr+8
        adc #5
        sta T48Ptr+10
        jsr Show
        jmp .shown
.named  jsr DrawX
.shown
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

; ---- a pen not built
Draw0
        NUM LAB_CASH, 0
        NUM LAB_COST, 1
        ldx #6
        jsr Gap
        lda #0
        jsr MenuCol
        ldx #LINE_BUILD
        lda Row
        cmp Built
        beq .next
        ldx #LINE_NOTYET        ; pens are built in order
.next   jsr DrawX
        MENU 1, LINE_BORROW
        MENU 2, LINE_BOOKS
        MENU 3, LINE_BACK
        jmp OBottom

; ---- no animal: the catalogue
Draw1
        NUM LAB_CASH, 0
        ldx #3
        jsr Gap
        lda OKind
        clc
        adc #LINE_K0
        tax
        jsr DrawX
        NUM LAB_COST, 1
        NUM LAB_DRAW, 2
        NUM LAB_WAGES, 3
        ldx #6
        jsr Gap
        MENU 0, LINE_BUY
        MENU 1, LINE_NEXT
        MENU 2, LINE_BORROW
        MENU 3, LINE_BOOKS
        MENU 4, LINE_BACK
        jmp OBottom

; ---- an animal
Draw2
        ldx Row
        lda PKind,x
        clc
        adc #LINE_K0
        tax
        jsr DrawX
        NUM LAB_HUNGER, 0
        NUM LAB_FENCE, 1
        ldy Row                 ; how it is
        ldx #LINE_OUT
        lda PState,y
        bne .state
        ldx #LINE_SICK
        lda SC_R+PSICK,y
        bne .state
        ldx #LINE_HUNGRY
        lda PHunger,y
        cmp #HUNGRY
        bcs .state
        ldx #LINE_WELL
.state  jsr DrawX
        ldx #6
        jsr Gap
        MENU 0, LINE_VET
        lda #1
        jsr MenuCol
        ldx Row
        lda SC_R+PGRADE,x
        cmp #2
        bcc .better
        ldx #LINE_BEST
        jsr DrawX
        jmp .sell
.better clc
        adc #LAB_TIMBER
        tax
        ldy #ShNum+9
        jsr DrawLN
.sell   lda #2
        jsr MenuCol
        NUM LAB_SELL, 2
        MENU 3, LINE_BOOKS
        MENU 4, LINE_BACK
        jmp OBottom

; ---- the books
DrawBooks
        ldx #2
        jsr Gap
        lda #$0A
        sta T2
        NUM LAB_CASH, 0
        NUM LAB_DEBT, 1
        NUM LAB_COST, 2
        NUM LAB_TAKEN, 3
        ldx #LAB_STALLS
        ldy #DispA
        jsr DrawLN
        NUM LAB_WORTH, 4
        NUM LAB_NAME, 5
        lda DrawNow             ; the price the visitors think fair
        asl
        rol
        rol
        and #3
        tay
        iny
        ldx #LAB_FAIR
        jsr PriceLine
        ldx #2
        jsr Gap
        lda #0
        jsr MenuCol
        ldy Price
        ldx #LAB_TICKET
        jsr PriceLine
        MENU 1, LINE_BORROW
        MENU 2, LINE_REPAY
        MENU 3, LINE_GOBACK
        lda #4
        jsr MenuCol
        lda SC_R+ARMED          ; chosen once: it asks, in another colour, to be chosen again
        beq .unsure
        lda #$3A
        sta T2
.unsure ldx #LINE_SELLPARK
        jsr DrawX
        jmp OBottom

; ---- the alarm
DrawAlarm
        ldx #LINE_ALARM
        jsr DrawX
        ldx #6
        jsr Gap
        ldy #0                  ; the first animal that is out
.who    lda PKind,y
        cmp #NO_KIND
        beq .nw
        lda PState,y
        bne .found
.nw     iny
        cpy #PENS-1
        bcc .who
.found  lda PKind,y
        cmp #NO_KIND
        bne .name
        lda #0
.name   clc
        adc #LINE_K0
        tax
        jsr DrawX
        ldx #LINE_OUT
        jsr DrawX
        ldx #10
        jsr Gap
        MENU 0, LINE_STAY
        MENU 1, LINE_CLEAR
        MENU 2, LINE_WARDENS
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
        sta Msg
        sta OfficeOpen
        jmp RetOffice

        BANK_END 5
        BANK_START 6
        BANK_END 6
        BANK_START 7
        BANK_END 7
