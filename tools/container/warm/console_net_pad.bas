' Console-only with sockets/HTTP and device input.
' Compile-only warm-up for the dev image (#442): never run. tools/container/warm/build.sh
' explains the set. Covers libqb_make_00110001.o.
Option _Explicit
$Console:Only
Dim h As Long, devs As Long
devs = _Devices
h = _OpenClient("TCP/IP:80:localhost")
If h Then Close #h
