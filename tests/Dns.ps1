# Pruebas aisladas. No se invocan los comandos de red de Windows.
$ErrorActionPreference='Stop'
$src=Get-Content (Join-Path $PSScriptRoot '..\PulsoRed.ps1') -Raw -Encoding UTF8
. ([scriptblock]::Create($src.Substring(0,$src.IndexOf('if($Prueba){')))) -SinMotor
$admin=$true
$anterior=$env:LOCALAPPDATA
$dirPrueba=Join-Path ([IO.Path]::GetTempPath()) ('PulsoRed-'+[guid]::NewGuid())
$env:LOCALAPPDATA=$dirPrueba
$script:d=[pscustomobject]@{Id='prueba';Nombre='Virtual';Auto=$true;IPs=@('192.0.2.1');Objeto='mock'}
function Estado-Dns($nic){$script:d}
function Preguntar($s){$script:resp}
function Consultar-Dns($ip,$dominio){if($script:fallar -and !$script:d.Auto){return -1};return 10}
function Set-DnsClientServerAddress {
 param($InputObject,[switch]$ResetServerAddresses,[string[]]$ServerAddresses,$ErrorAction)
 if($InputObject -ne 'mock'){throw 'Interfaz inesperada'}
 $script:d=[pscustomobject]@{Id='prueba';Nombre='Virtual';Auto=[bool]$ResetServerAddresses;IPs=$ServerAddresses;Objeto='mock'}
 if($ResetServerAddresses){$script:d.IPs=@('192.0.2.1')}
}
try{
 $script:resp='n'
 Cambiar-Dns $null $script:d '1'
 if(!$script:d.Auto){throw 'Cancelación fallida'}
 $script:resp='s'
 foreach($p in $perfiles){
  Cambiar-Dns $null $script:d $p.Id
  if(($script:d.IPs -join ',') -ne ($p.IPs -join ',')){throw 'Perfil incorrecto'}
 }
 Cambiar-Dns $null $script:d '6'
 if(!$script:d.Auto){throw 'Fallo de restauración'}
 $script:fallar=$true
 $recuperado=$false
 try{Cambiar-Dns $null $script:d '1'}catch{$recuperado=$_.Exception.Message -like '*restauró*'}
 if(!$recuperado -or !$script:d.Auto){throw 'Fallo de reversión'}
 foreach($v in @('256.0.0.1','0.0.0.0','224.1.2.3','host','::1')){
  $invalido=$false
  try{Validar-IPs @($v)}catch{$invalido=$true}
  if(!$invalido){throw "Aceptó $v"}
 }
 Write-Host 'OK: cancelación, perfiles, respaldo, reversión y validación.'
}finally{
 $env:LOCALAPPDATA=$anterior
 $sub=Join-Path $dirPrueba 'PulsoRed'
 $file=Join-Path $sub 'dns-prueba.json'
 if(Test-Path -LiteralPath $file){Remove-Item -LiteralPath $file}
 if(Test-Path -LiteralPath $sub){[IO.Directory]::Delete($sub,$false)}
 if(Test-Path -LiteralPath $dirPrueba){[IO.Directory]::Delete($dirPrueba,$false)}
}
