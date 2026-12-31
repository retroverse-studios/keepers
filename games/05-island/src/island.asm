; island.asm: Island.
;
; A 32K cartridge with RAM of its own (type 3E), 262 lines a frame.
;
; The rules are the Python version's, sims/island_model.py, and tools/compare.py
; holds this file to it tick by tick: same order of work, same random numbers.
; Change a rule there first, then here.
;
; A tick is four frames. Each frame has two spells of spare time, one before
; the picture (V) and one after (O), so a tick's work is cut into parts:
;
;   V0 the governor; what a season has cost O1 the money, as the strip shows it
;   V1 one row's farms, boats and workshops O2 the people, food and mood
;   V2 the cloud; the clock and the week
;   V3 the season's account                 O3 read the stick; open a page
;
; After every picture, Plan (slice 1) works out who is drawn where.
;
; The cartridge's 32K is sixteen slices of 2K. The last is always at $F800.
; One of the others, or one of 32 RAM banks of 1K, is in the window below it, at
; $F000: write a slice's number to $3F, or a RAM bank's to $3E. The RAM is read
; at $F000 and written at $F400. So code that works on the RAM directly has to
; be in the last slice, or go through one of its small routines (RdF, WrF).

        PROCESSOR 6502
        INCLUDE "tia.inc"
        INCLUDE "frame.inc"
        INCLUDE "numdisp.inc"
T48_NO_PREP     = 1             ; the words here set the six pointers themselves
        INCLUDE "text48.inc"
        INCLUDE "gen/tables1.inc"
        INCLUDE "gen/qrtab.inc"

SL_ISLE         = 0             ; the picture: the island
SL_PLAN         = 1             ; who is drawn where in it, and the sound
SL_RULES        = 2             ; the rules, but for those that go through the squares, which are in the last
SL_STRIP        = 3             ; the two status strips
SL_TITLE        = 4
SL_SUMS         = 5             ; the pages' sums, and the end screen's
SL_PAGES        = 6             ; the pages, and the end screen
SL_LABELS       = 7             ; labels and numbers,
SL_WORDS        = 8             ; and lines of words, for those
SL_CODE         = 9             ; the report's QR code: its screen and its squares (shared/qr/code.inc),
SL_PACK         = 10            ; what it says (pack.inc),
SL_MESS         = 11            ; and that as the code's message (shared/qr/message.inc)
SL_PACK2        = 12            ; the rest of what it says (pack2.inc)
SL_FIXED        = 15            ; the last

RAM_ISLE        = 0             ; the RAM bank with the squares, and the report's notes
RAM_OLDS        = 1             ; more notes: the buildings that others have followed
RAM_QR          = 2             ; the QR code's letters and message,
RAM_PIC         = 3             ; and its squares

; ---- RAM bank RAM_ISLE. Never read the write addresses: a read there writes
; rubbish. So no INC, DEC or shifts on this memory: read, change, write.
SC_R            = $F000
SC_W            = $F400
SKIND           = 0             ; 30: what stands on each square, 0-5, or 6 for nothing
SGROW           = 30            ; 30: what it has made so far; READY and over, it waits to be gathered
SFLAG           = 60            ; 30: bit 0 a hired hand, bit 1 broken
SPIC            = 90            ; 30: for the picture: the low byte of the square's
V_DUE           = 120           ; 2: the costs of the season about to end, in tens of dollars
; the report's notes (notes.inc). Two bytes each, low then high, unless it says otherwise
V_GOT           = 122           ; 8, 8: times gathered: by a hand, by kind; and 4 on, by the governor
V_FULL          = 138           ; money the till had no room for, in tens of dollars,
V_WASTE         = 140           ; and food the stores had none for
V_MEND          = 142           ; what mending cost, in tens of dollars
V_LAY           = 144           ; weeks buildings lay broken, added up
V_CROWD         = 146           ; weeks with too few roofs,
V_IDLE          = 148           ; weeks the hands would not work,
V_HUNG          = 150           ; and hungry weeks,
V_HUNG1         = 152           ; 1: the season of the first of them, from 1
V_SHORTS        = 153           ; 1: seasons the till could not pay in full,
V_SHORT1        = 154           ; 1: and the first of them, from 1
V_STORMS        = 155           ; 1: storms,
V_STOP          = 156           ; 1: those that a sea wall stopped,
V_WRECK         = 157           ; 1: and buildings broken by the rest
V_SPOILT        = 158           ; times what was made was left to spoil
V_TAXES         = 160           ; all the taxes, in tens of dollars
V_OLDS          = 162           ; 1: how many buildings others have followed on their square. OLDS+1: more than there are lines for
V_UNT           = 163           ; 5: and that, but 127 at most; what they cost, less what they fetched; and what they and their hands cost to keep
V_GONE          = 168           ; 5: the same of all that were pulled down
; and in its second page, as each season ended:
S_PEOPLE        = 0             ; 40
S_MOOD          = 40            ; 40
S_RATE          = 80            ; 40: the tax
S_FOOD          = 120           ; 40 low bytes and 40 high
BOOKS           = 200           ; 40: and each year: the cash, 10 low bytes and 10 high, and the debt, the same
; and in its third, the building on each square, or the last there was: seven lots of 30.
; In RAM bank RAM_OLDS are those that others have followed, eight bytes to each, in the same order
F_KIND          = 0             ; its kind and 1. 0: there has been none. In the other bank, and the square * 8
F_BUILT         = 1             ; the season it was built in,
F_GONE          = 2             ; and pulled down, and $40 if it was broken then
NOT_GONE        = $FF
F_FIRST         = 3             ; the first season a hand was paid in,
F_PAID          = 4             ; and the wages paid
F_BROKE         = 5             ; times a storm broke it,
F_SPOIL         = 6             ; and times what it made was left to spoil
F_N             = 7
N_ROWS          = $200
OLDS            = 44            ; as many as a report could have room for: a building that has gone takes 16 bits at the least
        IF OLDS * 16 < 5*[PK_MOST-1] - 194 - 30 - 15 - 9
            ECHO "a report may have room for more buildings than there are lines"
            ERR
        ENDIF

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
; The report's code is made and shown in the first part, up to KeepEnd: see code_zp.inc
Frame           ds 1
Sub             ds 1            ; which of the tick's four frames
TickNo          ds 2            ; ticks played
Tick            ds 1            ; 0-63 in the week
Week            ds 1            ; 0-12
Turn            ds 1            ; the row whose turn it is
Dry             ds 1            ; this year, a farm grows on this many of its turns in four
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
PplBcd          ds 1            ; the people, the food (hundreds, then the rest) and the mood, in tens and units
FoodH           ds 1
FoodBcd         ds 1
MoodBcd         ds 1
StripNo         ds 1            ; 0: the strip at the top is next. 1: the one at the bottom
KeepEnd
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
Over            ds 1            ; 0 playing, 1 recalled, 2 ten years, 3 resigned, 4 sent home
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
Snd             ds 1            ; the sound playing
SndT            ds 1            ; frames it has left; $FF = just asked for
ShopOpen        ds 1            ; not 0: the game is stopped and a page is on screen
KeepFrom                        ; a new game clears everything before this
Rand            ds 2
Level           ds 1            ; 0 easy, 1 normal, 2 hard
SndOff          ds 1
Armed           ds 1            ; not 0: resign has been chosen once, and waits for a second fire
curslice        ds 1            ; the slice in the window: what a call to the last slice goes back to
RamEnd
rp              = MPtr          ; where RamRd and RamWr look (the pictures' and the words', only while they are drawn)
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
EFrames         = StickNow      ; frames since the game ended
ESel            = ShSel         ; the line of the menu chosen: 0 the report's code, 1 back to the title
T48Ptr          = MPtr          ; the strips borrow the pictures' pointers
T48Line         = TmpC0
T48Tmp          = TmpC1
BandNo          = M1            ; the row being drawn,
BandG           = M2            ; and where its gauge's four bytes are
Levels          = MPtr          ; 6: what a row's squares have made, 0 to 4: see SqRow
SqGrow          = T1            ; what the square asked about has made,
SqFlag          = T2            ; and its hand, and whether it is broken: see SqNow
        IF RamEnd > $F0
            ECHO "too little room left for the stack"
            ERR
        ENDIF

        INCLUDE "code_zp.inc"
        INCLUDE "notes.inc"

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

; ============================== slice 0: the picture
        SEG rom
        SLICE_START SL_ISLE

        INCLUDE "gen/tables0.inc"
        SAME_PAGE AisleGfx, AisleEnd

        INCLUDE "pos.inc"

; ---- the island: five bands of six squares, a gauge under each, and the path
; below them, where the governor walks and the weather passes.
        SUBROUTINE
Isle
        lda #>SqGfx             ; the strip borrowed the pictures' pointers
        sta MPtr+1
        sta MPtr+3
        sta MPtr+5
        sta MPtr+7
        sta MPtr+9
        sta MPtr+11
        lda #6                  ; three copies of each player, 32 pixels apart
        sta NUSIZ0
        sta NUSIZ1
        lda #COL_SQ
        sta COLUP0
        sta COLUP1
        lda #COL_GAUGE
        sta COLUPF
        ldx #0
        stx BandNo
        stx BandG
.band   sta WSYNC               ; both players are placed on this line: they always go to the same two places
        lda #$10                ; 2
        sta HMP0                ; 5
        lda #0                  ; 7
        sta HMP1                ; 10
        ldx BandNo              ; 13
        lda RowBase,x           ; 17
        tax                     ; 19
        nop
        nop
        nop
        nop
        nop                     ; 29
        sta RESP0               ; 32
        nop                     ; 34
        sta RESP1               ; 37
        jsr SqPics              ; the six pointers: they are in the RAM. It takes some of the next line
        sta WSYNC
        sta HMOVE               ; 3
        lda #COL_LAND           ; 5
        sta COLUBK              ; 8
        ; The six pictures of a line are written to the two players as the beam
        ; passes: each player is drawn three times and is given a new picture
        ; between its copies. That loop is exactly one line, 76 cycles, and must
        ; start 61 cycles into a line. It is under 128 bytes with the gauge's, so starting
        ; it on a multiple of 128 keeps both inside one page.
        jmp .go                 ; 11
        ALIGN 128
.go     ldy #ROW_H-1            ; 13
        ldx #9                  ; 15
.wait   dex
        bne .wait               ; 59
        nop                     ; 61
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
        IF >.go != >*
            ECHO "the row's loop crosses a page"
            ERR
        ENDIF
        ; ---- the gauge: two lines of playfield. A square is four playfield
        ; dots wide. The playfield is drawn twice across the screen, so each
        ; register is written twice a line: once for each half.
        ldx BandG               ; 63
        ldy #2                  ; 65
.g      sta WSYNC
        lda #0                  ; 2
        sta PF0                 ; 5
        lda Gauge,x             ; 9
        sta PF1                 ; 12  square 1
        lda Gauge+1,x           ; 16
        sta PF2                 ; 19  squares 2 and 3
        lda #0                  ; 21
        sta GRP0                ; 24  the squares are done: before the first is reached
        sta GRP1                ; 27
        lda Gauge+2,x           ; 31
        sta PF0                 ; 34  square 4: after the left PF0 is drawn, before the right
        lda Gauge+3,x           ; 38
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
        dey                     ; 68
        bne .g                  ; 71
        IF >.g != >*
            ECHO "the gauge's loop crosses a page"
            ERR
        ENDIF
        ; ---- the path
        jmp .path
        ALIGN 32                ; keeps the cloud's positioning loop inside one page
.path   lda AttX
        ldx #0
        jsr PosObject
        lda CldX                ; as PosObject, but here in the line: far to the right, the
        ldx #1                  ; governor's strobe leaves no time for a call before the line ends
        sec
        sta WSYNC
.div    sbc #15
        bcs .div
        IF >.div != >[.div+4]
            ECHO "the cloud's positioning loop crosses a page"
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
        cpy BandNo
        bne .ng
        lda GovGfx
.ng     sta G0
        lda #<GfxNone
        ldy CldBand
        cpy BandNo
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
        lda #6                  ; 29
        sta NUSIZ0
        sta NUSIZ1              ; 35
        lda #COL_SQ
        sta COLUP0
        sta COLUP1              ; 43
        lda BandG
        clc
        adc #4
        sta BandG               ; 53
        inc BandNo              ; 58
        lda BandNo
        cmp #ROWS               ; 63
        bcs .done
        jmp .band               ; 68
.done   inc StripNo
        jmp StripGo             ; the strip at the bottom

        SLICE_END SL_ISLE

SPOILING        = 80            ; what a square has made, at which its picture begins to blink

; ============================== slice 1: who is drawn where
        SLICE_START SL_PLAN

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
        cpx #ROWS
        bcc .row
        ldx #0
.row    stx PlanRow
        lda RowBase1,x
        tax
        jsr SqRow
        ldx PlanRow
        lda Row41,x
        tax                     ; where the row's four bytes are
        ldy Levels
        lda GM,y
        sta Gauge,x             ; square 1, in PF1
        ldy Levels+1
        lda GL,y
        ldy Levels+2
        ora GLH,y
        sta Gauge+1,x           ; squares 2 and 3, in PF2
        ldy Levels+3
        lda GLH,y
        sta Gauge+2,x           ; square 4, in PF0
        ldy Levels+4
        lda GMH,y
        ldy Levels+5
        ora GM,y
        sta Gauge+3,x           ; squares 5 and 6, in PF1 again
        rts

; Sounds, by number. Mode: 0 one note, 1 rising, 2 falling, 3 warble.
SndLen  .byte 0,  6,  6, 12, 16, 20, 18, 24
SndC    .byte 0,  8,  4,  4, 12, 12,  8,  6
SndF    .byte 0, 28,  9,  6,  8, 14, 18, 20
SndV    .byte 0,  2,  5,  7,  8,  7,  8,  7
SndMode .byte 0,  0,  0,  1,  1,  2,  0,  2

        INCLUDE "gen/tables4.inc"

        SLICE_END SL_PLAN

; ============================== slice 2: the rules
        SLICE_START SL_RULES

Seed    .word 1                 ; tools/compare.py writes these three
TestMode .byte 0, 1             ; 1: skip the title. Then the level

; Each routine is the Python method named beside it. Those that go through the squares are in
; the last slice, where the RAM the squares are in can be reached at once.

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

; ---- a tick's first quarter: the governor; and in a season's last tick, what it has cost.
; Nothing that counts can change after him before it is paid, and then there is no time for this.
        SUBROUTINE
V0      jsr DoGov
        lda Tick
        cmp #TICKS_PER_WEEK-1
        bne .rts
        lda Week
        cmp #WEEKS-1
        bne .rts
        jsr Costs
        ldx #V_DUE
        lda T0
        jsr WrF
        inx
        lda T1
        jmp WrF
.rts    rts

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
        jmp GovGather
.mended jmp Mended
.rts    rts
.free   ldx Sq
        lda FireNow
        beq .move
        jsr WorkHere
        beq .rts                ; nothing to do here: he stands
        cmp #2
        bne .gather
        lda MendTab,y           ; mend: paid for now, on the debt if the till is empty
        sta T0
        lda #0
        sta T1
        sec
        lda Cash
        sbc T0
        sta Cash
        bcs .paid
        dec Cash+1
.paid   ldx #V_MEND             ; for the report
        jsr AddN
        jsr Owe
        ldx Sq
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
        ldy ColOf,x
        cmp #1
        bne .notL
        cpy #0
        beq .rts2
        dex
        bpl .walk               ; always
.notL   cmp #2
        bne .notR
        cpy #COLS-1
        beq .rts2
        inx
        bne .walk               ; always
.notR   cmp #3
        bne .notU
        cpx #COLS
        bcc .rts2
        txa
        sbc #COLS
        tax
        bpl .walk               ; always
.notU   cpx #SQUARES-COLS
        bcs .rts2
        txa
        adc #COLS
        tax
.walk   stx Sq
        lda #ROW_TICKS
        sta Busy
.rts2   rts

; Fresh8R: Fresh8, for Weather: it takes more room and less time.
        SUBROUTINE
Fresh8R
        REPEAT FRESH-1
        lsr Rand+1
        ror Rand
        bcc .noTap
        lda Rand+1
        eor #$B4
        sta Rand+1
.noTap
        SUBROUTINE
        REPEND
        jmp Rand8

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
        jsr Fresh8R
        cmp StormTab,x
        bcs .rain
        lda #2
        bne .make               ; always
.rain   cmp WetTab,x
        bcs .rts
        lda #1
.make   sta Cloud
        jsr Fresh8R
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
        jmp NewCloud
.rts    rts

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
        ldx #1
        stx T2                  ; not 0: fed
        ldy Mood
        cpy #RESTLESS
        bcs .calm
        txa
.calm   sta MaskA               ; not 0: the hands would not work. For the report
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
.roomy  jsr NoWeek              ; for the report
        ldx Tax                 ; the tax, a good week and the clinic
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
        adc Takings
        sta Takings
        lda T1
        adc Takings+1
        sta Takings+1
        ldx #V_TAXES
        jsr AddN
        clc
        lda T0
        adc Cash
        sta Cash
        lda T1
        adc Cash+1
        sta Cash+1
        jsr CapS
        jsr HandsPaid
        ldx #V_DUE              ; what it cost was worked out in V0
        jsr RdF
        sta T0
        inx
        jsr RdF
        sta T1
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
        jsr NoShort
.paid   jsr NoSeason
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
        jsr SqCosts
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
        clc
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
        NUMDISP_BODY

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

; ---- a new game. The RAM is clear
        SUBROUTINE
InitGame
        ldx #SQUARES-1
.fill   lda #NO_KIND
        jsr WrF                 ; SKIND is the first of the bank
        dex
        bpl .fill
        ldx #SPIC+SQUARES-1
.blank  lda #<SqBLANK
        jsr WrF
        dex
        cpx #SPIC-1
        bne .blank
        ldx #START_HOUSES
        lda #HOUSES
        jsr .stands
        ldx #START_FARM
        lda #FARM
        jsr .stands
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
        jsr WrF
        dex
        bpl .demo
        ldx #SGROW+2*SQUARES-1
.demo2  lda DemoGrow-SGROW,x
        jsr WrF
        dex
        cpx #SGROW-1
        bne .demo2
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
        jmp PplDisp
; a building of kind A stands on square X from the start; and its notes
.stands jsr WrF
        clc
        adc #1
        jsr WrB                 ; F_KIND is the first
        txa
        adc #F_GONE*SQUARES     ; carry is clear. It was built in season 0
        tax
        lda #NOT_GONE
        jmp WrB
        IFCONST DEMO
DemoKinds .byte 1, 0, 2, 0, 6, 4,  6, 2, 0, 3, 2, 1,  4, 2, 2, 0, 0, 1,  1, 0, 5, 2, 6, 6,  6, 6, 0, 6, 6, 1
DemoGrow  .byte 30, 50, 0, 64, 0, 0,  0, 0, 20, 40, 0, 64,  0, 0, 0, 70, 10, 33,  48, 16, 0, 0, 0, 0,  0, 0, 60, 0, 0, 5
DemoFlags .byte 1, 1, 0, 0, 0, 0,  0, 0, 1, 1, 0, 0,  0, 0, 0, 0, 1, 2,  0, 1, 0, 0, 0, 0,  0, 0, 0, 0, 0, 1
        ENDIF

; ---- after the picture: the strips' numbers, the stick, and which quarter of the tick is next
        SUBROUTINE
ORules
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
        rts

        NOTES_RULES

        TABLES_RULES
        SLICE_END SL_RULES

; ============================== slice 3: the status strips
        SLICE_START SL_STRIP

        INCLUDE "gen/tables2.inc"    ; first, where its pages waste least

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
        jmp SBack

SetLine SETLINE LineLo, LineHi

        IF (* & $FF) + 95 > 256
        ALIGN 256
        ENDIF
Text48  TEXT48_BODY

        SLICE_END SL_STRIP

; ============================== slice 4: the title screen
        SLICE_START SL_TITLE

TText48 TEXT48_BODY

; TPos: put object X at x = A. As PosObject in pos.inc, which slice 0 has.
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
        jsr DarkEnd             ; tools/compare.py: straight to the game
        FRAME_START
        jmp TBack
.show   lda #0
        sta TSel
        lda #$FF                ; nothing counts as newly pressed on the way in
        sta TPrev
        jsr DarkEnd             ; the frame that led here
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
        jmp TBack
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

        SLICE_END SL_TITLE

; ============================== slice 5: the pages' sums, and the end's
        SLICE_START SL_SUMS

        SUBROUTINE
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

; ------------------------------------------------------------ the pages' sums
; ShopOp. ShAct says what was asked for:
;   1 build   2 pull down   3 hire the hand or let him go   4 borrow   5 repay
;   6 the next kind   7 the kind before   8 the page has just opened
;   10 nothing, but the screen has changed
;   13 resign   14 the next rate of tax   16, 17, 18 the report's notes of a building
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
.armed  rts
.some   cmp #13
        bne .notUp
        lda Armed               ; ---- resign: chosen twice                    (resign)
        bne .sold
        inc Armed
        lda #0
        sta ShAct
        rts
.sold   lda #3
        sta Over
        inc ShClose
        lda #0
        sta ShAct
        sta Armed
        rts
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
        jmp .info
.n14    cmp #16
        bcc .n16                ; 10
        beq .tell
        cmp #17
        beq .went
        jsr NoLine
.n16    jmp .info
.tell   jsr NoBuild             ; the notes of a building take two steps
        lda #18
        bne .step               ; always
.went   jsr NoGone
        jmp .info
.act    cmp #1
        bne .not1
        ; ---- build                                                           (build)
        jsr SqNow
        cpy #NO_KIND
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
        jsr NewSq
        lda #SND_BUILD
        jsr SfxNow
        lda #16
.step   sta ShAct
        rts
.toInfo jmp .info
.not1   cmp #2
        bne .not2
        ; ---- pull down: half the cost back, or nothing if it is broken       (pull_down)
        jsr SqNow
        cpy #NO_KIND
        beq .toInfo
        lda SqFlag
        and #2
        bne .gone
        clc
        lda Cash
        adc Resale,y
        sta Cash
        bcc .c
        inc Cash+1
.c      jsr CapS
        lda #0
        beq .left               ; always
.gone   lda #$40
.left   ora Season              ; the season it went, and was it broken? For the report
        tay
        lda ShSlot
        clc
        adc #F_GONE*SQUARES
        tax
        tya
        jsr WrB
        ldx ShSlot
        ldy #NO_KIND
        jsr NewSq
        lda #SND_MEND
        jsr SfxNow
        lda #17
        bne .step               ; always
.not2   cmp #3
        bne .not3
        ; ---- hire a hand, or let him go                                      (set_hand)
        jsr SqNow
        lda MakesTab,y
        beq .toInfo2            ; nothing to gather here
        lda SqFlag
        and #1
        bne .letGo
        jsr Spare
        beq .toInfo2            ; no one to hire
        ldx ShSlot
        jsr SqNow
        sec                     ; a season's wage on hiring, on the debt if the till is empty
        lda Cash
        sbc WageTab,y
        sta Cash
        bcs .waged
        dec Cash+1
.waged  jsr Owe
        jsr Hired
        jmp .info
.letGo  jsr LetGo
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
        lda ColOf,x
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
        jsr SqNow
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
        lda SqFlag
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
.made   lda SqGrow              ; a building: how near it is to ready, of a hundred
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
        jmp .setAct

        ; ---- step two
.infoB  lda ShPage
        beq .makesB
        jsr CostS               ; the books: the season's costs, and the tax to come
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
        rts

        ; ---- step three
.infoC  lda ShPage
        beq .sellC
        jsr Spare               ; the books: the hands still to be hired
        ldx #ShNum+9
        jsr Small
        lda #12
        bne .setAct
.sellC  jsr SqNow               ; a building: what pulling it down brings
        lda SqFlag
        and #2
        bne .sell0
        lda Resale,y
        bne .sellN              ; always
.sell0  lda #0
.sellN  sta T0
        lda #0
        sta T1
        ldx #ShNum+9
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
; is worth and the rank, for the end screen.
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
        jsr Worth
        lda ProdLo
        sta EKinds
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
        rts

        NOTES_SUMS

        TABLES_SUMS
        SLICE_END SL_SUMS

; ============================== slice 6: the pages, and the end screen
        SLICE_START SL_PAGES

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
        sta WSYNC
        lda #$2E
        sta T2
        lda #LINE_NAME0
        clc
        adc ShShow
        tax
        jmp ShLine

; ---- the pages. A new press of fire where there is no work opens one for the square the
; governor stands at, and time stops. At an empty square it says what can be
; built. At a building it hires a hand or pulls the place down. Both lead
; to the books, where the loan and the tax are. Up and down choose a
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
ShIn    OVERSCAN_END            ; see out the island's last frame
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
.ask    jsr DoOp                ; the sums, in slice SL_SUMS
        jmp OpBack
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
        jsr ShLine
        ldx #LAB_CASH
        ldy #DispA
        jsr ShLab
        jsr DrawPic
        lda #$0A
        sta T2
        ldx #LAB_COST
        ldy #ShNum
        jsr ShLab
        ldx #LAB_MAKES
        ldy #ShNum+3
        jsr ShLab
        ldx #LAB_WAGES
        ldy #ShNum+6
        jsr ShLab
        TGAP 3
        lda #0
        jsr MenuCol
        ldx #LINE_BUILDIT
        jsr ShLine
        lda #1
        jsr MenuCol
        ldx #LINE_NEXT
        jsr ShLine
        lda #2
        jsr MenuCol
        ldx #LINE_SEEBOOKS
        jsr ShLine
        lda #3
        jsr MenuCol
        ldx #LINE_BACK
        jsr ShLine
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
        jsr ShLab
        lda #$0A
        sta T2
        ldx #LAB_READY
        ldy #ShNum
        jsr ShLab
        ldx #LAB_MAKES
        ldy #ShNum+3
        jsr ShLab
        ldx #LAB_WAGES
        ldy #ShNum+6
        jsr ShLab
        TGAP 4
        lda #0
        jsr MenuCol
        lda #LINE_HIRE
        clc
        adc ShHand
        tax
        jsr ShLine
        lda #1
        jsr MenuCol
        ldx #LAB_SELL
        ldy #ShNum+9
        jsr ShLab
        lda #2
        jsr MenuCol
        ldx #LINE_SEEBOOKS
        jsr ShLine
        lda #3
        jsr MenuCol
        ldx #LINE_BACK
        jsr ShLine
        jmp ShWait

        SUBROUTINE
Books   lda #$62
        sta COLUBK
        TGAP 3
        lda #$0E
        sta T2
        ldx #LINE_BOOKS
        jsr ShLine
        TGAP 1
        lda #$0A
        sta T2
        ldx #LAB_CASH
        ldy #DispA
        jsr ShLab
        ldx #LAB_DEBT
        ldy #ShNum
        jsr ShLab
        ldx #LAB_COSTS
        ldy #ShNum+3
        jsr ShLab
        ldx #LAB_TAXES
        ldy #ShNum+6
        jsr ShLab
        ldx #LAB_HANDS
        ldy #ShNum+9
        jsr ShLab
        ldx #LAB_WORTH
        ldy #ShNum+12
        jsr ShLab
        TGAP 1
        lda #0
        jsr MenuCol
        ldx #LINE_BORROW
        jsr ShLine
        lda #1
        jsr MenuCol
        ldx #LINE_REPAY
        jsr ShLine
        lda #2
        jsr MenuCol
        lda #LINE_TAX0          ; the rate chosen
        clc
        adc NextTax
        tax
        jsr ShLine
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
        jsr ShLine
        jmp .taxed
.same   ldx #14                 ; as many lines as the words take
.gapT   sta WSYNC
        dex
        bne .gapT
.taxed
        lda #3
        jsr MenuCol
        ldx #LINE_GOBACK
        jsr ShLine
        lda #4
        jsr MenuCol
        lda Armed               ; chosen once: it asks, in another colour, to be chosen again
        beq .unsure
        lda #$3A
        sta T2
.unsure ldx #LINE_SELLUP
        jsr ShLine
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
        jmp ShopBack            ; the last slice sees the frame out
.open   OVERSCAN_END
        jmp ShopLoop

MenuLen     .byte 4, 4, 5
MenuBase    .byte 0, 4, 8
MenuActs    .byte 1, 6, 20, 21          ; an empty square: build, next kind, the books, back to work
            .byte 3, 2, 20, 21          ; a building: the hand, pull down, the books, back
            .byte 4, 5, 14, 23, 13      ; the books: borrow, repay, the tax, go back, resign

; EBadge: line X of the words, in colour T2, or thirteen empty lines if A is 0.
        SUBROUTINE
EBadge  bne .draw
        ldx #13
.gap    sta WSYNC
        dex
        bne .gap
        rts
.draw   jmp ShLine

; ---- the end screen: how it ended, the year, the people, what the island
; is worth, a rank, a badge for each thing done well, and a menu: the report's
; code, or back to the title. RESET goes to the title too.
        SUBROUTINE
EndScreen
        lda #0
        sta AUDV0
        jmp EndIn
        ALIGN 16                ; keeps the waits inside one page
EndIn   OVERSCAN_END            ; see out the island's last frame
        FRAME_START
        jmp EndAgain            ; the sums, and the menu as it is on the way in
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
        and #$30                ; up or down: the other line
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
EnBack  lda #0                  ; the first line is chosen,
        sta ESel
        lda #$FF                ; and nothing counts as newly pressed
        sta EPrev
        jmp EnShow
        ALIGN 16                ; keeps the wait inside one page
EnShow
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
.head   jsr ShLine
        TGAP 4
        lda #$0A
        sta T2
        ldx #LAB_YEAR
        ldy #ShNum
        jsr ShLab
        ldx #LAB_PEOPLE
        ldy #ShNum+3
        jsr ShLab
        ldx #LAB_WORTH
        ldy #ShNum+12
        jsr ShLab
        TGAP 4
        lda #$1E
        sta T2
        lda ERank
        clc
        adc #LINE_RANK0
        tax
        jsr ShLine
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

        INCLUDE "gen/tables7.inc"

        SLICE_END SL_PAGES

; ============================== slice 7: labels and numbers
        SLICE_START SL_LABELS

        INCLUDE "gen/tables5.inc"   ; first, where its pages waste least

; DrawLab: label X in colour T2, and beside it the number whose three bytes are at Y.
; Two of its cells are looked up while Text48 would be waiting for the beam, so that
; a line of a page is no more than two lines after the last.
        SUBROUTINE
DrawLab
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
        jmp .show
        ALIGN 128               ; keeps the loop inside one page
.show   sta WSYNC
        nop                     ; 2
        lda.w T2                ; 6
        nop                     ; 8
        bit T2                  ; 11  and from here it is Text48: see shared/text48.inc
        sta COLUP0              ; 14
        sta COLUP1              ; 17
        lda #$10                ; 19
        sta HMP0                ; 22
        lda #$20                ; 24
        sta HMP1                ; 27
        lda #9                  ; 29
        sta.w T48Line           ; 33
        nop                     ; 35
        nop                     ; 37
        sta RESP0               ; 40
        sta RESP1               ; 43
        lda #3                  ; 45
        sta WSYNC               ; 48
                                ; ---- line 1
        sta HMOVE               ; 3
        sta NUSIZ0              ; 6
        sta NUSIZ1              ; 9
        sta VDELP0              ; 12
        sta VDELP1              ; 15
        ldx $02,y               ; 19  the number's last cell,
        lda NmLastLo,x          ; 23
        sta T48Ptr+10           ; 26
        lda NmLastHi,x          ; 30
        sta T48Ptr+11           ; 33
        ldx $01,y               ; 37  and the one before it
        lda NmPairLo,x          ; 41
        sta T48Ptr+8            ; 44
        lda NmPairHi,x          ; 48
        sta T48Ptr+9            ; 51
        nop                     ; 53
        bit T2                  ; 56
        sta HMCLR               ; 59
        nop                     ; 61
        sta T48Tmp              ; 64
.line
        lda T48Line             ; 67
        lsr                     ; 69
        tay                     ; 71
        lda (T48Ptr),y          ; 76
        sta GRP0                ; 3
        lda (T48Ptr+2),y        ; 8
        sta GRP1                ; 11
        lda (T48Ptr+4),y        ; 16
        sta GRP0                ; 19
        lda (T48Ptr+10),y       ; 24
        sta T48Tmp              ; 27
        lda (T48Ptr+8),y        ; 32
        tax                     ; 34
        lda (T48Ptr+6),y        ; 39
        ldy T48Tmp              ; 42
        sta GRP1                ; 45
        stx GRP0                ; 48
        sty GRP1                ; 51
        sta GRP0                ; 54
        nop                     ; 56
        dec T48Line             ; 61
        bpl .line               ; 64
.done
        IF ((.show) / 256) != ((.done) / 256)
            ECHO "a line of text's loop crosses a page"
            ERR
        ENDIF
        sta WSYNC               ; 66
        lda #0                  ; 2
        sta GRP0                ; 5
        sta GRP1                ; 8
        sta GRP0                ; 11
        sta VDELP0              ; 14
        sta VDELP1              ; 17
        sta NUSIZ0              ; 20
        sta NUSIZ1              ; 23
        rts                     ; 29

        SLICE_END SL_LABELS

; ============================== slice 8: words
        SLICE_START SL_WORDS

        INCLUDE "gen/tables6.inc"   ; first, where its pages waste least

; DrawLine: line X of the words, drawn in colour T2. Most of its cells are found, as
; DrawLab's are, while Text48 would be waiting. No line crosses a page.
        SUBROUTINE
DrawLine
        lda SLineHi,x
        sta T48Ptr+1
        sta T48Ptr+3
        sta T48Ptr+5
        sta T48Ptr+7
        sta T48Ptr+9
        sta T48Ptr+11
        lda SLineLo,x
        sta T48Ptr
        jmp .show
        ALIGN 128               ; keeps the loop inside one page
.show   sta WSYNC
        nop                     ; 2
        lda.w T2                ; 6
        nop                     ; 8
        bit T2                  ; 11  and from here it is Text48: see shared/text48.inc
        sta COLUP0              ; 14
        sta COLUP1              ; 17
        lda #$10                ; 19
        sta HMP0                ; 22
        lda #$20                ; 24
        sta HMP1                ; 27
        lda #9                  ; 29
        sta.w T48Line           ; 33
        nop                     ; 35
        nop                     ; 37
        sta RESP0               ; 40
        sta RESP1               ; 43
        lda #3                  ; 45
        sta WSYNC               ; 48
                                ; ---- line 1
        sta HMOVE               ; 3
        sta NUSIZ0              ; 6
        sta NUSIZ1              ; 9
        sta VDELP0              ; 12
        sta VDELP1              ; 15
        lda T48Ptr              ; 18
        clc                     ; 20
        adc #5                  ; 22
        sta T48Ptr+2            ; 25
        adc #5                  ; 27
        sta T48Ptr+4            ; 30
        adc #5                  ; 32
        sta T48Ptr+6            ; 35
        adc #5                  ; 37
        sta T48Ptr+8            ; 40
        adc #5                  ; 42
        sta T48Ptr+10           ; 45
        nop                     ; 47
        nop                     ; 49
        nop                     ; 51
        nop                     ; 53
        bit T2                  ; 56
        sta HMCLR               ; 59
        nop                     ; 61
        sta T48Tmp              ; 64
.line
        lda T48Line             ; 67
        lsr                     ; 69
        tay                     ; 71
        lda (T48Ptr),y          ; 76
        sta GRP0                ; 3
        lda (T48Ptr+2),y        ; 8
        sta GRP1                ; 11
        lda (T48Ptr+4),y        ; 16
        sta GRP0                ; 19
        lda (T48Ptr+10),y       ; 24
        sta T48Tmp              ; 27
        lda (T48Ptr+8),y        ; 32
        tax                     ; 34
        lda (T48Ptr+6),y        ; 39
        ldy T48Tmp              ; 42
        sta GRP1                ; 45
        stx GRP0                ; 48
        sty GRP1                ; 51
        sta GRP0                ; 54
        nop                     ; 56
        dec T48Line             ; 61
        bpl .line               ; 64
.done
        IF ((.show) / 256) != ((.done) / 256)
            ECHO "a line of text's loop crosses a page"
            ERR
        ENDIF
        sta WSYNC               ; 66
        lda #0                  ; 2
        sta GRP0                ; 5
        sta GRP1                ; 8
        sta GRP0                ; 11
        sta VDELP0              ; 14
        sta VDELP1              ; 17
        sta NUSIZ0              ; 20
        sta NUSIZ1              ; 23
        rts                     ; 29

        SLICE_END SL_WORDS

; ============================== slices 9 to 12: the report's QR code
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
        sta PX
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


        SLICE_START SL_PACK2
        INCLUDE "pack2.inc"
        HOP SL_PACK2, PackWork

; ============================== the last slice, always there
        ORG SL_FIXED*$800
        RORG $F800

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
        jsr WipeRam             ; for the next game. There is no time to spare in the frame that sets it up
        SLICE SL_TITLE
        jmp Title
TBack   jsr Dark                ; a new game, before the picture: clear all but the choices made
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
        SLICE SL_RULES
        jsr InitGame
        ldx Sq
        ldy ColOf,x
        lda SqX,y
        sta AttX
        sta CldX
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
        ALIGN 8                 ; keeps the wait inside one page
MVbl    VBLANK_END
        lda #227                ; 191 lines and a little: the picture's length
        sta TIM64T
        lda #0
        sta StripNo
StripGo lda #SL_STRIP
        sta $3F
        jmp Strip
SBack   lda StripNo
        beq .first
        jmp Bottom
.first  lda #SL_ISLE
        sta $3F
        jmp Isle

; SqPics: the pointers to the pictures of six squares, from square X on. For the picture.
SqPics  lda #RAM_ISLE
        sta $3E
.S      SET 0
        REPEAT 6
        lda SC_R+SPIC+.S,x
        sta MPtr+.S*2
.S      SET .S+1
        REPEND
        lda #SL_ISLE
        sta $3F
        rts                     ; 58, and 6 to come here

        ALIGN 8                 ; keeps the wait inside one page
Bottom
.bottom bit TIMINT
        bpl .bottom
        sta WSYNC
        OVERSCAN_START
        SLICE SL_RULES
        jsr ORules
        SAME_PAGE Bottom, Bottom+5
        jsr PlanAll
        lda Over                ; the game is over: after a moment, the end screen
        beq .going
        inc EFrames
        lda EFrames
        cmp #150
        bcs .end
.going  lda ShopOpen            ; a page has its own frames
        beq OWait
        SLICE SL_PAGES
        jmp Shop
.end    SLICE SL_PAGES
        jmp EndScreen
ShopBack                        ; from a page, part way through its last frame
        ldx #19                 ; the page used the gauges' memory: Plan fills them again, a row a frame
        lda #0
.wipe   sta Gauge,x
        dex
        bpl .wipe
        lda #$FF
        sta CldBand
        jsr PlanAll
        jmp OWait
        ALIGN 8                 ; keeps the wait inside one page
OWait
        OVERSCAN_END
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

; ToCode, EndAgain: from the end screen to the code's, and back. From the island it is EndAgain
; too: there is more time before the picture than after it.
ToCode  SLICE SL_CODE
        jmp CodeRoom
EndAgain
        SLICE SL_SUMS
        jsr EndSums
        SLICE SL_PAGES
        jmp EnBack
; DoOp: ShopOp, for the pages.
DoOp    SLICE SL_SUMS
        jsr ShopOp
        SLICE SL_PAGES
        rts
; CdDo: the work on the QR code, for as long as there is time. It ends in any of three slices.
CdDo    jsr CodeWork
        SLICE SL_CODE
        rts

; ShLine, ShLab: DrawLine and DrawLab, from any slice.
ShLine  lda #SL_WORDS
        sta $3F
        jsr DrawLine
        lda curslice
        sta $3F
        rts
ShLab   lda #SL_LABELS
        sta $3F
        jsr DrawLab
        lda curslice
        sta $3F
        rts

; CostS: Costs, for the pages' sums.
CostS   SLICE SL_RULES
        jsr Costs
        SLICE SL_SUMS
        rts

; ------------------------------------------------------------ the RAM, from a slice
; MapF: the squares' RAM in the window. Keeps A.
MapF    pha
        lda #RAM_ISLE
        sta $3E
        pla
        rts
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
; Byte X of the squares' bank, of its second page and of its third. They keep X and Y, and
; the flags are A's.
RdF     lda #RAM_ISLE
        sta $3E
        lda SC_R,x
        jmp RBack
RdF1    lda #RAM_ISLE
        sta $3E
        lda SC_R+$100,x
        jmp RBack
RdB     lda #RAM_ISLE
        sta $3E
        lda SC_R+N_ROWS,x
RBack   pha
        lda curslice
        sta $3F
        pla
        rts
WrF     jsr MapF
        sta SC_W,x
        jmp RBack
WrF1    jsr MapF
        sta SC_W+$100,x
        jmp RBack
WrB     jsr MapF
        sta SC_W+N_ROWS,x
        jmp RBack
; SqNow: square X: Y = what stands there, SqGrow = what it has made and SqFlag = its hand,
; and whether it is broken. From a slice. Keeps X.
SqNow   jsr MapF
        lda SC_R+SGROW,x
        sta SqGrow
        lda SC_R+SFLAG,x
        sta SqFlag
        ldy SC_R+SKIND,x
BackS   lda curslice
        sta $3F
        rts
; NewSq: a building of kind Y, just begun, on square X. From a slice. Keeps X.
NewSq   jsr MapF
        tya
        sta SC_W+SKIND,x
        lda #0
        sta SC_W+SGROW,x
        sta SC_W+SFLAG,x
        beq BackS               ; always
; CapS: CapCash, from a slice.
CapS    jsr CapCash
        jmp BackS
; Mended: the governor has mended square X. GovGather: he has gathered there. NewCloud: a cloud
; has come. From a slice.
Mended  jsr MapF
        lda SC_R+SFLAG,x
        and #$FD
        sta SC_W+SFLAG,x
        jmp BackS
GovGather
        jsr MapF
        lda #4                  ; for the report: he did it himself
        sta AisleCnt
        jsr Gather
        jmp BackS
NewCloud
        jsr MapF
        lda Cloud               ; for the report: one more storm
        lsr
        beq .fair
        NOTE1 V_STORMS
.fair   jsr Under
        jmp BackS
; Spare: A = the hands that can still be hired: one for every eight
; people, less those hired. From a slice.                      (hands_allowed, hands)
Spare   jsr MapF
        lda People
        lsr
        lsr
        lsr
        sta T0
        ldx #SQUARES-1
.sp     lda SC_R+SFLAG,x
        lsr
        bcc .spn
        lda T0
        beq .sp0                ; more hired than the people now allow
        dec T0
.spn    dex
        bpl .sp
.sp0    lda T0
        jmp RBack

; WipeRam: that bank, all noughts.
        SUBROUTINE
WipeRam lda #RAM_ISLE
        sta $3E                 ; these two, one after the other, are how Stella and others know
        lda #0                  ; a cartridge of type 3E
        tax
.wipe   sta SC_W,x
        sta SC_W+$100,x
        sta SC_W+$200,x
        sta SC_W+$300,x
        inx
        bne .wipe
        rts

; ---- a frame's work before the picture
        SUBROUTINE
VLogic
        lda Over
        bne .rts
        lda Sub
        bne .v1
        SLICE SL_RULES
        jmp V0
.v1     cmp #2
        beq .v2
        bcs .v3
        jsr MapF
        jmp DoRow
.v2     jsr MapF
        jsr DoCloud
        SLICE SL_RULES
        jmp TickEnd
.v3     lda Week
        cmp #WEEKS
        bcc .rts
        lda #0
        sta Week
        SLICE SL_RULES
        jmp SeasonEnd
.rts    rts

; PlanAll: Plan.
PlanAll SLICE SL_PLAN
        jmp Plan

; SqRow: choose the pictures of the six squares from square X on, and leave in Levels how much
; each has made, 0 to 4. From a slice.
        SUBROUTINE
SqRow   jsr MapF
        lda #0
        sta T0
.sq     jsr SqPlan
        tya
        ldy T0
        sta Levels,y
        inx
        inc T0
        cpy #COLS-1
        bne .sq
        jmp BackS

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
        lda MakesTab,y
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

; ------------------------------------------------------------ the rules
; Each routine is the Python method named beside it. These have the squares' RAM in the window, or
; do not need it, unless they say that they are called from a slice.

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

; CapCash: the till holds no more than MONEY_MAX. What it has no room for is noted, for
; the report. Uses Y and T1.
        SUBROUTINE
CapCash
        lda Cash
        cmp #<MONEY_MAX_T
        lda Cash+1
        sbc #>MONEY_MAX_T
        bcc .rts
        lda #RAM_ISLE           ; from a slice this is reached too
        sta $3E
        sec
        lda Cash
        sbc #<MONEY_MAX_T
        tay
        lda Cash+1
        sbc #>MONEY_MAX_T
        sta T1
        tya
        clc
        adc SC_R+V_FULL
        sta SC_W+V_FULL
        lda T1
        adc SC_R+V_FULL+1
        bcc .fits
        lda #$FF                ; the most there is room to say
        sta SC_W+V_FULL
.fits   sta SC_W+V_FULL+1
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
; with the flags set by it, and Y = what stands there. From a slice. Keeps X.       (work_here)
        SUBROUTINE
WorkHere
        jsr MapF
        ldy SC_R+SKIND,x
        lda SC_R+SFLAG,x
        and #2
        bne .got                ; (there is nothing broken where nothing stands)
        lda MakesTab,y
        beq .got
        lda SC_R+SGROW,x
        cmp #READY
        lda #0
        rol
.got    jmp RBack

; ---- take in what square X has made                         (_gather)
; Keeps X. AisleCnt is 4 if the governor did it, or 0.
        SUBROUTINE
Gather
        ldy SC_R+SKIND,x
        lda SC_R+SFLAG,x
        and #2
        bne .rts                ; a storm got there first,
        lda MakesTab,y          ; or it has been pulled down
        beq .rts
        lda SC_R+SGROW,x
        cmp #READY
        bcc .rts
        lda #0
        sta SC_W+SGROW,x
        lda #SND_GATHER
        jsr Sfx
        lda MuchTab,y
        sta T0
        lda MakesTab,y
        pha
        tya                     ; for the report
        clc
        adc AisleCnt
        tay
        lda SC_R+V_GOT,y
        adc #1
        sta SC_W+V_GOT,y
        bcc .noted
        lda SC_R+V_GOT+8,y
        adc #0
        sta SC_W+V_GOT+8,y
.noted  pla
        cmp #1
        bne .money
        clc
        lda Food
        adc T0
        sta Food
        bcc .cap
        inc Food+1
.cap    sec
        lda Food
        sbc #<FOOD_MAX
        tay
        lda Food+1
        sbc #>FOOD_MAX
        bcc .rts
        tya                     ; for the report: what there was no room for. It is under 256
        clc
        adc SC_R+V_WASTE
        sta SC_W+V_WASTE
        lda SC_R+V_WASTE+1
        adc #0
        sta SC_W+V_WASTE+1
        lda #<FOOD_MAX
        sta Food
        lda #>FOOD_MAX
        sta Food+1
.rts    rts
.money  lda T0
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
        lda #0                  ; for Gather: it is a hand that gathers
        sta AisleCnt
        ldx Turn
        lda RowAt1+1,x
        sta M2                  ; where the row ends
        lda RowAt1,x
        inx
        cpx #ROWS
        bcc .t
        ldx #0
.t      stx Turn
        tax
.sq     ldy SC_R+SKIND,x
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
        cmp #3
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
        lsr
        bcc .waits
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
        lda SC_R+N_ROWS+F_SPOIL*SQUARES,x       ; for the report
        adc #0                  ; carry is set: one more
        sta SC_W+N_ROWS+F_SPOIL*SQUARES,x
        NOTE2 V_SPOILT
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
        lda RowAt1,x
        clc
        adc CloudCol
        tax
        ldy SC_R+SKIND,x
        lda SC_R+SFLAG,x
        and #2
        bne .rts                ; broken: nothing more comes to it
        lda Cloud
        cmp #1
        bne .storm
        cpy #FARM               ; rain: it brings a farm on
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
        cpy #WALL
        bne .hit
        lda #0                  ; a sea wall stops the storm, and is broken by it
        sta Cloud
        NOTE1 V_STOP
        jmp .wreck
.hit    cpy #BOAT
        beq .lost               ; a boat is always lost to it
        jsr Fresh8
        cmp #STORM_HIT
        bcs .rts
.lost   NOTE1 V_WRECK
.wreck  NOTE1X N_ROWS+F_BROKE*SQUARES
        lda SC_R+SFLAG,x
        ora #2
        sta SC_W+SFLAG,x
        lda #0
        sta SC_W+SGROW,x
        lda #SND_WRECK
        jmp Sfx

; Room: A and M1 = how many people the island holds. T1 = not 0: there is a clinic. For the
; report, ProdLo = how many buildings are broken, and AisleCnt = $FF: there is no hand. From a slice.   (room)
        SUBROUTINE
Room
        jsr MapF
        lda #0
        sta T1
        sta ProdLo
        lda #$FF
        sta AisleCnt
        lda #CAMP_ROOM
        sta M1
        ldx #SQUARES-1
.sq     lda SC_R+SFLAG,x
        lsr
        bcc .noHand
        stx AisleCnt
.noHand bne .broken
        ldy SC_R+SKIND,x
        cpy #HOUSES
        beq .house
        cpy #CLINIC
        bne .next
        inc T1
        bne .next               ; always
.broken inc ProdLo              ; it holds nobody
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
        jmp RBack

; SqCosts: T0, T1 = and the upkeep of every building, and its hand's wages. From a slice.
        SUBROUTINE
SqCosts jsr MapF
        ldx #SQUARES-1
.sq     ldy SC_R+SKIND,x
        lda SC_R+SFLAG,x
        lsr
        lda UpTab,y
        bcc .add
        clc
        lda KeepTab,y
.add    adc T0
        sta T0
        bcc .nx
        inc T1
.nx     dex
        bpl .sq
        jmp BackS

; Worth: M1, M2 = what the island is worth, in tens of dollars. ProdLo has a bit for each
; kind of building that stands whole. From a slice.                 (worth)
        SUBROUTINE
Worth   jsr MapF
        sec
        lda Cash
        sbc Debt
        sta M1
        lda Cash+1
        sbc Debt+1
        sta M2
        lda #0
        sta ProdLo
        ldx #SQUARES-1
.w      ldy SC_R+SKIND,x
        cpy #NO_KIND
        beq .n
        lda SC_R+SFLAG,x
        and #2
        bne .n                  ; a broken building is worth nothing
        lda BitTab,y
        ora ProdLo
        sta ProdLo
        clc
        lda Resale,y
        adc M1
        sta M1
        bcc .n
        inc M2
.n      dex
        bpl .w
        jmp BackS

        NOTES_FIXED

        INCLUDE "gen/tables15.inc"

        IF * > $FFFC
            ECHO "the last slice is", [* - $FFFC]d, "bytes too long"
            ERR
        ENDIF
        ECHO "the last slice:", [$FFFC - *]d, "bytes free"
        ORG SL_FIXED*$800 + $7FC
        RORG $FFFC
        .word Start
        .word Start
