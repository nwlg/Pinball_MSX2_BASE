
		output	"mem_data.bin"
		
		org	#C000

		
		
		

BallX			ds		2		; Ball X coordinate
BallY			ds		2		; Ball Y coordinate
BallVX			ds		2		; Ball X velocity
BallVYlow		ds		1		; Ball Y velocity lowest byte
BallVY			ds		2		; Ball Y velocity



MB_Var			ds		2

Sin_Table		ds		256

		
hmmc_str:	;from CPU to VRAM
			DW  #0000,#0000                                     ;dx,dy
			DW  96,160           								;nx,ny
			DB  0,0,#F0			

spr_attribs:
		db	#20,#20,0,0
left_flipper1_spr_attrib:
		db	LeftFlipper1_Y,LeftFlipper1_X,#04,#00	
right_flipper1_spr_attrib:
		db	RightFlipper1_Y,RightFlipper1_X,#18,#00
		
		
		
LeftFlipper1_X		equ	#16
LeftFlipper1_Y		equ	#8A
RightFlipper1_X		equ	#32
RightFlipper1_Y		equ	#8A
;LeftFlipper2_X		equ	
;RightFlipper2_X	equ	
		
		
TableFlippers:	;number of plippers, x,y  ,x,y , .... x adds 128 if right flipper					;;;16x10	
				db	2,	LeftFlipper1_X,LeftFlipper1_Y	,RightFlipper1_X+128,RightFlipper1_Y
		
		
keypressed		db	0
LastKeysPressed	db	0
LeftPushed		db	0
RightPushed		db	0
LeftFlipper		db	0
RightFlipper	db	0

LeftFlipperSlopeTablePointer 	dw	#0000
RightFlipperSlopeTablePointer 	dw	#0000
currentFlipperSlopeTablePointer dw	#0000

TableData		dw		#0000
TableSlope		dw		#0000		
		
MB_BVX		dw		#0000
MB_BVY		dw		#0000	
MB_HackY	db		#00
MB_HackX	db		#00		
MB_HackPush	db		#00	
MB_HackDir	dw		#0000
MB_HackJump	dw		#0000	


BounceList:
	incbin	"bouncers.dat"
BounceListEnd:
BounceNum:	db	(BounceListEnd-BounceList)/4
