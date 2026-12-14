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
 if(@($perfiles.Id|Select-Object -Unique).Count -ne 7){throw 'Perfiles duplicados o faltantes'}
 $actual=[pscustomobject]@{Id='—';Nombre='Actual';IPs=@('192.0.2.1')}
 $opciones=@($actual,$perfiles[0],$perfiles[1])
 $muestras=@{'192.0.2.1'=@(20,20,20,20,20);'1.1.1.1'=@(5,5,5,5,5);'1.0.0.1'=@(5,5,5,5,-1);'8.8.8.8'=@(19,19,19,19,19);'8.8.4.4'=@(19,19,19,19,19)}
 function Ganador { (Elegir-Dns @(Puntuar-Dns $opciones $muestras 5)).Id }
 if((Ganador) -ne '—'){throw 'Debería conservar el actual si hay empate técnico o fallos'}
 $muestras['1.0.0.1']=@(5,5,5,5,5)
 if((Ganador) -ne '1'){throw 'No seleccionó el proveedor rápido'}
 $muestras['1.0.0.1']=@(5,5,5,200,200)
 if((Ganador) -ne '—'){throw 'No penalizó la inestabilidad del secundario'}
 foreach($clave in @($muestras.Keys)){$muestras[$clave]=@(-1,-1,-1,-1,-1)}
 if(Ganador){throw 'No debería recomendar sin respuestas'}
 function Find-NetRoute {param($RemoteIPAddress,$ErrorAction) [pscustomobject]@{InterfaceIndex=8}}
 if(Ruta-Dns '1.1.1.1' ([pscustomobject]@{Indice=9;Wifi=$true})){throw 'Se aceptó una ruta de otra placa'}
 if(!(Ruta-Dns '1.1.1.1' ([pscustomobject]@{Indice=8;Wifi=$true}))){throw 'Se rechazó la ruta correcta'}
 Write-Host 'OK: selección de red, estabilidad, desempate y fallos.'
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
