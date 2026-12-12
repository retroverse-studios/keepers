; numdisp.inc: a sum of money as three bytes for a text line. Copied from
; the arcade, which keeps its own. Needs T0, T1, M1, M2, ProdLo and AisleCnt.
; NUMDISP_BODY: the number in T0, T1 (tens of dollars, signed) as three
; bytes for a text line, written at address X: sign and thousands, hundreds
; and tens, units. See number_cells in tools/make_tables.py. A macro, so
; the rules' bank and the shop's bank can each have one.
        MAC NUMDISP_BODY
        stx ProdLo
        ldy #0
        lda T1
        bpl .abs
        ldy #11                 ; below zero: the minus sign
        sec
        lda #0
        sbc T0
        sta T0
        lda #0
        sbc T1
        sta T1
.abs    sty AisleCnt
        lda T0                  ; the strip has four digits
        cmp #<10000
        lda T1
        sbc #>10000
        bcc .fits
        lda #<9999
        sta T0
        lda #>9999
        sta T1
.fits   ldx #0
.thou   sec
        lda T0
        sbc #<1000
        tay
        lda T1
        sbc #>1000
        bcc .thouDone
        sta T1
        sty T0
        inx
        bne .thou
.thouDone
        stx M1                  ; thousands
        ldx #0
.hund   sec
        lda T0
        sbc #100
        tay
        lda T1
        sbc #0
        bcc .hundDone
        sta T1
        sty T0
        inx
        bne .hund
.hundDone
        stx M2                  ; hundreds
        ldx #0
        lda T0
.tens   cmp #10
        bcc .tensDone
        sbc #10
        inx
        bne .tens
.tensDone
        stx T0                  ; tens
        tay
        ora T0
        ora M1
        ora M2
        bne .some
        ldy #11                 ; nought is one digit, not "00"
.some   tya
        ldy ProdLo
        sta $0002,y             ; units
        lda M1
        bne .lead
        lda #10                 ; no thousands: a space
.lead   clc
        adc AisleCnt
        sta $0000,y
        lda M2
        asl
        asl
        asl
        asl
        ora T0                  ; hundreds and tens as two digits
        ldx M1
        bne .pair
        ldx M2
        bne .pair
        lda T0                  ; no hundreds either: one digit, or none
        ora #$A0
        cmp #$A0
        bne .pair
        lda #$AA
.pair   sta $0001,y
        rts

        ENDM
