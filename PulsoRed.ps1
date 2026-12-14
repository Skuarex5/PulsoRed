param([switch]$Prueba,[switch]$SinMotor)
$ErrorActionPreference='Stop'
$admin=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$svc=$null
function Titulo($s){Write-Host "  $s" -ForegroundColor Cyan}
function Aviso($s){Write-Host "  $s" -ForegroundColor Yellow}
function Preguntar($s){(Read-Host "  $s").Trim()}
function Ruta {
 $ruta=Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' | Where-Object {$_.NextHop -ne '0.0.0.0' -and $_.State -ne 'Dead'} | Sort-Object {$_.RouteMetric+$_.InterfaceMetric} | Select-Object -First 1
 if(!$ruta){throw 'No hay puerta de enlace IPv4. Revisá la conexión.'}
 $nic=[Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()|Where-Object Name -eq $ruta.InterfaceAlias|Select-Object -First 1
 if(!$nic){throw 'No se encontró la placa activa.'}
 Titulo ("{0}   /   enlace {1:N0} Mbps   /   router {2}" -f $nic.Name,($nic.Speed/1e6),$ruta.NextHop)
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
 Titulo '    PROGRAMA                               BAJA      SUBE   Mbps'
 for($i=0;$i -lt $apps.Count;$i++){
 $x=$apps[$i]
 Write-Host ('  {0,2}  {1,-34} {2,9:N3} {3,9:N3}' -f ($i+1),$x.App,$x.Baja,$x.Sube)
 }
}
function Medir([int]$n){
 $net=Ruta
 $dest=@($net.gw,'1.1.1.1','8.8.8.8')
 $ping=foreach($h in $dest){New-Object Net.NetworkInformation.Ping}
 $old=$net.nic.GetIPv4Statistics()
 $timer=[Diagnostics.Stopwatch]::StartNew()
 $m=New-Object Collections.ArrayList
 $tot=@{}
 Titulo '   Muestra    Router    Cloudflare    Google      Baja      Sube'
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
 $color=if($ms -contains -1 -or $ms[1] -gt 50 -or $ms[2] -gt 50){'Yellow'}else{'Gray'}
 Write-Host ('  {0,4}/{1,-4} {2,7} {3,12} {4,9} {5,10:N2} {6,9:N2}' -f $i,$n,$ms[0],$ms[1],$ms[2],$down,$up) -ForegroundColor $color
 }
 }finally{foreach($p in $ping){$p.Dispose()}}
 Titulo 'Latencia en ms   /   -1 indica que no se obtuvo respuesta'
 foreach($key in 'Router','Cloudflare','Google'){
 $v=@($m | ForEach-Object {$_.$key} | Where-Object {$_ -ge 0}|Sort-Object)
 if(!$v.Count){Aviso "$key sin respuestas";continue}
 Write-Host ('  {0,-11} mediana {1,4}   p95 {2,4}   máx {3,4}   sin respuesta {4}/{5}' -f $key,$v[[math]::Floor($v.Count/2)],$v[([math]::Ceiling($v.Count*.95)-1)],$v[-1],($n-$v.Count),$n)
 }
 $local=@($m|Where-Object {$_.Router -lt 0 -or $_.Router -gt 10}).Count
 $ext=@($m|Where-Object {($_.Cloudflare -gt 50 -or $_.Cloudflare -lt 0) -and ($_.Google -gt 50 -or $_.Google -lt 0) -and $_.Router -in (0..10)})
 $busy=@($ext|Where-Object {$_.SubeMbps -ge 20 -or $_.BajaMbps -ge 300}).Count
 if($local){Aviso "$local muestras con demora local o sin respuesta. Revisá señal, cable y carga del router."}
 if($ext.Count){Aviso "$($ext.Count) picos o fallos simultáneos fuera de la red local. $busy coincidieron con tráfico alto de la PC."
 if($busy){Aviso 'Probá prioridad alta para el juego y baja para las descargas.'}else{Aviso 'Antes de bajar los límites, revisá otros dispositivos y la conexión de Antel.'}}
 if(!$local -and !$ext.Count){Titulo 'Sin picos simultáneos destacados. Conservá los ajustes si el juego va bien.'}
 $top=$tot.GetEnumerator()|Sort-Object Value -Descending|Select-Object -First 1
 if($top.Value -gt 0){Titulo "Mayor subida acumulada en las muestras de apps: $($top.Key)"}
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
 Titulo 'PULSORED    /    Latencia y ancho de banda'
 Write-Host ''
 try{$null=Ruta}catch{Aviso $_.Exception.Message}
 if($svc){
 Titulo "NetLimiter   /   prioridades $($svc.IsPriorityEnabled)   /   límites $($svc.IsLimiterEnabled)"
 if(!$svc.License.IsRegistered){Aviso "Prueba de NetLimiter • $($svc.License.DaysLeft) días restantes"}
 }else{Aviso 'Modo Windows • usá 6 y 7 para administrar prioridades y subida.'}
 if(!$admin){Aviso 'Modo consulta. Para editar, iniciá PowerShell como administrador.'}
 Write-Host @'

  1   Analizar conexión · CSV opcional
  2   Ver consumo en vivo por programa
  3   NetLimiter · Elegir prioridades y límites
  4   NetLimiter · Retirar un grupo de PulsoRed
  5   Ver reglas de NetLimiter y Windows
  6   Windows · Priorizar o limitar subida por aplicación
  7   Windows · Retirar una regla de PulsoRed
  0   Salir

'@
 $opcion=Preguntar 'Opción'
 switch($opcion){
 '6'{Politica-Windows}
 '7'{Politica-Windows -Quitar}
 '0'{return}
 '1'{$n=Preguntar 'Segundos de análisis (5 a 900, Enter para 30)';if(!$n){$n=30};if($n -notmatch '^\d{1,3}$' -or [int]$n -lt 5 -or [int]$n -gt 900){throw 'Duración inválida.'};Medir ([int]$n)}
 '2'{if(!$svc){Start-Process -FilePath "$env:windir\System32\resmon.exe" -WindowStyle Normal;Titulo 'Abrí la pestaña Red del Monitor de recursos.'}else{do{Clear-Host;Titulo 'CONSUMO ACTUAL    /    pulsá una tecla para volver';$apps=@(Aplicaciones);Tabla ($apps|Select-Object -First 15);Start-Sleep -Seconds 1}until([Console]::KeyAvailable);$null=[Console]::ReadKey($true)}}
 '3'{Crear-Regla}
 '4'{Retirar}
 '5'{if($svc){Reglas|Format-Table Filtro,Regla,Activa|Out-Host};Get-NetQosPolicy | Select-Object Name,AppPathName,@{n='Tope subida Mbps (0 sin límite)';e={$_.ThrottleRate/1e6}}|Format-Table|Out-Host}
 }
 }catch{Aviso $_.Exception.GetBaseException().Message}
 $null=Read-Host '  Enter para volver'
}
