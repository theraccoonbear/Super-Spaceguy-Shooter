' venueart.bas -- the cantinas' picture files, written by tools/bake_venue_art: don't edit
'   d$ = VEN_File$("venue/piece")  the bytes of assets/cantina/<venue>/<piece>.png, "" for no such file
'   l$ = VEN_Files$                 every file, as " venue/piece venue/piece "

$EMBED:'assets/cantina/bar/closeup.png':'VENART1'
$EMBED:'assets/cantina/bar/closeupeyes.png':'VENART2'
$EMBED:'assets/cantina/bar/closeupmouth1.png':'VENART3'
$EMBED:'assets/cantina/oilspell/closeup.png':'VENART4'
$EMBED:'assets/cantina/oilspell/closeuplogo.png':'VENART5'
$EMBED:'assets/cantina/oilspell/closeupmouth1.png':'VENART6'
$EMBED:'assets/cantina/oilspell/closeuppatrons.png':'VENART7'
$EMBED:'assets/cantina/oilspell/mouth.png':'VENART8'

Function VEN_File$ (vfName As String)
    VEN_File$ = ""
    Select Case vfName
        Case "bar/closeup" : VEN_File$ = _Embedded$("VENART1")
        Case "bar/closeupeyes" : VEN_File$ = _Embedded$("VENART2")
        Case "bar/closeupmouth1" : VEN_File$ = _Embedded$("VENART3")
        Case "oilspell/closeup" : VEN_File$ = _Embedded$("VENART4")
        Case "oilspell/closeuplogo" : VEN_File$ = _Embedded$("VENART5")
        Case "oilspell/closeupmouth1" : VEN_File$ = _Embedded$("VENART6")
        Case "oilspell/closeuppatrons" : VEN_File$ = _Embedded$("VENART7")
        Case "oilspell/mouth" : VEN_File$ = _Embedded$("VENART8")
    End Select
End Function

Function VEN_Files$
    VEN_Files$ = " bar/closeup bar/closeupeyes bar/closeupmouth1 oilspell/closeup oilspell/closeuplogo oilspell/closeupmouth1 oilspell/closeuppatrons oilspell/mouth "
End Function
