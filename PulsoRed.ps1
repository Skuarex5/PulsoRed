param([switch]$Prueba,[switch]$SinMotor)
$ErrorActionPreference='Stop'
$admin=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$svc=$null
function Ancho {
 $w=try{$Host.UI.RawUI.WindowSize.Width}catch{0}
 if($w -lt 1){return 78}
 [math]::Min(84,[math]::Max(24,$w-2))
}
function Tramo($texto,$color='Gray'){Write-Host $texto -ForegroundColor $color -NoNewline}
function Titulo($s){Write-Host "  $s" -ForegroundColor Cyan}
function Aviso($s){Tramo '  !  ' Yellow; Write-Host $s -ForegroundColor Yellow}
function Preguntar($s){Tramo '  ›  ' Cyan; (Read-Host $s).Trim()}
function Linea($nombre,$color='Cyan'){
 Tramo "  $nombre  " $color
 Write-Host ('─'*[math]::Max(0,((Ancho)-4-$nombre.Length))) -ForegroundColor DarkGray
}
function Cabecera($vista){
 Write-Host ''
 if((Ancho) -ge 57){
  Tramo '      ╭╮      ' Cyan
  Tramo 'PULSO' White; Tramo 'RED' Cyan
  Write-Host ('  /  '+$vista) -ForegroundColor Gray
  Tramo '  ────╯╰╮╭──  ' Cyan
  Write-Host 'Red y ancho de banda' -ForegroundColor DarkGray
  Titulo '      ╰╯'
 }else{Titulo "PULSORED  /  $vista"}
}
function Atajo($id,$texto,$color='Cyan'){
 Tramo '  '
 Write-Host " $id " -ForegroundColor Black -BackgroundColor $color -NoNewline
 Write-Host "  $texto" -ForegroundColor White
}
function Inicio {
 Cabecera 'Panel principal'
 try{$null=Ruta}catch{Aviso $_.Exception.Message}
 $modo=if($admin){'Administrador'}else{'Consulta'}
 $motor=if($svc){'Windows + NetLimiter'}else{'Windows'}
 Tramo "  $modo" Green; Tramo "   ·   $motor" Gray
 if($svc -and !$svc.License.IsRegistered -and (Ancho) -ge 60){Tramo "   ·   Prueba: $($svc.License.DaysLeft) días" Yellow}
 Write-Host ''
 Write-Host ''
 Linea 'MONITOREO'
 Atajo 1 'Analizar conexión y latencia'
 Atajo 2 'Ver consumo por aplicación'
 Atajo 5 'Consultar reglas de tráfico'
 Write-Host ''
 Linea 'PRIORIDADES Y LÍMITES' Magenta
 if($svc){
  Atajo 3 'Crear grupo en NetLimiter' Magenta
  Atajo 4 'Retirar grupo de PulsoRed' Magenta
 }
 Atajo 6 'Priorizar o limitar subida en Windows' Magenta
 Atajo 7 'Retirar regla de Windows' Magenta
 Write-Host ''
 if(!$admin){Write-Host '  Para editar, abrí PowerShell como administrador.' -ForegroundColor Gray}
 Tramo '  0  Salir' Yellow; Write-Host ''
}
function Ruta {
 $ruta=Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' | Where-Object {$_.NextHop -ne '0.0.0.0' -and $_.State -ne 'Dead'} | Sort-Object {$_.RouteMetric+$_.InterfaceMetric} | Select-Object -First 1
 if(!$ruta){throw 'No hay puerta de enlace IPv4. Revisá la conexión.'}
 $nic=[Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()|Where-Object Name -eq $ruta.InterfaceAlias|Select-Object -First 1
 if(!$nic){throw 'No se encontró la placa activa.'}
 if((Ancho) -lt 61){Titulo ("{0}  ·  {1:N0} Mbps" -f $nic.Name,($nic.Speed/1e6))}else{Titulo ("{0}   /   enlace {1:N0} Mbps   /   router {2}" -f $nic.Name,($nic.Speed/1e6),$ruta.NextHop)}
 if($nic.NetworkInterfaceType -eq 'Wireless80211'){
 netsh.exe wlan show interfaces | Select-String 'Se.al\s+:|Signal\s+:|Canal\s+:|Channel\s+:'|ForEach-Object {Write-Host $_.Line}
 }
 @{nic=$nic;gw=$ruta.NextHop}
}
function Aplicaciones {
 if(!$svc){throw 'NetLimiter no está disponible.'}
 $l=$svc.CreateNodeLoader()
 try{
 $l.SelectAllNodes($true);$l.Load()
 $tabla=@{}
 foreach($n in $l.Applications.Nodes){
 $p=$n.FilePath
 if(!$p -or $p -notmatch '^[a-z]:\\.+\.exe$'){continue}
 if(!$tabla.ContainsKey($p)){$tabla[$p]=[pscustomobject]@{Ruta=$p;App=[IO.Path]::GetFileName($p);Baja=0.0;Sube=0.0}}
 $tabla[$p].Baja+=$n.TransferRate.In/125000.0
 $tabla[$p].Sube+=$n.TransferRate.Out/125000.0
 }
 $tabla.Values | Sort-Object @{Expression={$_.Sube+$_.Baja};Descending=$true},App
 }finally{$l.Dispose()}
}
function Tabla($apps){
 $apps=@($apps)
 $w=Ancho
 $bar=if($w -ge 67){14}else{0}
 $col=[math]::Max(9,($w-28-$bar))
 $max=($apps|ForEach-Object {$_.Baja+$_.Sube}|Measure-Object -Maximum).Maximum
 Linea 'TRÁFICO  /  Mbps'
 Tramo ('   #  '+'Programa'.PadRight($col)) Gray
 Tramo ('↓ Baja'.PadLeft(10)) Cyan
 Tramo ('↑ Sube'.PadLeft(10)) Magenta
 if($bar){Tramo '   Actividad' Gray}
 Write-Host ''
 for($i=0;$i -lt $apps.Count;$i++){
  $x=$apps[$i]; $nombre=$x.App
  if($nombre.Length -gt $col){$nombre=$nombre.Substring(0,$col-1)+'…'}
  Tramo (' {0,3}  ' -f ($i+1)) DarkGray
  Tramo $nombre.PadRight($col) White
  Tramo ('{0,10:N3}' -f $x.Baja) Cyan
  Tramo ('{0,10:N3}' -f $x.Sube) Magenta
  if($bar){
   $fill=if($max -gt 0){[int][math]::Ceiling(12*($x.Baja+$x.Sube)/$max)}else{0}
   Tramo ('   '+('■'*$fill)) Green
   Tramo ('·'*(12-$fill)) DarkGray
  }
  Write-Host ''
 }
 if(!$apps.Count){Aviso 'Todavía no hay aplicaciones con tráfico visible.'}
 if($bar){Write-Host '  Barras relativas al programa con más tráfico.' -ForegroundColor Gray}
}
function Monitor {
 $anterior=''
 do{
  $limite=[math]::Max(1,[math]::Min(15,($Host.UI.RawUI.WindowSize.Height-13)))
  $apps=@(Aplicaciones|Select-Object -First $limite)
  $layout="$($apps.Count)-$(Ancho)-$limite"
  if($layout -ne $anterior){Clear-Host;$anterior=$layout}
  else{try{[Console]::SetCursorPosition(0,0)}catch{Clear-Host}}
  Cabecera 'En vivo'
  Tabla $apps
  Write-Host ''
  Titulo 'Presioná cualquier tecla para volver'
  Start-Sleep -Milliseconds 1000
 }until([Console]::KeyAvailable)
 $null=[Console]::ReadKey($true)
}
function Medir([int]$n){
 Clear-Host
 Cabecera 'Diagnóstico'
 $net=Ruta
 $dest=@($net.gw,'1.1.1.1','8.8.8.8')
 $ping=foreach($h in $dest){New-Object Net.NetworkInformation.Ping}
 $old=$net.nic.GetIPv4Statistics()
 $timer=[Diagnostics.Stopwatch]::StartNew()
 $m=New-Object Collections.ArrayList
 $tot=@{}
 Write-Host ''
 Linea 'EN VIVO  /  ms y Mbps'
 $compacto=(Ancho) -lt 63
 if($compacto){Tramo ('{0,4}{1,6}{2,6}{3,6}{4,9}' -f 'N°','LAN','CF','G','↓ Baja') Cyan}else{
  Tramo (' {0,-7}{1,9}{2,13}{3,10}' -f 'Muestra','Router','Cloudflare','Google') Gray
  Tramo ('{0,11}' -f '↓ Baja') Cyan
 }
 Write-Host ('{0,9}' -f '↑ Sube') -ForegroundColor Magenta
 try{
 for($i=1;$i -le $n;$i++){
 $tasks=foreach($j in 0..2){$ping[$j].SendPingAsync($dest[$j],900)}
 $ms=foreach($t in $tasks){try{if($t.Result.Status -eq 'Success'){$t.Result.RoundtripTime}else{-1}}catch{-1}}
 if($svc -and ($i%3 -eq 1)){
 try{foreach($a in Aplicaciones){if(!$tot.ContainsKey($a.App)){$tot[$a.App]=0.0};$tot[$a.App]+=$a.Sube}}catch{Aviso 'Consumo por app temporalmente no disponible.'}
 }
 Start-Sleep -Milliseconds ([int][math]::Max(1,1000-$timer.ElapsedMilliseconds))
 $b=$net.nic.GetIPv4Statistics()
 $s=$timer.Elapsed.TotalSeconds;$timer.Restart()
 $down=[math]::Round(($b.BytesReceived-$old.BytesReceived)/125000/$s,3)
 $up=[math]::Round(($b.BytesSent-$old.BytesSent)/125000/$s,3)
 $old=$b
 $null=$m.Add([pscustomobject]@{Hora=(Get-Date -Format s);Router=$ms[0];Cloudflare=$ms[1];Google=$ms[2];BajaMbps=$down;SubeMbps=$up})
 if($compacto){Tramo (' {0,3}' -f $i) Gray}else{Tramo (' {0,3}/{1,-3}' -f $i,$n) Gray}
 foreach($j in 0..2){
  $val=$ms[$j];$tope=if($j){50}else{10}
  $color=if($val -lt 0){'Red'}elseif($val -gt $tope){'Yellow'}else{'Green'}
  $label=if($val -lt 0){'—'}else{[string]$val}
  if($compacto){Tramo $label.PadLeft(6) $color}else{Tramo $label.PadLeft(@(9,13,10)[$j]) $color}
 }
 if($compacto){Tramo ('{0,9:N2}' -f $down) Cyan}else{Tramo ('{0,11:N2}' -f $down) Cyan}
 Write-Host ('{0,9:N2}' -f $up) -ForegroundColor Magenta
 }
 }finally{foreach($p in $ping){$p.Dispose()}}
 Write-Host ''
 Linea 'RESUMEN  /  ms'
 if($compacto){Titulo 'Destino     Med   P95   Máx  Fallos'}else{Titulo 'Destino      Mediana     P95      Máx    Sin respuesta'}
 foreach($key in 'Router','Cloudflare','Google'){
 $v=@($m | ForEach-Object {$_.$key} | Where-Object {$_ -ge 0}|Sort-Object)
 if(!$v.Count){Aviso "$key sin respuestas";continue}
 $format=if($compacto){'  {0,-10} {1,4} {2,5} {3,5}'}else{'  {0,-12} {1,8} {2,7} {3,8}'}
 Tramo ($format -f $key,$v[[math]::Floor($v.Count/2)],$v[([math]::Ceiling($v.Count*.95)-1)],$v[-1]) White
 $color=if($v.Count -lt $n){'Yellow'}else{'Green'}
 $format=if($compacto){'{0,5}/{1}'}else{'{0,11}/{1}'}
 Write-Host ($format -f ($n-$v.Count),$n) -ForegroundColor $color
 }
 Write-Host ''
 Linea 'LECTURA DE LA RED' Magenta
 $local=@($m|Where-Object {$_.Router -lt 0 -or $_.Router -gt 10}).Count
 $ext=@($m|Where-Object {($_.Cloudflare -gt 50 -or $_.Cloudflare -lt 0) -and ($_.Google -gt 50 -or $_.Google -lt 0) -and $_.Router -in (0..10)})
 $busy=@($ext|Where-Object {$_.SubeMbps -ge 20 -or $_.BajaMbps -ge 300}).Count
 if($local){Aviso "$local muestras con demora local o sin respuesta. Revisá señal, cable y carga del router."}
 if($ext.Count){Aviso "$($ext.Count) picos o fallos simultáneos fuera de la red local. $busy coincidieron con tráfico alto de la PC."
 if($busy){Aviso 'Probá prioridad alta para tu aplicación principal y baja para las descargas.'}else{Aviso 'Antes de bajar los límites, revisá otros dispositivos y la conexión de tu proveedor.'}}
 if(!$local -and !$ext.Count){Titulo 'Sin picos simultáneos. Mantené los ajustes actuales.'}
 $top=$tot.GetEnumerator()|Sort-Object Value -Descending|Select-Object -First 1
 if($top.Value -gt 0){Titulo "Mayor subida acumulada: $($top.Key)"}
 if($Prueba -or (Preguntar '¿Guardar CSV en tu carpeta de usuario? [s/N]') -ne 's'){return}
 $out=Join-Path $HOME ('Informe-'+(Get-Date -Format yyyyMMdd-HHmmss)+'.csv')
 $m|Export-Csv $out -NoTypeInformation -UseCulture -Encoding UTF8
 Write-Host "  Guardado en $out"
}
function Reglas {
 foreach($f in $svc.Filters){
 foreach($r in $svc.Rules | Where-Object {$_.FilterId -eq $f.Id -and ($_.GetType().Name -in 'PriorityRule','LimitRule')}){
 $detalle=if($r.GetType().Name -eq 'PriorityRule'){"Prioridad $($r.Priority)"}else{"$($r.Dir) $($r.LimitSize/125000) Mbps"}
 [pscustomobject]@{Filtro=$f.Name;Regla=$detalle;Activa=$r.IsActive;Id=$r.Id}
 }
 }
}
function Permiso {
 if(!$svc){throw 'Usá las opciones 6 y 7 de Windows.'}
 if(!$admin){throw 'Ejecutá el mismo comando en Windows PowerShell como administrador.'}
 if($svc.License.IsExpired){throw 'La licencia venció. Usá las opciones 6 y 7.'}
}
function Limite($texto){
 $v=(Preguntar "$texto en Mbps (0 para omitir)").Replace(',','.')
 if($v -notmatch '^\d{1,5}(\.\d{1,3})?$' -or [double]$v -gt 10000){throw 'Ingresá de 0 a 10000 Mbps.'}
 return [double]$v
}
function Crear-Regla {
 Permiso
 $apps=@(Aplicaciones)
 Tabla $apps
 $sel=(Preguntar 'Elegí una o varias apps por número, separadas por coma') -split '\s*,\s*'
 $paths=@(foreach($i in ($sel|Select-Object -Unique)){
 if($i -notmatch '^[1-9]\d{0,3}$' -or [int]$i -gt $apps.Count){throw 'Número de app inválido.'}
 $apps[([int]$i-1)].Ruta
 })
 $own=@($svc.Filters|Where-Object Name -like 'PulsoRed-*')
 foreach($f in $own){foreach($fun in $f.Functions){foreach($v in $fun.Values){if($v.Path -in $paths){throw "Ya pertenece a $($f.Name). Retirá ese grupo antes de cambiarlo."}}}}
 $op=Preguntar '1 Alta    2 Normal    3 Baja    4 Solo límites    0 Cancelar'
 if($op -notin '1','2','3','4'){return}
 $prioridad=@{'1'='High';'2'='Normal';'3'='Low';'4'='None'}[$op]
 if($op -ne '4' -and !$svc.IsPriorityEnabled){throw 'Prioridades desactivadas en NetLimiter.'}
 $down=0;$up=0
 if($op -eq '4' -or (Preguntar '¿Agregar topes compartidos? [s/N]') -eq 's'){
 if(!$svc.IsLimiterEnabled){throw 'Limitador apagado en NetLimiter.'}
 $down=Limite 'Bajada';$up=Limite 'Subida'
 }
 if($op -eq '4' -and !$down -and !$up){return}
 $nombre='PulsoRed-'+[IO.Path]::GetFileNameWithoutExtension($paths[0])+'-'+(Get-Date -Format HHmmss)
 Titulo "$nombre   $prioridad   |   Baja $down   Sube $up Mbps   |   0 omite el tope"
 $paths|ForEach-Object {Write-Host "  $_"}
 Aviso 'Persistente en esta PC. Las reglas existentes de Windows y NetLimiter siguen vigentes.'
 Reglas | Where-Object Activa | Format-Table Filtro,Regla | Out-Host
 if((Preguntar '¿Aplicar este grupo? [s/N]') -ne 's'){return}
 $f=[NetLimiter.Service.Filter]::new($nombre)
 $ff=[NetLimiter.Service.FFPathEqual]::new($paths[0])
 foreach($p in $paths|Select-Object -Skip 1){$ff.Values.Add([NetLimiter.Service.AppPathFilterValue]::new($p))}
 $f.Functions.Add($ff)
 $rules=@()
 if($op -ne '4'){$rules+=[NetLimiter.Service.PriorityRule]::new([NetLimiter.Service.FlowPriority]$prioridad)}
 if($down){$rules+=[NetLimiter.Service.LimitRule]::new([NetLimiter.Service.RuleDir]::In,[uint32]($down*125000))}
 if($up){$rules+=[NetLimiter.Service.LimitRule]::new([NetLimiter.Service.RuleDir]::Out,[uint32]($up*125000))}
 $created=$svc.AddFilter($f)
 try{
 foreach($r in $rules){$r.IsEnabled=$true;$null=$svc.AddRule($created.Id,$r)}
 Start-Sleep -Milliseconds 450
 $ok=@($svc.Rules|Where-Object {$_.FilterId -eq $created.Id -and $_.IsActive})
 if($ok.Count -ne $rules.Count){throw 'NetLimiter no confirmó todas las reglas.'}
 Titulo 'Grupo activo. Podés retirarlo desde la opción 4.'
 }catch{$svc.RemoveFilterDeep($created);throw}
}
function Retirar {
 Permiso
 $list=@($svc.Filters|Where-Object Name -like 'PulsoRed-*')
 if(!$list.Count){Titulo 'Todavía no hay grupos creados por PulsoRed.';return}
 for($i=0;$i -lt $list.Count;$i++){Write-Host "  $($i+1)  $($list[$i].Name)"}
 $num=Preguntar 'Grupo a retirar, Enter cancela'
 if($num -notmatch '^[1-9]\d{0,3}$' -or [int]$num -gt $list.Count){return}
 $f=$list[([int]$num-1)]
 Reglas | Where-Object Filtro -eq $f.Name | Format-Table Filtro,Regla,Activa | Out-Host
 if((Preguntar "¿Eliminar $($f.Name) y sus reglas? [s/N]") -eq 's'){
 $svc.RemoveFilterDeep($f)
 Titulo 'Grupo retirado.'
 }
}
function Politica-Windows([switch]$Quitar){
 if(!$admin){throw 'Abrí Windows PowerShell como administrador y ejecutá el mismo comando.'}
 $actual=@(Get-NetQosPolicy)
 if($Quitar){
  $propias=@($actual|Where-Object Name -match '^PulsoRed-[a-f0-9]{32}$')
  if(!$propias.Count){Titulo 'Sin reglas de Windows creadas por PulsoRed.';return}
  for($i=0;$i -lt $propias.Count;$i++){Write-Host "  $($i+1)  $($propias[$i].AppPathName)"}
  $i=Preguntar 'Número a retirar (Enter cancela)'
  if($i -notmatch '^[1-9]\d{0,4}$' -or [int]$i -gt $propias.Count){return}
  $q=$propias[([int]$i-1)]
  if((Preguntar "¿Retirar la regla de $($q.AppPathName)? [s/N]") -eq 's'){
   Remove-NetQosPolicy -Name $q.Name -Confirm:$false
   if((Get-NetQosPolicy).Name -contains $q.Name){throw 'Windows aún muestra la regla.'}
   Titulo 'Regla retirada.'
  }
  return
 }
 $nombres=@(Get-Process|Where-Object {$_.Name -notin 'System','Idle','Registry','svchost' -and $_.Name -match '^[\p{L}\d ._()-]+$'}|Select-Object -ExpandProperty Name -Unique|Sort-Object)
 $busca=Preguntar 'Parte del nombre del programa (Enter muestra todos)'
 $lista=@($nombres|Where-Object {$_.IndexOf($busca,[StringComparison]::OrdinalIgnoreCase) -ge 0})
 if(!$lista.Count){Aviso 'No hay coincidencias.';return}
 for($i=0;$i -lt $lista.Count;$i++){Write-Host "  $($i+1)  $($lista[$i]).exe"}
 $i=Preguntar 'Número de programa (Enter cancela)'
 if($i -notmatch '^[1-9]\d{0,4}$' -or [int]$i -gt $lista.Count){return}
 $exe=$lista[([int]$i-1)]+'.exe'
 if($actual.AppPathName -contains $exe){throw "Ya existe una política para $exe. Revisá la opción 5."}
 Aviso 'DSCP marca tráfico saliente. Depende de que la red respete esas marcas.'
 $op=Preguntar '1 Alta (46)   2 Baja (8)   3 Solo tope de subida   0 Cancelar'
 if($op -notin '1','2','3'){return}
 $params=@{Name='PulsoRed-'+[guid]::NewGuid().ToString('N');AppPathNameMatchCondition=$exe}
 if($op -eq '3'){
  $mb=Limite 'Subida'
  if(!$mb){return}
  $params.ThrottleRateActionBitsPerSecond=[uint64]($mb*1000000)
  $accion="tope de subida de $mb Mbps"
 }else{
  $params.DSCPAction=if($op -eq '1'){46}else{8}
  $accion="DSCP $($params.DSCPAction)"
 }
 if((Preguntar "¿Aplicar $accion a todos los procesos $exe de esta PC de forma persistente? [s/N]") -ne 's'){return}
 $null=New-NetQosPolicy @params
 Get-NetQosPolicy -Name $params.Name | Format-List Name,AppPathName,ThrottleRate,DSCPValue | Out-Host
}
if(!$SinMotor -and (Test-Path 'C:\Program Files\Locktime Software\NetLimiter\NetLimiter.dll')){
 try{
$dir='C:\Program Files\Locktime Software\NetLimiter'
$a=[Reflection.Assembly]::LoadFrom("$dir\NetLimiter.dll")
$svc=New-Object NetLimiter.Service.NLClient
if(!('PulsoResolve' -as [type])){
Add-Type -TypeDefinition @"
using System;
using System.Reflection;
using System.IO;
public class PulsoResolve {
 public static void Init(){AppDomain.CurrentDomain.AssemblyResolve += (o,e) => {
 string name=new AssemblyName(e.Name).Name;
 if(name!=Path.GetFileName(name))return null;
 string path=Path.Combine(@"C:\Program Files\Locktime Software\NetLimiter",name+".dll");
 return File.Exists(path)?Assembly.LoadFrom(path):null;
 }; }
}
"@
[PulsoResolve]::Init()
}
$svc.Connect()

 }catch{$svc=$null;Aviso "Modo diagnóstico. $($_.Exception.GetBaseException().Message)"}
}
if($Prueba){
 if($svc){$apps=@(Aplicaciones);Tabla ($apps|Select-Object -First 4);Reglas|Format-Table Filtro,Regla,Activa}
 Medir 3
 return
}
while($true){
 try{
 Clear-Host
 Inicio
 $opcion=Preguntar 'Opción'
 switch($opcion){
 '6'{Clear-Host;Cabecera 'Prioridad de Windows';Politica-Windows}
 '7'{Clear-Host;Cabecera 'Retirar regla';Politica-Windows -Quitar}
 '0'{return}
 '1'{$n=Preguntar 'Segundos de análisis (5 a 900, Enter para 30)';if(!$n){$n=30};if($n -notmatch '^\d{1,3}$' -or [int]$n -lt 5 -or [int]$n -gt 900){throw 'Duración inválida.'};Medir ([int]$n)}
 '2'{if(!$svc){Start-Process -FilePath "$env:windir\System32\resmon.exe" -WindowStyle Normal;Titulo 'Abrí la pestaña Red del Monitor de recursos.'}else{Monitor;continue}}
 '3'{Clear-Host;Cabecera 'Nuevo grupo';Crear-Regla}
 '4'{Clear-Host;Cabecera 'Retirar grupo';Retirar}
 '5'{Clear-Host;Cabecera 'Reglas';if($svc){Reglas|Format-Table Filtro,Regla,Activa|Out-Host};Get-NetQosPolicy | Select-Object Name,AppPathName,@{n='Tope subida Mbps (0 sin límite)';e={$_.ThrottleRate/1e6}}|Format-Table|Out-Host}
 default{Aviso 'Elegí un número del menú.'}
 }
 }catch{Aviso $_.Exception.GetBaseException().Message}
 $null=Read-Host '  Enter para volver'
}
