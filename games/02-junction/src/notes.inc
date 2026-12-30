; The notes the report needs, in slice SL_RULES. tools/report.py keeps the same
; ones in Python (Recorded). They are sums in the line's RAM: most are made where
; the thing happens (SellMany, Finish, DoTrain, NoTrain, OfficeOp). These are a season's.

; NoSeason: the end of a season: its takings (LastTake) and engines, and every fourth the cash and the debt.
        SUBROUTINE
NoSeason
        lda LastTake
        sta T0
        lda LastTake+1
        sta T1
        jsr NoTake
        lda Season
        and #3
        cmp #3
        bne .rts
        lda Season
        lsr
        lsr
        clc
        adc #BOOKS
        tax
        lda Cash
        jsr .book
        lda Cash+1
        jsr .book
        lda Debt
        jsr .book
        lda Debt+1
.book   jsr WrF1                ; and ten on, to the next of the four
        txa
        clc
        adc #10
        tax
.rts    rts

; NoLast: the game is over: if the line was sold, the season it was cut short in.
NoLast  lda Over
        cmp #3
        bne .rts
        lda Takings
        sta T0
        lda Takings+1
        sta T1
; NoTake: this season's takings are T0, T1, and its engines those there are now.
NoTake  ldx Season
        lda T0
        jsr WrF1
        txa
        clc
        adc #40
        tax
        lda T1
        jsr WrF1
        lda #0
        sta T0
        ldx #3
.track  RD TKIND                ; two bits each, the first track's the lowest
        clc
        adc #1
        asl T0
        asl T0
        ora T0
        sta T0
        dex
        bpl .track
        lda Season
        clc
        adc #FLEET
        tax
        lda T0
        jmp WrF1
