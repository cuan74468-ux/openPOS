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
  $permissions = & $aapt dump permissions $Path
  if ($LASTEXITCODE -ne 0 -or !($permissions -match 'android\.permission\.BLUETOOTH') -or
      ($permissions -match 'android\.permission\.(INTERNET|ACCESS_NETWORK_STATE)')) { throw 'Pemeriksaan izin APK gagal.' }
}
Test-KasirOffline $apk
& $align -c -P 16 4 $apk
if ($LASTEXITCODE -ne 0) { throw 'Periksa keselarasan APK atau perbarui Android SDK Build-Tools.' }
if (!(Test-Path -LiteralPath $KeyStore -PathType Leaf)) {
  if ($Alias -ne 'upload') { throw 'Keystore tidak ditemukan. Periksa lokasinya.' }
  Write-Host "Lokasi kunci baru: $KeyStore"
  if ((Read-Host 'Khusus instalasi pertama. Ketik BUAT untuk membuat kunci baru') -cne 'BUAT') { throw 'Dibatalkan. Untuk pembaruan, gunakan kunci lama.' }
  $null = New-Item -ItemType Directory -Force -Path (Split-Path -Parent $KeyStore)
  & keytool -genkeypair -v -storetype JKS -keystore $KeyStore -keyalg RSA -keysize 2048 -validity 10000 -alias upload
  if ($LASTEXITCODE -ne 0) { throw 'Pembuatan kunci gagal.' }
}
# Semua kata sandi diminta langsung oleh keytool/apksigner.
$tmp = Join-Path $PSScriptRoot ("verifikasi-" + [guid]::NewGuid().ToString() + ".apk")
try {
  & $signer sign --ks $KeyStore --ks-key-alias $Alias --v4-signing-enabled false --out $tmp $apk
  if ($LASTEXITCODE -ne 0) { throw 'Penandatanganan gagal.' }
  & $signer verify --verbose --print-certs $tmp
  if ($LASTEXITCODE -ne 0) { throw 'Tanda tangan tidak valid.' }
  Test-KasirOffline $tmp
  Move-Item -LiteralPath $tmp -Destination $out
  Get-FileHash -Algorithm SHA256 -LiteralPath $out
  Write-Host "APK sudah ditandatangani dan diverifikasi di $out"
  Write-Host 'Simpan salinan kunci di tempat aman dan kata sandi secara terpisah.'
} finally {
  if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp }
}
