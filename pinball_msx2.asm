		output	"pinball_msx2.rom"
	
VDP_ADDR equ 0x99
VDP_DATA equ 0x98	
	
ENASLT	equ	#0024	
LDIRVM	equ	#005C
CHGCLR	equ	#0062

FORCLR equ 0xF3E9  ; Foreground color (+1 = background color , +1 border)
CLIKSW equ 0xF3DB  ; bios click switch


PSG_A	equ	0a0h	;reg address
PSG_W	equ	0a1h	;reg data WR
PSG_R	equ	0a2h	;reg data

RG1SAV	equ	0xF3E0	
RG8SAV equ	0xFFE7

	
XSIZE	equ		96
YSIZE	equ		160	
	
	
	
	
	
	
	
	
	
		org		#4000
			
		db "AB"
		word BEGIN
		word 0,0,0,0,0,0
		
		
		
		include		"mem_data.sym"
		
		
GRAVITY		equ	25000	; Gravitational acceleration (1/65536 pixels per ticks squared)				
FORCEFACTOR	equ	1900
		
BEGIN:

		di
		im 		1
		ld 		sp,0xF380

		ld		a,#c9
		ld		[#fd9f],a			;Disk BIOS hook is not gonna distrub us 		

		xor		a
		ld		[#6000],a
		inc		a
		ld		[#7000],a
		
		
		ld		a,3
		out		[#fc],a
		dec		a
		out		[#fd],a
		dec		a
		out		[#fe],a
		dec		a
		out		[#ff],a			


;;;;;;;;;;;;Turbo R
CHGCPU	equ	0180h
 
ENATURBO:
		ld	A,(CHGCPU)
		cp	0C3h
		ld	a,82h              ; can be ld a,81h for R800 ROM if you wish
		call	z,CHGCPU
		;
;;;;;;;;;;;;End TurboR		
		
	
		;HB-10P fix
		in	a,[#a8]
		and	00111111b	
		ld	b,a	
		and	00110000b
		rla
		rla
		or	b
		out	[#a8],a		



		call	figure_where_ram_is
		call	figure_where_rom_is
		
		
		ld		hl,FORCLR
		ld		a,1
		ld		[hl],a	;fore
		inc		hl
		ld		[hl],a	;backg
		inc		hl
		ld		[hl],a	;border
		call	CHGCLR		

		ld		a,5
		call	set_screen_mode

		
		
		ld		a,[#f001]
		ld		h,#80		;pag 2
		call	ENASLT		;set rom
		
		
		ld		a,2
		ld		[#7000],a

		;init mem
		ld		hl,MEM_DATA
		ld		de,#c000
		ld		bc,MEM_DATA_END-MEM_DATA
		ldir	
		
		;load pic
		ld		hl,hmmc_str
		ld		de,#8000
		call	render_hmmc
		
		
		;load slopes
		ld		a,3
		ld		[#7000],a
		
		ld		hl,00000000b		;page 0
		ld		a,[#f000]		;slot where RAM is
		call	enaslt_mio2
		
		
		ld		hl,slopes_data_init
		ld		de,#0000
		ld		bc,slopes_data_init_end - slopes_data_init
		ldir
		
		call	BuildData
		
		
		call	setIM2tableAndHook
		
		ld		hl,#2200			
		ld		[BallX],hl
		ld		[BallY],hl
		
		xor		a
		ld		[keypressed],a
		
		call	load_sprites		;ei already
		
		;ei
		
main_loop:		
		halt
		call	show_sprites
		
		call	check_controllers
		call	updateFlippersSlopeTable
		call	MoveBall
		
		call	update_sprites
		
		jr		main_loop
		
		




updateFlippersSlopeTable:
		ld		hl,left_0
		ld		a,[LeftFlipper]
		ld		b,a
		or		a
		jr		z,.skip
		
		ld		de,160
.loop:
		add		hl,de
		djnz	.loop
.skip:		
		ld		[LeftFlipperSlopeTablePointer],hl
/*
		;hl ready
		ld		de,#0000 + (LeftFlipper1_Y*XSIZE) + LeftFlipper1_X		
		call	copyBlock
*/		
		
		ld		hl,right_0		
		ld		a,[RightFlipper]
		ld		b,a
		or		a
		jr		z,.skip2
		
		ld		de,160
.loop2:
		add		hl,de
		djnz	.loop2
.skip2:		
		;hl ready
/*		
		ld		de,#0000 + (RightFlipper1_Y*XSIZE) + RightFlipper1_X
		jp		copyBlock
*/
		ld		[RightFlipperSlopeTablePointer],hl

		;ret


/*
;hl - src
;de - dst
copyBlock:
		ld		b,10
.loop:
		push	bc
		ld		bc,16
		ldir	
		ld		bc,XSIZE-16
		ex		de,hl
		add		hl,bc			;dst updated
		ex		de,hl
		pop		bc
		djnz	.loop
		
		ret
*/




MoveLeftFlippers:
	ld		a,[LastKeysPressed]
	and		#04

 ld (LeftPushed),a			; Saving push state
 ld a,(LeftFlipper)
 jr z,MLF_Released
 cp 4						; Raising flipper
 ret nc
 inc a
 jr MLF_Exit				; Saving two bytes...
MLF_Released:
 or a						; Lowering flipper
 ret z
 dec a
MLF_Exit:
 ld (LeftFlipper),a
 ret

MoveRightFlippers:
	ld		a,[LastKeysPressed]
	and		#08

 ld (RightPushed),a			; Saving push state
 ld a,(RightFlipper)
 jr z,MRF_Released
 cp 4						; Raising flipper
 ret nc
 inc a
 jr MRF_Exit				; Saving two bytes...
MRF_Released:
 or a						; Lowering flipper
 ret z
 dec a
MRF_Exit:
 ld (RightFlipper),a
 ret









check_controllers:
		;	a - 0P2TRLDU
		call	update_controllers_status
		ld		[LastKeysPressed],a
		call	MoveLeftFlippers
		call	MoveRightFlippers
		
		ld		a,[LastKeysPressed]
		bit		4,a
		jr.		nz,pushBallUp
		xor		a
		ld		[keypressed],a
		ret
		


pushBallUp:
		ld		a,[keypressed]
		or		a
		ret		nz
		
		ld		a,1
		ld		[keypressed],a

		ld		hl,[BallVY]
		bit		7,h
		jr.		z,.pos
		;neg
		ld		de,#0000;#5000
		jr.		.cont
.pos:
		ld		de,1110000000000000b
.cont:		

		ld hl,[BallVY]
		add hl,de
		ld [BallVY],hl		
		ret
		
		
		
		
		

update_sprites:
	;ball
		ld		a,[BallY+1]
		sub		3
		ld		[spr_attribs+0],a
		ld		a,[BallX+1]
		sub		2
		ld		[spr_attribs+1],a
	;flippers
		ld		a,[LeftFlipper]
		inc		a		;first sprite is 1
[2]		sla		a		;4		
		ld		[left_flipper1_spr_attrib+2],a
		
		ld		a,[RightFlipper]
		add		6		;first patter is 6
[2]		sla		a		;4				
		ld		[right_flipper1_spr_attrib+2],a		
		
		ret



		
		
		

		
		
		;;;WARNING ... self modifying code!!!!
		
MoveBall:				; Taking care of the ball
 ld hl,(BallX)			; BallX += BallVX
 ld de,(BallVX)
 sra d \ rr e \ sra d \ rr e \ sra d \ rr e \ sra d \ rr e
 add hl,de
 ld (BallX),hl
 ld hl,(BallY)			; BallY += BallVY
 ld de,(BallVY)
 sra d \ rr e \ sra d \ rr e \ sra d \ rr e \ sra d \ rr e
 add hl,de
 ld (BallY),hl
 ld hl,(BallVYlow)		; BallVY += GRAVITY / 256
 ld a,(BallVY+1)
;;;;PARAM_GRAVITY	equ	$+1
 ld de,GRAVITY
 add hl,de
 adc a,0
 ld (BallVYlow),hl
 ld (BallVY+1),a
 ld a,(BallX+1)			; Checking left and right sides
 cp 2
 jp p,MB_XLeftOK
 ld a,2
MB_XLeftOK:
 cp 94
 jr c,MB_XRightOK
 ld a,94
MB_XRightOK:
 ld (BallX+1),a
 ld bc,$feff			; Checking eight points of the ball for collision
 call MB_Bounce
 ld bc,$fe01
 call MB_Bounce
 ld bc,$ff02
 call MB_Bounce
 ld bc,$0102
 call MB_Bounce
 ld bc,$0201
 call MB_Bounce
 ld bc,$02ff
 call MB_Bounce
 ld bc,$01fe
 call MB_Bounce
 ld bc,$fffe
MB_Bounce:
 ld a,(BallY+1)			; Checking if the ball touches a wall
 add a,b
 cp 160
 ret nc					; No checks under the table area
 ld [MB_HackY],a
 
 ld		hl,#00
 ld		de,XSIZE
 ld		b,a				
.loop_mult_y: 
 add	hl,de
 djnz	.loop_mult_y		;hl = XSIZE*Y
 ex de,hl
 ld hl,(TableSlope)
 add hl,de					;hl = tabledata(or slopes)+ XSIZE*Y
 ld a,(BallX+1)
 add a,c
 ld [MB_HackX],a
 ld d,0
 ld e,a
 add	hl,de				;hl = tabledata(or slopes)+ XSIZE*Y + X
 ld		a,[hl]
 or		a
 jp z,check_flippers_asbackground	; Nothing touched, nothing to do
 					    ; Zero (theoretically upwards) angle denotes unmasked area
comeback_flipper_background_touched: 
 push hl
 ld hl,(BallVX)			; Calculating the current angle of the ball's velocity
 add hl,hl
 ld b,h
 ld hl,(BallVY)
 add hl,hl
 ld c,h
 call ArcTan2_BC
 pop hl
 sub (hl)				; No collision at acute angle with the surface normal
 add a,64
 ret p
 push hl
 ld a,(hl)
 ld ix,Sin_Table		; Just pushing the ball 1/4 pixel away from the point touched
 ld b,0
 ld c,a
 add ix,bc
 ld a,(ix)				; BallX += Sin(Angle) / 4
 ld e,a
 add a,a
 sbc a,a
 ld d,a
 ld (MB_BVX),de
 sra e
 ld hl,(BallX)
 add hl,de
 ld (BallX),hl
 ld a,c
 sub 64
 ld c,a
 ld ix,Sin_Table
 add ix,bc
 ld a,(ix)				; BallY -= Cos(Angle) / 4
 ld e,a
 add a,a
 sbc a,a
 ld d,a
 ld (MB_BVY),de
 sra e
 ld hl,(BallY)
 add hl,de
 ld (BallY),hl
 ld a,(BallX+1)			; Bounce verification
 ld d,a
 ld e,h					; BallY integer part
 ld hl,BounceList
 ld a,[BounceNum]
 or a
 jr z,MB_NoBounce		; No bounces at all on the table
 ;;;; hack here to avoid bouncers
 ld b,a
 ld c,0
MB_VBounce:
 push hl
 ld a,(hl)
 sub 3
 cp d
 jp p,MB_SkipB			; Ball is far in the left
 inc hl
 ld a,(hl)
 sub 3
 cp e					; Ball is far above
 jp p,MB_SkipB
 inc hl
 ld a,(hl)
 add a,2
 cp d
 jr c,MB_SkipB			; Ball is far in the right
 inc hl
 ld a,(hl)
 add a,2
 cp e
 jr c,MB_SkipB			; Ball is far below
 ld c,1
MB_SkipB:
 pop hl
 inc hl
 inc hl
 inc hl
 inc hl
 djnz MB_VBounce
 ld a,c
 or a
 jr z,MB_NoBounce		; Applying extra spring force in the bounce area
;;;MB_BVX = $+1
 ld hl,[MB_BVX]
 call NegHL32
 ld de,(BallVX)
 add hl,de
 ld (BallVX),hl
;MB_BVY = $+1
 ld hl,[MB_BVY]
 call NegHL32
 ld de,(BallVY)
 add hl,de
 ld (BallVY),hl
 
 
MB_NoBounce:
 pop hl
 ld a,(hl)				; Var = BallVX * Sin(Angle) / 2
;;;;;;;;;;;;;;;;;;;;;; ld (MB_HackAngle+1),a				;;;this is for the flippers!
 ld e,a
 push hl
 ld bc,(BallVX)
 call Mul_BC_SinE
 ld (MB_Var),hl
 pop hl
 ld a,(hl)				; Var -= BallVY * Cos(Angle) / 2
 add a,192
 ld e,a
 push hl
 ld bc,(BallVY)
 call Mul_BC_SinE
 ex de,hl
 ld hl,(MB_Var)
 add hl,de
 add hl,hl				; Var *= 2
 ld (MB_Var),hl
 pop hl
 ld a,(hl)				; BallVX -= Var * Sin(Angle) * 3
 add a,128
 ld e,a
 push hl
 ld bc,(MB_Var)
 call Mul_BC_SinE
 ex de,hl
 ld hl,(BallVX)
 add hl,de
 add hl,de
 add hl,de
 ld (BallVX),hl
 pop hl
 ld a,(hl)				; BallVY += Var * Cos(Angle) * 3
 add a,64
 ld e,a
 push hl
 ld bc,(MB_Var)
 call Mul_BC_SinE
 ex de,hl
 ld hl,(BallVY)
 add hl,de
 add hl,de
 add hl,de
 ld (BallVY),hl
 pop hl
 
 ;;;flippers
 ld a,(hl)
 ;;;;;;;;;;add a,64
 ;;;;;;;;;;and 128
 ;;;;;;;;;;rlca
 cp	64
 jr.	c,.above_flipper
 cp 192
 jr.    nc,.above_flipper
 xor	a
 jr		.cont_above_flipper
.above_flipper:
 ld		a,1
.cont_above_flipper:
 
 ld (MB_HackPush),a	; A is 1 if the surface touched is pointing downwards
 ld hl,TableFlippers	; Handling collision with flippers
 ld b,(hl)
 inc hl
MB_Flippers:
 push bc
 ld a,(hl)				; Flipper X coordinate
 ld	ix,MB_HackAngle		;;;
 ld de,LeftFlipper
 ;;;;;ld b,3
 or a
 jp p,MB_DirOK
 ld	ix,MB_HackAngle_2		;;;
 inc de					; Because RightFlipper comes just after LeftFlipper
 ;;;;ld b,0
MB_DirOK:
 ld	[MB_HackJump],ix	;;;
 ld (MB_HackDir),de
 and $7f
 ld d,a
 ;;;ld a,b
 ;;;ld (MB_HackJump+1),a
 pop bc
 inc hl
 ld e,(hl)				; Flipper Y coordinate
 inc hl
 ld a,(BallY+1)			; Checking if the ball is within the flipper's area
 add a,0;2
 sub e
 jr c,MB_NoFlipper
 cp 14;12
 jr nc,MB_NoFlipper
 ld a,(BallX+1)
 add a,0;1
 sub d
 jr c,MB_NoFlipper
 cp 20;18
 ;;;;jr nc,MB_NoFlipper
 jr		c,bussiness_as_usual
 
MB_NoFlipper:
 djnz MB_Flippers
 ret 


bussiness_as_usual: 
 
 ld	hl,[MB_HackJump]
 jp	[hl]				;;;TODO: this might be rewritten
MB_HackAngle_2:
 cpl
 add a,19
MB_HackAngle:
 ld e,0					; Angle of flipper surface
 push de
 ld de,FORCEFACTOR		; Force: proportional to the distance from the axis of rotation
 call Mul_A_DE			; of the flipper
 ld b,h
 ld c,l
 pop de
 ld hl,[MB_HackDir]				; No force exerted if the flipper is at either extreme position
 ld a,(hl)
 or a
 ret z
 cp 4
 ret z
 inc hl					; No force exerted if the flipper is moving away from the ball
 inc hl					;;; Left or Right Flipper pushed vars are here!!
 ld a,(hl)
 ld h,0					; If the flipper is being pushed, A will be 1, otherwise 0
 or a
 jr nz,MB_PushOK
 inc h
MB_PushOK:
 ld a,h
 ld		ix,MB_HackPush	;TODO: optimize 
 xor [ix]					; A=0 if the flipper was touched from the bottom while being
 ret z					; pushed or touched at the top while being released
 push de
 push bc
 call Mul_BC_SinE
 ex de,hl
 ld hl,(BallVX)
 add hl,de
 ld (BallVX),hl
 pop bc
 pop de
 ld a,e
 add a,192
 ld e,a
 call Mul_BC_SinE
 ex de,hl
 ld hl,(BallVY)
 add hl,de
 ld (BallVY),hl
 ret
		



check_flippers_asbackground:
	;;;;;;;;;;;;push	hl	;(**)

	ld hl,TableFlippers
	ld a,[hl]
	;or a
	;ret	z				;no flippers, ... out! (optimize if there is always flippers)
	ld	b,a					;one flipper at least!!!!!
	inc	hl
.loop:
	ld a,(hl)				;x beware of bit 7
	push	af				;;;;(*)
	push	hl
	and	01111111b
	;a=FX
	ld	d,a
	ld	a,[MB_HackX]
	cp	d					
	jr	c,.out_of_area
	sub	16					;flipper width 16 , !!WARNING ... flipper will never be x less than 16
	cp	d
	jr	nc,.out_of_area
	;similar Y
	inc	hl
	ld  a,(hl)				;y flipper
	ld	e,a
	ld	a,[MB_HackY]
	cp	e					
	jr	c,.out_of_area
	sub	10					;flipper height 10 , !!WARNING ... flipper will never be y less than 10
	cp	e
	jr	nc,.out_of_area
	;collision! so Ball([MB_HackX],[MB_HackY]) is within Flipper(x,x+16,y,y+10)
	
	pop	hl			;get rid of previous push
	ld	a,[MB_HackY]
	sub	e			
[4]	sla	a				;x16
	ld	h,0
	ld	l,a
	ld	a,[MB_HackX]
	sub	d
	add	l				;so hl is offset inside the 16x12 flipper table
	ld	l,a
	ex	de,hl			;save on hl
	pop	af
	bit	7,a
	jr	z,.setLeftFlipperPointer
	ld	hl,[RightFlipperSlopeTablePointer]
	jr	.flipperPointerSet
.setLeftFlipperPointer:	
	ld	hl,[LeftFlipperSlopeTablePointer]
.flipperPointerSet:
	ld	[currentFlipperSlopeTablePointer],hl	
	add	hl,de
	ld	a,[hl]
	or		a
	ret		z			;original ret 
	;HL is pointing at the right value!!! (no the slopes table but the flippers slopes constants)
	jp	comeback_flipper_background_touched
	
.out_of_area:
	pop	hl
	pop	af
[2]	inc	hl
	djnz .loop
	ret

		
		
		
		
		
		
		

Mul_BC_SinE:			; HL=BC*sin(E*PI/128)/2 - BC is signed
 ld d,0
 ld hl,Sin_Table
 add hl,de
 ld e,(hl)
 ld a,e
 add a,a
 sbc a,a
 ld d,a					; DE=sin(E)
 push de				; To calculate: HL=ext(hi(C*DE))+B*DE+s*E<<8
 ld a,c
 call Mul_A_DE			; C*DE
 pop de
 ld c,h					; C=hi(C*DE)
 push de
 ld a,b
 call Mul_A_DE			; B*DE
 ld e,c
 ld a,e
 add a,a
 sbc a,a
 ld d,a					; DE=ext(hi(C*DE)) - sign extension
 add hl,de				; HL=ext(hi(C*DE))+B*DE
 pop de
 ld a,b
 add a,a
 ret nc
 ld a,h
 sub e					; HL-=E<<8 if BC is negative
 ld h,a
 ret
		
		
		



NegHL32:				; Multiplies HL by -32
 add hl,hl
 add hl,hl
 add hl,hl
 add hl,hl
 add hl,hl
 add hl,hl 
NegHL:					; Multiplies HL by -1
 ld a,l
 cpl
 ld l,a
 ld a,h
 cpl
 ld h,a
 inc hl
 ret
		
		
		
		
Mul_A_DE:		; HL=A*DE, where A is unsigned and DE is signed, in less than 250 cycles!
 ld hl,0		; A can be greater than 127 as opposed to signed multiplication.
 rra \ jp nc,$+4 \ add hl,de \ sla e \ rl d
 rra \ jp nc,$+4 \ add hl,de \ sla e \ rl d
 rra \ jp nc,$+4 \ add hl,de \ sla e \ rl d
 rra \ jp nc,$+4 \ add hl,de \ sla e \ rl d
 rra \ jp nc,$+4 \ add hl,de \ sla e \ rl d
 rra \ jp nc,$+4 \ add hl,de \ sla e \ rl d
 rra \ jp nc,$+4 \ add hl,de
 rra
 ret nc
 add hl,de		; Faster than shifting and adding only once
 add hl,de
 ret		
		
		
		
		
		
		
		
		
BuildData:					; Calculating in-game data
 ld de,Sin_Table_Source		; Building the sine table
 ld hl,Sin_Table
 ld ix,Sin_Table+128
 ld b,64
BD_SinLoop:
 ld a,(de)
 inc de
 ld (hl),a
 inc hl
 ld (ix),a
 dec ix
 djnz BD_SinLoop
 ld (hl),a
 ld de,Sin_Table
 ld hl,Sin_Table+128
 ld b,128
BD_SinNeg:
 ld a,(de)
 inc de
 neg
 ld (hl),a
 inc hl
 djnz BD_SinNeg
 
 
 /*		;;flippers stuff
 ld de,LeftFlipperSprites	; Calculating the sprites of the rightward flippers
 ld hl,RightFlipperSprites
 ld b,40
BD_RFLoop:
 push bc
 ld a,(de)
 ld c,a
 inc de
 ld a,(de)
 inc de
 push de
 ld b,8
BD_RFBits:
 rra
 rl d
 rr c
 rl e
 djnz BD_RFBits
 ld (hl),d
 inc hl
 ld (hl),e
 inc hl
 pop de
 pop bc
 djnz BD_RFLoop
 */
 
 ret		
		
		
		
		
Angle_Table:		; Angles used by ArcTan2
 db 96,64,64,64,64,64,64,64,64,64,64,64,64,64,64,64
 db 128,96,83,77,74,72,71,70,69,69,68,68,67,67,67,67
 db 128,109,96,88,83,80,77,75,74,73,72,71,71,70,70,69
 db 128,115,104,96,90,86,83,80,79,77,76,75,74,73,73,72
 db 128,118,109,102,96,91,88,85,83,81,80,78,77,76,75,75
 db 128,120,112,106,101,96,92,89,87,85,83,81,80,79,78,77
 db 128,121,115,109,104,100,96,93,90,88,86,84,83,82,80,80
 db 128,122,117,112,107,103,99,96,93,91,89,87,86,84,83,82
 db 128,123,118,113,109,105,102,99,96,94,91,90,88,86,85,84
 db 128,123,119,115,111,107,104,101,98,96,94,92,90,89,87,86
 db 128,124,120,116,112,109,106,103,101,98,96,94,92,91,89,88
 db 128,124,121,117,114,111,108,105,102,100,98,96,94,93,91,90
 db 128,125,121,118,115,112,109,106,104,102,100,98,96,94,93,91
 db 128,125,122,119,116,113,110,108,106,103,101,99,98,96,94,93
 db 128,125,122,119,117,114,112,109,107,105,103,101,99,98,96,95
 db 128,125,123,120,117,115,112,110,108,106,104,102,101,99,97,96

Sin_Table_Source:		; The values of 127*sin(x*PI/128), x: 0-63
 db 0,3,6,9,12,16,19,22,25,28,31,34,37,40,43,46
 db 49,51,54,57,60,63,65,68,71,73,76,78,81,83,85,88
 db 90,92,94,96,98,100,102,104,106,107,109,111,112,113,115,116
 db 117,118,120,121,122,122,123,124,125,125,126,126,126,127,127,127




ArcTan2_BC:		; Calculating the angle of the (B, C) vector, where B and C are
 ld a,b			; 8-bit signed integers
 ld d,c
 ld e,0			; E contains the angle to add to the result
 rl d
 rra
 and $c0		; A7: sign of C; A6: sign of B
 jr z,AT2_LookUp	; Right bottom (+0)
 cp $80
 jr z,AT2_0		; Right top (+192)
 cp $40
 jr z,AT2_180		; Left bottom (+64)
 ld e,128		; Left top (+128)
 ld a,b
 neg
 ld b,a
 ld a,c
 neg
 ld c,a
 jr AT2_LookUp
AT2_0:
 ld e,192		; Rotating vector
 ld a,c
 ld d,b
 neg
 ld b,a
 ld c,d
 jr AT2_LookUp
AT2_180:
 ld e,64		; Rotating vector
 ld a,b
 ld d,c
 neg
 ld c,a
 ld b,d
AT2_LookUp:
 ld a,b			; Shifting until both coordinates are within 4 bits
 cp 16
 jr nc,AT2_Shift
 ld a,c
 cp 16
 jr c,AT2_ShiftOK
AT2_Shift:
 srl b
 srl c
 jr AT2_LookUp
AT2_ShiftOK:
 ld a,c
 rlca
 rlca
 rlca
 rlca
 or b
 ld c,a
 ld b,0
 ld hl,Angle_Table
 add hl,bc
 ld a,(hl)
 add a,e
 ret		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
show_sprites:
		;spr attribs
		ld		a,0
		ld		hl,#7600
		call	SetVdp_Write	;vram pointer set		

		ld		hl,spr_attribs
		ld		de,4*3
		jp		myldirvm
		
		
		;ret
		
		
		
		


load_sprites:
;attribs at #07600
	;patterns
	ld		a,0
	ld		hl,#7800
	call	SetVdp_Write	;vram pointer set

	ld		hl,ball_sprite
	ld		de,ball_sprite_cols-ball_sprite
	call	myldirvm
	
	;cols
	ld		a,0
	ld		hl,#7400
	call	SetVdp_Write	;vram pointer set

	ld		hl,ball_sprite_cols
	ld		de,sprite_cols_end-ball_sprite_cols
	jp		myldirvm
	
	
	
;	ret
		
		
		
		
setIM2tableAndHook:

; disable interrupts while we're install ours
	di
	;table #f200 to #f300 with #f1f1 everywhere
	ld hl,#f200
	ld (hl),#f1
	ld de,#f201	
	ld bc,256				;OJO... la tabla son 257 bytes!!! Tocatelaspelotas!!!
	ldir	
	
	ld		a,#c3
	ld		[#f1f1],a
	ld		hl,isr
	ld		[#f1f2],hl
	
	ld a,$f2			;set table int
	ld I,a
; set interrupt mode 2
	im 2
	
	ret		
		
		
		
		
		
		
		
		
isr:
	push	hl
	push	de
	push	bc
	push	af
	exx
	ex		af,af'
	push	hl
	push	de
	push	bc
	push	af
	push	iy
	push	ix


	in	a,(0x99)
	

	pop ix
	pop iy
	pop af
	pop bc
	pop de
	pop	hl

	ex	af,af'
	exx

	pop af
	pop bc
	pop de
	pop	hl
	
	ei
	ret		
		
		
		
		
		
		
		
		
		
		
;;;;;;;;-------------------------------------------





		
enaslt_mio2:
		ld		b,a			;save for later
		ld		a,h
		and		11000000b
[2]		rlca
		ld		h,a
		
		ld		a,b

		bit		7,a
		jr		z,.nosubslot
		;subslot
		ld		a,b
		ld		c,a				;save on c too
		and		00000011b
		ld		b,a
		ld		a,c
		and		00001100b
		ld		c,a				;b primary, c secondary

		ld		a,h			;page number?
		or		a
		jr		z,.is0
		dec		a
		jr		z,.is1
		dec		a
		jr		z,.is2
		;is3
		ld		a,[#ffff]
		cpl
		and		00111111b
[4]		rlc		c
		jp		.common_sublsot
			
.is2:
		ld		a,[#ffff]
		cpl
		and		11001111b
[2]		rlc		c
		jp		.common_sublsot
		
.is1:
		ld		a,[#ffff]
		cpl
		and		11110011b
		jp		.common_sublsot

.is0:
		ld		a,[#ffff]
		cpl
		and		11111100b
[2]		rrc		c


.common_sublsot:
		or		c
		ld		[#ffff],a
		jp		.coming_from_subslot

		

.nosubslot:		
		ld		a,b
		and		00000011b
		ld		b,a
.coming_from_subslot:
		ld		a,h			;page number?
		or		a
		jr		z,.nosubslotis0
		dec		a
		jr		z,.nosubslotis1
		dec		a
		jr		z,.nosubslotis2
		;nosubslotis3
[2]		rrc		b
		in		a,[#a8]
		and		00111111b
		jp		.end
.nosubslotis2:		
[4]		rlc		b
		in		a,[#a8]
		and		11001111b
		jp		.end
		
.nosubslotis1:		
[2]		rlc		b
		in		a,[#a8]
		and		11110011b
		jp		.end		
.nosubslotis0:		
;[4]		rrc		b
		in		a,[#a8]
		and		11111100b;11001111b	
.end:	
		or		b
		out		[#a8],a


		ret













;[#f000] will contain the memory ExxxxSSPP
figure_where_ram_is:				
		in		a,[#a8]
		and		11000000b
		rlca
		rlca
		ld		b,a
		ld		hl,#FCC1
		ld		d,0
		ld		e,a
		add		hl,de
		ld		c,[hl]
		bit		7,c
		jr		z,.no_expanded
		;expanded
		ld		a,[#ffff]
		cpl
		and		11000000b
[4]		rlca
.no_expanded:
		or		b
		or		c
		ld		[#f000],a
		ret








;[#f001 will contain the rom ExxxxSSPP
figure_where_rom_is:				
		jp search_slot
		;jp ENASLT


; -----------------------
; SEARCH_SLOT
; Busca slot de nuestro rom
; -----------------------

search_slot:

	call #0138 ;RSLREG
	rrca
	rrca
	and 3
	ld c,a
	ld b,0
	ld hl,0FCC1h
	add hl,bc
	ld a,(hl)
	and 080h
	or c
	ld c,a
	inc hl
	inc hl
	inc hl
	inc hl
	ld a,(hl)
	and 0Ch
	or c
	ld h,080h
	ld (#f001),a
	ret			
		
		
		
		
		
		
		
		
;;;;;;;;;;;;;;;;;;;;;
; KEYBOARD & JOYSTICK
;depends on the next rountine
;	returns 
;	a - 0P2TRLDU
update_controllers_status:
		call	check_8th_keyboard_row
[4]		rrc		a
		ld		b,a		;save for later  xxxTRDUL
		
		and		#01		;save L
		sla		a
		sla		a		;now 00000L00
		ld		c,a		;save for later
		
		ld		a,b		;again we've got xxxTRDUL. I am interested on leaving 000000DU on a
		srl		a
		and		00000011b
						;we've got 000000DU on a
		or		c		;now we've got 00000LDU
		ld		c,a		;save for later
		
		ld		a,b
		and		00011000b ;we've got 000TR000
		or		c
		;finally		000TRLDU    
		
		;and		00000100			;preserve just 				
		ld		b,a		;save for later
		call	check_4th_keyboard_row			;check M & P
		push	af
		and		00000100b						;filter just M
		add		a
		add		a								
		add		a								;shift 3th to 6th bit
		or		b								;merge with previous
		ld		b,a
		
		call	read_joy_0
		and		00111111b	;we want just 002TRLDU  from joystick		(2 is second trigger)
		or		b			;added 000TRLDU from keyboard
		ld		b,a			;save for later
		pop		af			; let's check on P
		
		and		00100000b
		add		a			;P status on 6th bit  ... so 0P2TRLDU
		or		b

		ret




;ret 
;	a -            xxxTRLDU	
read_joy_0:
			di
			ld		a,15
			out		[PSG_A],a
			in		a,[PSG_R]
			and		10111111b				;joy0
			
			out		[PSG_W],a				;set joy0
		
			ld		a,14
			out		[PSG_A],a
			in		a,[PSG_R]
			
			ei
			cpl
			
			ret	
		
		
		
		
;ret
;	a -			RDULxxxT
check_8th_keyboard_row:
		di
		in		a,(#aa)
		and		#f0
		or		8
		out		(#aa),a
		in		a,(#a9)
		ei
		cpl		
		
		ret	




;ret
;	a -			xxxxxMxx
check_4th_keyboard_row:
		di
		in		a,(#aa)
		and		#f0
		or		4
		out		(#aa),a
		in		a,(#a9)
		ei
		cpl
		
		ret	


;ret
;	a -			
check_0_keyboard_row:
		di
		in		a,(#aa)
		and		#f0
		or		0			;lol
		out		(#aa),a
		in		a,(#a9)
		ei
		cpl
		
		ret			
		
		
		
		
		
		
		
		
		
		
;
;
;=================================================================
;= VDP-Routines ==================================================
;=================================================================
;


;
;		set screen mode
;		
;		a=screen mode		
;		
set_screen_mode:
        ld iy, ((0xfcc0 - 1))
        ld ix, 0x005f
        call 0x001c  ; use bios to go screen mode

		;xor	a  					; set 192 lines
		ld		a,#80				; set 212 lines
		di
		out	(0x99),a
		ld	a,9+128
		out	(0x99),a
		ld	a,(RG1SAV)			; sprites 16x16
		or	2
		ld	(RG1SAV),a
		out	(0x99),a
		ld	a,1+128
		;ei
		out	(0x99),a
		

		;ld	a,[STATFL]		
		ld	a,[RG8SAV]		
		;or	00000010b				; sprites off			
		and	11111101b				; sprites on
		;ld	[STATFL],a			
		ld	[RG8SAV],a
		out	(0x99),a
		ld	a,8+128				
		ei
		out	(0x99),a

;keyboard klick disable
		xor		a
		ld		[#F3DB],a


		ret



;
;Set VDP port #98 to start writing from address AHL (17-bit)
;
SetVdp_Write: rlc     h
              rla
              rlc     h
              rla
              srl     h
              srl     h
              di
              out     (#99),a       ;set bits 15-17
              ld      a,14+128
              out     (#99),a
              ld      a,l           ;set bits 0-7
              nop
              out     (#99),a
              ld      a,h           ;set bits 8-14
              or      64            ; + write access
              ei
              out     (#99),a       
              ret

;VDP must previously be set up
;hl		source
;de		bytes block size		
myldirvm:

                ld      c,VDP_DATA
myldirvm_lp:
				ld		a,[hl]
				out		[c],a
                inc		hl
                dec		de
                ld		a,d
                or		e
                jp		nz,myldirvm_lp	

                ret


		
		
		
		
		



;NO INTS VERSION				;TODO!!!!!!!!!!!!!!! join with render_hmmc2
; HL = vdp command data
; DE = graphic buffer
render_hmmc:
	;ld hl,COMMAND_HMMC ; vdp command data
	;ld de,GRAPHIC ; graphic to dump

.waitvdp: 
	ld a,2
	call ReadReg
	and 1
	jr nz,.waitvdp ; wait till the VDP is free
	xor a
	call ReadReg ; "resets" VDP register reading
	push	hl
	pop		ix
	ld a,[de]

	inc		de

	ld [ix+8],a ; sets first byte
	ld a,36 ; first register to write
	out ($99),a
	ld a,17+128 ; autoincrement mode
	out ($99),a
	ld c,$9B
	REPEAT 11
	outi ; executes 11 out's, 1 for every reg
	ENDREPEAT
	ld a,44+128
	out ($99),a
	ld a,17+128 ; sets register to write data and sets autoincrement
	out ($99),a
	;inc de
	ex de,hl ; HL now points to graphic
.waittrans: 
	ld a,2
	call ReadReg ; reads S#2
	bit 0,a
	jp z,.endvdp ; the command is over
	bit 7,a
	jp z,.waittrans ; still not ready to transfer next byte
	;di
	ld	a,[hl]	
	;ei
	out	[#9b],a			;TRANSFER BYTE
	inc	hl

	;outi ; dump data (faster!)
	jp .waittrans ; loop
.endvdp: 
	xor a
	call ReadReg ; "resets" VDP
	;ei ; finish enabling interrupts
	ret
;
; Name : ReadReg
; Description : Reads VDP
; Input : A=n (VDP register)
; Output : A=S#n
;
ReadReg: 
	out ($99),a
	ld a,15+128
	out ($99),a
	in a,($99)
	ret

	
	
	
	

;ball
ball_sprite:
	DB $70,$F8,$F8,$F8,$70,$00,$00,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00

;;;flippers
;;;LEFT
; mask 0
	DB $00,$00,$00,$C0,$FC,$FF,$3F,$03
	DB $00,$00,$00,$00,$00,$00,$00,$00
	DB $00,$00,$00,$00,$00,$C0,$FC,$FF
	DB $3F,$03,$00,$00,$00,$00,$00,$00
; 
; mask 0
	DB $00,$00,$00,$F0,$FF,$FF,$0F,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00
	DB $00,$00,$00,$00,$F0,$F0,$FF,$0F
	DB $0F,$00,$00,$00,$00,$00,$00,$00
; 
; mask 0
	DB $00,$00,$00,$FF,$FF,$FF,$00,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00
	DB $00,$00,$00,$FF,$FF,$FF,$00,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00
; 
; mask 0
	DB $00,$00,$0F,$FF,$FF,$F0,$00,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00
	DB $00,$0F,$FF,$FF,$F0,$00,$00,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00
;
; mask 0
	DB $00,$03,$3F,$FF,$FE,$C0,$00,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00
	DB $7F,$FF,$FC,$C0,$00,$00,$00,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00

;;RIGHT
; mask 0
	DB $00,$00,$00,$00,$00,$03,$3F,$FF
	DB $FC,$C0,$00,$00,$00,$00,$00,$00
	DB $00,$00,$00,$03,$3F,$FF,$FC,$C0
	DB $00,$00,$00,$00,$00,$00,$00,$00
; 
; mask 0
	DB $00,$00,$00,$00,$0F,$0F,$FF,$F0
	DB $F0,$00,$00,$00,$00,$00,$00,$00
	DB $00,$00,$00,$0F,$FF,$FF,$F0,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00
; 
; mask 0
	DB $00,$00,$00,$FF,$FF,$FF,$00,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00
	DB $00,$00,$00,$FF,$FF,$FF,$00,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00
; 
; mask 0
	DB $00,$F0,$FF,$FF,$0F,$00,$00,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00
	DB $00,$00,$F0,$FF,$FF,$0F,$00,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00
;
; mask 0
	DB $FE,$FF,$3F,$03,$00,$00,$00,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00
	DB $00,$C0,$FC,$FF,$7F,$03,$00,$00
	DB $00,$00,$00,$00,$00,$00,$00,$00






; attr 0
ball_sprite_cols:
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D

; attr 0
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
; attr 0
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
; attr 0
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
; attr 0
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
; attr 0
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
; attr 0
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
; attr 0
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
; attr 0
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
; attr 0
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
; attr 0
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
	DB $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D
sprite_cols_end:


;17, 13, 1, -12, -16    	#11 #0d #01 #F4 #F0		
;;128+17   128+13  128+1  128-12   128-16

;160 bytes per block
left_0:
/*
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#11,#11,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#11,#11,#11,#11,#11,#11,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#91,#91,#11,#11,#11,#11,#11,#11,#11,#11,#00,#00,#00,#00,#00,#00
	db	#00,#00,#91,#91,#91,#91,#11,#11,#11,#11,#11,#11,#11,#11,#00,#00
	db	#00,#00,#00,#00,#00,#00,#91,#91,#91,#91,#11,#11,#11,#11,#11,#11
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#91,#91,#91,#91,#11,#11
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#91,#91
*/
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#11,#11,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#11,#11,#11,#11,#11,#11,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#11,#11,#11,#11,#11,#11,#11,#11,#11,#11,#00,#00,#00,#00,#00,#00
	db	#11,#11,#11,#11,#11,#11,#11,#11,#11,#11,#11,#11,#11,#11,#00,#00
	db	#91,#91,#11,#11,#11,#11,#11,#11,#11,#11,#11,#11,#11,#11,#11,#11
	db	#91,#91,#91,#91,#91,#91,#11,#11,#11,#11,#11,#11,#11,#11,#41,#41
	db	#91,#91,#91,#91,#91,#91,#91,#91,#91,#91,#11,#11,#11,#11,#41,#41
	db	#00,#00,#91,#91,#91,#91,#91,#91,#91,#91,#91,#91,#91,#91,#41,#41
	db	#00,#00,#00,#00,#00,#00,#91,#91,#91,#91,#91,#91,#91,#00,#91,#91
left_1:
/*
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#0D,#0D,#0D,#0D,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#00,#00,#00,#00
	db	#8D,#8D,#8D,#8D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D
	db	#00,#00,#00,#00,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#0D,#0D,#0D,#0D
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#8D,#8D,#8D,#8D
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
*/
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#0D,#0D,#0D,#0D,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#00,#00,#00,#00
	db	#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D
	db	#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D
	db	#8D,#8D,#8D,#8D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#0D,#4D,#4D
	db	#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#0D,#0D,#4D,#4D
	db	#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#4D,#4D
	db	#00,#00,#00,#00,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D,#8D
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#8D,#8D,#8D,#8D

left_2:
/*
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01
	db	#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01
	db	#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
*/
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01
	db	#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01
	db	#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#41,#41
	db	#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#01,#41,#41
	db	#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#41,#41
	db	#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81
	db	#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81,#81
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00




left_3:
/*
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#F4,#F4,#F4,#F4
	db	#00,#00,#00,#00,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4
	db	#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#74,#74,#74,#74
	db	#F4,#F4,#F4,#F4,#74,#74,#74,#74,#74,#74,#74,#74,#00,#00,#00,#00
	db	#74,#74,#74,#74,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
*/
	db	#00,#00,#00,#00,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4
	db	#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4
	db	#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#44,#44
	db	#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#F4,#74,#74,#44,#44
	db	#F4,#F4,#F4,#F4,#74,#74,#74,#74,#74,#74,#74,#74,#74,#74,#74,#74
	db	#74,#74,#74,#74,#74,#74,#74,#74,#74,#74,#74,#74,#74,#74,#74,#74
	db	#74,#74,#74,#74,#74,#74,#74,#74,#74,#74,#74,#74,#00,#00,#00,#00
	db	#74,#74,#74,#74,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00


left_4:
/*
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#F0,#F0,#F0,#F0,#F0,#F0,#F0
	db	#00,#00,#00,#00,#00,#00,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#70,#70
	db	#00,#00,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#70,#70,#70,#70,#00,#00
	db	#F0,#F0,#F0,#F0,#F0,#F0,#F0,#70,#70,#70,#00,#00,#00,#00,#00,#00
	db	#F0,#F0,#F0,#70,#70,#70,#70,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#70,#70,#70,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
*/
	db	#00,#00,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0
	db	#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0
	db	#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0,#F0
	db	#F0,#F0,#F0,#F0,#F0,#F0,#F0,#70,#70,#70,#70,#70,#70,#70,#40,#40
	db	#F0,#F0,#F0,#70,#70,#70,#70,#70,#70,#70,#70,#70,#70,#70,#40,#40
	db	#70,#70,#70,#70,#70,#70,#70,#70,#70,#70,#70,#70,#70,#70,#70,#70
	db	#70,#70,#70,#70,#70,#70,#70,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#70,#70,#70,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00


;-17, -13, -1, 12, 16	#EF #F3 #FF #0C #10
;128-17, 128-13, 128-1, 128+12, 128+16 
;6f       73      7f     8c      90

right_0:
/*
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#EF,#EF
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#EF,#EF,#EF,#EF,#EF,#EF
	db	#00,#00,#00,#00,#00,#00,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#6F,#6F
	db	#00,#00,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#6F,#6F,#6F,#6F,#00,#00
	db	#EF,#EF,#EF,#EF,#EF,#EF,#6F,#6F,#6F,#6F,#00,#00,#00,#00,#00,#00
	db	#EF,#EF,#6F,#6F,#6F,#6F,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#6F,#6F,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
*/	
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#EF,#EF,#EF,#EF,#EF,#EF
	db	#00,#00,#00,#00,#00,#00,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF
	db	#00,#00,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF
	db	#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#6F,#6F
	db	#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#EF,#6F,#6F,#6F,#6F,#6F,#6F
	db	#CF,#CF,#EF,#EF,#EF,#EF,#6F,#6F,#6F,#6F,#6F,#6F,#6F,#6F,#6F,#6F
	db	#CF,#CF,#6F,#6F,#6F,#6F,#6F,#6F,#6F,#6F,#6F,#6F,#6F,#6F,#00,#00
	db	#6F,#6F,#6F,#6F,#6F,#6F,#6F,#6F,#6F,#6F,#00,#00,#00,#00,#00,#00
	
	
right_1:
/*
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#F3,#F3,#F3,#F3
	db	#00,#00,#00,#00,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3
	db	#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#73,#73,#73,#73
	db	#F3,#F3,#F3,#F3,#73,#73,#73,#73,#73,#73,#73,#73,#00,#00,#00,#00
	db	#73,#73,#73,#73,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
*/
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#F3,#F3,#F3,#F3
	db	#00,#00,#00,#00,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3
	db	#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3
	db	#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3
	db	#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#F3,#73,#73,#73,#73
	db	#C3,#C3,#F3,#F3,#73,#73,#73,#73,#73,#73,#73,#73,#73,#73,#73,#73
	db	#C3,#C3,#73,#73,#73,#73,#73,#73,#73,#73,#73,#73,#73,#73,#73,#73
	db	#73,#73,#73,#73,#73,#73,#73,#73,#73,#73,#73,#73,#00,#00,#00,#00
	db	#73,#73,#73,#73,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00

right_2:
/*
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF
	db	#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF
	db	#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
*/
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF
	db	#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF
	db	#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF
	db	#CF,#CF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF
	db	#CF,#CF,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F
	db	#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F
	db	#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F,#7F
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00



right_3:
/*
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#0C,#0C,#0C,#0C,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#00,#00,#00,#00
	db	#8C,#8C,#8C,#8C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C
	db	#00,#00,#00,#00,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#0C,#0C,#0C,#0C
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#8C,#8C,#8C,#8C
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
*/
	db	#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#00,#00,#00,#00
	db	#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C
	db	#CC,#CC,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C
	db	#CC,#CC,#8C,#8C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C,#0C
	db	#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#0C,#0C,#0C,#0C
	db	#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C
	db	#00,#00,#00,#00,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C,#8C
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#8C,#8C,#8C,#8C
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00


right_4:
/*
	db	#10,#10,#10,#10,#10,#10,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#90,#90,#10,#10,#10,#10,#10,#10,#10,#10,#00,#00,#00,#00,#00,#00
	db	#00,#00,#90,#90,#90,#90,#10,#10,#10,#10,#10,#10,#10,#10,#00,#00
	db	#00,#00,#00,#00,#00,#00,#90,#90,#90,#10,#10,#10,#10,#10,#10,#10
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#90,#90,#90,#90,#10,#10,#10
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#90,#90,#90
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
*/
	db	#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#00,#00
	db	#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10
	db	#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10,#10
	db	#C0,#C0,#90,#90,#90,#90,#90,#90,#90,#10,#10,#10,#10,#10,#10,#10
	db	#C0,#C0,#90,#90,#90,#90,#90,#90,#90,#90,#90,#90,#90,#10,#10,#10
	db	#90,#90,#90,#90,#90,#90,#90,#90,#90,#90,#90,#90,#90,#90,#90,#90
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#90,#90,#90,#90,#90,#90,#90
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#90,#90,#90
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
	db	#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00

	
	ds	#c000-$
	
	
	
;page 2
	org		#8000
	incbin	"small_96x160.btvraw"
MEM_DATA:
	incbin	"mem_data.bin"
MEM_DATA_END:	
	ds		#c000-$
;end page 2	

;page 3
	org		#8000
slopes_data_init:	
	incbin	"slopes.dat"
slopes_data_init_end:	
	ds		#c000-$
;end page 3

	
	
	
	
	
			
		
