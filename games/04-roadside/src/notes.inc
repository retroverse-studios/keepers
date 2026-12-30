; The notes the report needs. tools/report.py keeps the same ones in Python
; (Recorded). They are sums, and each is added to on the tick the thing happens.
; They are in RAM bank RAM_TOWN, with the lots: see the top of road.asm.
;
; Every building has a line of ROW bytes. The last one there has been on each lot has
; the lot's own line. When another follows it there, its line is kept with
; those of the others that have been followed, if there is room. The report has none for
; the 22nd of them, but only for sums of them all, so those are kept as well (NoBuild).
;
; NOTES_FIXED goes in the last slice, with the rules for a car, where the RAM can be
; reached at once. NOTES_RULES is a season's, with its account, and NOTES_SUMS is the pages'.

; RADD note: one more in that note, two bytes, of the line at Y. The RAM is in the window. Keeps X and Y.
        MAC RADD
        lda SC_R+ROWS+{1},y
        clc
        adc #1
        sta SC_W+ROWS+{1},y
        bcc .n
        lda SC_R+ROWS+{1}+1,y
        adc #0
        sta SC_W+ROWS+{1}+1,y
.n
        ENDM

        MAC NOTES_FIXED
; ------------------------------------------------------------ the report's notes (notes.inc)
; NoCar: one more car that found nothing here: X = the kind it wanted, if they
; were all sold out, 6 if the town had none, or 7 if they were all busy.
        SUBROUTINE
NoCar   lda SC_R+V_CARS,x
        clc
        adc #1
        sta SC_W+V_CARS,x
        bcc .rts
        lda SC_R+V_CARS+8,x
        adc #0
        sta SC_W+V_CARS+8,x
.rts    rts

; PaidAt: a hand is paid for a season at lot X. Keeps X.
        SUBROUTINE
PaidAt  ldy RowOf,x
        lda SC_R+ROWS+F_PAID,y
        bne .n
        lda Season
        sta SC_W+ROWS+F_FIRST,y
        lda #0
.n      clc
        adc #1
        sta SC_W+ROWS+F_PAID,y
        rts

; HandsPaid: the season's wages are paid. The hands let go in it are off the books. From a slice.
        SUBROUTINE
HandsPaid
        jsr MapF
        ldx #LOTS-1
.lot    lda SC_R+LHAND,x
        beq .nx
        and #$80
        sta SC_W+LHAND,x
        jsr PaidAt
.nx     dex
        bpl .lot
        jmp BackS

; NoDown: the building on lot X is pulled down, and its hand paid. From a slice. Keeps X.
        SUBROUTINE
NoDown  jsr MapF
        lda SC_R+LHAND,x
        beq .none
        jsr PaidAt
.none   ldy RowOf,x
        lda Season
        sta SC_W+ROWS+F_GONE,y
        lda #1
        sta SC_W+V_PARTED
        lda #NO_KIND
        sta SC_W+LKIND,x
        lda #0
        sta SC_W+LHAND,x
        jmp BackS

; NewRow: a building of kind A-1 is built on lot X: its line begins. From a slice. Uses M1 and M2.
        SUBROUTINE
NewRow  jsr MapF
        sta M1
        stx M2
        ldy RowOf,x
        ldx #ROW-1
        lda #0
.z      sta SC_W+ROWS,y
        iny
        dex
        bpl .z
        ldx M2
        ldy RowOf,x
        txa
        asl
        asl
        asl
        asl
        ora M1
        sta SC_W+ROWS+F_KIND,y
        lda Season
        sta SC_W+ROWS+F_BUILT,y
        lda #NOT_GONE
        sta SC_W+ROWS+F_GONE,y
        jmp BackS

; CopyRow: the line at rp to the one at MPtr+2. From a slice.
CopyRow jsr MapF
        ldy #ROW-1
.byte   lda (rp),y
        sta (MPtr+2),y
        dey
        bpl .byte
        jmp BackS

; RowAt: rp on line A of the notes: 0 to 11 are the lots', and the rest those of the followed.
; ROWS1 of them are in the first page and the rest in the next. None may run from one page into the
; other: the processor reads from the wrong page before it writes, and to read where the RAM is written spoils it.
RowAt   ldx #>[SC_R+ROWS]
        cmp #ROWS1
        bcc .page
        sbc #ROWS1
        inx
.page   sta rp
        asl
        adc rp
        asl
        asl                     ; twelve times it: under 256
        adc rp
        sta rp
        stx rp+1
        rts
        IF <[SC_R+ROWS]
            ECHO "RowAt has the lines at the start of a page"
            ERR
        ENDIF

; NoTake: this season's takings go down, and in the sum of them all. From a slice.
        SUBROUTINE
NoTake  jsr MapF
        ldx Season
        lda Takings
        sta SC_W+$100+TAKES,x
        clc
        adc SC_R+V_TOTAL
        sta SC_W+V_TOTAL
        lda Takings+1
        sta SC_W+$100+TAKES+40,x
        adc SC_R+V_TOTAL+1
        bcc .c
        lda #$FF                ; the most there is room to say
        sta SC_W+V_TOTAL
.c      sta SC_W+V_TOTAL+1
        jmp BackS
        ENDM

        MAC NOTES_RULES
; ---- a building is stocked up again: T0 tens of dollars
        SUBROUTINE
NoStock ldx #V_STOCK
        jsr RdF
        clc
        adc T0
        jsr WrF
        bcc .times
        inx
        jsr RdF
        adc #0
        jsr WrF
.times  ldx #V_ROUNDS
        jsr RdF
        clc
        adc #1
        jsr WrF
        bcc .rts
        inx
        jsr RdF
        adc #0
        jmp WrF
.rts    rts

; ---- a season the till could not pay in full
        SUBROUTINE
NoShort ldx #V_SHORTS
        jsr RdF
        clc
        adc #1
        jsr WrF
        ldx #V_FIRST
        jsr RdF
        bne .rts
        ldy Season
        iny
        tya
        jmp WrF
.rts    rts

; ---- the end of a season: its takings, and every fourth the cash, the debt and the name
        SUBROUTINE
NoSeason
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
        jsr .book
        lda Name
.book   jsr WrF1                ; and ten on, to the next of the five
        txa
        clc
        adc #10
        tax
.rts    rts
        ENDM

        MAC NOTES_SUMS
; ---- a building of kind ShKind is built on lot ShSlot. If one has stood there before, that is one more
; of the followed: how many there are of them, what they cost less what they fetched, and what
; they and their hands cost to keep; and its line is put with theirs.
        SUBROUTINE
NoBuild lda ShSlot
        jsr RowAt
        ldy #F_KIND
        jsr RdRow
        beq .new
        and #7
        tax
        dex
        stx AisleCnt            ; its kind
        lda LossLo,x
        sta T0
        lda LossHi,x
        sta T1
        ldx #V_COST
        lda #$80                ; 15 bits
        jsr .sum
        ldy #F_BUILT
        jsr RdRow
        sta T0
        ldy #F_GONE
        jsr RdRow
        sec
        sbc T0
        ldx AisleCnt
        ldy UpTab,x
        jsr .times
        ldy #F_PAID
        jsr RdRow
        ldx AisleCnt
        ldy WageTab,x
        jsr .times
        ldx #V_UNTOLD
        jsr RdF
        cmp #63                 ; six bits
        bcs .most
        adc #1
        jsr WrF
.most   ldx #V_OLDS
        jsr RdF
        cmp #OLDS+1
        bcs .new
        adc #1
        jsr WrF
        cmp #OLDS+1
        beq .new                ; the first there is no room for: the report has none either
        lda rp                  ; its line's new place
        pha
        lda rp+1
        pha
        jsr RdF
        clc
        adc #LOTS-1
        jsr RowAt
        lda rp
        sta MPtr+2
        lda rp+1
        ora #$04                ; to be written
        sta MPtr+3
        pla
        sta rp+1
        pla
        sta rp
        jsr CopyRow
.new    ldx ShSlot
        ldy ShKind
        iny
        tya
        jmp NewRow

; .times: A times Y more in V_RAN. .sum: T0, T1 more in note X, up to 256 times A, less 1.
.times  jsr Mul8
        sta T1
        lda ProdLo
        sta T0
        ldx #V_RAN
        lda #$40                ; 14 bits
.sum    sta T2
        jsr RdF
        clc
        adc T0
        sta M1
        inx
        jsr RdF
        adc T1
        cmp T2
        bcc .fits
        lda #$FF
        sta M1
        ldy T2
        dey
        tya
.fits   jsr WrF
        dex
        lda M1
        jmp WrF

; RdRow: A = byte Y of the line at rp.
RdRow   ldx #RAM_TOWN
        jmp RamRd
        ENDM
