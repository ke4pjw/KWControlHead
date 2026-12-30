# Turn the last DUMP in a p2remote.ps1 log (TMD700_Head_Top) into a PNG.
param([string]$Log,[string]$Out)
Add-Type -AssemblyName System.Drawing
$fs=New-Object IO.FileStream($Log,'Open','Read','ReadWrite'); $t=(New-Object IO.StreamReader($fs)).ReadToEnd(); $fs.Close()
$e=$t.LastIndexOf('FB END'); $b=$t.LastIndexOf('CMD DUMP',$e); if($b -lt 0){$b=0}
$bmp=New-Object Drawing.Bitmap 480,320,([Drawing.Imaging.PixelFormat]::Format1bppIndexed); $pal=$bmp.Palette; $pal.Entries[0]=[Drawing.Color]::FromArgb(255,170,0); $pal.Entries[1]=[Drawing.Color]::FromArgb(30,20,0); $bmp.Palette=$pal
$n=0
foreach($m in [regex]::Matches($t.Substring($b,$e-$b),'FB (\d+) ([0-9A-F]{120})')){ $y=[int]$m.Groups[1].Value; $h=$m.Groups[2].Value; $r=New-Object byte[] 60; for($i=0;$i -lt 60;$i++){$r[$i]=[Convert]::ToByte($h.Substring($i*2,2),16)}
 $d=$bmp.LockBits((New-Object Drawing.Rectangle 0,$y,480,1),'WriteOnly','Format1bppIndexed'); [Runtime.InteropServices.Marshal]::Copy($r,0,$d.Scan0,60); $bmp.UnlockBits($d); $n++ }
$want=[int][regex]::Match($t.Substring($e),"FB END (\d+)").Groups[1].Value; $bmp.Save($Out,[Drawing.Imaging.ImageFormat]::Png); if($n -ne $want){"LOST ROWS: $n of $want"}else{"$n rows ok"}
