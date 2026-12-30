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
PkLo    .byte <(PkSize-1), <(PkDrop-1), <(PkWide-1), <(PkGone-1), <(PkHead-1), <(PkMoney-1), <(PkDebt-1), <(PkWorth-1), <(PkRep-1), <(PkShort-1)
        .byte <(PkTake-1), <(PkBook-1), <(PkYear-1), <(PkMore-1), <(PkMoreT-1), <(PkLine-1), <(PkEnd-1)
PkHi    .byte >(PkSize-1), >(PkDrop-1), >(PkWide-1), >(PkGone-1), >(PkHead-1), >(PkMoney-1), >(PkDebt-1), >(PkWorth-1), >(PkRep-1), >(PkShort-1)
        .byte >(PkTake-1), >(PkBook-1), >(PkYear-1), >(PkMore-1), >(PkMoreT-1), >(PkLine-1), >(PkEnd-1)

PkNext  inc PI
        lda #0
        sta PX
        sta PT
        rts

; ---------------------------------------------------------------- how much will fit
; AddN: T0, T1 more by A, Y times over.
        SUBROUTINE
AddN    sta M1
        cpy #0
        beq .rts
.l      clc
        lda T0
        adc M1
        sta T0
        bcc .c
        inc T1
.c      dey
        bne .l
.rts    rts
; Fits: carry clear if T0, T1 and ten bits for each of the PB books are no more than there is room for.
Fits    lda PB
        asl
        sta M1
        asl
        asl
        adc M1                  ; no carry: ten times 12 at most
        clc
        adc T0
        sta M1
        lda T1
        adc #0
        sta M2
        lda #<PK_BITS
        cmp M1
        lda #>PK_BITS
        sbc M2
        lda #0
        rol
        eor #1
        lsr
        rts

; PkSize: the bits it all takes: 70 of the game's, 7 a month, 16 a year, 12 a
; machine and 6 more if it was sold, 5 a machine for its repairs and price, and
; 10 each time the books are noted. The books by half years if that is too many,
; then no repairs or prices, and then the first machines sold are only counted.
        SUBROUTINE
PkSize  ldx #V_LINES
        jsr RdF
        sta PLN
        ldx Month
        inx
        stx PMN
        txa
        sta T2
        asl
        adc T2
        asl
        adc T2                  ; seven times 36 at most: no carry
        adc #70
        sta T0
        lda #0
        rol
        sta T1
        lda PMN                 ; the years begun
        ldy #0
.year   iny
        sec
        sbc #12
        beq .years
        bcs .year
.years  sty PYR
        lda #16
        jsr AddN
        lda PLN
        ldy #12
        jsr AddN
        ldx #V_SOLD
        jsr RdF
        ldy #6
        jsr AddN
        lda PLN
        ldy #5
        jsr AddN
        lda PMN                 ; the whole months, in threes
        ldx Over
        cpx #3
        bne .whole
        sec
        sbc #1
.whole  ldy #0
.third  cmp #3
        bcc .books
        sbc #3
        iny
        bne .third
.books  sty PB
        lda #0
        sta PL
        sta PD
        jsr Fits
        bcc .fits
        inc PL
        lsr PB
        jsr Fits
        bcc .fits
        inc PL
        lda PLN
        sta M1
        asl
        asl
        php
        clc
        adc M1
        sta M1                  ; five times
        lda #0
        adc #0
        plp
        adc #0
        sta M2
        sec
        lda T0
        sbc M1
        sta T0
        lda T1
        sbc M2
        sta T1
        jsr Fits
        bcc .fits
        inc PL                  ; 14 to say how many are only counted
        lda #14
        ldy #1
        jsr AddN
        lda T0
        sta PS0
        lda T1
        sta PS1
        jmp PkNext              ; PkDrop
.fits   inc PI
        jmp PkNext              ; PkWide

; PkDrop: 18 bits fewer for each machine only counted, until it fits.
        SUBROUTINE
PkDrop  lda PS0
        sta T0
        lda PS1
        sta T1
        jsr Fits
        bcc .done
        inc PD
        sec
        lda PS0
        sbc #18
        sta PS0
        bcs .rts
        dec PS1
.rts    rts
.done   jmp PkNext

; PkWide: was the till over $9,300 in any of the books shown?
        SUBROUTINE
PkWide  lda PX
        bne .on
        sta PW
.on     cmp PB
        bcs .done
        jsr BookX
        lda T0                  ; $9,310 and over
        cmp #<931
        lda T1
        sbc #>931
        bcc .no
        inc PX
        lda #1
        sta PW
.done   lda #0
        sta PS0
        sta PS1
        sta PG
        sta PC
        jmp PkNext
.no     inc PX
        rts

; BookX: T0, T1 the cash, and T2, M2 the debt, in the PXth of the books shown.
BookX   lda PX
        ldx PL
        beq .three
        asl
        ora #1
.three  clc
        adc #BCLO
        tax
        stx M1
        jsr RdF1
        sta T0
        lda M1
        adc #12                 ; carry is clear throughout
        sta M1
        tax
        jsr RdF1
        sta T1
        lda M1
        adc #12
        sta M1
        tax
        jsr RdF1
        sta T2
        lda M1
        adc #12
        tax
        jsr RdF1
        sta M2
        rts

; PkGone: the first PD machines sold: what they took between them. PG is the line after the last of them.
        SUBROUTINE
PkGone  lda PC
        cmp PD
        bcs .done
        lda PG
        sta PIX
        inc PG
        ldx #F_SOLD
        jsr LineRd
        beq .rts
        inc PC
        ldx #F_TLO
        jsr LineRd
        clc
        adc PS0
        sta PS0
        php
        ldx #F_THI
        jsr LineRd
        plp
        adc PS1
        sta PS1
.rts    rts
.done   lda #0                  ; the letters start
        sta PIX
        sta PC
        jmp PkNext

; LineRd: A = field X of line PIX.
        SUBROUTINE
LineRd  lda PkBaseLo,x
        clc
        adc PIX
        sta rp
        lda PkBaseHi,x
        adc #0
        sta rp+1
        ldx #RAM_LEDGER
        ldy #0
        jsr RamRd
        ora #0
        rts
PkBaseLo .byte <LKIND, <LMON, <LSOLD, <LTLO, <LTHI, <LFIX
PkBaseHi .byte >LKIND, >LMON, >LSOLD, >LTLO, >LTHI, >LFIX

; ---------------------------------------------------------------- the letters
        SUBROUTINE
PkHead  lda Level               ; the edition, the level and the end,
        asl
        asl
        ora Over
        ora #PK_EDITION<<4
        ldy #7
        jsr PutA
        lda PMN                 ; the months, what was left out, and is the cash in $600s?
        asl
        asl
        sta T0
        lda #0
        rol
        sta T1
        lda T0
        ora PL
        asl
        rol T1
        ora PW
        sta T0
        ldy #9
        jsr PutN
        jmp PkNext

PkMoney clc                     ; the cash and 100 more, held to 0 and 2047
        lda Cash
        adc #100
        sta T0
        lda Cash+1
        adc #0
        bpl .plus
        lda #0
        sta T0
.plus   sta T1
        lda #<2047
        ldx #>2047
        jsr AtMost
        ldy #11
        jsr PutN
        jmp PkNext
PkDebt  lda Debt
        sta T0
        lda Debt+1
        sta T1
        ldy #11
        jsr PutN
        jmp PkNext

        SUBROUTINE
PkWorth ldx #V_WORTH
        jsr RdF
        clc
        adc #<1500
        sta T0
        php
        ldx #V_WORTH+1
        jsr RdF
        plp
        adc #>1500
        bpl .plus
        lda #0
        sta T0
.plus   sta T1
        lda #<4095
        ldx #>4095
        jsr AtMost
        ldy #12
        jsr PutN
        jmp PkNext
PkRep   lda Rep
        ldy #8
        jsr PutA
        jmp PkNext

PkShort ldx #V_SHORTS
        jsr RdF
        ldy #6
        jsr PutA
        ldx #V_FIRST
        jsr RdF
        ldy #6
        jsr PutA
        jmp PkNext

; AtMost: T0, T1 held to A and X.
AtMost  sta M1
        stx M2
        cmp T0
        txa
        sbc T1
        bcs .less
        lda M1
        sta T0
        lda M2
        sta T1
.less   rts

        SUBROUTINE
PkTake  ldx PX
        jsr RdF1
        sta T0
        lda PX
        clc
        adc #36
        tax
        jsr RdF1
        sta T1
        lda #10
        ldx #63
        jsr Near
        ldy #6
        jsr PutA
        inc PX
        lda PX
        cmp PMN
        bcc .rts
        jmp PkNext
.rts    rts

        SUBROUTINE
PkBook  lda PX
        cmp PB
        bcs .done
        jsr BookX
        ldy #30
        lda PT
        beq .cash
        lda T2                  ; the debt
        sta T0
        lda M2
        sta T1
        jmp .put
.cash   lda PW
        beq .put
        ldy #60
.put    tya
        ldx #31
        jsr Near
        ldy #5
        jsr PutA
        lda PT
        eor #1
        sta PT
        bne .rts
        inc PX
.rts    rts
.done   jmp PkNext

; PkYear: the machine-days, and which of them were lost to breakdowns and to full boxes, in 64ths.
        SUBROUTINE
PkYear  lda PT                  ; 3 and 6: a share; 0, the last
        clc
        adc #3
        sta PT
        cmp #9
        beq .went
        adc PX                  ; carry is clear
        adc #YDAYS
        jmp .share
.went   lda #0
        sta PT
        lda PX
        clc
        adc #YWENT
        tax
        jsr RdF
        clc
        adc #1
        bcc .w
        lda #$FF
.w      lsr
        cmp #63
        bcc .put
        lda #63
.put    ldy #6
        jsr PutA
        inc PX
        lda PX
        cmp PYR
        bcc .rts
        jmp PkNext
.rts    rts
.share  tax                     ; T0, T1: the days lost
        stx PC
        jsr RdF
        sta T0
        lda PC
        clc
        adc #9
        tax
        jsr RdF
        sta T1
        lda PX                  ; M1, M2: all of them
        clc
        adc #YDAYS
        tax
        jsr RdF
        sta M1
        lda PX
        clc
        adc #YDAYS+9
        tax
        jsr RdF
        sta M2
        lda #0
        sta T2
        lda M1
        ora M2
        beq .got
        ldx #6
.bit    asl T0
        rol T1
        lda T0
        cmp M1
        lda T1
        sbc M2
        bcc .nought
        sta T1
        lda T0
        sbc M1                  ; carry is set
        sta T0
        sec
.nought rol T2
        dex
        bne .bit
.got    lda T2
        cmp #31
        bcc .few
        lda #31
.few    ldy #5
        jmp PutA

        SUBROUTINE
PkMore  lda PL
        cmp #3
        bne .none
        lda PD
        ldy #6
        jsr PutA
.none   jmp PkNext
PkMoreT lda PL
        cmp #3
        bne .no
        lda PS0
        sta T0
        lda PS1
        sta T1
        lda #20
        ldx #255
        jsr Near
        ldy #8
        jsr PutA
.no     lda #0
        sta PC                  ; the month
        jmp PkNext

; PkLine: the next line of the ledger, in three pieces, or the end of month PC.
        SUBROUTINE
PkLine  lda PX
        beq .look
        cmp #2
        bcc .second
        jmp .third
.look   lda PIX
        cmp PLN
        bcs .month
        ldx #F_MON
        jsr LineRd
        cmp PC
        bne .month
        lda PIX
        cmp PG
        bcs .put
        ldx #F_SOLD             ; one of those only counted?
        jsr LineRd
        beq .put
        inc PIX
        rts
.put    ldx #F_KIND
        jsr LineRd
        and #7
        asl
        ora #$10                ; 1, the kind, and sold?
        sta T0
        ldx #F_SOLD
        jsr LineRd
        beq .still
        sec
        sbc #1
        pha
        lda T0
        ora #1
        ldy #5
        jsr PutA
        pla                     ; the month it was sold
        ldy #6
        jsr PutA
        inc PX
        rts
.still  lda T0
        ldy #5
        jsr PutA
        inc PX
        rts
.month  lda #0
        ldy #1
        jsr PutA
        inc PC
        lda PC
        cmp PMN
        bcc .rts
        jmp PkNext
.second ldx #F_TLO              ; what it took,
        jsr LineRd
        sta T0
        ldx #F_THI
        jsr LineRd
        sta T1
        lda #10
        ldx #127
        jsr Near
        ldy #7
        jsr PutA
        inc PX
        rts
.third  lda PL
        cmp #2
        bcs .next
        ldx #F_FIX              ; its repairs, and the price it was left at
        jsr LineRd
        clc
        adc #2
        bcs .many
        lsr
        lsr
        cmp #16
        bcc .few
.many   lda #15
.few    asl
        sta T0
        ldx #F_KIND
        jsr LineRd
        and #$10
        beq .cheap
        inc T0
.cheap  lda T0
        ldy #5
        jsr PutA
.next   inc PIX
        lda #0
        sta PX
.rts    rts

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

; Near: A = T0, T1 over A, to the nearest, and no more than X.
        SUBROUTINE
Near    sta M1
        stx T2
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
        cmp M1
        bcc .no
        sbc M1
        inc T0
.no     dex
        bne .bit
        lda T1
        bne .most
        lda T0
        cmp T2
        bcc .got
.most   lda T2
.got    rts

; PutA: the low Y bits of A, 8 at most, high bit first. PutN: of T1 and T0, 9 to 12.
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
