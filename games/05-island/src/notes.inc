; The notes the report needs. tools/report.py keeps the same ones in Python
; (Recorded). They are sums, and each is added to on the tick the thing happens.
; They are in RAM bank RAM_ISLE, with the squares: see the top of island.asm.
;
; Every building has seven bytes, F_KIND to F_SPOIL. Those of the last there has been on each
; square are in that bank. When another follows it there, they are put with
; those of the others that have been followed, in RAM_OLDS, if there is room. A report that tells of
; so many of them does not fit, and gives only sums of them, so those are kept as well (NoSum).
;
; NOTES_FIXED goes in the last slice, where the RAM can be
; reached at once. NOTES_RULES is a season's, with its account, and NOTES_SUMS is the pages'.

; One more in a note, with the RAM in the window. They keep X and Y. NOTE1: one byte, and 255 is the
; most. NOTE1X: the same, X on. NOTE2: two bytes.
        MAC NOTE1
        lda SC_R+{1}
        clc
        adc #1
        bcc .k
        lda #$FF
.k      sta SC_W+{1}
        ENDM
        MAC NOTE1X
        lda SC_R+{1},x
        clc
        adc #1
        bcc .k
        lda #$FF
.k      sta SC_W+{1},x
        ENDM
        MAC NOTE2
        lda SC_R+{1}
        clc
        adc #1
        sta SC_W+{1}
        bcc .n
        lda SC_R+{1}+1
        adc #0
        sta SC_W+{1}+1
.n
        ENDM

        MAC NOTES_FIXED
; ------------------------------------------------------------ the report's notes (notes.inc)
; AddN: T0, T1 more in note X, up to 65535. From a slice. Keeps X.
        SUBROUTINE
AddN    jsr MapF
        clc
        lda SC_R,x
        adc T0
        sta SC_W,x
        lda SC_R+1,x
        adc T1
        bcc .fits
        lda #$FF
        sta SC_W,x
.fits   sta SC_W+1,x
        jmp BackS

; NoWeek: how the week was, for people, roofs, hands and broken buildings: see TickEnd. From a slice.
        SUBROUTINE
NoWeek  jsr MapF
        lda SC_R+V_LAY
        clc
        adc ProdLo
        sta SC_W+V_LAY
        bcc .lay
        lda SC_R+V_LAY+1
        adc #0
        sta SC_W+V_LAY+1
.lay    lda T2
        bne .fed
        NOTE2 V_HUNG
        lda SC_R+V_HUNG1
        bne .fed
        ldx Season
        inx
        stx SC_W+V_HUNG1
.fed    lda Temp
        beq .roomy
        NOTE2 V_CROWD
.roomy  lda MaskA
        beq .works
        lda AisleCnt
        bmi .works
        NOTE2 V_IDLE
.works  jmp BackS

; Hired: a hand is hired at square X, and paid for this season. LetGo: he is let go. From a slice.
        SUBROUTINE
Hired   jsr MapF
        lda SC_R+SFLAG,x
        ora #1
        sta SC_W+SFLAG,x
        lda SC_R+N_ROWS+F_PAID*SQUARES,x
        bne .paid
        lda Season
        sta SC_W+N_ROWS+F_FIRST*SQUARES,x
.paid   NOTE1X N_ROWS+F_PAID*SQUARES
        jmp BackS
LetGo   jsr MapF
        lda SC_R+SFLAG,x
        and #$FE
        sta SC_W+SFLAG,x
        jmp BackS

; HandsPaid: the season's wages are paid. From a slice.
        SUBROUTINE
HandsPaid
        jsr MapF
        ldx #SQUARES-1
.sq     lda SC_R+SFLAG,x
        lsr
        bcc .nx
        NOTE1X N_ROWS+F_PAID*SQUARES
.nx     dex
        bpl .sq
        jmp BackS

; AnyBroke: A = not 0: a building is broken. From a slice.
AnyBroke
        jsr MapF
        ldx #SQUARES-1
        lda #0
.any    ora SC_R+SFLAG,x
        dex
        bpl .any
        and #2
        jmp RBack
        ENDM

        MAC NOTES_RULES
; ---- a season the till could not pay in full
        SUBROUTINE
NoShort ldx #V_SHORTS
        jsr RdF
        clc
        adc #1
        jsr WrF
        inx                     ; V_SHORT1
        jsr RdF
        bne .rts
        ldy Season
        iny
        tya
        jmp WrF
.rts    rts

; ---- the end of a season: the people, the mood, the tax and the food, and every fourth the cash and the debt
        SUBROUTINE
NoSeason
        ldx Season
        lda People
        jsr .forty
        lda Mood
        jsr .forty
        lda Tax
        jsr .forty
        lda Food
        jsr .forty
        lda Food+1
        jsr WrF1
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
        jsr .ten
        lda Cash+1
        jsr .ten
        lda Debt
        jsr .ten
        lda Debt+1
        jmp WrF1
.forty  ldy #40
        bne .put                ; always
.ten    ldy #10
.put    jsr WrF1                ; and so many on, to the next
        sty T0
        txa
        clc
        adc T0
        tax
.rts    rts
        IF [S_MOOD != 40] || [S_RATE != 80] || [S_FOOD != 120]
            ECHO "NoSeason has the notes of a season 40 apart"
            ERR
        ENDIF
        ENDM

        MAC NOTES_SUMS
; ---- a building has been pulled down on square ShSlot: that is one more of those that have gone
        SUBROUTINE
NoGone  ldx #V_GONE
        jmp NoSum

; ---- a building is built on square ShSlot. If one has stood there before, that is one more
; of the followed
NoBuild ldx ShSlot              ; F_KIND is the first
        jsr RdB
        bne .has
        rts
.has    ldx #V_UNT

; NoSum: the building there was on square ShSlot goes to the sums at X: how many there are, what they
; cost less what they fetched, and what they and their hands cost to keep.
NoSum   stx Temp
        jsr RdF
        cmp #127                ; seven bits
        bcs .most
        adc #1
        jsr WrF
.most   ldx ShSlot
        jsr RdB
        sta MaskA
        dec MaskA               ; its kind
        lda #F_GONE*SQUARES
        jsr .line
        sta MaskB
        ldy MaskA
        lda CostLo,y
        sta T0
        lda CostHi,y
        sta T1
        lda MaskB
        and #$40                ; if it was broken it fetched nothing
        bne .costs
        sec
        lda T0
        sbc Resale,y
        sta T0
        bcs .costs
        dec T1
.costs  ldx Temp
        inx
        lda #$80                ; 15 bits
        jsr .sum
        lda #F_BUILT*SQUARES
        jsr .line
        sta T0
        lda MaskB
        and #$3F
        sec
        sbc T0
        ldx MaskA
        ldy UpTab,x
        jsr .times
        lda #F_PAID*SQUARES
        jsr .line
        ldx MaskA
        ldy WageTab,x
; .times: A times Y more in what they cost to keep. .sum: T0, T1 more in note X, up to 256 times A, less 1.
.times  jsr Mul8
        sta T1
        lda ProdLo
        sta T0
        ldx Temp
        inx
        inx
        inx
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
.line   clc                     ; A = the byte so many on of that building's
        adc ShSlot
        tax
        jmp RdB

; ---- and then its line is put with theirs, if there is room, and the new building's begins
        SUBROUTINE
NoLine  ldx ShSlot
        jsr RdB
        beq .new
        ldx #V_OLDS
        jsr RdF
        cmp #OLDS+1
        bcs .new
        adc #1
        jsr WrF
        tay
        dey
        tya
        cmp #OLDS
        bcs .new                ; the first there is no room for: the report has none either
        jsr OldAt
        lda ShSlot
        sta Temp                ; where its next byte is
        asl
        asl
        asl
        sta M1
        ldy #0
.byte   ldx Temp
        jsr RdB
        cpy #F_KIND
        bne .put
        ora M1                  ; with the square, for there it is not known by its place
.put    ldx #RAM_OLDS
        jsr RamWr
        lda Temp
        clc
        adc #SQUARES
        sta Temp
        iny
        cpy #F_N
        bne .byte
.new    ldx ShSlot
        ldy ShKind
        iny
        tya
        jsr .next
        lda Season              ; F_BUILT
        jsr .next
        lda #NOT_GONE
        jsr .next
        ldy #F_N-F_FIRST        ; and the rest are noughts
.zero   lda #0
        jsr .next
        dey
        bne .zero
        rts
.next   jsr WrB
        txa
        clc
        adc #SQUARES
        tax
        rts

; OldAt: rp on line A of the others.
OldAt   ldx #$F0
        asl
        asl
        asl
        bcc .page
        inx
.page   sta rp
        stx rp+1
        rts
        IF OLDS > 64
            ECHO "OldAt has them in two pages"
            ERR
        ENDIF
        ENDM
