; The notes the report needs. tools/report.py keeps the same ones in Python
; (Recorded). The first few are a season's: they are in slice SL_RULES, with its
; account. The rest, in NOTES_FIXED, go in the last slice, where the RAM can be
; reached at once: an animal gets out, or is caught, when there is little time.
;
; RAM bank RAM_LEDGER has a line for each thing that happened. OUTEV, with the
; park, has the line of each loose animal's escape, and OWK the weeks since.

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
        ldx Season
        lda Takings
        jsr WrF1
        txa
        clc
        adc #40
        tax
        lda Takings+1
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

        MAC NOTES_FIXED
; ------------------------------------------------------------ the report's notes (notes.inc)
; NoteEv: a thing happened: A = which, and the pen (E_PEN on); Y = more about it.
; Keeps X. Y = its line and 1, or 0 if there was no room. Uses M1 and M2.
        SUBROUTINE
NoteEv  sta M1
        sty M2
        lda #RAM_FLOOR
        sta $3E
        ldy SC_R+V_EVENTS
        cpy #EVENTS
        bcs .full
        iny
        sty SC_W+V_EVENTS
        dey
        lda #RAM_LEDGER
        sta $3E
        lda M1
        sta EWHAT+$400,y
        lda M2
        sta EARG+$400,y
        lda Season
        sta ESEA+$400,y
        iny
        jmp BackS
.full   lda #1
        sta SC_W+V_FULL
        ldy #0
        jmp BackS

; Fled: the animal of pen X is out: where it is on the path, when it moves, and the note. Keeps X.
Fled    txa
        ora #E_ESCAPE
        ldy #NO_ANSWER
        jsr NoteEv
        lda #RAM_FLOOR
        sta $3E
        tya
        sta SC_W+OUTEV,x
        lda #1
        sta SC_W+OWK,x
        txa
        sta SC_W+PPATH,x
        ldy PKind,x
        lda KMove,y
        sta SC_W+PMOVE,x
        jmp BackS

; NoHome: the animal of pen X is caught, and how many weeks it was out goes with its escape.
; If the wardens brought it home while the keeper was darting it, it comes home
; twice: the second time there is nothing to note. Keeps X. Uses Y and M1.
NoHome  lda #RAM_FLOOR
        sta $3E
        ldy SC_R+OUTEV,x
        lda SC_R+OWK,x
        sta M1
        lda #0
        sta SC_W+OUTEV,x
        sta SC_W+OWK,x
        tya
        beq .none
        dey
        lda #RAM_LEDGER
        sta $3E
        lda EARG,y
        ora M1
.put    sta EARG+$400,y
.none   jmp BackS

; NoHurt: the loose animal of pen X has hurt a visitor. Keeps X. Uses Y.
NoHurt  lda #RAM_FLOOR
        sta $3E
        ldy SC_R+OUTEV,x
        beq .none
        dey
        lda #RAM_LEDGER
        sta $3E
        lda EARG,y
        and #$18
        cmp #$18                ; three at most
        beq .none
        lda EARG,y
        clc
        adc #$08
        bne .put

; NoAnswer: the answer to the alarm, A = 0 to 2, goes with every escape that has none yet.
        SUBROUTINE
NoAnswer
        asl
        asl
        asl
        asl
        asl
        sta M1
        ldx #PENS-1
.pen    lda #RAM_FLOOR
        sta $3E
        ldy SC_R+OUTEV,x
        beq .next
        dey
        lda #RAM_LEDGER
        sta $3E
        lda EARG,y
        cmp #NO_ANSWER
        bcc .next
        and #$1F
        ora M1
        sta EARG+$400,y
.next   dex
        bpl .pen
        jmp BackS

; YearLook: as a week ends, before its rules: the animals, the hungry ones, and the
; fences that might give way; was the ticket dear or cheap; and a week more for those that are out.
        SUBROUTINE
YearLook
        jsr MapF
        lda #0
        sta T0
        sta T1
        sta T2
        ldx #PENS-1
.pen    lda SC_R+OWK,x
        beq .in
        cmp #7
        bcs .next
        adc #1                  ; carry is clear
        sta SC_W+OWK,x
        bne .next
.in     lda PKind,x
        cmp #NO_KIND
        beq .next
        inc T0
        lda PHunger,x
        cmp #HUNGRY
        bcc .fed
        inc T1
.fed    lda PFence,x
        cmp #WEAK
        bcs .next
        inc T2
.next   dex
        bpl .pen
        lda Season
        lsr
        lsr
        tay
        ldx #0
.sum    lda SC_R+YSUM,y
        clc
        adc T0,x
        sta SC_W+YSUM,y
        lda SC_R+YSUM+30,y
        adc #0
        sta SC_W+YSUM+30,y
        tya
        clc
        adc #10
        tay
        inx
        cpx #3
        bcc .sum
        lda DrawNow             ; the fair price: $1, and $1 more for each 64 of draw
        asl
        rol
        rol
        and #3
        clc
        adc #1
        cmp Price
        beq .rts
        bcc .dear
        tya                     ; cheaper: the last ten
        adc #9                  ; carry is set
        tay
.dear   lda SC_R+YSUM+30,y
        clc
        adc #1
        sta SC_W+YSUM+30,y
.rts    jmp BackS
        ENDM
