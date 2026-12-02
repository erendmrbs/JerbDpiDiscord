# Jerb-DpiDiscord: release zip dosyasını ve release notlarını hazırlar.
# Kullanım (depo klasöründe): powershell -ExecutionPolicy Bypass -File .github\derle.ps1
# Çıktı: cikti\JerbDpiDiscord.zip, cikti\SHA256SUMS.txt, cikti\Release-notlari.md

$ErrorActionPreference = 'Stop'
$kok   = Split-Path $PSScriptRoot -Parent
$cikti = Join-Path $kok 'cikti'
$paket = Join-Path $cikti 'JerbDpiDiscord'
$betik = Join-Path $kok 'byedpi\discord.ps1'

# 1) discord.ps1 kontrolleri: tek BOM olmalı (çift BOM PowerShell'de ilk satırı bozuyor)
$bayt = [System.IO.File]::ReadAllBytes($betik)
$bom  = $bayt.Length -ge 3 -and $bayt[0] -eq 0xEF -and $bayt[1] -eq 0xBB -and $bayt[2] -eq 0xBF
$cift = $bayt.Length -ge 6 -and $bom -and $bayt[3] -eq 0xEF -and $bayt[4] -eq 0xBB -and $bayt[5] -eq 0xBF
if (-not $bom) { throw 'HATA: byedpi\discord.ps1 UTF-8 BOM ile kaydedilmemiş (Türkçe karakterler bozulur).' }
if ($cift)     { throw 'HATA: byedpi\discord.ps1 başında çift BOM var.' }

# Sözdizimi kontrolü
$hatalar = $null
[System.Management.Automation.Language.Parser]::ParseFile($betik, [ref]$null, [ref]$hatalar) | Out-Null
if ($hatalar.Count -gt 0) {
    $hatalar | ForEach-Object { Write-Host "  satır $($_.Extent.StartLineNumber): $($_.Message)" -ForegroundColor Red }
    throw 'HATA: byedpi\discord.ps1 sözdizimi hatası içeriyor.'
}

# Sürüm numarası
$surum = (Select-String -Path $betik -Pattern "^\`$SURUM = '([^']+)'" | Select-Object -First 1).Matches[0].Groups[1].Value
if (-not $surum) { throw 'HATA: discord.ps1 içinde $SURUM bulunamadı.' }
Write-Host "Sürüm: v$surum"

# 2) Paket klasörünü hazırla (kullanıcıya özel ayar dosyaları hariç)
if (Test-Path $cikti) { Remove-Item $cikti -Recurse -Force }
New-Item -ItemType Directory -Path $paket -Force | Out-Null
Copy-Item (Join-Path $kok 'byedpi')     $paket -Recurse
Copy-Item (Join-Path $kok 'goodbyedpi') $paket -Recurse
foreach ($d in 'Baslat.bat', 'LICENSE', 'README.md', 'README.en.md') { Copy-Item (Join-Path $kok $d) $paket }
foreach ($d in 'byedpi_ayar.txt', 'goodbyedpi_ayar.txt', 'goodbyedpi_modu.txt', 'sessiz_mod.txt',
               'dns_sorma.txt', 'dis_goodbyedpi_kapat.txt', 'baslatici.log') {
    Remove-Item (Join-Path $paket "byedpi\$d") -Force -ErrorAction SilentlyContinue
}

# 3) Zip
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = Join-Path $cikti 'JerbDpiDiscord.zip'
[System.IO.Compression.ZipFile]::CreateFromDirectory($paket, $zip, [System.IO.Compression.CompressionLevel]::Optimal, $true)

# 4) SHA-256
$ozet = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
$satir = "$ozet  JerbDpiDiscord.zip"
Set-Content -Path (Join-Path $cikti 'SHA256SUMS.txt') -Value $satir -Encoding ASCII

# 5) Release notları
$sablon = Get-Content (Join-Path $PSScriptRoot 'release-notlari.md') -Raw -Encoding UTF8
$notlar = $sablon.Replace('{{SURUM}}', $surum).Replace('{{SHA256}}', $satir)
[System.IO.File]::WriteAllText((Join-Path $cikti 'Release-notlari.md'), $notlar, (New-Object System.Text.UTF8Encoding($false)))

Write-Host "Hazır:"
Write-Host "  $zip"
Write-Host "  $satir"
Write-Host "  $(Join-Path $cikti 'Release-notlari.md')"
