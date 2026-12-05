' Graphics window with device input: the game controller objects.
' Compile-only warm-up for the dev image (#442): never run. tools/container/warm/build.sh
' explains the set. Covers libqb_make_00000001.o.
Option _Explicit
Dim devs As Long
Screen _NewImage(64, 64, 32)
devs = _Devices
Print devs
