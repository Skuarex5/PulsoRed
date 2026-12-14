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
# Perfiles IPv4. El número del menú es estable aunque cambie el ranking.
$perfiles=@(
 [pscustomobject]@{Id='1';Nombre='Cloudflare';IPs=@('1.1.1.1','1.0.0.1');Nota='General'}
 [pscustomobject]@{Id='2';Nombre='Google';IPs=@('8.8.8.8','8.8.4.4');Nota='General'}
 [pscustomobject]@{Id='3';Nombre='Quad9';IPs=@('9.9.9.9','149.112.112.112');Nota='Bloqueo de amenazas'}
 [pscustomobject]@{Id='10';Nombre='OpenDNS';IPs=@('208.67.222.222','208.67.220.220');Nota='OpenDNS Home'}
 [pscustomobject]@{Id='11';Nombre='Control D';IPs=@('76.76.2.0','76.76.10.0');Nota='Sin filtros'}
 [pscustomobject]@{Id='12';Nombre='AdGuard';IPs=@('94.140.14.14','94.140.15.15');Nota='Anuncios y rastreo'}
 [pscustomobject]@{Id='13';Nombre='CleanBrowsing';IPs=@('185.228.168.9','185.228.169.9');Nota='Bloqueo de amenazas'}
)
function Estado-Dns($nic){
 $idx=$nic.GetIPProperties().GetIPv4Properties().Index
 $obj=Get-DnsClientServerAddress -InterfaceIndex $idx -AddressFamily IPv4
 if(!$obj -or $obj.InterfaceAlias -ne $nic.Name){throw 'La interfaz cambió. Volvé a abrir DNS.'}
 $guid=([guid]$nic.Id).ToString('B')
 $reg=Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$guid"
 $auto=[string]::IsNullOrWhiteSpace($reg.NameServer)
 [pscustomobject]@{Id=$guid;Indice=$idx;Wifi=($nic.NetworkInterfaceType -eq 'Wireless80211');Nombre=$nic.Name;Auto=$auto;IPs=@($obj.ServerAddresses|Where-Object {$_});Objeto=$obj}
}
function Describir-Dns($cfg){
 $modo=if($cfg.Auto){'Automático'}else{'Manual'}
 "$modo  ·  $($cfg.IPs -join '  /  ')"
}
function Consultar-Dns($ip,$dominio){
 $reloj=[Diagnostics.Stopwatch]::StartNew()
 try{
  $res=Resolve-DnsName -Name $dominio -Type A -Server $ip -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop
  $reloj.Stop()
  if($res|Where-Object {$_.IPAddress -and $_.Type -eq 'A'}){return [math]::Round($reloj.Elapsed.TotalMilliseconds,1)}
 }catch{}
 return -1
}
function Ruta-Dns($ip,$cfg){
 # Resolve-DnsName sigue la tabla de rutas de Windows.
 try{
  $ruta=@(Find-NetRoute -RemoteIPAddress $ip -ErrorAction Stop)
  return ($ruta.Count -gt 0 -and !($ruta|Where-Object InterfaceIndex -ne $cfg.Indice))
 }catch{return $false}
}
function Puntuar-Dns($opciones,$tiempos,$rondas){
 foreach($p in $opciones){
  $muestras=@(foreach($ip in $p.IPs){$tiempos[$ip]})
  $v=@($muestras|Where-Object {$_ -ge 0}|Sort-Object)
  $total=$rondas*$p.IPs.Count
  $med=$p90=$nota=[double]::MaxValue
  if($v.Count){
   $med=($v[[math]::Floor(($v.Count-1)/2)]+$v[[math]::Floor($v.Count/2)])/2
   $p90=$v[([math]::Ceiling($v.Count*.9)-1)]
   $nota=$med*0.7+$p90*0.3
  }
  [pscustomobject]@{Id=$p.Id;Nombre=$p.Nombre;Nota=$p.Nota;OK=$v.Count;Total=$total;Exito=$v.Count/$total;Mediana=$med;P90=$p90;Costo=$nota}
 }
}
function Elegir-Dns($orden){
 $mejor=$orden|Where-Object Exito -eq 1|Sort-Object Costo|Select-Object -First 1
 if(!$mejor){return}
 $actual=$orden|Where-Object Id -eq '—'
 if($actual -and $actual.Exito -eq 1 -and ($actual.Costo-$mejor.Costo) -le [math]::Max(3.0,$actual.Costo*0.1)){return $actual}
 return $mejor
}
function Comparar-Dns($cfg){
 $opciones=@($perfiles)
 if($cfg.IPs.Count){$opciones=@([pscustomobject]@{Id='—';Nombre='Actual';IPs=$cfg.IPs;Nota='Configuración actual'})+$opciones}
 $dominios='example.com.','www.microsoft.com.','github.com.','www.wikipedia.org.','www.mozilla.org.'
 $tiempos=@{}
 $lista=@($opciones | ForEach-Object {$_.IPs} | Select-Object -Unique)
 $tipo=if($cfg.Wifi){'Wi-Fi'}else{'IPv4'}
 Linea "PRUEBA DNS  /  $tipo  ·  $($cfg.Nombre)"
 Write-Host '  Cinco dominios por servidor. No se cambia la configuración.'
 foreach($ip in $lista){
  $tiempos[$ip]=@()
  if(!(Ruta-Dns $ip $cfg)){
   Aviso "Windows no enruta $ip por $($cfg.Nombre). Elegí la placa activa en 9."
   return
  }
 }
 $null=Consultar-Dns $lista[0] 'example.com.'
 $paso=0
 foreach($d in $dominios){
  $paso++
  Tramo "  $paso/5  " Cyan;Write-Host $d
  foreach($ip in ($lista|Get-Random -Count $lista.Count)){
   if(!(Ruta-Dns $ip $cfg)){Aviso 'Cambió la ruta durante la prueba. Repetí la comparación.';return}
   $tiempos[$ip]+=(Consultar-Dns $ip $d)
  }
 }
 $orden=@(Puntuar-Dns $opciones $tiempos $dominios.Count|Sort-Object @{Expression='Exito';Descending=$true},Costo)
 Linea 'DNS  /  TIEMPO EN MS'
 Write-Host '   #  Proveedor        OK   Mediana     P90'
 foreach($r in $orden){
  $val=if($r.OK){'{0,9:N1}{1,8:N1}' -f $r.Mediana,$r.P90}else{'   Sin respuesta'}
  $color=if($r.Exito -eq 1){'Green'}else{'Yellow'}
  Write-Host ('  {0,2}  {1,-14}{2,5}{3}' -f $r.Id,$r.Nombre,"$($r.OK)/$($r.Total)",$val) -ForegroundColor $color
 }
 $mejor=Elegir-Dns $orden
 if(!$mejor){Aviso 'Ningún perfil respondió a todo. Repetí antes de cambiar.'}
 elseif($mejor.Id -eq '—'){Titulo "Recomendación para $($cfg.Nombre): mantené tu DNS actual."}
 else{
  Titulo "Recomendado para $($cfg.Nombre): $($mejor.Nombre)  ·  opción $($mejor.Id)"
  Write-Host "  $($mejor.Nota). Para aplicarlo, elegí su número en el menú DNS."
 }
 Write-Host '  Se priorizan respuestas completas y luego mediana y P90.'
 Write-Host '  La caché influye. El DNS no mide la señal ni el ping de un juego.'
}
function Recomendar-Wifi {
 Clear-Host
 Cabecera 'DNS para Wi-Fi'
 $wifi=@([Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()|Where-Object {
  $_.NetworkInterfaceType -eq 'Wireless80211' -and $_.OperationalStatus -eq 'Up' -and $_.Supports([Net.NetworkInformation.NetworkInterfaceComponent]::IPv4)
 })
 if(!$wifi.Count){Aviso 'No hay Wi-Fi activo. Conectate a la red que querés medir o usá 8 → 7 para Ethernet.';return}
 $idx=0
 if($wifi.Count -gt 1){
  for($j=0;$j -lt $wifi.Count;$j++){Write-Host "  $($j+1)  $($wifi[$j].Name)"}
  $k=Preguntar 'Placa Wi-Fi (Enter cancela)'
  if($k -notmatch '^[1-9]\d{0,3}$' -or [int]$k -gt $wifi.Count){return}
  $idx=[int]$k-1
 }
 $cfg=Estado-Dns $wifi[$idx]
 Comparar-Dns $cfg
}
function Validar-IPs($valores){
 if(!$valores.Count){throw 'Falta una dirección IPv4.'}
 foreach($v in $valores){
  $ip=$null
  if($v -notmatch '^\d{1,3}(\.\d{1,3}){3}$' -or ![ipaddress]::TryParse($v,[ref]$ip) -or $ip.ToString() -ne $v -or $ip.GetAddressBytes()[0] -eq 0 -or $ip.GetAddressBytes()[0] -ge 224){throw "IPv4 inválida: $v"}
 }
 if(@($valores|Select-Object -Unique).Count -ne $valores.Count){throw 'Los servidores deben ser distintos.'}
}
function Aplicar-Dns($nic,$destino){
 $actual=Estado-Dns $nic
 if($destino.Id -ne $actual.Id){throw 'El respaldo pertenece a otra placa.'}
 if($destino.Auto){Set-DnsClientServerAddress -InputObject $actual.Objeto -ResetServerAddresses -ErrorAction Stop}
 else{
  Validar-IPs $destino.IPs
  Set-DnsClientServerAddress -InputObject $actual.Objeto -ServerAddresses ([string[]]$destino.IPs) -ErrorAction Stop
 }
 $nuevo=Estado-Dns $nic
 if($nuevo.Auto -ne $destino.Auto -or (!$destino.Auto -and ($nuevo.IPs -join ',') -ne ($destino.IPs -join ','))){throw 'Windows no confirmó el ajuste solicitado.'}
}
function Cambiar-Dns($nic,$cfg,$op){
 if(!$admin){throw 'Para cambiar DNS, ejecutá PowerShell como administrador.'}
 $archivo=Join-Path $env:LOCALAPPDATA ("PulsoRed\dns-"+$cfg.Id+'.json')
 $destino=[pscustomobject]@{Id=$cfg.Id;Auto=($op -eq '5');IPs=@()}
 switch($op){
  '4'{
   $dos=Preguntar 'DNS IPv4 principal y opcional secundario, separados por coma'
   $destino.IPs=@($dos -split '\s*,\s*')
   if($destino.IPs.Count -gt 2){throw 'Elegí hasta dos servidores.'}
  }
  '6'{
   if(!(Test-Path -LiteralPath $archivo)){throw 'Todavía no hay un respaldo de esta placa.'}
   $destino=Get-Content -LiteralPath $archivo -Raw -Encoding UTF8|ConvertFrom-Json
   if($destino.Id -ne $cfg.Id -or $destino.Auto -isnot [bool]){throw 'Respaldo inválido.'}
  }
  '5'{}
  default{
   $perfil=$perfiles|Where-Object Id -eq $op
   if(!$perfil){throw 'Perfil inexistente.'}
   $destino.IPs=$perfil.IPs
  }
 }
 if(!$destino.Auto){Validar-IPs $destino.IPs}
 Titulo "$($cfg.Nombre)  /  DNS IPv4"
 Write-Host "  Antes    $(Describir-Dns $cfg)"
 Write-Host "  Después  $(Describir-Dns $destino)"
 Aviso 'El proveedor elegido podrá recibir consultas DNS. Puede afectar nombres internos y VPN.'
 Write-Host '  Se conserva IPv6. El cambio de Windows persiste al salir.'
 if((Preguntar '¿Aplicar y verificar? [s/N]') -ne 's'){return}
 if($op -notin '5','6'){
  foreach($ip in $destino.IPs){
   if((Consultar-Dns $ip 'example.com.') -lt 0 -and (Consultar-Dns $ip 'www.microsoft.com.') -lt 0){throw "$ip no respondió. Se conserva la configuración."}
  }
 }
 $antes=Estado-Dns $nic
 if((Describir-Dns $antes) -ne (Describir-Dns $cfg)){throw 'La configuración cambió. Revisala de nuevo.'}
 if(!(Test-Path -LiteralPath $archivo)){
  $null=New-Item -ItemType Directory -Path (Split-Path $archivo) -Force
  $copia=[pscustomobject]@{Id=$cfg.Id;Auto=$cfg.Auto;IPs=$cfg.IPs}
  $copia|ConvertTo-Json|Out-File -LiteralPath $archivo -Encoding UTF8 -NoClobber
 }
 try{
  Aplicar-Dns $nic $destino
  $final=Estado-Dns $nic
  if($op -ne '6'){
   $ok=$false
   foreach($ip in $final.IPs){if((Consultar-Dns $ip 'example.com.') -ge 0 -or (Consultar-Dns $ip 'www.microsoft.com.') -ge 0){$ok=$true;break}}
   if(!$ok){throw 'No hubo resolución de prueba.'}
  }
 }catch{
  $motivo=$_.Exception.Message
  try{Aplicar-Dns $nic $antes}catch{throw "Falló la recuperación. Revisá DNS en Windows. Respaldo: $archivo"}
  throw "$motivo Se restauró el estado anterior."
 }
 Titulo "Configuración verificada · $(Describir-Dns $final)"
}
function Panel-Dns {
 try{$nic=(Ruta).nic}catch{
  $nic=[Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()|Where-Object {$_.NetworkInterfaceType -in 'Ethernet','Wireless80211' -and $_.Supports([Net.NetworkInformation.NetworkInterfaceComponent]::IPv4)}|Select-Object -First 1
  if(!$nic){throw 'No se encontró una interfaz IPv4.'}
 }
 while($true){
  Clear-Host
  Cabecera 'DNS'
  $cfg=Estado-Dns $nic
  Titulo "$($nic.Name)  ·  IPv4  ·  $(Describir-Dns $cfg)"
  $v6=(Get-DnsClientServerAddress -InterfaceIndex $cfg.Indice -AddressFamily IPv6).ServerAddresses
  if($v6){Write-Host "  IPv6 sin cambios  ·  $($v6 -join ' / ')"}
  Write-Host ''
  Linea 'ELEGÍ UN PROVEEDOR'
  foreach($p in $perfiles){
   $label=if((Ancho) -ge 74){'{0,-14} {1,-32} {2}' -f $p.Nombre,($p.IPs -join ' / '),$p.Nota}else{"$($p.Nombre) · $($p.Nota)"}
   Atajo $p.Id.PadLeft(2) $label
  }
  Atajo 4 'Ingresar servidores IPv4 propios'
  Atajo 5 'Volver a DNS automático (DHCP)'
  Atajo 6 'Restaurar el primer respaldo de esta placa' Yellow
  Write-Host ''
  Linea 'HERRAMIENTAS' Magenta
  Atajo 7 'Recomendar DNS para esta conexión' Magenta
  Atajo 8 'Vaciar la caché DNS de Windows' Magenta
  Atajo 9 'Elegir otra placa de red' Magenta
  Write-Host '  0  Volver'
  if(!$admin){Aviso 'Para editar, abrí PowerShell como administrador.'}
  $op=Preguntar 'Opción DNS'
  try{
   switch($op){
    '0'{return}
    '7'{Comparar-Dns $cfg}
    '8'{if((Preguntar '¿Vaciar la caché DNS de esta PC? [s/N]') -eq 's'){Clear-DnsClientCache;Titulo 'Caché vaciada.'}}
    '9'{
     $placas=@([Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()|Where-Object {$_.NetworkInterfaceType -ne 'Loopback' -and $_.Supports([Net.NetworkInformation.NetworkInterfaceComponent]::IPv4)})
     for($j=0;$j -lt $placas.Count;$j++){Write-Host "  $($j+1)  $($placas[$j].Name)  $($placas[$j].OperationalStatus)"}
     $k=Preguntar 'Placa (Enter cancela)'
     if($k -match '^[1-9]\d{0,3}$' -and [int]$k -le $placas.Count){$otra=$placas[([int]$k-1)];$null=Estado-Dns $otra;$nic=$otra}
    }
    default{if($op -in $perfiles.Id -or $op -in '4','5','6'){Cambiar-Dns $nic $cfg $op}else{Aviso 'Opción inválida.'}}
   }
  }catch{Aviso $_.Exception.GetBaseException().Message}
  $null=Read-Host '  Enter para seguir'
 }
}
function Prueba-Carga {
 Clear-Host
 Cabecera 'Latencia bajo carga'
 $red=Ruta
 Aviso 'Puede causar tirones. Evitá hacerla en partidas o llamadas.'
 Write-Host '  Cloudflare · 40 MB de descarga y 12 MB de subida de ceros, más cabeceras.'
 Write-Host '  El tráfico cuenta para tu plan. La prueba no cambia las reglas.'
 if((Preguntar '¿Empezar la prueba? [s/N]') -ne 's'){return}
 Add-Type -AssemblyName System.Net.Http
 $handler=[Net.Http.HttpClientHandler]::new()
 $handler.AllowAutoRedirect=$false
 $cliente=[Net.Http.HttpClient]::new($handler)
 $cliente.Timeout=[timespan]::FromSeconds(25)
 $p=[Net.NetworkInformation.Ping]::new()
 $base=$null
 try{
  foreach($fase in 'Reposo','Descarga','Subida'){
   Tramo ('  '+$fase.PadRight(11)) Cyan
   $datos=@();$total=0;$tareas=@();$fallos=0
   $reloj=[Diagnostics.Stopwatch]::StartNew()
   if($fase -ne 'Reposo'){
    $tareas=foreach($i in 1..2){
     if($fase -eq 'Descarga'){
      $cliente.GetAsync("https://speed.cloudflare.com/__down?bytes=20000000&test=$i")
     }else{
      $cliente.PostAsync('https://speed.cloudflare.com/__up',[Net.Http.ByteArrayContent]::new([byte[]]::new(6000000)))
     }
    }
   }
   do{
    try{$r=$p.Send('1.1.1.1',900);if($r.Status -eq 'Success'){$datos+=$r.RoundtripTime}else{$fallos++}}catch{$fallos++}
    Start-Sleep -Milliseconds 75
    $seguir=if($fase -eq 'Reposo'){$reloj.ElapsedMilliseconds -lt 2200}else{@($tareas|Where-Object {!$_.IsCompleted}).Count -gt 0}
   }while($seguir -and $reloj.Elapsed.TotalSeconds -lt 27)
   $reloj.Stop()
   foreach($t in $tareas){
    if($t.Status -ne 'RanToCompletion' -or !$t.Result.IsSuccessStatusCode){throw 'Cloudflare no completó la transferencia. Reintentá más tarde.'}
    try{
     if($fase -eq 'Descarga'){$total+=$t.Result.Content.ReadAsByteArrayAsync().Result.Length}else{$total+=6000000}
    }finally{$t.Result.Dispose()}
   }
   if($fase -eq 'Descarga' -and $total -ne 40000000){throw 'Descarga incompleta.'}
   if($total){$vel=$total*8/1e6/$reloj.Elapsed.TotalSeconds;Tramo ('{0,7:N1} Mbps   ' -f $vel) White}
   if(!$datos.Count){Aviso 'Sin respuestas ICMP. No se puede estimar la latencia.';if(!$total){return};continue}
   $media=($datos|Measure-Object -Average).Average
   if(!$total){$base=$media}
   $delta=$media-$base
   $color=if($delta -gt 30 -or $fallos){'Yellow'}else{'Green'}
   Write-Host ('Media {0:N0} ms  ({1:+0;-0;0} ms)  Fallos {2}/{3}' -f $media,$delta,$fallos,($datos.Count+$fallos)) -ForegroundColor $color
   if($datos.Count -lt 5){Aviso 'Muy pocas muestras. Repetí antes de decidir.'}
   elseif($delta -gt 30 -and $total -and !$fallos){
    $sugerido=[math]::Round($vel*0.9,1)
    Aviso "Como prueba, usá $sugerido Mbps de $($fase.ToLower()) para las apps de fondo (90 % de esta muestra)."
   }elseif($fallos){Aviso 'Hay respuestas faltantes. Repetí antes de ajustar los límites.'}
   Start-Sleep -Milliseconds 800
  }
  Write-Host '  Estimación breve frente a 1.1.1.1. No equivale a la nota de Waveform.'
 }finally{$p.Dispose();$cliente.Dispose()}
}
function Salud {
 Clear-Host
 Cabecera 'Estado de la red'
 $red=Ruta
 $nic=$red.nic
 $cfg=Estado-Dns $nic
 $ip=Get-NetIPInterface -InterfaceIndex $cfg.Indice -AddressFamily IPv4
 $stats=$nic.GetIPv4Statistics()
 $errores=$stats.IncomingPacketsWithErrors+$stats.OutgoingPacketsWithErrors
 $descartes=$stats.IncomingPacketsDiscarded+$stats.OutgoingPacketsDiscarded
 Write-Host "  $($nic.Description)"
 Write-Host "  MTU $($ip.NlMtu)  ·  DHCP $($ip.Dhcp)  ·  Métrica $($ip.InterfaceMetric)"
 Write-Host "  DNS IPv4  $(Describir-Dns $cfg)"
 Write-Host "  Contadores acumulados  ·  Errores $errores  ·  Descartes $descartes"
 if($errores -or $descartes){Aviso 'Repetí la revisión. Si aumentan los errores, revisá el cable o la señal.'}
 Linea 'CONECTIVIDAD'
 foreach($h in @($red.gw,'1.1.1.1','8.8.8.8')){
  $p=[Net.NetworkInformation.Ping]::new()
  try{$r=$p.Send($h,1000);if($r.Status -eq 'Success'){Titulo "$h   $($r.RoundtripTime) ms"}else{Aviso "$h  $($r.Status)"}}catch{Aviso "$h sin respuesta"}finally{$p.Dispose()}
 }
 foreach($servidor in $cfg.IPs){
  $ms=Consultar-Dns $servidor 'example.com.'
  if($ms -lt 0){Aviso "DNS $servidor sin respuesta. Probá 8 → 7."}else{Titulo "DNS $servidor   $ms ms"}
 }
 if($nic.NetworkInterfaceType -eq 'Wireless80211'){
  Write-Host '  Si la señal fluctúa, compará las mediciones cerca del router.'
 }else{Write-Host '  La velocidad de enlace local no mide la velocidad de Internet.'}
 Linea 'HERRAMIENTAS DE WINDOWS'
 Atajo 1 'Abrir conexiones de red'
 Atajo 2 'Abrir el Monitor de recursos'
 Atajo 3 'Ver ruta hasta Cloudflare (máximo 10 saltos)'
 Write-Host '  0  Volver'
 switch(Preguntar 'Opción'){
  '1'{Start-Process -FilePath "$env:windir\System32\control.exe" -ArgumentList 'ncpa.cpl' -WindowStyle Normal}
  '2'{Start-Process -FilePath "$env:windir\System32\resmon.exe" -WindowStyle Normal}
  '3'{tracert.exe -d -h 10 -w 600 1.1.1.1;Aviso 'Un salto sin respuesta puede filtrar ICMP. Revisá el destino final.';$null=Read-Host '  Enter para volver'}
 }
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
 Atajo 8 'DNS · Comparar, cambiar o restaurar' Green
 Atajo W 'Recomendar DNS para Wi-Fi' Green
 Atajo 9 'Salud de red y herramientas' Green
 Atajo 10 'Medir latencia bajo carga' Green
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
 if($compacto){Titulo 'Destino     Med   P95   Máx  Fallos'}else{Titulo 'Destino      Mediana     P95      Máx   Variación  Fallos'}
 foreach($key in 'Router','Cloudflare','Google'){
 $v=@($m | ForEach-Object {$_.$key} | Where-Object {$_ -ge 0}|Sort-Object)
 if(!$v.Count){Aviso "$key sin respuestas";continue}
 $format=if($compacto){'  {0,-10} {1,4} {2,5} {3,5}'}else{'  {0,-12} {1,8} {2,7} {3,8}'}
 Tramo ($format -f $key,$v[[math]::Floor($v.Count/2)],$v[([math]::Ceiling($v.Count*.95)-1)],$v[-1]) White
 $color=if($v.Count -lt $n){'Yellow'}else{'Green'}
 if(!$compacto){
  $dif=0.0;$pares=0
  for($j=1;$j -lt $m.Count;$j++){
   if($m[$j].$key -ge 0 -and $m[$j-1].$key -ge 0){$dif+=[math]::Abs($m[$j].$key-$m[$j-1].$key);$pares++}
  }
  $jitter=if($pares){'{0,11:N1}' -f ($dif/$pares)}else{'          —'}
  Tramo $jitter Cyan
 }
 $format=if($compacto){'{0,5}/{1}'}else{'{0,6}/{1}'}
 Write-Host ($format -f ($n-$v.Count),$n) -ForegroundColor $color
 }
 Write-Host ''
 Linea 'LECTURA DE LA RED' Magenta
 if(!$compacto){Write-Host '  Variación = cambio medio entre respuestas consecutivas.' -ForegroundColor Gray}
 $local=@($m|Where-Object {$_.Router -lt 0 -or $_.Router -gt 10}).Count
 $ext=@($m|Where-Object {($_.Cloudflare -gt 50 -or $_.Cloudflare -lt 0) -and ($_.Google -gt 50 -or $_.Google -lt 0) -and $_.Router -in (0..10)})
 $busy=@($ext|Where-Object {$_.SubeMbps -ge 20 -or $_.BajaMbps -ge 300}).Count
 if($local){Aviso "$local muestras con demora local o sin respuesta. Revisá señal, cable y carga del router."}
 if($ext.Count){Aviso "$($ext.Count) picos o fallos simultáneos fuera de la red local. $busy coincidieron con tráfico alto de la PC."
 if($busy){Aviso 'Probá prioridad alta para tu aplicación principal y baja para las descargas.'}else{Aviso 'Antes de bajar los límites, revisá otros dispositivos y la conexión de tu proveedor.'}}
 $aislados=@($m|Where-Object {$_.Cloudflare -lt 0 -or $_.Google -lt 0 -or $_.Cloudflare -gt 50 -or $_.Google -gt 50}).Count
 if(!$ext.Count -and $aislados){Aviso "Hubo $aislados muestras con demora o fallo externo. Compará otra vez."}
 if(!$local -and !$aislados){Titulo 'Sin picos simultáneos. Mantené los ajustes actuales.'}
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
:panelPrincipal while($true){
 try{
 Clear-Host
 Inicio
 $opcion=Preguntar 'Opción'
 switch($opcion){
 'W'{Recomendar-Wifi}
 '8'{Panel-Dns;continue panelPrincipal}
 '9'{Salud;continue panelPrincipal}
 '10'{Prueba-Carga}
 '6'{Clear-Host;Cabecera 'Prioridad de Windows';Politica-Windows}
 '7'{Clear-Host;Cabecera 'Retirar regla';Politica-Windows -Quitar}
 '0'{return}
 '1'{$n=Preguntar 'Segundos de análisis (5 a 900, Enter para 30)';if(!$n){$n=30};if($n -notmatch '^\d{1,3}$' -or [int]$n -lt 5 -or [int]$n -gt 900){throw 'Duración inválida.'};Medir ([int]$n)}
 '2'{if(!$svc){Start-Process -FilePath "$env:windir\System32\resmon.exe" -WindowStyle Normal;Titulo 'Abrí la pestaña Red del Monitor de recursos.'}else{Monitor;continue panelPrincipal}}
 '3'{Clear-Host;Cabecera 'Nuevo grupo';Crear-Regla}
 '4'{Clear-Host;Cabecera 'Retirar grupo';Retirar}
 '5'{Clear-Host;Cabecera 'Reglas';if($svc){Reglas|Format-Table Filtro,Regla,Activa|Out-Host};Get-NetQosPolicy | Select-Object Name,AppPathName,@{n='Tope subida Mbps (0 sin límite)';e={$_.ThrottleRate/1e6}}|Format-Table|Out-Host}
 default{Aviso 'Elegí un número del menú.'}
 }
 }catch{Aviso $_.Exception.GetBaseException().Message}
 $null=Read-Host '  Enter para volver'
}
