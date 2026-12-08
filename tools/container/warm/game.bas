' The game's set: graphics, image codecs, sockets/HTTP, device input and audio.
' Compile-only warm-up for the dev image (#442): never run. tools/container/warm/build.sh
' explains the set. Covers libqb_make_01010001.o.
Option _Explicit
Dim img As Long, devs As Long, h As Long, snd As Long
Screen _NewImage(64, 64, 32)
devs = _Devices
img = _LoadImage("warm.png", 32)
If img < -1 Then _FreeImage img
h = _OpenClient("TCP/IP:80:localhost")
If h Then Close #h
snd = _SndOpen("warm.wav")
If snd Then _SndPlay snd
