<#
.SYNOPSIS
Writes a raw disk image to a removable card or USB disk on Windows, after
checking that the disk is the one meant for it.

.DESCRIPTION
Run it elevated (sudo). It refuses the disk unless its bus is USB, SD or
MMC, it is neither a boot nor a system disk, it is no larger than -MaxGB,
and its name contains -Model. It clears the disk, writes everything after
the first MiB with dd for Windows (choco install dd), then the first MiB,
so Windows mounts none of the new partitions while the rest is written.
With -Verify it reads the image's length back and compares SHA-256 hashes.

.EXAMPLE
sudo pwsh -File write-image.ps1 -Image board.img -Disk 2 -Model "SD/MMC"
#>
param(
  [Parameter(Mandatory)] [string] $Image,
  [Parameter(Mandatory)] [int] $Disk,
  # Part of the disk's FriendlyName (Get-Disk), so the caller has to name it.
  [Parameter(Mandatory)] [string] $Model,
  [int] $MaxGB = 256,
  [switch] $Verify
)
$ErrorActionPreference = 'Stop'

$dd = (Get-Command dd.exe -All | Where-Object Source -NotLike '*\Git\*' | Select-Object -First 1).Source
if (-not $dd) { throw 'dd for Windows not found (choco install dd)' }
$img = Get-Item $Image
if ($img.Extension -in '.xz', '.gz', '.zst', '.zip') { throw "$($img.Name) is compressed; decompress it first" }
if ($img.Length % 512) { throw "$($img.Name) is not a whole number of 512-byte sectors" }

$d = Get-Disk -Number $Disk
$why = @()
if ($d.BusType -notin 'USB', 'SD', 'MMC') { $why += "bus is $($d.BusType)" }
if ($d.IsBoot -or $d.IsSystem) { $why += 'it is a boot or system disk' }
if ($d.Size -gt $MaxGB * 1GB) { $why += "it is larger than $MaxGB GB" }
if ($d.FriendlyName -notlike "*$Model*") { $why += "its name '$($d.FriendlyName)' lacks '$Model'" }
if ($d.Size -lt $img.Length) { $why += 'the image is larger than the disk' }
if ($why) { throw "refusing disk ${Disk}: $($why -join '; ')" }
Write-Host "disk ${Disk}: $($d.FriendlyName), $($d.BusType), $([math]::Round($d.Size / 1GB, 1)) GB"

$dev = "\\?\Device\Harddisk$Disk\Partition0"
$mib = [math]::Ceiling($img.Length / 1MB)

Clear-Disk -Number $Disk -RemoveData -RemoveOEM -Confirm:$false
& $dd "if=$($img.FullName)" "of=$dev" bs=1M skip=1 seek=1 --progress
if ($LASTEXITCODE) { throw "dd failed writing the body ($LASTEXITCODE)" }
& $dd "if=$($img.FullName)" "of=$dev" bs=1M count=1
if ($LASTEXITCODE) { throw "dd failed writing the first MiB ($LASTEXITCODE)" }
Update-Disk -Number $Disk

if ($Verify) {
  $back = Join-Path $env:TEMP "write-image-$Disk.img"
  & $dd "if=$dev" "of=$back" bs=1M "count=$mib"
  $a = (Get-FileHash $img.FullName).Hash
  $f = [IO.File]::Open($back, 'Open', 'ReadWrite')
  $f.SetLength($img.Length)
  # Windows moves a GPT's backup to the end of the disk, which rewrites the
  # primary header's CRC (bytes 16-19), backup LBA (32-39) and last usable
  # LBA (48-55). Accept exactly that: put the image's header back if nothing
  # else in it differs.
  $mine = [byte[]]::new(92); $theirs = [byte[]]::new(92)
  $i = [IO.File]::OpenRead($img.FullName); $i.Position = 512; [void]$i.Read($mine, 0, 92); $i.Close()
  $f.Position = 512; [void]$f.Read($theirs, 0, 92)
  $same = $true
  for ($k = 0; $k -lt 92; $k++) {
    if (($k -ge 16 -and $k -lt 20) -or ($k -ge 32 -and $k -lt 40) -or ($k -ge 48 -and $k -lt 56)) { continue }
    if ($mine[$k] -ne $theirs[$k]) { $same = $false }
  }
  if ($same -and [Text.Encoding]::ASCII.GetString($mine, 0, 8) -eq 'EFI PART') { $f.Position = 512; $f.Write($mine, 0, 92) }
  $f.Close()
  $b = (Get-FileHash $back).Hash
  Remove-Item $back
  if ($a -ne $b) { throw "read-back differs: image $a, disk $b" }
  Write-Host "verified: $a"
}
Write-Host "done: $($img.Name) on disk $Disk"
