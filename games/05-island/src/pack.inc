; The report of the game, in slice SL_PACK, for shared/qr/code.inc.
; tools/report.py says what it holds, and makes the same one in Python (pack).
; It is written a bit after another, five to a letter, a piece at a time. First it
; is gone through with nothing written, only the bits counted (PDRY), to find how
; much has to be left out: nothing, or 1 to 5 as report.py says.
; The pieces are in two slices, SL_PACK and SL_PACK2 (pack2.inc). What they all use, PK_COMMON, is in
; both, at the same place, so it goes on running when one takes the other's place.
PK_TICKS = 26                   ; the timer ticks for a piece
PK_BITS = 5*(PK_MOST-1)         ; the most there is room for, less the check
PK_ALL  = 5                     ; what is left out when as much is as can be: that always fits
PK_SEASONS = 25                 ; the first piece in the second slice

; the pieces, in the order of report.py
        MAC PK_PIECES
        .byte {1}(PkInit-1), {1}(PkHead-1), {1}(PkMoney-1), {1}(PkDebt-1), {1}(PkPeople-1), {1}(PkFood-1), {1}(PkMood-1)
        .byte {1}(PkShort-1), {1}(PkShort1-1), {1}(PkHung-1), {1}(PkHung1-1), {1}(PkCrowd-1), {1}(PkIdle-1), {1}(PkLay-1)
        .byte {1}(PkWaste-1), {1}(PkFull-1), {1}(PkMend-1), {1}(PkStorm-1), {1}(PkSpoilt-1), {1}(PkGot-1), {1}(PkFlags-1)
        .byte {1}(PkSquare-1), {1}(PkUntold-1), {1}(PkWages-1), {1}(PkTaxes-1)
        .byte {1}(PkRates-1), {1}(PkFolk-1), {1}(PkMoods-1), {1}(PkStores-1), {1}(PkBooks-1), {1}(PkEnd-1)
        ENDM

        MAC PK_COMMON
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

PkStep  ldx PI
        lda #SL_PACK
        cpx #PK_SEASONS
        bcc .slice
        lda #SL_PACK2
.slice  sta curslice
        sta $3F
        lda PkHi,x
        pha
        lda PkLo,x
        pha
        rts
PkLo    PK_PIECES <
PkHi    PK_PIECES >

PkNext  inc PI
        lda #0
        sta PX
        sta PT
        rts

; PkTry: from the start, with what PL says left out. The bits are counted first, but for the last way.
PkTry   lda #0
        sta PS0
        sta PS1
        ldx #1
        lda PL
        cmp #PK_ALL
        bne .dry
        dex
.dry    stx PDRY
PkAgain lda #0
        sta PLOT
        sta POLD
        sta PI
        jmp PkNext

; PkFits: only counted so far: is there room for so many bits? Carry clear if not.
PkFits  lda #<PK_BITS
        cmp PS0
        lda #>PK_BITS
        sbc PS1
        rts
PkLess  inc PL
        jmp PkTry

; ---------------------------------------------------------------- numbers
; Note: T0, T1 = note X. Told9: a 0 if note X is nought; if not a 1, and it in units of A, in nine bits
; and never 0.
        SUBROUTINE
Note    jsr RdF
        sta T0
        inx
        jsr RdF
        sta T1
        rts
Told9   pha
        jsr Note
        pla
        tax
        lda T0
        ora T1
        beq .nought
        txa
        jsr Div
        lda T0
        ora T1
        bne .some
        inc T0
.some   ldy #9
        lda T1
        cmp #2
        bcc ToldN
        lda #$FF
        sta T0
        lda #1
        sta T1
; ToldN: a 0 if T0, T1 is nought; if not a 1, and it in Y bits.
ToldN   lda T0
        ora T1
        beq .nought
        lda T0
        sta PD0
        lda T1
        sta PD1
        sty PD2
        lda #1
        ldy #1
        jsr PutA
        lda PD0
        sta T0
        lda PD1
        sta T1
        ldy PD2
        jmp PutN
.nought ldy #1
        jmp PutA
; Told: the same, with T0, T1 in units of A, to the nearest but never 0 and no more than X, in Y bits.
Told    sty PD2
        tay
        lda T0
        ora T1
        beq .nought
        tya
        jsr Near
        cmp #0
        bne .n
        lda #1
.n      sta PD0
        lda #1
        ldy #1
        jsr PutA
        lda PD0
        ldy PD2
        jmp PutA
; NearP: T0, T1 in units of A, to the nearest and no more than X, in Y bits.
NearP   sty PD2
        jsr Near
        ldy PD2
        jmp PutA
; UpTo: T0, T1, but if T1 is over X it is X and 255, in Y bits.
UpTo    cpx T1
        bcs .fits
        stx T1
        lda #$FF
        sta T0
.fits   jmp PutN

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
        ENDM

        PK_COMMON

        SUBROUTINE
PkInit  ldx Season
        inx
        stx PMN
        lda Over
        cmp #3                  ; resigned or sent home: the last season was not paid for
        bcc .whole
        dex
.whole  stx PWH
        ldx #V_GONE
        jsr RdF
        sta PPART
        jsr AnyBroke
        sta PWRK
        ldy #0
        ldx #V_OLDS             ; more followed than there are lines for: then only the last on each square can be told of
        jsr RdF
        cmp #OLDS+1
        bcc .try
        ldy #4
.try    sty PL
        jmp PkTry

; ---------------------------------------------------------------- one number after another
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
        lda PL                  ; and what was left out
        ldy #3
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
        ldx #$0F
        ldy #12
        jsr UpTo
        jmp PkNext
PkPeople
        lda People
        jmp .seven
PkMood  lda Mood
.seven  ldy #7
        jsr PutA
        jmp PkNext
PkFood  lda Food
        sta T0
        lda Food+1
        sta T1
        ldy #9
        jsr PutN
        jmp PkNext

; was the till ever short? How many seasons, and the first of them. The same of the hungry weeks.
        SUBROUTINE
PkShort ldx #V_SHORTS
        jsr RdF
        sta T0
        lda #0
        sta T1
        lda #1
        ldx #63
        ldy #6
        jsr Told
        jmp PkNext
PkShort1
        ldx #V_SHORT1
        bne .first              ; always
PkHung  ldx #V_HUNG
        lda #1
        jsr Told9
        jmp PkNext
PkHung1 ldx #V_HUNG1
.first  jsr RdF
        beq .none
        ldy #6
        jsr PutA
.none   jmp PkNext

; the weeks with too few roofs, those the hands would not work, and those that buildings lay broken
        SUBROUTINE
PkCrowd ldx #V_CROWD
        jsr Note
        ldx #63
        ldy #6
        bne .eights             ; always
PkLay   ldx #V_LAY
        jsr Note
        ldx #127
        ldy #7
.eights lda #8
        jsr NearP
        jmp PkNext
PkIdle  ldx #V_IDLE
        jsr Note
        lda #8
        ldx #63
        ldy #6
        jsr Told
        jmp PkNext

PkWaste ldx #V_WASTE
        lda #20
        jsr Told9
        jmp PkNext
PkFull  ldx #V_FULL
        jsr Note
        ldy #16
        jsr ToldN
        jmp PkNext
PkMend  ldx #V_MEND
        jsr Note
        ldx #$0F
        ldy #12
        jsr UpTo
        jmp PkNext
PkSpoilt
        ldx #V_SPOILT
        jsr Note
        ldx #$07
        ldy #11
        jsr UpTo
        jmp PkNext

; the storms, those that a wall stopped, and what the others broke
        SUBROUTINE
PkStorm ldx PX
        inc PX
        lda .most,x
        sta T2
        ldy .bits,x
        txa
        clc
        adc #V_STORMS
        tax
        jsr RdF
        cmp T2
        bcc .put
        lda T2
.put    jsr PutA
        lda PX
        cmp #3
        bcc .rts
        jmp PkNext
.rts    rts
.most   .byte 127, 63, 127
.bits   .byte 7, 6, 7

; the times gathered: by hands from farms, boats and workshops, and then by the governor
        SUBROUTINE
PkGot   ldx PX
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
        ldx #$07
        ldy #11
        jsr UpTo
        lda PX
        cmp #6
        bcc .rts
        jmp PkNext
.rts    rts
.which  .byte V_GOT+FARM, V_GOT+BOAT, V_GOT+WORKSHOP, V_GOT+4+FARM, V_GOT+4+BOAT, V_GOT+4+WORKSHOP

        SUBROUTINE
PkFlags lda PPART
        jsr .is
        lda PWRK
        jsr .is
        jmp PkNext
.is     beq .no
        lda #1
.no     ldy #1
        jmp PutA

; ---------------------------------------------------------------- the squares
; PkSquare: a piece for each part of a building's line. PT says which part, and at 0 the
; next building of square PLOT is looked for: the followed, from POLD on, and last the square's own.
        SUBROUTINE
PkSquare
        ldx PT
        beq .find
        inc PT
        lda .hi-1,x
        pha
        lda .lo-1,x
        pha
        rts
.lo     .byte <(PkWhat-1), <(PkGone-1), <(PkHand-1), <(PkEvery-1), <(PkSpoil-1), <(PkBroke-1), <(PkAfter-1)
.hi     .byte >(PkWhat-1), >(PkGone-1), >(PkHand-1), >(PkEvery-1), >(PkSpoil-1), >(PkBroke-1), >(PkAfter-1)
.find   lda PDRY
        beq .room
        jsr PkFits              ; there are too many bits already: no need to go on
        bcs .room
        jmp PkLess
.room   lda PL
        cmp #4
        bcs .last
        ldx #V_OLDS
        jsr RdF
        sta PD0
        lda #6                  ; so many of them a piece
        sta PD1
        ldy #F_KIND
.old    lda POLD
        cmp PD0
        bcs .last
        jsr OldRd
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
        ora #$80
        bne .tell               ; always
.last   ldx PLOT                ; F_KIND is the first
        jsr RdB
        beq .nought             ; there never was one here
        lda PL
        cmp #PK_ALL
        bne .own
        lda PLOT                ; only what stands is told of
        clc
        adc #F_GONE*SQUARES
        tax
        jsr RdB
        cmp #NOT_GONE
        bne .nought
.own    lda PLOT
.tell   sta PROW
        inc PT
        rts
; PkAfter: the building is told of. The last of the square: a 0, if any building was ever pulled down.
PkAfter lda #0
        sta PT
        lda PROW
        bmi .rts
        lda PPART
        beq .square
        lda PL
        cmp #4
        bcs .square
.nought lda #0
        ldy #1
        jsr PutA
.square lda #0
        sta POLD
        inc PLOT
        lda PLOT
        cmp #SQUARES
        bcc .rts
        jmp PkNext
.rts    rts

; RdRow: A = byte Y of the building's line. OldRd: the same, of line A of the others. They keep Y.
        SUBROUTINE
RdRow   lda PROW
        bmi .old
        clc
        adc .at,y
        tax
        jmp RdB
.old    and #$7F
OldRd   ldx #$F0
        asl
        asl
        asl
        bcc .page
        inx
.page   sta rp
        stx rp+1
        ldx #RAM_OLDS
        jmp RamRd
.at     .byte F_KIND*SQUARES, F_BUILT*SQUARES, F_GONE*SQUARES, F_FIRST*SQUARES, F_PAID*SQUARES, F_BROKE*SQUARES, F_SPOIL*SQUARES

; PkWhat: a 1; the kind; when it was built.
        SUBROUTINE
PkWhat  ldy #F_KIND
        jsr RdRow
        and #7
        tax
        dex
        stx PKIND
        lda PkKind,x
        ldy PkKindN,x
        jsr PutA
        ldy #F_BUILT
        jsr RdRow
        ldy #6
        jmp PutA

; PkGone: when it was pulled down, and was it broken; or if it stands, is it?
        SUBROUTINE
PkGone  ldy #F_GONE
        jsr RdRow
        cmp #NOT_GONE
        beq .stands
        asl                     ; season * 2, and $80 if it was broken
        bpl .r
        and #$7E
        ora #1
.r      ora #$80
        ldy #8
        jmp PutA
.stands lda PPART
        beq .broken
        lda PL
        cmp #PK_ALL
        beq .broken
        lda #0
        ldy #1
        jsr PutA
.broken lda PWRK
        beq .rts
        ldx PLOT                ; only the last on its square can be standing
        jsr SqNow
        lda SqFlag
        lsr
        ldy #1
        jmp PutA
.rts    rts

; PkHand: did a hand ever work here? If so, from when.
        SUBROUTINE
PkHand  ldx PKIND
        lda MakesTab,x
        beq .rts
        lda PL
        cmp #PK_ALL
        bcs .rts
        ldy #F_PAID
        jsr RdRow
        ldx PL
        cpx #4
        beq .wages
        tax
        beq .none
        lda #1
        ldy #1
        jsr PutA
        ldy #F_BUILT            ; the season it was built in?
        jsr RdRow
        sta PD0
        ldy #F_FIRST
        jsr RdRow
        cmp PD0
        beq .yes
        ldy #7                  ; a 0 and the season
        jmp PutA
.yes    lda #1
.none   ldy #1
        jmp PutA
.wages  sta T0                  ; only the wages
        lda #0
        sta T1
        lda #1
        ldx #127
        ldy #7
        jmp Told
.rts    rts

; PkEvery: was he kept on from then on? If not, the wages.
        SUBROUTINE
PkEvery ldx PKIND
        lda MakesTab,x
        beq .rts
        lda PL
        cmp #4
        bcs .rts
        ldy #F_PAID
        jsr RdRow
        sta PD1
        tax
        beq .rts
        ldy #F_FIRST
        jsr RdRow
        sta PD0
        ldy #F_GONE
        jsr RdRow
        cmp #NOT_GONE
        bne .gone
        lda PWH
.gone   and #$3F
        sec                     ; one as he starts, and one as each season ends
        sbc PD0
        bcs .some
        lda #0
.some   clc
        adc #1
        cmp PD1
        beq .every
        lda PD1
        cmp #127
        bcc .put
        lda #127
.put    ldy #8                  ; a 0 and the wages
        jmp PutA
.every  lda #1
        ldy #1
        jmp PutA
.rts    rts

; PkSpoil: how often was what it made left to spoil?
        SUBROUTINE
PkSpoil ldx PKIND
        lda MakesTab,x
        beq .rts
        lda PL
        cmp #2
        bcs .rts
        ldy #F_SPOIL
        jsr RdRow
        beq .one
        tax
        dex
        txa
        cmp #8
        bcc .put
        lsr                     ; from 9 up, eight to a step
        lsr
        lsr
        clc
        adc #7
        cmp #16
        bcc .put
        lda #15
.put    ora #16
        ldy #5
        jmp PutA
.one    ldy #1
        jmp PutA
.rts    rts

; PkBroke: how often did a storm break it?
        SUBROUTINE
PkBroke lda PL
        cmp #3
        bcs .rts
        ldy #F_BROKE
        jsr RdRow
        cmp #6
        bcc .few
        lda #6
.few    tax
        lda .bits,x
        ldy .n,x
        jmp PutA
.rts    rts
.bits   .byte 0, 2, 6, 28, 29, 30, 31
.n      .byte 1, 2, 3, 5, 5, 5, 5

; ---------------------------------------------------------------- the sums of those not told of
; PkUntold: how many there are, what they cost less what they fetched, and what they cost to keep.
        SUBROUTINE
PkUntold
        lda PL
        cmp #4
        bcc .done
        ldx PPART
        beq .done
        ldx #V_UNT
        cmp #4
        beq .x
        ldx #V_GONE
.x      lda PT
        inc PT
        tay
        beq .many
        txa
        dey
        beq .cost
        clc
        adc #3
        tax
        jsr Note
        ldy #14
        jsr PutN
.done   jmp PkNext
.cost   clc
        adc #1
        tax
        jsr Note
        ldy #15
        jmp PutN
.many   jsr RdF
        ldy #7
        jmp PutA

; PkWages: the wages of the hands where buildings stood at the end. Three squares a piece.
        SUBROUTINE
PkWages lda PL
        cmp #PK_ALL
        bne .done
        lda PX
        bne .on
        sta PD2
        sta PD3
.on     lda #3
        sta PD0
.sq     ldx PX
        cpx #SQUARES
        bcs .put
        inc PX
        jsr RdB
        beq .nx                 ; there never was one
        sta PD1
        txa
        clc
        adc #F_GONE*SQUARES
        tax
        jsr RdB
        cmp #NOT_GONE
        bne .nx
        txa
        clc
        adc #[F_PAID-F_GONE]*SQUARES
        tax
        jsr RdB
        beq .nx
        ldx PD1
        ldy PkWage-1,x
        jsr Mul8
        tax
        lda ProdLo
        clc
        adc PD2
        sta PD2
        txa
        adc PD3
        sta PD3
.nx     dec PD0
        bne .sq
        rts
.put    lda PD2
        sta T0
        lda PD3
        sta T1
        ldx #$3F
        ldy #14
        jsr UpTo
.done   jmp PkNext

PkTaxes lda PL
        cmp #2
        bcc .no
        ldx #V_TAXES
        jsr Note
        ldx #$7F
        ldy #15
        jsr UpTo
.no     jmp PkNext

        TABLES_PACK
