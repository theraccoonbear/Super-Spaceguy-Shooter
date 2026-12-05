' Console-only with the image codecs.
' Compile-only warm-up for the dev image (#442): never run. tools/container/warm/build.sh
' explains the set. Covers libqb_make_01100000.o.
Option _Explicit
$Console:Only
Dim img As Long
img = _LoadImage("warm.png", 32)
If img < -1 Then _FreeImage img
