# Jalankan dari folder hasil ekstraksi artefak. Jangan taruh kunci dalam repo.
[CmdletBinding()]
param(
  [string]$KeyStore = (Join-Path $env:USERPROFILE 'KunciKasirUMKM\upload-keystore.jks'),
  [string]$SdkPath = $env:ANDROID_HOME,
  [string]$Alias = 'upload'
)
$ErrorActionPreference = 'Stop'
if (!$SdkPath) { $SdkPath = Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
$tools = Get-ChildItem -LiteralPath (Join-Path $SdkPath 'build-tools') -Directory |
  Where-Object { $_.Name -match '^\d+\.\d+\.\d+$' -and (Test-Path (Join-Path $_.FullName 'apksigner.bat')) } |
  Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
if (!$tools) { throw 'Pasang Android SDK Build-Tools dari Android Studio.' }
$signer = Join-Path $tools.FullName 'apksigner.bat'
$aapt = Join-Path $tools.FullName 'aapt.exe'
$align = Join-Path $tools.FullName 'zipalign.exe'
$apk = Join-Path $PSScriptRoot 'BAKSO-LEN-POS-unsigned.apk'
$out = Join-Path $PSScriptRoot 'BAKSO-LEN-POS.apk'
if (Test-Path -LiteralPath $out) { throw 'Pindahkan APK lama terlebih dahulu agar tidak tertimpa.' }
$expected = ((Get-Content -LiteralPath (Join-Path $PSScriptRoot 'SHA256SUMS') -First 1) -split '\s+')[0]
if ((Get-FileHash -Algorithm SHA256 -LiteralPath $apk).Hash -ne $expected) { throw 'Checksum APK tidak cocok.' }
function Test-KasirOffline([string]$Path) {
  $info = & $aapt dump badging $Path
  if ($LASTEXITCODE -ne 0 -or !($info -match "^package: name='id\.linggauai\.kasirumkm' versionCode='16' versionName='1\.5\.0'") -or
      !($info -match "^application-label:'BAKSO LEN POS'$")) { throw 'Identitas atau versi APK salah.' }
  $permissions = & $aapt dump permissions $Path
  if ($LASTEXITCODE -ne 0 -or !($permissions -match 'android\.permission\.BLUETOOTH') -or
      ($permissions -match 'android\.permission\.(INTERNET|ACCESS_NETWORK_STATE)')) { throw 'Pemeriksaan izin APK gagal.' }
}
Test-KasirOffline $apk
& $align -c -P 16 4 $apk
if ($LASTEXITCODE -ne 0) { throw 'Periksa keselarasan APK atau perbarui Android SDK Build-Tools.' }
if (!(Test-Path -LiteralPath $KeyStore -PathType Leaf)) {
  throw 'Kunci penandatanganan lama tidak ditemukan. Periksa lokasinya. Jangan buat kunci pengganti.'
}
# Masukkan sandi hanya saat diminta langsung oleh apksigner.
$tmp = Join-Path $PSScriptRoot ("verifikasi-" + [guid]::NewGuid().ToString() + ".apk")
try {
  & $signer sign --ks $KeyStore --ks-key-alias $Alias --v4-signing-enabled false --out $tmp $apk
  if ($LASTEXITCODE -ne 0) { throw 'Penandatanganan gagal.' }
  & $signer verify --verbose --print-certs $tmp
  if ($LASTEXITCODE -ne 0) { throw 'Tanda tangan tidak valid.' }
  Test-KasirOffline $tmp
  & $align -c -P 16 4 $tmp
  if ($LASTEXITCODE -ne 0) { throw 'Keselarasan APK bertanda tangan tidak valid.' }
  Move-Item -LiteralPath $tmp -Destination $out
  Get-FileHash -Algorithm SHA256 -LiteralPath $out
  Write-Host "APK sudah ditandatangani dan diverifikasi di $out"
  Write-Host 'Simpan salinan kunci di tempat aman dan kata sandi secara terpisah.'
} finally {
  if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp }
}
