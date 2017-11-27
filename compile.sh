#!/bin/bash

PLATFORM=`uname`
if [ $PLATFORM == "Linux" ]
then
	COMPILER="sjasm"
	echo "PLATFORM: Linux"
else
	COMPILER="./sjasm.exe"
fi

rm *.bin *.sym *.rom *.lst

$COMPILER -s mem_data.asm
$COMPILER -s pinball_msx2.asm
 
