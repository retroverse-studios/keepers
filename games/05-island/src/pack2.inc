; The rest of the report's pieces, in slice SL_PACK2: the seasons, one after another, and the end. See pack.inc.
        PK_COMMON

; ---------------------------------------------------------------- the seasons
; RateAt: A = the tax of season A.
        SUBROUTINE
RateAt  cmp PWH
        bcs .now                ; the one the game ended in, not paid
        adc #S_RATE             ; carry is clear
        tax
        jmp RdF1
.now    lda Tax
        rts

; PkRates: the rate of each season but the first, if it is another than the one before.
        SUBROUTINE
PkRates inc PX
        lda PX
        cmp PMN
        bcs .done
        jsr RateAt
        sta PD0
        lda PL
        cmp #PK_ALL
        beq .two
        ldx PX
        dex
        txa
        jsr RateAt
        cmp PD0
        beq .same
        lda PD0
        ora #4
        ldy #3
        jmp PutA
.two    lda PD0
        ldy #2
        jmp PutA
.same   lda #0
        ldy #1
        jmp PutA
.done   jmp PkNext

; PkFolk: the people as each season ended, or each year.
        SUBROUTINE
PkFolk  lda #1
        ldy PL
        cpy #2
        bcc .step
        lda #4
.step   clc
        adc PX
        sta PX
        cmp PMN
        bcs .done
        tax
        dex
        jsr RdF1                ; S_PEOPLE is the first
        cpy #2
        bcs .seven
        dex
        bmi .first
        sta PD0
        jsr RdF1
        jmp .was
.first  sta PD0
        lda #START_PEOPLE
.was    sta PD1
        lda PD0                 ; one lost to five more as 0 to 6
        sec
        sbc PD1
        clc
        adc #1
        cmp #7
        bcs .far
        ldy #3
        jmp PutA
.far    adc #15-1+224           ; carry is set. 7, and the change and 16
        ldy #8
        jmp PutA
.seven  ldy #7
        jmp PutA
.done   jmp PkNext

; PkMoods: the mood as each season ended, or every second, or each year: a 0 if it is what the tax would have made of it.
        SUBROUTINE
PkMoods lda PX
        sta PD1                 ; the first season of those since the last
        bne .on
        lda #START_MOOD
        sta PMOOD
.on     ldx PL
        lda .step,x
        clc
        adc PX
        sta PX
        cmp PMN
        bcc .more
        jmp PkNext
.more   lda PMOOD
        sta PD0
.season lda PD1
        inc PD1
        jsr RateAt
        tax
        lda TaxDrift,x
        bmi .down
        clc
        adc PD0
        cmp #MOOD_MAX+1
        bcc .put
        lda #MOOD_MAX
        bne .put                ; always
.down   clc
        adc PD0
        bcs .put
        lda #0
.put    sta PD0
        lda PD1
        cmp PX
        bne .season
        ldx PX                  ; what it was
        lda #0
        dex
        txa
        clc
        adc #S_MOOD
        tax
        jsr RdF1
        sta PD2
        ldx PD0
        jsr .near
        bcs .notTax
        stx PMOOD
        lda #0
        ldy #1
        jmp PutA
.notTax ldx PMOOD
        jsr .near
        bcs .far
        lda #2
        ldy #2
        jmp PutA
.far    lda PD2                 ; in sevens
        ldx #0
        clc
        adc #3
.seven  cmp #7
        bcc .got
        sbc #7
        inx
        bne .seven              ; always
.got    cpx #15
        bcc .most
        ldx #14
.most   stx PD0
        txa
        asl
        asl
        asl
        sec
        sbc PD0
        sta PMOOD
        lda PD0
        ora #$30
        ldy #6
        jmp PutA
.near   stx PD3                 ; carry clear if X is no more than 3 from what it was. Keeps X
        lda PD2
        sec
        sbc PD3
        clc
        adc #3
        cmp #7
        rts
.step   .byte 1, 1, 2, 2, 2, 4

; PkStores: the food, in 27s.
        SUBROUTINE
PkStores
        ldx PL
        lda .step,x
        clc
        adc PX
        sta PX
        cmp PMN
        bcs .done
        adc #S_FOOD-1           ; carry is clear
        tax
        jsr RdF1
        sta T0
        txa
        clc
        adc #40
        tax
        jsr RdF1
        sta T1
        lda #27
        ldx #15
        ldy #4
        jmp NearP
.done   jmp PkNext
.step   .byte 1, 2, 2, 2, 2, 4

; PkBooks: the books as the next of the years shown ended: the cash and the debt.
        SUBROUTINE
PkBooks lda PL
        beq .each
        lda #4
.each   clc
        adc #4                  ; every fourth season, or every eighth
        adc PX                  ; seasons gone by then
        cmp PMN
        bcs .done
        pha
        lsr
        lsr
        adc #BOOKS-1            ; the year's place in each ten. Carry is clear
        ldx PT
        bne .debt
        inc PT
        jsr .two
        pla
        jmp Purse
.debt   adc #20
        jsr .two
        pla
        sta PX
        lda #0
        sta PT
        lda #40
        ldx #31
        ldy #5
        jmp Told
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

; Purse: six bits: T0, T1 in $200s up to 31 of them, and from 32 up $6,400 and $3,000 more for each.
        SUBROUTINE
Purse   lda T0
        cmp #<630
        lda T1
        sbc #>630
        bcs .large
        lda #20
        ldx #63
        ldy #6
        jmp NearP
.large  sec                     ; half a step less than $6,400; and then both halved
        lda T0
        sbc #<490
        sta T0
        lda T1
        sbc #>490
        lsr
        sta T1
        ror T0
        lda #31
        sta T2
        lda #150
        jsr Div0
        jsr Most
        ora #32
        ldy #6
        jmp PutA

        SUBROUTINE
PkEnd   lda PDRY
        beq .pad
        jsr PkFits              ; only counted: do they fit?
        bcc .less
        lda #0
        sta PDRY
        jmp PkAgain
.less   jmp PkLess
.pad    lda PNB                 ; noughts to the end of the letter,
        cmp #5
        beq .whole
        lda #0
        ldy #1
        jsr PutA
        jmp .pad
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

        TABLES_PACK2
