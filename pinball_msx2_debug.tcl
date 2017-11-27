proc update_overlay {} {
	
	osd configure pinball_ballX -text [format %X [peek16 0xC000]]
	osd configure pinball_ballY -text [format %X [peek16 0xC002]]
	osd configure pinball_ballSX -text [format %X [peek16 0xC004]]
	osd configure pinball_ballSY -text [format %X [peek16 0xC006]]


	after frame update_overlay

}


proc debug_pinball_msx2 {} {

	if {[osd exists pinball_scene]} {
		osd destroy pinball_scene
	}

	osd create text pinball_ballX -x 0 -y 0 -rgba 0xffffffff -size 10 -text "BallX"
	osd create text pinball_ballY -x 0 -y 32 -rgba 0xffffffff -size 10 -text "BallY"
	osd create text pinball_ballSX -x 64 -y 0 -rgba 0xffffffff -size 10 -text "BallSX"
	osd create text pinball_ballSY -x 64 -y 32 -rgba 0xffffffff -size 10 -text "BallSY"

	after frame update_overlay

}
