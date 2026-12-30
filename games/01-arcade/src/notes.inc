; The notes the report needs, in slice SL_NOTES. tools/report.py keeps the same
; ones in Python (Recorded). Notes, in the fixed slice, comes here: Y is which
; note, and X the place in the room, where there is one.
;
; The ledger has a line for each machine ever bought, in RAM bank RAM_LEDGER.
; LIX, with the floor, has the line of the machine at each place.
;
; A machine is sold from seven calls deep, and the stack has 18 bytes: nothing
; is pushed here.
        SUBROUTINE
NotesGo lda NoHi,y
        pha
        lda NoLo,y
        pha
        rts
NoLo    .byte <(NoFix-1), <(NoTook-1), <(NoBuy-1), <(NoSell-1), <(NoShort-1), <(NoMonth-1), <(NoEnd-1)
NoHi    .byte >(NoFix-1), >(NoTook-1), >(NoBuy-1), >(NoSell-1), >(NoShort-1), >(NoMonth-1), >(NoEnd-1)

; NoLine: M2 = the ledger's line for place X. Carry set: it has none.
NoLine  txa
        clc
        adc #LIX
        tax
        jsr RdF
        sta M2
        cmp #LEDGER
        rts
; NoRd, NoWr: field X of line M2. NoWr writes what is in A.
NoAt    lda NoBaseLo,x
        clc
        adc M2
        sta rp
        lda NoBaseHi,x
        adc #0
        sta rp+1
        ldx #RAM_LEDGER
        rts
NoRd    jsr NoAt
        ldy #0
        jmp RamRd
NoWr    tay
        jsr NoAt
        tya
        ldy #0
        jmp RamWr
NoBaseLo .byte <LKIND, <LMON, <LSOLD, <LTLO, <LTHI, <LFIX
NoBaseHi .byte >LKIND, >LMON, >LSOLD, >LTLO, >LTHI, >LFIX

; ---- a machine repaired
        SUBROUTINE
NoFix   jsr NoLine
        bcs .rts
        ldx #F_FIX
        jsr NoRd
        clc
        adc #1
        beq .rts                ; as far as a byte goes
        ldx #F_FIX
        jmp NoWr
.rts    rts

; ---- its coin box emptied: what is in it is what it took
        SUBROUTINE
NoTook  stx M1
        jsr NoLine
        bcs .rts
        lda M1
        adc #MBOX               ; carry is clear
        tax
        jsr RdF
        sta M1
        ldx #F_TLO
        jsr NoRd
        clc
        adc M1
        ror ProdLo              ; the carry, as its bit 7
        ldx #F_TLO
        jsr NoWr
        bit ProdLo
        bpl .rts
        ldx #F_THI
        jsr NoRd
        clc
        adc #1
        ldx #F_THI
        jmp NoWr
.rts    rts

; ---- a machine of kind ShKind bought, for place X
        SUBROUTINE
NoBuy   stx M1
        ldx #V_LINES
        jsr RdF
        sta M2
        cmp #LEDGER
        bcc .room
        lda #$FF                ; the ledger is full: this one has no line
        bne .link
.room   adc #1                  ; carry is clear
        ldx #V_LINES
        jsr WrF
        lda ShKind
        ldx #F_KIND
        jsr NoWr
        lda Month
        ldx #F_MON
        jsr NoWr
        ldx #F_FIX              ; not sold, nothing taken, no repairs
.clear  stx T1
        lda #0
        jsr NoWr
        ldx T1
        dex
        cpx #F_SOLD
        bcs .clear
        lda M2
.link   pha
        lda M1
        clc
        adc #LIX
        tax
        pla
        jmp WrF

; ---- the machine at place X is sold
        SUBROUTINE
NoSell  stx T1
        jsr NoLast
        bcs .rts
        lda Month
        adc #1                  ; carry is clear: 1 to 36
        ldx #F_SOLD
        jsr NoWr
        ldx #V_SOLD
        jsr RdF
        clc
        adc #1
        ldx #V_SOLD
        jsr WrF
        lda T1
        clc
        adc #LIX
        tax
        lda #$FF
        jmp WrF
.rts    rts

; NoLast: the last of the machine at place X: the coins in its box, and the
; price it was left at. Carry set: it has no line.
        SUBROUTINE
NoLast  stx T0
        jsr NoTook
        ldx T0
        jsr NoLine
        bcs .rts
        ldx T0
        jsr RdF                 ; (MKIND is first)
        and #$10
        sta M1
        ldx #F_KIND
        jsr NoRd
        and #$0F
        ora M1
        ldx #F_KIND
        jsr NoWr
        clc
.rts    rts

; ---- a month the till could not pay in full
        SUBROUTINE
NoShort ldx #V_SHORTS
        jsr RdF
        clc
        adc #1
        ldx #V_SHORTS
        jsr WrF
        ldx #V_FIRST
        jsr RdF
        bne .rts
        ldx Month
        inx
        txa
        ldx #V_FIRST
        jmp WrF
.rts    rts

; ---- the end of a month: its takings, and every third month the cash and debt
        SUBROUTINE
NoMonth jsr NoTake
        ldy #$FF
        lda Month
        sec
.third  iny
        sbc #3
        bcs .third
        cmp #$FF                ; the third of a quarter
        bne .rts
        tya
        clc
        adc #BCLO
        tax
        lda Cash
        jsr .book
        lda Cash+1
        jsr .book
        lda Debt
        jsr .book
        lda Debt+1
.book   jsr WrF1                ; and twelve on, to the next of the four
        txa
        clc
        adc #12
        tax
.rts    rts
NoTake  ldx Month
        lda Takings
        jsr WrF1
        lda Month
        clc
        adc #36
        tax
        lda Takings+1
        jmp WrF1

; ---- the game is over: the machine still at place X, and with the first of
; them the takings of a month cut short
        SUBROUTINE
NoEnd   txa
        bne .place
        lda Over
        cmp #3
        bne .place
        jsr NoTake
.place  ldx EFrames
        dex
        jmp NoLast
