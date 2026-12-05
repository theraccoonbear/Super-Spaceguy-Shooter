' Graphics window with audio: the miniaudio stack (parts/audio).
' Compile-only warm-up for the dev image (#442): never run. tools/container/warm/build.sh
' explains the set. Covers libqb_make_00000000.o.
Option _Explicit
Dim snd As Long
Screen _NewImage(64, 64, 32)
snd = _SndOpen("warm.wav")
If snd Then _SndPlay snd
