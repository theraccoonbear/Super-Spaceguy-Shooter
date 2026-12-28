' venueart.bas -- the cantinas' picture files, written by tools/bake_venue_art: don't edit
'   d$ = VEN_File$("venue/piece")  the bytes of assets/cantina/<venue>/<piece>.png, "" for no such file
'   l$ = VEN_Files$                 every file, as " venue/piece venue/piece "

$EMBED:'assets/cantina/oilspell/mouth.png':'VENART1'

Function VEN_File$ (vfName As String)
    VEN_File$ = ""
    Select Case vfName
        Case "oilspell/mouth" : VEN_File$ = _Embedded$("VENART1")
    End Select
End Function

Function VEN_Files$
    VEN_Files$ = " oilspell/mouth "
End Function
