; The notes the report needs. tools/report.py keeps the same ones in Python
; (Recorded). They are sums: a payment is added to three of them at most, on the
; tick it is made. They are in RAM bank RAM_FLOOR, with the parking places.
;
; NOTES_FIXED goes in the last slice, with the rules for a plane, where the RAM
; can be reached at once. NOTES_RULES is a season's, with its account, and
; NOTES_SUMS is the pages'.

; NADD note: A is added to that note's two bytes. The RAM is in the window. Keeps X and Y.
        MAC NADD
        clc
        adc SC_R+{1}
        sta SC_W+{1}
        bcc .n
        lda SC_R+{1}+1
        adc #0
        sta SC_W+{1}+1
.n
        ENDM
; PADD notes: T0 to the note place X has among those six. Its high byte is six on.
        MAC PADD
        lda SC_R+{1},x
        clc
        adc T0
        sta SC_W+{1},x
        bcc .n
        lda SC_R+{1}+6,x
        adc #0
        sta SC_W+{1}+6,x
.n
        ENDM

        MAC NOTES_FIXED
; ------------------------------------------------------------ the report's notes (notes.inc)
; EarnAt: A tens of dollars come in from the plane at place X. Keeps X and Y, and
; the sum is left in T0.
        SUBROUTINE
EarnAt  jsr Earn
        PADD V_SPOTS
        rts

; NoLost: the plane of kind Y goes without what it wants, A: no parts for it, no fuel, or
; nobody came. Then NoYear: one more of what is counted by year from place A. They keep X.
        SUBROUTINE
NoLost  and #WANT_MEND
        beq .fuel
        lda Parts
        beq .why                ; 0: no parts
        bne .late               ; always
.fuel   lda Fuel
        cmp TakesTab,y
        lda #1                  ; no fuel
        bcc .why
.late   lda #2                  ; nobody came
.why    tay
        lda SC_R+V_WHY,y
        cmp #63                 ; the most there is room to say
        bcs .year
        adc #1
        sta SC_W+V_WHY,y
.year   lda #Y_LOST
NoYear  sta T1
        lda Season
        lsr
        lsr
        clc
        adc T1
        tay
        lda SC_R+V_YEARS,y
        cmp #255
        beq .rts
        adc #1                  ; carry is clear
        sta SC_W+V_YEARS,y
.rts    rts

; NoHelp: there is a hand this season. From a slice.
NoHelp  lda Season
        clc
        adc #HELPED
        tax
        lda #1
        jmp WrF1
; NoTake: this season's takings go down. From a slice.
NoTake  ldx Season
        lda Takings
        jsr WrF1
        txa
        clc
        adc #40
        tax
        lda Takings+1
        jmp WrF1
        ENDM

        MAC NOTES_RULES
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

; ---- the end of a season: its takings, and every fourth the cash and the debt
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
.book   jsr WrF1                ; and ten on, to the next of the four
        txa
        clc
        adc #10
        tax
.rts    rts
        ENDM

        MAC NOTES_SUMS
; ---- something is built: thing ShKind, in this season
        SUBROUTINE
NoBuilt ldx #V_BUILT
        jsr RdF
        tay
        clc
        adc #1
        jsr WrF
        tya
        clc
        adc #BUILT
        tax
        lda Season
        asl
        asl
        ora ShKind
        jmp WrF
; ---- so much more fuel is ordered: T0 units
        SUBROUTINE
NoFuel  ldx #V_BOUGHT
        jsr RdF
        clc
        adc T0
        jsr WrF
        bcc .rts
        inx
        jsr RdF
        clc
        adc #1
        jmp WrF
.rts    rts
        ENDM
