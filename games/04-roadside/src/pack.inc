; The report of the game, in slice SL_PACK, for shared/qr/code.inc.
; tools/report.py says what it holds, and makes the same one in Python (pack).
; It is written a bit after another, five to a letter, a piece at a time. First it
; is gone through with nothing written, only the bits counted (PDRY), to find how
; much has to be left out: nothing, or 1, 2 or 3 as report.py says.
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
PK_TICKS = 27                   ; the timer ticks for a piece
PK_BITS = 5*(PK_MOST-1)         ; the most there is room for, less the check

PkStep  ldx PI
        lda PkHi,x
        pha
        lda PkLo,x
        pha
        rts
PkLo    .byte <(PkInit-1), <(PkHead-1), <(PkMoney-1), <(PkDebt-1), <(PkName-1), <(PkShort-1), <(PkBoard-1), <(PkSums-1)
        .byte <(PkFull-1), <(PkCars-1), <(PkLot-1), <(PkUntold-1), <(PkTake-1), <(PkBook-1), <(PkEnd-1)
PkHi    .byte >(PkInit-1), >(PkHead-1), >(PkMoney-1), >(PkDebt-1), >(PkName-1), >(PkShort-1), >(PkBoard-1), >(PkSums-1)
        .byte >(PkFull-1), >(PkCars-1), >(PkLot-1), >(PkUntold-1), >(PkTake-1), >(PkBook-1), >(PkEnd-1)

PkNext  inc PI
        lda #0
        sta PX
        sta PT
        rts

        SUBROUTINE
PkInit  ldx Season
        inx
        stx PMN
        lda Over
        cmp #3                  ; sold: the last season was not paid for
        bne .whole
        dex
.whole  stx PWH
        ldx #V_PARTED
        jsr RdF
        sta PPART
        ldy #0
        ldx #V_OLDS             ; more followed than there are lines for: 3 is certain
        jsr RdF
        cmp #OLDS+1
        bcc .try
        ldy #3
.try    sty PL
; PkTry: from the start, with what PL says left out. The bits are counted first, but for 3: that always fits.
PkTry   lda #0
        sta PS0
        sta PS1
        sta PLOT
        sta POLD
        ldx #0
        lda PL
        cmp #3
        beq .dry
        inx
.dry    stx PDRY
        lda #0
        sta PI
        jmp PkNext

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
        asl
        ora PL
        ldy #8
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
        cmp #$10                ; 4095 at most
        bcc .debt
        lda #$FF
        sta T0
        lda #$0F
.debt   sta T1
        ldy #12
        jsr PutN
        jmp PkNext

; Pc: A = the name A as the books show it, 0 to 99.
Pc      ldy #100
        jmp Mul8

PkName  lda Name
        jsr Pc
        ldy #7
        jsr PutA
        jmp PkNext

; PkShort: was the till ever short? How many seasons, and the first of them.
PkShort ldx #V_SHORTS
        jsr RdF
        beq .never
        ldx PT
        bne .first
        inc PT
        ora #$40
        ldy #7
        jmp PutA
.first  ldx #V_FIRST
        jsr RdF
        ldy #6
        jsr PutA
        jmp PkNext
.never  ldy #1
        jsr PutA
        jmp PkNext

; PkBoard: the billboards, and the exit sign.
        SUBROUTINE
PkBoard lda PT
        bne .on
        inc PT
        lda Signs
        ldy #2
        jmp PutA
.on     lda PX
        cmp Signs
        bcs .exit
        inc PX
        adc #V_BOARDS           ; carry is clear
        tax
        jsr RdF
        ldy #6
        jmp PutA
.exit   ldx #V_EXIT
        jsr RdF
        beq .none
        sec
        sbc #19
.none   ldy #5
        jsr PutA
        jmp PkNext

; PkSums: all that was taken, what restocking cost, and the times.
        SUBROUTINE
PkSums  ldx PT
        inc PT
        lda .which,x
        tax
        jsr RdF
        sta T0
        inx
        jsr RdF
        sta T1
        lda PT
        cmp #2
        bcs .stock
        ldy #16
        jmp PutN
.stock  bne .times
        lda T1
        bpl .fits
        lda #$FF
        sta T0
        lda #$7F
        sta T1
.fits   ldy #15
        jmp PutN
.times  lda #16
        jsr Near7
        jmp PkNext
.which  .byte V_TOTAL, V_STOCK, V_ROUNDS

; Near7: seven bits: T0, T1 in units of A.
Near7   ldx #127
        jsr Near
        ldy #7
        jmp PutA

; PkFull: did the till ever overflow?
        SUBROUTINE
PkFull  ldx #V_FULL
        jsr RdF
        sta T0
        inx
        jsr RdF
        sta T1
        ldx PT
        bne .sum
        inc PT
        ora T0
        beq .never
        lda #1
        ldy #1
        jmp PutA
.never  ldy #1
        jsr PutA
        jmp PkNext
.sum    ldy #16
        jsr PutN
        jmp PkNext

; PkCars: the cars that found nothing: sold out, by kind; and then all busy, and none of it here.
        SUBROUTINE
PkCars  ldx PX
        cpx #8
        beq .parted
        inc PX
        lda .which,x
        tax
        jsr RdF
        sta T0
        txa
        clc
        adc #8
        tax
        jsr RdF
        sta T1
        lda PX
        cmp #7
        bcs .forty
        jmp Cars
.forty  lda #40
        jmp Near7
.parted lda PPART
        ldy #1
        jsr PutA
        jmp PkNext
.which  .byte V_CARS, V_CARS+1, V_CARS+2, V_CARS+3, V_CARS+4, V_CARS+5, V_CARS+7, V_CARS+6

; Cars: five bits: T0, T1 as it is up to 15, and from 16 up 16 more for each.
        SUBROUTINE
Cars    lda T1
        bne .big
        lda T0
        cmp #16
        bcc .put
.big    sec
        lda T0
        sbc #16
        sta T0
        bcs .c
        dec T1
.c      lda #16
        ldx #15
        jsr Near
        ora #16
.put    ldy #5
        jmp PutA

; ---------------------------------------------------------------- the buildings
; PkLot: a piece for each part of a building's line. PT says which part, and at 0 the
; next building of lot PLOT is looked for: the followed, from POLD on, and last the lot's own.
        SUBROUTINE
PkLot   ldx PT
        beq .find
        lda .hi-1,x
        pha
        lda .lo-1,x
        pha
        rts
.lo     .byte <(PkWhat-1), <(PkServed-1), <(PkSecond-1), <(PkGave-1), <(PkHand-1), <(PkOwn-1), <(PkAfter-1)
.hi     .byte >(PkWhat-1), >(PkServed-1), >(PkSecond-1), >(PkGave-1), >(PkHand-1), >(PkOwn-1), >(PkAfter-1)
.find   lda PL
        cmp #3
        beq .last
        ldx #V_OLDS
        jsr RdF
        sta PD0
        lda #6                  ; so many of them a piece
        sta PD1
        ldy #F_KIND
.old    lda POLD
        cmp PD0
        bcs .last
        adc #LOTS               ; carry is clear
        jsr RowAt
        jsr RdAt
        lsr
        lsr
        lsr
        lsr
        cmp PLOT
        beq .this
        inc POLD
        dec PD1
        bne .old
        rts
.this   lda POLD
        inc POLD
        clc
        adc #LOTS
        bne .tell               ; always
.last   lda PLOT
        jsr RowAt
        ldy #F_KIND
        jsr RdAt
        beq .nought             ; there never was one here
        lda PLOT
.tell   sta PROW
        inc PT
        rts
; PkAfter: the building is told of. The last of the lot: a 0, if any building was ever pulled down.
PkAfter lda #0
        sta PT
        lda PROW
        cmp #LOTS
        bcs .rts
        lda PPART
        beq .lot
        lda PL
        cmp #3
        beq .lot
.nought lda #0
        ldy #1
        jsr PutA
.lot    lda #0
        sta POLD
        inc PLOT
        lda PLOT
        cmp #LOTS
        bcc .rts
        jmp PkNext
.rts    rts

; RdRow2: A = byte Y of the building's line. RdTwo: T0, T1 = that and the next. They
; keep Y. RdAt: the same, of the line rp is on.
RdTwo   jsr RdRow2
        sta T0
        iny
        jsr RdRow2
        sta T1
        rts
RdRow2  lda PROW
        jsr RowAt
RdAt    ldx #RAM_TOWN
        jmp RamRd

; PkWhat: a 1; the kind; when it was built and pulled down.
        SUBROUTINE
PkWhat  inc PT
        ldy #F_KIND
        jsr RdRow2
        and #7
        clc
        adc #7                  ; its kind is one less; and the 1
        ldy #4
        jsr PutA
        ldy #F_BUILT
        jsr RdRow2
        ldy #6
        jsr PutA
        lda PPART
        beq .rts
        ldy #F_GONE
        jsr RdRow2
        cmp #NOT_GONE
        beq .stands
        ora #$40
        ldy #7
        jmp PutA
.stands lda #0
        ldy #1
        jmp PutA
.rts    rts

; PkServed: the cars served. PkSecond: those that were on a second stop.
        SUBROUTINE
PkServed
        inc PT
        ldy #F_SERVED
        jsr RdTwo
        lda PL
        cmp #3
        bcs .eights
        lda #4                  ; in fours, 511 at most
        jsr Div
        lda T1
        cmp #2
        bcc .put
        lda #$FF
        sta T0
        lda #1
        sta T1
.put    ldy #9
        jmp PutN
.eights lda #8
        ldx #255
        jsr Near
        ldy #8
        jmp PutA
PkSecond
        inc PT
        ldy #F_SECOND
        jsr RdTwo
        ldy PL
        cpy #3
        bcs .rough
        lda #8
        ldx #63
        jsr Near
        ldy #6
        jmp PutA
.rough  lda #16
        ldx #31
        jsr Near
        ldy #5
        jmp PutA

; PkGave: the cars that gave up waiting here.
        SUBROUTINE
PkGave  inc PT
        ldy #F_GAVE
        jsr RdTwo
        lda PL
        cmp #3
        beq .cars
        lda T0
        ora T1
        beq .none
        lda #1
        ldy #1
        jsr PutA
        ldy #F_GAVE
        jsr RdTwo
.cars   jmp Cars
.none   ldy #1
        jmp PutA

; PkHand: did a hand work here? If so, from when, and for how long.
        SUBROUTINE
PkHand  inc PT
        ldy #F_PAID
        jsr RdRow2
        sta PD1
        ldy PL
        cpy #3
        bne .more
        inc PT                  ; only the seasons he was paid for
        ldy #6
        jmp PutA
.more   tax
        beq .unpaid
        ldy #F_FIRST            ; (rp is still on the line)
        jsr RdAt
        sta PD0                 ; the first season he was paid for
        jmp .worked
.unpaid ldy #F_SERVED           ; one may work, and the town be sold before he is paid
        jsr RdAt
        ldy #F_OWN
        sta T0
        jsr RdAt
        cmp T0
        bne .hired
        ldy #F_SERVED+1
        jsr RdAt
        ldy #F_OWN+1
        sta T0
        jsr RdAt
        cmp T0
        bne .hired
        inc PT
        lda #0
        ldy #1
        jmp PutA
.hired  ldx PMN
        dex
        stx PD0
.worked lda #1
        ldy #1
        jsr PutA
        ldy #F_BUILT            ; the season it was built in?
        jsr RdRow2
        cmp PD0
        jsr .same
        ldy #F_GONE             ; and every one from then on?
        jsr RdRow2
        cmp #NOT_GONE
        bne .gone
        ldx PWH
        dex
        txa
.gone   sec                     ; the last he could be paid for, less the first, and 1
        sbc PD0
        clc
        adc #1
        bpl .every
        lda #0
.every  ldx PD1
        stx PD0
        cmp PD0
; .same: if Z is set, a 1. If not, a 0, and PD0 in six bits.
.same   beq .yes
        lda PD0
        ldy #7
        jmp PutA
.yes    lda #1
        ldy #1
        jmp PutA

; PkOwn: did the keeper ever serve here himself? His part of the cars, in 32nds, 1 to 31.
; (If he served them all it comes to 31, as the sum never has room for 32.)
        SUBROUTINE
PkOwn   inc PT
        ldy #F_OWN
        jsr RdTwo
        lda T0
        sta PD0
        lda T1
        sta PD1
        ora T0
        beq .none
        ldy #F_SERVED
        jsr RdTwo
        lda #0
        sta T2
        ldx #5
.bit    asl PD0
        rol PD1
        lda PD0
        cmp T0
        lda PD1
        sbc T1
        bcc .nought
        sta PD1
        lda PD0
        sbc T0                  ; carry is set
        sta PD0
        sec
.nought rol T2
        dex
        bne .bit
        lda T2
        bne .some
        lda #1
.some   ora #32
        ldy #6
        jmp PutA
.none   ldy #1
        jmp PutA

; PkUntold: with only the last building of each lot told of, the sums of the others.
        SUBROUTINE
PkUntold
        ldx PL
        cpx #3
        bne .done
        lda PPART
        beq .done
        ldx PT
        inc PT
        cpx #1
        bcs .sum
        ldx #V_UNTOLD
        jsr RdF
        ldy #6
        jmp PutA
.sum    beq .cost
        ldx #V_RAN
        jsr .get
        ldy #14
        jsr PutN
.done   jmp PkNext
.cost   ldx #V_COST
        jsr .get
        ldy #15
        jmp PutN
.get    jsr RdF
        sta T0
        inx
        jsr RdF
        sta T1
        rts

; ---------------------------------------------------------------- the seasons
; PkTake: the takings of the next season, or of the next year.
        SUBROUTINE
PkTake  lda PL
        cmp #2
        bcs .year
        jsr .get
        lda #80
        jsr Stepped
        jmp .on
.year   lda #0
        sta PD0
        sta PD1
.more   jsr .get
        clc
        lda PD0
        adc T0
        sta PD0
        lda PD1
        adc T1
        sta PD1
        lda PX
        and #3
        beq .put
        lda PX
        cmp PMN                 ; (the last year may be a short one)
        bcc .more
.put    lda PD0
        sta T0
        lda PD1
        sta T1
        lda #80
        jsr Near7
.on     lda PX
        cmp PMN
        bcc .rts
        jmp PkNext
.rts    rts
.get    ldx PX                  ; T0, T1 = the takings of season PX, and PX is the next
        inc PX
        jsr RdF1
        sta T0
        txa
        clc
        adc #40
        tax
        jsr RdF1
        sta T1
        rts

; Stepped: six bits: T0, T1 in $200s up to 31 of them, and from 32 up $6,400 and more in
; steps of A tens of dollars, or of $3,000 if A is 0.
        SUBROUTINE
Stepped tay
        lda T0
        cmp #<630
        lda T1
        sbc #>630
        bcs .big
        lda #20
        ldx #63
        jsr Near
        jmp .put
.big    tya
        beq .large
        lda #<640
        ldx #>640
        jsr .less
        tya
        ldx #31
        jsr Near
        jmp .high
.large  lda #<490               ; half a step less than $6,400; and then both halved
        ldx #>490
        jsr .less
        lsr T1
        ror T0
        lda #31
        sta T2
        lda #150
        jsr Div0
        jsr Most
.high   ora #32
.put    ldy #6
        jmp PutA
.less   sta M1
        stx M2
        sec
        lda T0
        sbc M1
        sta T0
        lda T1
        sbc M2
        sta T1
        rts

; PkBook: the books as the next of the years shown ended: the cash, the debt and the name.
        SUBROUTINE
PkBook  lda PL
        beq .each
        lda #4
.each   clc
        adc #4                  ; every fourth season, or every eighth
        adc PX                  ; seasons gone by then
        sta PD0
        cmp PMN
        bcs .done
        lsr
        lsr
        adc #BOOKS-1            ; the year's place in each ten. Carry is clear
        ldx PT
        inc PT
        dex
        beq .debt
        bpl .name
        jsr .two
        lda #0
        jmp Stepped
.debt   adc #20
        jsr .two
        ora T0
        beq .none
        lda #40
        ldx #31
        jsr Near
        ora #32
        ldy #6
        jmp PutA
.none   ldy #1
        jmp PutA
.name   adc #40
        tax
        jsr RdF1
        jsr Pc
        sta T0
        lda PD0
        sta PX
        lda #0
        sta PT
        sta T1
        lda T0
        cmp #99
        beq .best
        lda #7
        ldx #15
        jsr Near
        ldy #5
        jmp PutA
.best   lda #1
        ldy #1
        jmp PutA
.done   jmp PkNext
.two    tax                     ; T0, T1: the sum at A in the second page, and T1 in A
        jsr RdF1
        sta T0
        txa
        clc
        adc #10
        tax
        jsr RdF1
        sta T1
        rts

        SUBROUTINE
PkEnd   lda PDRY
        beq .pad
        lda #<PK_BITS           ; only counted: do they fit?
        cmp PS0
        lda #>PK_BITS
        sbc PS1
        bcc .less
        lda #0
        sta PDRY
        sta PLOT
        sta POLD
        sta PI
        jmp PkNext
.less   inc PL
        jmp PkTry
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

; Near: A = T0, T1 over A, to the nearest, and no more than X. Div: the same in T0, T1, whatever it is.
; Div0: the same, but only the whole ones. Most: A = T0, T1, or T2 if that is less.
        SUBROUTINE
Near    stx T2
        jsr Div
Most    lda T1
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
.c      lda M1
Div0    sta M1
        ldx #16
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

; PutA: the low Y bits of A, 8 at most, high bit first. PutN: of T1 and T0, 16 at most.
; While they are only counted: Y more.
        SUBROUTINE
PutA    sta T1
        lda PDRY
        bne .count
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
.count  tya
        clc
        adc PS0
        sta PS0
        bcc .rts
        inc PS1
.rts    rts
PutN    lda PDRY
        bne .count
        sty PY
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

; PkLet: A is the report's next letter.
PkLet   ldy #<SP_LET
        sty rp
        ldy #>SP_LET
        sty rp+1
        ldy PN
        inc PN
        ldx #RAM_QR
        jmp RamWr
