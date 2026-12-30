; The report of the game, in slice SL_PACK, for shared/qr/code.inc.
; tools/report.py says what it holds, and makes the same one in Python (pack).
; It is written a bit after another, five to a letter, a piece at a time.
        SUBROUTINE
PackWork
        ldx QST
        cpx #QS_TEXT
        bcs .hop
        lda INTIM
        bmi .out
        cmp #PK_TICKS
        bcc .out
        jsr PkStep
        jmp PackWork
.hop    lda #SL_MESS
        jmp PkHop
.out    rts
PK_TICKS = 24                   ; the timer ticks for a piece
PK_BITS = 5*(PK_MOST-1)         ; the most there is room for, less the check

PkStep  ldx PI
        lda PkHi,x
        pha
        lda PkLo,x
        pha
        rts
PkLo    .byte <(PkInit-1), <(PkHead-1), <(PkMoney-1), <(PkDebt-1), <(PkRest-1), <(PkFirst-1), <(PkSums-1), <(PkHang-1), <(PkSums-1)
        .byte <(PkGrass-1), <(PkSpot-1), <(PkTake-1), <(PkYear-1), <(PkBook-1), <(PkShed-1), <(PkEnd-1)
PkHi    .byte >(PkInit-1), >(PkHead-1), >(PkMoney-1), >(PkDebt-1), >(PkRest-1), >(PkFirst-1), >(PkSums-1), >(PkHang-1), >(PkSums-1)
        .byte >(PkGrass-1), >(PkSpot-1), >(PkTake-1), >(PkYear-1), >(PkBook-1), >(PkShed-1), >(PkEnd-1)

PkNext  inc PI
        lda #0
        sta PX
        sta PT
        rts

; ---------------------------------------------------------------- how much will fit
; PkInit: the bits it all takes: 231 of the game's, 8 a season, 19 a year, 11 for
; the books of each year but the last, 8 for each hangar and 3 for each thing
; built. If that is too many, the books are only of every second year.
        SUBROUTINE
PkInit  ldx #V_BUILT
        jsr RdF
        sta PEV
        ldx Season
        inx
        stx PMN
        lda #0
        sta PIX
        sta PL
        sta PS1
        lda #231
        sta PS0
        txa                     ; 8 times 40 is over 255: half of it, and again
        asl
        asl
        sta T0
        jsr PkAdd
        lda T0
        jsr PkAdd
        jsr Years
        sta T0
        asl
        sta T1
        asl
        asl
        asl
        clc
        adc T1
        adc T0
        jsr PkAdd
        lda Season
        lsr
        lsr
        sta T0
        asl
        sta T1
        asl
        asl
        clc
        adc T1
        adc T0
        sta T2
        lda Hangars
        asl
        asl
        asl
        adc T2                  ; carry is clear throughout
        sta T2
        lda PEV
        asl
        adc PEV
        adc T2
        jsr PkAdd
        lda #<PK_BITS
        cmp PS0
        lda #>PK_BITS
        sbc PS1
        lda #4
        bcs .fits
        inc PL
        asl
.fits   sta PSTEP
        jmp PkNext

; PkAdd: A more bits.
PkAdd   clc
        adc PS0
        sta PS0
        bcc .a
        inc PS1
.a      rts
; Years: A = the years begun.
Years   lda PMN
        clc
        adc #3
        lsr
        lsr
        rts

; ---------------------------------------------------------------- the letters
        SUBROUTINE
PkHead  lda Level               ; the edition, the level and the end,
        asl
        asl
        clc
        adc Over
        sbc #0                  ; carry is clear: one less
        ora #PK_EDITION<<4
        ldy #7
        jsr PutA
        lda PMN                 ; the seasons, and what was left out
        asl
        ora PL
        ldy #7
        jsr PutA
        jmp PkNext

PkMoney lda Cash
        sta T0
        lda Cash+1
        sta T1
        ldy #14
        jsr PutN
        jmp PkNext
PkDebt  lda Debt
        sta T0
        lda Debt+1
        sta T1
        ldy #11
        jsr PutN
        jmp PkNext
PkRest  lda Name
        ldy #8
        jsr PutA
        ldx #V_SHORTS           ; seasons the till was short,
        jsr RdF
        jmp .six
PkFirst ldx #V_FIRST            ; and the first of them
        jsr RdF
.six    ldy #6
        jsr PutA
        jmp PkNext

; PkSums: the next of the sums, as SuBits lists them, up to a 0 there.
        SUBROUTINE
PkSums  ldx PIX
        lda SuHi,x
        tax
        jsr RdF
        sta T1
        ldx PIX
        lda SuLo,x
        tax
        jsr RdF
        sta T0
        ldx PIX
        lda SuFour,x            ; in fours
        beq .put
        lsr T1
        ror T0
        lsr T1
        ror T0
.put    ldy SuBits,x
        jsr PutN
        inc PIX
        ldx PIX
        lda SuBits,x
        bne .rts
        inc PIX
        jmp PkNext
.rts    rts
SuLo    .byte V_KINDS, V_KINDS+1, V_KINDS+2, V_SOLD, V_HAND, V_BOUGHT, V_REP, V_LOTS, 0
        .byte V_WHY, V_WHY+1, V_WHY+2, V_FULLS, 0
SuHi    .byte V_KINDS+3, V_KINDS+4, V_KINDS+5, V_SOLD+1, V_HAND+1, V_BOUGHT+1, V_REP+1, V_NIL, 0
        .byte V_NIL, V_NIL, V_NIL, V_FULLS+1, 0
SuFour  .byte 0, 0, 0, 1, 1, 1, 0, 0, 0
        .byte 0, 0, 0, 0, 0
SuBits  .byte 10, 10, 10, 11, 11, 11, 10, 6, 0
        .byte 6, 6, 6, 11, 0

; PkHang: what all the hangars took, one hangar a piece.
        SUBROUTINE
PkHang  ldx PX
        bne .on
        stx PS0
        stx PS1
.on     cpx #PLACES
        bcs .put
        lda #V_SHEDS
        jsr PkPair
        clc
        lda PS0
        adc T0
        sta PS0
        lda PS1
        adc T1
        sta PS1
        inc PX
        rts
.put    lda PS0
        sta T0
        lda PS1
        sta T1
        ldy #12
        jsr PutN
        jmp PkNext

; PkPair: T0, T1 = the PXth of the six notes from A.
PkPair  clc
        adc PX
        tax
        jsr RdF
        sta T0
        txa
        clc
        adc #6
        tax
        jsr RdF
        sta T1
        rts

; PkGrass: planes the long grass turned away, all the years'.
        SUBROUTINE
PkGrass lda #0
        sta PIX                 ; and next that counts the things built
        ldx #V_YEARS+Y_GRASS+9
.year   sta T2
        jsr RdF
        clc
        adc T2
        bcc .k
        lda #255
.k      dex
        cpx #V_YEARS+Y_GRASS-1
        bne .year
        cmp #127
        bcc .put
        lda #127
.put    ldy #7
        jsr PutA
        jmp PkNext

; PkSpot: what the planes at the second to the sixth place paid, in hundreds of dollars.
        SUBROUTINE
PkSpot  lda #V_SPOTS+1
        jsr PkPair
        lda #10
        jsr Div
        lda T1
        cmp #2
        bcc .put
        lda #1                  ; 511 at most
        sta T1
        lda #255
        sta T0
.put    ldy #9
        jsr PutN
        inc PX
        lda PX
        cmp #PLACES-1
        bcc .rts
        jmp PkNext
.rts    rts

; PkTake: the takings of the next season and whether there was a hand; and then, a
; piece each, the things built in it.
        SUBROUTINE
PkTake  lda PT
        bne .built
        ldx PX
        jsr RdF1
        sta T0
        txa
        clc
        adc #40
        tax
        jsr RdF1
        sta T1
        ldy #0
        jsr Stepped
        asl
        sta PS0
        lda PX
        clc
        adc #HELPED
        tax
        jsr RdF1
        ora PS0
        ldy #7
        jsr PutA
        inc PT
        rts
.built  lda PIX
        cmp PEV
        bcs .end
        adc #BUILT              ; carry is clear
        tax
        jsr RdF
        sta T2
        lsr
        lsr
        cmp PX
        bne .end
        lda T2
        and #3
        ora #4
        ldy #3
        jsr PutA
        inc PIX
        rts
.end    lda #0
        sta PT
        ldy #1
        jsr PutA
        inc PX
        lda PX
        cmp PMN
        bcc .rts
        jmp PkNext
.rts    rts

; Stepped: A = the sum T0, T1, in units, 0 to 31, and from 32 up in larger steps.
; Y: 0 a season's takings, 1 the cash.
Stepped lda T0
        cmp StFromLo,y
        lda T1
        sbc StFromHi,y
        bcs .big
        lda StUnit,y
        ldx #63
        jmp Near
.big    sec
        lda T0
        sbc StTopLo,y
        sta T0
        lda T1
        sbc StTopHi,y
        sta T1
        lda StStep,y
        ldx #31
        jsr Near
        ora #32
        rts
StUnit  .byte 10, 20            ; all in tens of dollars
StFromLo .byte <315, <630       ; half a unit less than 32 of them
StFromHi .byte >315, >630
StTopLo .byte <320, <640
StTopHi .byte >320, >640
StStep  .byte 30, 130

; PkYear: the planes that landed that year, flew on for want of a place and for the
; long grass, and left without what they came for. The larger, the more roughly.
        SUBROUTINE
PkYear  ldx PT
        lda .base,x
        clc
        adc PX
        tax
        jsr RdF
        ldx PT
        beq .landed
        dex
        beq .full
        dex
        beq .grass
        cmp #10                 ; lost: to 10, and then in fours
        bcc .put
        sbc #10
        lsr
        lsr
        clc
        adc #10
        cmp #15
        bcc .put
        lda #15
        bne .put                ; always
.landed cmp #127
        bcc .put
        lda #127
        bne .put                ; always
.full   cmp #8                  ; to 8, and then in eights
        bcc .put
        lsr
        lsr
        lsr
        clc
        adc #7
        cmp #31
        bcc .put
        lda #31
        bne .put                ; always
.grass  ldx #0                  ; how many bits long it is
.bit    cmp #0
        beq .long
        inx
        lsr
        jmp .bit
.long   txa
        cmp #7
        bcc .put
        lda #7
.put    ldx PT
        ldy .wide,x
        jsr PutA
        inc PT
        lda PT
        cmp #4
        bcc .rts
        lda #0
        sta PT
        inc PX
        jsr Years
        cmp PX
        bne .rts
        jmp PkNext
.rts    rts
.base   .byte V_YEARS+Y_LANDED, V_YEARS+Y_FULL, V_YEARS+Y_GRASS, V_YEARS+Y_LOST
.wide   .byte 7, 5, 3, 4

; PkBook: the books as the next of the years shown ended: the cash, and then the debt.
        SUBROUTINE
PkBook  lda PX                  ; seasons gone by then
        clc
        adc PSTEP
        cmp PMN
        bcs .done
        lsr
        lsr
        clc
        adc #BOOKS-1            ; the year's place in each ten
        ldx PT
        bne .debt
        jsr .two
        ldy #1
        jsr Stepped
        ldy #6
        jsr PutA
        inc PT
        rts
.debt   adc #20                 ; carry is clear
        jsr .two
        lda #40
        ldx #31
        jsr Near
        ldy #5
        jsr PutA
        dec PT
        lda PX
        clc
        adc PSTEP
        sta PX
        rts
.done   jmp PkNext
.two    tax                     ; T0, T1: the sum at A in the second page
        jsr RdF1
        sta T0
        txa
        clc
        adc #10
        tax
        jsr RdF1
        sta T1
        rts

; PkShed: what each hangar took, in hundreds of dollars.
        SUBROUTINE
PkShed  lda PX
        cmp Hangars
        bcs .done
        lda #V_SHEDS
        jsr PkPair
        lda #10
        ldx #255
        jsr Near
        ldy #8
        jsr PutA
        inc PX
        rts
.done   jmp PkNext

        SUBROUTINE
PkEnd   lda PNB                 ; noughts to the end of the letter,
        cmp #5
        beq .whole
        lda #0
        ldy #1
        jsr PutA
        jmp PkEnd
.whole  lda PCHK                ; and the check
        jsr PkLet
        ldx PN                  ; the game's own letter counts too
        inx
        stx PKLEN
        lda #0
        sta QI
        sta QK
        sta PKJ
        sta PKPH
        sta PKACC
        lda #8
        sta PKNB
        inc QST                 ; QS_TEXT
        rts

; Near: A = T0, T1 over A, to the nearest, and no more than X. Div: the same in T0, T1, whatever it is.
        SUBROUTINE
Near    stx T2
        jsr Div
        lda T1
        bne .most
        lda T0
        cmp T2
        bcc .got
.most   lda T2
.got    rts
Div     sta M1
        lsr
        clc
        adc T0
        sta T0
        bcc .c
        inc T1
.c      ldx #16
        lda #0
.bit    asl T0
        rol T1
        rol
        bcs .take               ; (A may be over 127)
        cmp M1
        bcc .no
.take   sbc M1
        inc T0
.no     dex
        bne .bit
        rts

; PutA: the low Y bits of A, 8 at most, high bit first. PutN: of T1 and T0, 15 at most.
        SUBROUTINE
PutA    sta T1
        sty PY
        tya
        eor #$FF
        clc
        adc #9
        tax
        beq .bit
.up1    asl T1
        dex
        bne .up1
        beq .bit
PutN    sty PY
        tya
        eor #$FF
        clc
        adc #17
        tax
.up     asl T0
        rol T1
        dex
        bne .up
.bit    asl T0
        rol T1
        rol PACC
        dec PNB
        bne .on
        lda PACC
        and #$1F
        jsr PkLet
        lda PCHK                ; the check: five times what it was, and these
        asl
        asl
        adc PCHK
        adc PACC
        and #$1F
        sta PCHK
        lda #5
        sta PNB
.on     dec PY
        bne .bit
        rts

; PkLet: A is the report's next letter.
PkLet   ldy #<SP_LET
        sty rp
        ldy #>SP_LET
        sty rp+1
        ldy PN
        inc PN
        ldx #RAM_QR
        jmp RamWr
