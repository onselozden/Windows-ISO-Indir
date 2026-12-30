# Kendini güncellemeyi gerçek Windows'ta dener: sürümü düşürülmüş bir kopya, yerel sunucudaki asıl exe'ye kendini yükseltmeli
param([string]$Exe, [string]$Zip, [string]$Refs = "")
$ErrorActionPreference = 'Stop'
$csc = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$t = Join-Path $env:RUNNER_TEMP 'gnc'; Remove-Item $t -Recurse -Force -ErrorAction SilentlyContinue; New-Item "$t\src", "$t\srv", "$t\pr" -ItemType Directory | Out-Null
$yeni = [Reflection.AssemblyName]::GetAssemblyName((Resolve-Path $Exe)).Version
$u = New-Object Text.UTF8Encoding($true)
Get-ChildItem src\*.cs | ForEach-Object {
  $s = [IO.File]::ReadAllText($_.FullName)
  $s = $s -replace 'Version\("\d+\.\d+\.\d+\.\d+"\)', 'Version("0.1.0.0")' -replace 'Kok = "[^"]*"', 'Kok = "http://127.0.0.1:8099/"' -replace 'Arayuzde\(Goster\);', 'Arayuzde(delegate { Goster(); Uygula(); });'
  [IO.File]::WriteAllText("$t\src\$($_.Name)", $s, $u)
}
$r = @(); if ($Refs) { $r = $Refs.Split(',') | ForEach-Object { "/r:$_" } }
$ic = @(); if (Test-Path assets\logo.ico) { $ic = "/resource:assets\logo.ico,logo.ico" }
& $csc /nologo /target:winexe /codepage:65001 /win32manifest:assets\app.manifest "/resource:assets\logo96.png,logo96.png" $ic $r "/out:$t\pr\$(Split-Path $Exe -Leaf)" "$t\src\*.cs"
if ($LASTEXITCODE -ne 0) { exit 1 }
Copy-Item $Zip, surum.txt "$t\srv"
$srv = Start-Process python -ArgumentList '-m', 'http.server', '8099', '--bind', '127.0.0.1' -WorkingDirectory "$t\srv" -PassThru -WindowStyle Hidden
Start-Sleep 2
$h = "$t\pr\$(Split-Path $Exe -Leaf)"; $ad = [IO.Path]::GetFileNameWithoutExtension($h)
$ilk = Start-Process $h -WorkingDirectory "$t\pr" -PassThru
$tamam = $false
for ($i = 0; $i -lt 40; $i++) {
  Start-Sleep 1
  try { $v = [Reflection.AssemblyName]::GetAssemblyName($h).Version } catch { continue }
  $p = @(Get-Process $ad -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne $ilk.Id })
  if ($v -eq $yeni -and $ilk.HasExited -and $p.Count -eq 1 -and -not (Test-Path "$h.eski")) { $tamam = $true; Start-Sleep 3; if ($p[0].HasExited) { $tamam = $false }; break }
}
"Sonuç: dosya $v, beklenen $yeni, yeniden açıldı: $($p.Count), eski kapandı: $($ilk.HasExited), artık: $(Test-Path "$h.eski")"
Get-Process $ad -ErrorAction SilentlyContinue | Stop-Process -Force; Stop-Process $srv -Force
if (-not $tamam) { Get-ChildItem "$t\pr"; Write-Error 'Kendini güncelleme denemesi başarısız'; exit 1 }
exit 0
