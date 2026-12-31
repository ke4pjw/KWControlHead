# Turn sharp photos of the TM-D700 head (from shots.ps1, same camera position) into its exact LCD dots.
# All photos given are fitted together. The start point below is for the bench setup; after moving the
# camera, give the photo position (x,y) of a known dot and its column,row in the Fit() call.
param([string[]]$F,[string]$OutDir)
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition ([IO.File]::ReadAllText("$PSScriptRoot\Lcd.cs"))
$F | % { [Lcd]::Load($_) }; [Lcd]::Fit(925.07,203.39,170,28); for($i=0;$i -lt $F.Count;$i++){ "$([Lcd]::nm[$i]) doubtful $([Lcd]::Save($i,"$OutDir\$([Lcd]::nm[$i])_lcd.png",6))" }
