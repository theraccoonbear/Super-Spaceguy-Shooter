' asteroidshape.bas -- which of the AST_SHAPES asteroid shapes (#436) an asteroid is.
' The pick is derived from the spin rate the spawner already drew (dry, in [-1, 1)), so a shape costs
' no RNG_GAME draw and a seeded run keeps its layout. Needs AST_SHAPES from dims.bas.
' AST_HitR! is a rock's hit radius from its shape's extents and its scale.
' Local variable prefix: ash

Function AST_ShapeFor%(ashDry As Single)
    Dim ashK As Long
    ashK = Int((ashDry + 1) * 0.5 * 997)
    If ashK < 0 Then ashK = 0
    AST_ShapeFor% = ashK Mod AST_SHAPES
End Function

' The hit radius of a rock drawn at scale ashScl from a shape whose aabb half-extents are ashHX..:
' the mean half-extent, scaled. One sphere for collisions (ASTEROIDS_Update) and the rings'
' prediction (ICPT_Rock) alike, so they agree (#569). A sphere because rocks tumble: it fits the
' shape's size whatever its turn, between its short and long axes (the shard is the only long one).
Function AST_HitR! (ashHX As Single, ashHY As Single, ashHZ As Single, ashScl As Single)
    AST_HitR! = ashScl * (ashHX + ashHY + ashHZ) / 3
End Function
