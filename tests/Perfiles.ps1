# Pruebas locales de PulsoRed 2.0 sin tocar la placa ni crear políticas reales.
$ErrorActionPreference='Stop'
$src=Get-Content (Join-Path $PSScriptRoot '..\PulsoRed.ps1') -Raw -Encoding UTF8
. ([scriptblock]::Create($src.Substring(0,$src.IndexOf('if($Prueba){')))) -SinMotor
$estado=@{Pct=100;Malas=0;Buenas=0}
foreach($v in 70,80,-1){$null=Paso-Adaptativo $estado $v 50 $false}
if($estado.Pct -ne 100){throw 'Cambió el tope sin carga'}
foreach($v in 70,80){$null=Paso-Adaptativo $estado $v 50 $true}
if($estado.Pct -ne 90){throw 'No se redujo ante congestión'}
1..20|ForEach-Object {$null=Paso-Adaptativo $estado 100 50 $true}
if($estado.Pct -ne 50){throw 'Falló el piso'}
1..4|ForEach-Object {$null=Paso-Adaptativo $estado 20 50 $true}
if($estado.Pct -ne 55){throw 'Falló recuperación gradual'}
1..50|ForEach-Object {$null=Paso-Adaptativo $estado 20 50 $false}
if($estado.Pct -ne 100){throw 'Falló el máximo'}
if((Canal-Sugerido @(1,2,6,7)) -ne 11){throw 'Canal inesperado'}
Registrar-Medicion @([pscustomobject]@{Cloudflare=-1},[pscustomobject]@{Cloudflare=10},[pscustomobject]@{Cloudflare=20}) 'Prueba'
if($sesion[0].FallosPct -ne 33.3 -or $sesion[0].Variacion -ne 10){throw 'Historial incorrecto'}
# Simular una salida anticipada tras instalar ambos grupos temporales.
$svc=[pscustomobject]@{IsPriorityEnabled=$true;IsLimiterEnabled=$true;Quitados=@();License=@{IsExpired=$false}}
$svc|Add-Member ScriptMethod RemoveFilterDeep {param($f) $this.Quitados+=$f.Name}
$admin=$true
function Aplicaciones {
 [pscustomobject]@{Ruta='C:\Prueba\Principal.exe';App='Principal.exe';Baja=0;Sube=0}
 [pscustomobject]@{Ruta='C:\Prueba\Fondo.exe';App='Fondo.exe';Baja=0;Sube=0}
}
function Nuevo-Temporal($paths,$tipo,$down,$up){
 if($tipo -eq 'Low' -and ($paths[0] -ne 'C:\Prueba\Fondo.exe' -or $down -ne 50 -or $up -ne 20)){throw 'Fondo incorrecto'}
 [pscustomobject]@{Name=$tipo}
}
$script:cola=[Collections.Queue]::new([string[]]@('1','2','50','20','10','s'))
function Preguntar($s){$script:cola.Dequeue()}
$perfilTest=(Get-Command Perfil).Definition.Replace('$grupos+=$bg','$grupos+=$bg;throw "fin simulado"')
try{& ([scriptblock]::Create($perfilTest)) '6'}catch{if($_.Exception.Message -ne 'fin simulado'){throw}}
if(($svc.Quitados -join ',') -ne 'Critical,Low'){throw 'Fallo de limpieza'}
Write-Host 'OK: adaptación, canales, historial y recuperación de perfiles.'

