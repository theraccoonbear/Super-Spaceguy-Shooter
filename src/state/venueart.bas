' venueart.bas -- the cantinas' picture files, written by tools/bake_venue_art: don't edit
'   d$ = VEN_File$("venue/piece")  the bytes of assets/cantina/<venue>/<piece>.png, "" for no such file
'   l$ = VEN_Files$                 every file, as " venue/piece venue/piece "

$EMBED:'assets/cantina/bar/closeup.png':'VENART1'
$EMBED:'assets/cantina/bar/closeupeyes.png':'VENART2'
$EMBED:'assets/cantina/bar/closeupmouth1.png':'VENART3'
$EMBED:'assets/cantina/bar/kitchen.png':'VENART4'
$EMBED:'assets/cantina/bar/kitchencook.png':'VENART5'
$EMBED:'assets/cantina/bar/kitcheneyes.png':'VENART6'
$EMBED:'assets/cantina/bar/kitchenmouth.png':'VENART7'
$EMBED:'assets/cantina/oilspell/closeup.png':'VENART8'
$EMBED:'assets/cantina/oilspell/closeuplogo.png':'VENART9'
$EMBED:'assets/cantina/oilspell/closeupmouth1.png':'VENART10'
$EMBED:'assets/cantina/oilspell/closeuppatrons.png':'VENART11'
$EMBED:'assets/cantina/oilspell/mouth.png':'VENART12'
$EMBED:'assets/cantina/sansan/closeup.png':'VENART13'
$EMBED:'assets/cantina/sansan/closeuplogo.png':'VENART14'
$EMBED:'assets/cantina/sansan/closeupmouth1.png':'VENART15'
$EMBED:'assets/cantina/sansan/closeupmouth2.png':'VENART16'
$EMBED:'assets/cantina/sansan/closeuppatrons.png':'VENART17'

Function VEN_File$ (vfName As String)
    VEN_File$ = ""
    Select Case vfName
        Case "bar/closeup" : VEN_File$ = _Embedded$("VENART1")
        Case "bar/closeupeyes" : VEN_File$ = _Embedded$("VENART2")
        Case "bar/closeupmouth1" : VEN_File$ = _Embedded$("VENART3")
        Case "bar/kitchen" : VEN_File$ = _Embedded$("VENART4")
        Case "bar/kitchencook" : VEN_File$ = _Embedded$("VENART5")
        Case "bar/kitcheneyes" : VEN_File$ = _Embedded$("VENART6")
        Case "bar/kitchenmouth" : VEN_File$ = _Embedded$("VENART7")
        Case "oilspell/closeup" : VEN_File$ = _Embedded$("VENART8")
        Case "oilspell/closeuplogo" : VEN_File$ = _Embedded$("VENART9")
        Case "oilspell/closeupmouth1" : VEN_File$ = _Embedded$("VENART10")
        Case "oilspell/closeuppatrons" : VEN_File$ = _Embedded$("VENART11")
        Case "oilspell/mouth" : VEN_File$ = _Embedded$("VENART12")
        Case "sansan/closeup" : VEN_File$ = _Embedded$("VENART13")
        Case "sansan/closeuplogo" : VEN_File$ = _Embedded$("VENART14")
        Case "sansan/closeupmouth1" : VEN_File$ = _Embedded$("VENART15")
        Case "sansan/closeupmouth2" : VEN_File$ = _Embedded$("VENART16")
        Case "sansan/closeuppatrons" : VEN_File$ = _Embedded$("VENART17")
    End Select
End Function

Function VEN_Files$
    VEN_Files$ = " bar/closeup bar/closeupeyes bar/closeupmouth1 bar/kitchen bar/kitchencook bar/kitcheneyes bar/kitchenmouth oilspell/closeup oilspell/closeuplogo oilspell/closeupmouth1 oilspell/closeuppatrons oilspell/mouth sansan/closeup sansan/closeuplogo sansan/closeupmouth1 sansan/closeupmouth2 sansan/closeuppatrons "
End Function
