' Console-only, no other dependencies.
' Compile-only warm-up for the dev image (#442): never run. tools/container/warm/build.sh
' explains the set. Covers libqb_make_00100000.o.
Option _Explicit
$Console:Only
Print "warm"
