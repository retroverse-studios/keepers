; floor.asm: The Arcade, test cartridge 1. It draws the floor and nothing else.
;
; What it proves: three rows of six different machines at full detail, with
; an attendant and up to three children in the aisle under each row, on a
; 32K cartridge with a Superchip (type F4SC), 262 lines a frame.
;
; Stick: the attendant walks. Up and down work only in the side passages.
; The children are a demonstration: every two seconds they move to another
; of eight seatings, some of which need flicker.

        PROCESSOR 6502
        INCLUDE "tia.inc"
        INCLUDE "frame.inc"

; ---- Superchip memory: 128 bytes. Write at $F000+n, read at $F080+n.
; Never read the write addresses: a read there writes rubbish.
SC_W            = $F000
SC_R            = $F080
KIND            = 0             ; 18 bytes: the kind of machine at each place

PASS_L          = 18            ; the attendant's x in the left passage
PASS_R          = 134           ; and the right
COL_ROW0        = $9C
COL_ROW1        = $CA
COL_ROW2        = $3A
COL_FLOOR       = $00
COL_AISLE       = $02

        SEG.U ram
        ORG $80
Frame           ds 1
Scene           ds 1            ; which demonstration seating
AttX            ds 1
AttRow          ds 1
StickWas        ds 1
KidMask         ds 3            ; per aisle: bit n set = a child at place n
AX0             ds 3            ; per aisle, for the kernel: x of player 0
AX1             ds 3
ANu0            ds 3            ; NUSIZ of player 0
ANu1            ds 3
AG0             ds 3            ; picture of player 0: 0 none, 1 attendant, 2 child
AG1             ds 3
MPtr            ds 12           ; six pointers to machine pictures
TmpC0           ds 1
TmpC1           ds 1
G0              ds 2            ; aisle pointers: pictures and colours
G1              ds 2
C0              ds 2
C1              ds 2
Temp            ds 1
MaskA           ds 1
MaskB           ds 1

; ---- one row of the floor: six machines, then the aisle under them.
; {1} = row, {2} = the row's colour
        MAC FLOOR_ROW
        lda #MX
        ldx #0
        jsr PosObject
        lda #MX+16
        ldx #1
        jsr PosObject
        sta WSYNC
        sta HMOVE
        lda #6                  ; three copies of each player, 32 pixels apart
        sta NUSIZ0
        sta NUSIZ1
        lda #{2}
        sta COLUP0
        sta COLUP1
        lda #COL_FLOOR
        sta COLUBK
.S      SET 0
        REPEAT 6
        ldx SC_R+KIND+{1}*6+.S
        lda MachineLo,x
        sta MPtr+.S*2
.S      SET .S+1
        REPEND
        ; The six pictures of a line are written to the two players as the
        ; beam passes: each player is drawn three times and is given a new
        ; picture between its copies. The loop is exactly one line, 76
        ; cycles, and must start 61 cycles into a line.
        sta WSYNC
        ldx #11
.wait   dex
        bne .wait
        ldy #ROW_H-1
        bit Temp
.line   lda (MPtr+8),y          ; fifth machine, kept for later in the line
        sta TmpC0
        lda (MPtr+10),y         ; sixth
        sta TmpC1
        lda (MPtr),y            ; first
        sta GRP0
        lda (MPtr+2),y          ; second
        sta GRP1
        lda (MPtr+6),y          ; fourth
        tax
        lda (MPtr+4),y          ; third
        nop
        nop
        nop
        bit Temp
        sta GRP0                ; cycle 41: after copy one of player 0, before copy two
        stx GRP1                ; 44
        lda TmpC0
        sta GRP0                ; 50
        lda TmpC1
        sta GRP1                ; 56
        dey
        bpl .line
        IF ((.wait) / 256) != ((.line - 1) / 256)
            ECHO "the row's wait crosses a page"
            ERR
        ENDIF
        IF ((.line) / 256) != ((. ) / 256)
            ECHO "the row's loop crosses a page"
            ERR
        ENDIF
        sta WSYNC
        lda #0
        sta GRP0
        sta GRP1

        ; the aisle
        lda AX0+{1}
        ldx #0
        jsr PosObject
        lda AX1+{1}
        ldx #1
        jsr PosObject
        sta WSYNC
        sta HMOVE
        lda ANu0+{1}
        sta NUSIZ0
        lda ANu1+{1}
        sta NUSIZ1
        ldx AG0+{1}
        lda AisleGfxLo,x
        sta G0
        lda AisleColLo,x
        sta C0
        ldx AG1+{1}
        lda AisleGfxLo,x
        sta G1
        lda AisleColLo,x
        sta C1
        lda #COL_AISLE
        sta COLUBK
        ldy #AISLE_H-1
.aisle  sta WSYNC
        lda (G0),y
        sta GRP0
        lda (G1),y
        sta GRP1
        lda (C0),y
        sta COLUP0
        lda (C1),y
        sta COLUP1
        dey
        bpl .aisle
        sta WSYNC
        lda #0
        sta GRP0
        sta GRP1
        ENDM

; ---- every bank starts with 256 bytes left alone for the Superchip, and
; ends with the same few bytes that switch to bank 0 and start there.
        MAC BANK_START
        ORG {1}*$1000
        RORG $F000
        ds 256, 0
        ENDM

        MAC BANK_END
        ORG {1}*$1000+$FE0
        RORG $FFE0
        lda $FFF4               ; reading here switches to bank 0
        jmp Start
        ORG {1}*$1000+$FFC
        RORG $FFFC
        .word $FFE0             ; reset
        .word $FFE0
        ENDM

; ============================== bank 0
        SEG rom
        BANK_START 0

        INCLUDE "pos.inc"

Start
        COLD_START
        ldx #17
.fill   lda StartKinds,x
        sta SC_W+KIND,x
        dex
        bpl .fill
        lda #>MachineGfx
        ldx #10
.hi     sta MPtr+1,x
        dex
        dex
        bpl .hi
        lda #>AisleGfx
        sta G0+1
        sta G1+1
        sta C0+1
        sta C1+1
        lda #PASS_L
        sta AttX
        lda #2
        sta AttRow

MainLoop
        FRAME_START
        inc Frame
        lda Frame
        and #127
        bne .same
        inc Scene
.same
        ; ---- the stick
        lda SWCHA
        bmi .notRight
        ldx AttX
        cpx #PASS_R
        bcs .notRight
        inc AttX
.notRight
        asl
        bmi .notLeft
        ldx AttX
        cpx #PASS_L+1
        bcc .notLeft
        dec AttX
.notLeft
        ; up and down: once a push, and only in a side passage
        lda AttX
        cmp #PASS_L+4
        bcc .passage
        cmp #PASS_R-3
        bcc .noClimb
.passage
        lda SWCHA
        eor #$FF
        and #$30
        tax
        eor StickWas
        and #$30
        stx StickWas
        beq .noClimb            ; no change
        txa
        and #$10                ; up, newly pushed?
        beq .tryDown
        lda AttRow
        beq .noClimb
        dec AttRow
        bpl .noClimb
.tryDown
        txa
        and #$20
        beq .noClimb
        lda AttRow
        cmp #2
        bcs .noClimb
        inc AttRow
.noClimb

        ; ---- the demonstration children
        lda Scene
        and #7
        sta Temp
        asl
        adc Temp                ; times three
        tax
        lda Scenes,x
        sta KidMask
        lda Scenes+1,x
        sta KidMask+1
        lda Scenes+2,x
        sta KidMask+2

        ; ---- who draws what in each aisle
        ldx #2
.plan   ldy KidMask,x
        lda SplitA,y
        sta MaskA               ; what one player can draw
        eor KidMask,x
        sta MaskB               ; what is left over
        cpx AttRow
        bne .twoFree
        ; The attendant has player 0. Player 1 draws all the children if it
        ; can. If not, it draws part A and part B on alternate frames.
        lda AttX
        sta AX0,x
        lda #0
        sta ANu0,x
        lda #1
        sta AG0,x
        ldy MaskA
        lda MaskB
        beq .p1
        lda Frame
        lsr
        bcc .p1
        ldy MaskB
        bcs .p1
.twoFree
        ; No attendant here: player 0 draws part A, player 1 part B.
        ldy MaskA
        lda DrawX,y
        sta AX0,x
        lda DrawNu,y
        sta ANu0,x
        lda #0
        cpy #0
        beq .none0
        lda #2
.none0  sta AG0,x
        ldy MaskB
.p1     lda DrawX,y
        sta AX1,x
        lda DrawNu,y
        sta ANu1,x
        lda #0
        cpy #0
        beq .none1
        lda #2
.none1  sta AG1,x
        dex
        bpl .plan

        VBLANK_END
        lda #227                ; 191 lines and a little: the picture's length
        sta TIM64T
        lda #$06
        sta COLUBK
        ldx #6
.top    sta WSYNC
        dex
        bne .top

        FLOOR_ROW 0, COL_ROW0
        FLOOR_ROW 1, COL_ROW1
        FLOOR_ROW 2, COL_ROW2

        lda #$06
        sta COLUBK
        jmp Bottom
        ALIGN 32                ; keeps the two waits below inside one page
Bottom
.bottom bit TIMINT
        bpl .bottom
        sta WSYNC
        OVERSCAN_START
        OVERSCAN_END
        jmp MainLoop

StartKinds
        .byte 0, 1, 2, 3, 4, 5
        .byte 6, 7, 8, 2, 4, 1
        .byte 1, 0, 8, 8, 2, 7

; Three aisles a scene. Bit n = a child at place n.
Scenes
        .byte %000001, %000101, %000111
        .byte %001001, %100001, %010010         ; pairs one player cannot draw
        .byte %101001, %001011, %110100         ; threes one player cannot draw
        .byte %010101, %111000, %000011
        .byte %100101, %001001, %001001
        .byte %000000, %100000, %010001
        .byte %011010, %101100, %100110
        .byte %000111, %010101, %110001

        INCLUDE "gen/tables.inc"

        BANK_END 0

; ============================== banks 1 to 7, empty for now
BANKN   SET 1
        REPEAT 7
        BANK_START BANKN
        BANK_END BANKN
BANKN   SET BANKN+1
        REPEND
