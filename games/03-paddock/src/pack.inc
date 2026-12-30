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
PkLo    .byte <(PkInit-1), <(PkCount-1), <(PkSize-1), <(PkDrop-1), <(PkHead-1), <(PkMoney-1), <(PkDebt-1), <(PkRest-1)
        .byte <(PkTake-1), <(PkBook-1), <(PkYear-1), <(PkMore-1), <(PkPens-1), <(PkTell-1), <(PkEnd-1)
PkHi    .byte >(PkInit-1), >(PkCount-1), >(PkSize-1), >(PkDrop-1), >(PkHead-1), >(PkMoney-1), >(PkDebt-1), >(PkRest-1)
        .byte >(PkTake-1), >(PkBook-1), >(PkYear-1), >(PkMore-1), >(PkPens-1), >(PkTell-1), >(PkEnd-1)

PkNext  inc PI
        lda #0
        sta PX
        sta PT
        rts

; ---------------------------------------------------------------- how much will fit
; PkInit: the bits all the seasons take: 70 of the game's, and for each season
; 7, and 1 to end it; and 14 a year.
        SUBROUTINE
PkInit  ldx #V_EVENTS
        jsr RdF
        sta PEV
        ldx Season
        inx
        stx PMN
        lda #0
        sta PS1
        sta PFN0
        sta PFN1
        sta PL
        sta PC
        sta PIX
        txa                     ; eight times 40 at most
        asl
        asl
        asl
        rol PS1
        clc
        adc #70
        sta PS0
        bcc .c
        inc PS1
.c      txa                     ; the years begun
        clc
        adc #3
        lsr
        lsr
        tay
.year   lda #14
        jsr PkAdd
        dey
        bne .year
        lda #1                  ; how the game starts: one pen, with the iguanodon
        sta PBU
        lda #0
        sta PKS
        lda #NO_KIND
        ldx #PENS-1
.pen    sta PKS,x
        dex
        bne .pen
        jmp PkNext

; PkAdd: A more bits.
PkAdd   clc
        adc PS0
        sta PS0
        bcc .a
        inc PS1
.a      rts

; PkCount: the bits of the next thing noted.
        SUBROUTINE
PkCount ldx #V_FULL             ; too many things: none is told, and there is no need to count
        jsr RdF
        bne .done
        lda PIX
        cmp PEV
        bcs .done
        jsr EvWhat
        tay
        lda EvBits,y
        jsr PkAdd
        cpy #E_FENCE/8
        bne .n
        lda EvBits,y
        clc
        adc PFN0
        sta PFN0
        bcc .n
        inc PFN1
.n      inc PIX
        rts
.done   lda #0
        sta PIX
        jmp PkNext
EvBits  .byte 4, 10, 7, 7, 7, 14

; EvWhat: A = which thing line PIX is, 0 to 5. EvRd: byte X of the line: 0 what and the pen, 1 the season, 2 the rest.
EvWhat  ldx #0
        jsr EvRd
        lsr
        lsr
        lsr
        rts
EvRd    txa
        ora #>EWHAT
        sta rp+1
        lda PIX
        sta rp
        ldx #RAM_LEDGER
        ldy #0
        jsr RamRd
        ora #0
        rts

; Fits: carry clear if the bits there are, and 17 for each of the books of every
; PSTEP seasons, are no more than there is room for. Keeps X.
        SUBROUTINE
Fits    lda PS0
        sta T0
        lda PS1
        sta T1
        lda PSTEP
.book   cmp PMN                 ; not of the season the game ended with
        bcs .all
        tay
        lda T0
        clc
        adc #17
        sta T0
        bcc .c
        inc T1
.c      tya
        clc
        adc PSTEP
        bne .book
.all    lda #<PK_BITS
        cmp T0
        lda #>PK_BITS
        sbc T1
        lda #0
        rol
        eor #1
        lsr
        rts

; PkSize: what has to be left out: the books of every other year, then the better
; fences, then the first seasons' telling (PkDrop).
        SUBROUTINE
PkSize  lda #4
        sta PSTEP
        ldx #V_FULL
        jsr RdF
        bne .full
        jsr Fits
        bcc .fits
        inc PL
        asl PSTEP
        jsr Fits
        bcc .fits
        inc PL
        sec
        lda PS0
        sbc PFN0
        sta PS0
        lda PS1
        sbc PFN1
        sta PS1
        jsr Fits
        bcc .fits
        inc PL
        lda #24                 ; to say where it starts, and the pens there
        jsr PkAdd
        jmp PkNext              ; PkDrop
.full   lda #3                  ; more happened than there was room to note: none of it is told
        sta PL
        asl PSTEP
        lda PMN
        sta PC
        lda PEV
        sta PIX
        lda Built
        sta PBU
        ldx #PENS-1
.pen    lda PKind,x
        sta PKS,x
        dex
        bpl .pen
.fits   inc PI
        jmp PkNext              ; PkHead

; PkDrop: the next thing of season PC is not told, or the season has no more: is it enough?
        SUBROUTINE
PkDrop  lda PIX
        cmp PEV
        bcs .season
        ldx #1
        jsr EvRd
        cmp PC
        bne .season
        jsr EvWhat
        cmp #E_FENCE/8          ; those are left out already
        beq .on
        tax
        sec
        lda PS0
        sbc EvBits,x
        sta PS0
        bcs .c
        dec PS1
.c      txa
        bne .notPen
        inc PBU
        bne .on
.notPen cmp #E_ESCAPE/8
        beq .on
        cmp #E_BUY/8            ; bought: which animal; sold or dead: none
        bne .gone
        ldx #2
        jsr EvRd
        bpl .kind
.gone   lda #NO_KIND
.kind   pha
        ldx #0
        jsr EvRd
        and #7
        tax
        pla
        sta PKS,x
.on     inc PIX
        rts
.season inc PC
        lda PS0                 ; and the nought that ends it
        bne .b
        dec PS1
.b      dec PS0
        jsr Fits
        bcs .rts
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
        sta T1
        cmp #8                  ; 2047 at most
        bcc .debt
        lda #$FF
        sta T0
        lda #7
        sta T1
.debt   ldy #11
        jsr PutN
        jmp PkNext

        SUBROUTINE
PkRest  ldx PT
        cpx #5
        bcs .done
        inc PT
        cpx #3
        bcs .ram
        lda Name
        cpx #1
        bcc .put
        lda Hurt
        beq .put
        cpx #2
        bcc .put
        bcs .esc
.put    cpx #2
        beq .esc
        ldy .wide,x
        jmp PutA
.esc    lda Escapes
        cmp #127
        bcc .e
        lda #127
.e      ldy #7
        jmp PutA
.ram    txa                     ; seasons the till was short, and the first of them
        clc
        adc #V_SHORTS-3
        tax
        jsr RdF
        ldy #6
        jmp PutA
.done   jmp PkNext
.wide   .byte 8, 3

; PkTake: the takings of the next season.
        SUBROUTINE
PkTake  ldx PX
        jsr RdF1
        sta T0
        txa
        clc
        adc #40
        tax
        jsr RdF1
        sta T1
        lda #50
        jsr Stepped
        inc PX
        lda PX
        cmp PMN
        bcc .rts
        jmp PkNext
.rts    rts

; Stepped: seven bits of the sum T0, T1: hundreds, or from 64 up $6,400 and more in steps of A tens.
Stepped tay
        lda T0
        cmp #<635
        lda T1
        sbc #>635
        bcs .big
        lda #10
        ldx #63
        jsr Near
        jmp .put
.big    sec
        lda T0
        sbc #<640
        sta T0
        lda T1
        sbc #>640
        sta T1
        tya
        ldx #63
        jsr Near
        ora #64
.put    ldy #7
        jmp PutA

; PkBook: the books as the PXth of the years shown ended: the cash, and then the debt and the name.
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
        bne .second
        jsr .two
        lda #150
        inc PT
        jmp Stepped
.second adc #20
        jsr .two
        txa
        adc #10                 ; carry is clear throughout
        tax
        jsr RdF1
        sta PFN0                 ; the name
        lda #40
        ldx #31
        jsr Near
        ldy #5
        jsr PutA
        lda PFN0
        lsr
        lsr
        lsr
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

; PkYear: the hungry animals and the weak fences, in 32nds of the animals looked at,
; and the weeks the ticket was dear and cheap, in eights.
        SUBROUTINE
PkYear  lda PT
        cmp #2
        bcs .ticket
        lda #0
        jsr .year
        sta M1                  ; M1, M2: the animals
        lda T1
        sta M2
        inc PT
        lda PT
        jsr .year
        sta T0
        lda #0
        sta T2
        lda M1
        ora M2
        beq .got
        ldx #5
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
        cmp #15
        bcc .few
        lda #15
.few    ldy #4
        jmp PutA
.year   tax                     ; the PXth of the sums numbered A: the low byte, and T1 the high.
        lda .tens,x
        clc
        adc PX
        pha
        adc #30
        tax
        jsr RdF
        sta T1
        pla
        tax
        jmp RdF
.tens   .byte YSUM, YSUM+10, YSUM+20
.ticket lda #YSUM+60
        jsr .eights
        lda #YSUM+70
        jsr .eights
        lda #0
        sta PT
        inc PX
        lda PMN
        clc
        adc #3
        lsr
        lsr
        cmp PX
        beq .done
        rts
.done   jmp PkNext
.eights clc
        adc PX
        tax
        jsr RdF
        clc
        adc #4
        lsr
        lsr
        lsr
        cmp #7
        bcc .e
        lda #7
.e      ldy #3
        jmp PutA

; PkMore, PkPens: where the telling starts, and the pens there.
        SUBROUTINE
PkMore  lda PL
        cmp #3
        bne .none
        lda PC
        ldy #6
        jsr PutA
        lda PBU
        ldy #3
        jsr PutA
        jmp PkNext
.none   inc PI
        jmp PkNext
PkPens  ldx PX
        lda PKS,x
        ldy #3
        jsr PutA
        inc PX
        lda PX
        cmp #PENS
        bcc .rts
        jmp PkNext
.rts    rts

; PkTell: the next thing that happened in season PC, or the season's end.
        SUBROUTINE
PkTell  lda PC
        cmp PMN
        bcs .done
        lda PIX
        cmp PEV
        bcs .season
        ldx #1
        jsr EvRd
        cmp PC
        bne .season
        jsr EvWhat
        sta T2                  ; (PutA leaves it)
        cmp #E_FENCE/8
        bne .put
        lda PL
        cmp #2
        bcs .on
.put    ldx #0
        jsr EvRd
        ora #$40                ; 1, which thing, and the pen
        ldy #7
        ldx T2                  ; but for the next pen built there is no need to say which
        bne .pen
        lda #$08
        ldy #4
.pen    jsr PutA
        lda T2
        ldy #3
        cmp #E_BUY/8            ; the animal
        beq .more
        ldy #7
        cmp #E_ESCAPE/8         ; the answer, visitors hurt, weeks out
        bne .on
.more   sty T2
        ldx #2
        jsr EvRd
        ldy T2
        jsr PutA
.on     inc PIX
        rts
.season inc PC
        lda #0
        ldy #1
        jmp PutA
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
