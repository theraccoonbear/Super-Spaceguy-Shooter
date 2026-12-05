' Graphics window with the image codecs (parts/video/image) and device input.
' Compile-only warm-up for the dev image (#442): never run. tools/container/warm/build.sh
' explains the set. Covers libqb_make_01000001.o.
Option _Explicit
Dim img As Long, devs As Long
Screen _NewImage(64, 64, 32)
devs = _Devices
img = _LoadImage("warm.png", 32)
If img < -1 Then _FreeImage img
