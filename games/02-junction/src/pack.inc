; The report of the game, in slice SL_PACK, for shared/qr/code.inc.
; tools/report.py says what it holds, and makes the same one in Python (pack).
; It is written a bit after another, five to a letter, a piece at a time. If the
; letters run out it is begun again, with more left out.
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
PK_TICKS = 25                   ; the timer ticks for a piece

        SUBROUTINE
PkStep  lda PFULL
        beq .go
        inc PL                  ; no room: again, from the start
        lda #0
        sta PI
.go     ldx PI
        lda PkHi,x
        pha
        lda PkLo,x
        pha
        rts
PkLo    .byte <(PkInit-1), <(PkSum-1), <(PkHead-1), <(PkMoney-1), <(PkDebt-1), <(PkField-1), <(PkCell-1)
        .byte <(PkSeas-1), <(PkYear-1), <(PkBook-1), <(PkPaid-1), <(PkEnd-1)
PkHi    .byte >(PkInit-1), >(PkSum-1), >(PkHead-1), >(PkMoney-1), >(PkDebt-1), >(PkField-1), >(PkCell-1)
        .byte >(PkSeas-1), >(PkYear-1), >(PkBook-1), >(PkPaid-1), >(PkEnd-1)

PkNext  inc PI
        lda #0
        sta PX
        sta PT
        rts

; PkInit: nothing is written yet.
        SUBROUTINE
PkInit  lda #0
        sta PFULL
        sta PN
        sta PCHK
        sta PS0
        sta PS1
        sta PPAID
        lda #5
        sta PNB
        ldx Season
        inx
        stx PMN
        lda #1                  ; a game starts with a tank engine on the first track
        sta PWAS
        lda #4
        ldx PL
        beq .step
        asl
.step   sta PSTEP
        jmp PkNext

; PkSum: another season's takings, for all that was taken.
        SUBROUTINE
PkSum   lda PX
        jsr PkTook
        clc
        lda PS0
        adc T0
        sta PS0
        lda PS1
        adc T1
        sta PS1
        bcc .fits
        lda #$FF                ; more than it can hold: the most
        sta PS0
        sta PS1
.fits   jmp PkMany
; PkTook: T0, T1: the takings of season PX.
PkTook  ldx PX
        jsr RdF1
        sta T0
        txa
        clc
        adc #40
        tax
        jsr RdF1
        sta T1
        rts
; PkMany: on to the next of the seasons, or after the last to the next part.
PkMany  inc PX
        lda PX
        cmp PMN
        bcc .rts
        jmp PkNext
.rts    rts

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
        lda PMN                 ; the seasons,
        ldy #6
        jsr PutA
        lda PL                  ; what was left out, and did an engine break down?
        asl
        ldx Broke
        beq .b
        ora #1
.b      ldy #3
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

; PkField: the next of the numbers that go in one after another: where it is, what to
; divide it by, and its bits. If it is too big for them it goes in as the most they hold.
        SUBROUTINE
PkField ldx PX
        cpx #PF_MANY
        bcc .on
        jmp PkNext
.on     lda PfBy,x
        cmp #PF_SUM
        bne .ram
        lda PS0
        sta T0
        lda PS1
        jmp .got
.ram    lda PfLo,x
        pha
        lda PfHi,x
        beq .byte
        tax
        jsr RdF
.byte   sta T1
        pla
        tax
        jsr RdF
        sta T0
        ldx PX
        ldy PfBy,x
        beq .most
        cpy #4
        bcs .near
.half   lsr T1                  ; a half or a quarter, cut down
        ror T0
        dey
        bne .half
        beq .most
.near   tya
        ldx #255
        jsr Near
        sta T0
        lda #0
.got    sta T1
.most   lda #0                  ; the most that goes in: M1, M2
        sta M1
        sta M2
        ldx PX
        ldy PfBits,x
.one    sec
        rol M1
        rol M2
        dey
        bne .one
        lda M1
        cmp T0
        lda M2
        sbc T1
        bcs .fits
        lda M1
        sta T0
        lda M2
        sta T1
.fits   inc PX
        ldy PfBits,x
        cpy #9
        bcs .wide
        lda T0
        jmp PutA
.wide   jmp PutN
PF_SUM  = 3                     ; not in the RAM: all that was taken
PF_MANY = 38
PfLo  ; where it is
        .byte V_SHORTS, V_FIRST, N_OPEN+1, N_OPEN+1+1, N_OPEN+1+2, N_NEW, N_NEW+1, N_NEW+2
        .byte N_PART, N_PART+1, N_PART+2, 0, N_WAG, N_WAG+1, N_WAG+2, N_WAG+3
        .byte N_WAG+4, N_COAL, N_SERV, N_MEND, N_CLEAR, N_TRIPS, N_TRIPS+1, N_TRIPS+2
        .byte N_TRIPS+3, N_WAIT, N_WAIT+1, N_WAIT+2, N_WAIT+3, N_STUCK, N_STUCK+1, N_STUCK+2
        .byte N_STUCK+3, N_DEAR, N_DEAR+1, N_DEAR+2, N_DEAR+3, N_DEAR+4
PfHi  ; and its high byte; 0: it has none
        .byte 0, 0, 0, 0, 0, 0, 0, 0
        .byte 0, 0, 0, 0, N_WAG+5, N_WAG+5+1, N_WAG+5+2, N_WAG+5+3
        .byte N_WAG+5+4, N_COAL+1, N_SERV+1, 0, 0, 0, 0, 0
        .byte 0, N_WAIT+4, N_WAIT+4+1, N_WAIT+4+2, N_WAIT+4+3, 0, 0, 0
        .byte 0, N_DEAR+5, N_DEAR+5+1, N_DEAR+5+2, N_DEAR+5+3, N_DEAR+5+4
PfBy  ; 0 as it is, 1 a half, 2 a quarter, from 4 up to the nearest so many
        .byte 0, 0, 0, 0, 0, 0, 0, 0
        .byte 0, 0, 0, PF_SUM, 4, 4, 4, 4
        .byte 4, 0, 0, 0, 0, 0, 0, 0
        .byte 0, 2, 2, 2, 2, 1, 1, 1
        .byte 1, 20, 20, 20, 20, 20
PfBits
        .byte 6, 6, 6, 6, 6, 5, 5, 5
        .byte 5, 5, 5, 15, 8, 8, 8, 8
        .byte 8, 11, 9, 6, 6, 8, 8, 8
        .byte 8, 7, 7, 7, 7, 6, 6, 6
        .byte 6, 7, 7, 7, 7, 7

; PkCell: what the next place took for the next good, leaving out the good a place makes.
        SUBROUTINE
PkCell  lda PX
        cmp #25
        bcc .on
        jmp PkNext
.on     cmp #6                  ; the goods they make are every sixth
        bcc .which
        sbc #6
        bcs .on
.which  tay
        beq .none
        lda PX
        clc
        adc #N_SOLD
        tax
        jsr RdF
        sta T0
        txa
        clc
        adc #25
        tax
        jsr RdF
        sta T1
        ldx #ST_CELL
        jsr Stepped
        cmp #0
        beq .nought
        pha
        lda #1
        ldy #1
        jsr PutA
        pla
        ldy #8
        bne .put
.nought ldy #1
.put    jsr PutA
.none   inc PX
        rts

; PkSeas: the takings of the next season, and then its engines if they are not those of the
; one before: two bits for each track there was. If so left out, only the last of each year's.
        SUBROUTINE
PkSeas  lda PT
        bne .fleet
        inc PT
        jsr PkTook
        ldx #ST_TOOK
        jsr Stepped
        ldy #6
        jmp PutA
.fleet  dec PT
        lda PL
        cmp #2
        bcc .tell
        lda PX
        and #3
        cmp #3
        beq .tell
        ldx PX
        inx
        cpx PMN
        bne .next
.tell   lda PX
        clc
        adc #FLEET
        tax
        jsr RdF1
        ldx #0
        cmp PWAS
        beq .same
        inx
.same   sta PWAS
        sta PB
        stx PC
        txa
        ldy #1
        jsr PutA
        lda PC
        beq .next
        lda #0
        sta PC
.track  lda PC
        clc
        adc #N_OPEN
        tax
        jsr RdF
        beq .shut
        sec                     ; it is 1 for the first season, and PX is 0
        sbc #1
        cmp PX
        beq .open
        bcs .shut
.open   lda PB
        and #3
        ldy #2
        jsr PutA
.shut   lsr PB
        lsr PB
        inc PC
        lda PC
        cmp #4
        bcc .track
.next   jmp PkMany

; PkYear: the breakdowns and washouts mended of a year, three at most, and if there is
; room the weeks engines stood at the platforms, in eights.
        SUBROUTINE
PkYear  lda #N_YB
        jsr .mark
        lda #N_YW
        jsr .mark
        lda PL
        bne .on
        lda #N_YS
        clc
        adc PX
        tax
        jsr RdF
        lsr
        lsr
        lsr
        ldy #5
        jsr PutA
.on     inc PX
        lda PMN
        clc
        adc #3
        lsr
        lsr
        cmp PX
        bne .rts
        jmp PkNext
.rts    rts
.mark   clc
        adc PX
        tax
        jsr RdF
        cmp #3
        bcc .few
        lda #3
.few    ldy #2
        jmp PutA

; PkBook: the books as the next of the years shown ended: the cash, and then the debt.
        SUBROUTINE
PkBook  lda PX                  ; seasons gone by then
        clc
        adc PSTEP
        cmp PMN                 ; not of the season the game ended with
        bcs .done
        lsr
        lsr
        clc
        adc #BOOKS-1            ; the year's place in each ten
        ldx PT
        bne .debt
        inc PT
        jsr .two
        ldx #ST_CASH
        jsr Stepped
        ldy #6
        jmp PutA
.debt   dec PT
        adc #20                 ; carry is clear
        jsr .two
        lda PX
        clc
        adc PSTEP
        sta PX
        lda #40
        ldx #31
        jsr Near
        ldy #5
        jmp PutA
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

; PkPaid: if the engines are of each year's end: the season's wages paid, one for each engine
; as each season ended. A line that was sold paid none for its last.
        SUBROUTINE
PkPaid  lda PL
        cmp #2
        bcc .none
        lda PX
        ldx Over
        cpx #3
        bne .whole
        clc
        adc #1
.whole  cmp PMN
        bcs .done
        lda PX
        clc
        adc #FLEET
        tax
        jsr RdF1
        ldy #4
.track  tax
        and #3
        beq .no
        inc PPAID
.no     txa
        lsr
        lsr
        dey
        bne .track
        inc PX
        rts
.done   lda PPAID
        ldy #8
        jsr PutA
.none   jmp PkNext

        SUBROUTINE
PkEnd   lda PNB                 ; noughts to the end of the letter,
        cmp #5
        beq .whole
        lda #0
        ldy #1
        jsr PutA
        jmp PkEnd
.whole  lda PFULL
        bne .rts
        lda PCHK                ; and the check
        jsr PkPut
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
.rts    rts

; Stepped: the sum T0, T1 to the nearest unit, or from so many up, in bigger steps. X = which kind.
        SUBROUTINE
Stepped lda T0
        cmp StFromLo,x
        lda T1
        sbc StFromHi,x
        bcs .big
        lda StUnit,x
        ldx #255
        jmp Near
.big    sec
        lda T0
        sbc StTopLo,x
        sta T0
        lda T1
        sbc StTopHi,x
        sta T1
        lda StMost,x
        sta PB
        lda StStep,x
        ldx PB
        jsr Near
        sec
        adc PB
        rts
ST_TOOK = 0                     ; a season's takings: $100s, and from $3,200 up $250s
ST_CASH = 1                     ; cash: $200s, and from $6,400 up $1,800s
ST_CELL = 2                     ; what a place took for a good: $100s, and from $12,800 up $300s
StUnit  .byte 10, 20, 10
StStep  .byte 25, 180, 30
StTopLo .byte <320, <640, <1280
StTopHi .byte >320, >640, >1280
StFromLo .byte <315, <630, <1275        ; where the nearest unit would be one too many
StFromHi .byte >315, >630, >1275
StMost  .byte 31, 31, 127       ; how many steps there are, less one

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
        bcs .take               ; (A may be over 127)
        cmp M1
        bcc .no
.take   sbc M1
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

; PutA: the low Y bits of A, 8 at most, high bit first. PutN: of T1 and T0, 9 to 16.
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
        beq .bit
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

; PkLet: A is the report's next letter, if there is room for it and the check. PkPut: whatever room there is.
        SUBROUTINE
PkLet   ldy PN
        cpy #PK_MOST-1
        bcc PkPut
        inc PFULL
        rts
PkPut   ldy #<SP_LET
        sty rp
        ldy #>SP_LET
        sty rp+1
        ldy PN
        inc PN
        ldx #RAM_QR
        jmp RamWr
