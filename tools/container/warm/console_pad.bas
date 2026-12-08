' Console-only with device input.
' Compile-only warm-up for the dev image (#442): never run. tools/container/warm/build.sh
' explains the set. Covers libqb_make_00100001.o.
Option _Explicit
$Console:Only
Dim devs As Long
devs = _Devices
Print devs
