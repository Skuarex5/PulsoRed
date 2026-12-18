param([switch]$Prueba,[switch]$SinMotor)
$ErrorActionPreference='Stop'
$admin=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$svc=$null
$en=$false
$panel=84
$ui=@{Col=0;Filas=0;Lineas=[Collections.Generic.Queue[object]]::new();Repetir=$false}
$interactivo=$Host.Name -eq 'ConsoleHost' -and ![Console]::IsInputRedirected -and ![Console]::IsOutputRedirected
function Medidas {
 $tam=$Host.UI.RawUI.WindowSize
 "$($tam.Width)x$($tam.Height)"
}
function Limpiar-Pantalla {
 $ui.Col=0
 $ui.Filas=0
 $ui.Lineas.Clear()
 if($interactivo){$ui.Tamano=Medidas}
 Clear-Host
}
function Registrar-Tramo($mensaje,$ForegroundColor,$BackgroundColor,$NoNewline){
 if($interactivo -and !$ui.Repetir){
  # Acotar el historial visual de las mediciones largas.
  if($ui.Lineas.Count -ge 1200){
   do{$vieja=$ui.Lineas.Dequeue()}while($vieja.Continuar -and $ui.Lineas.Count)
  }
  $ui.Lineas.Enqueue(@{Texto=[string]$mensaje;Color=$ForegroundColor;Fondo=$BackgroundColor;Continuar=[bool]$NoNewline;Panel=$panel})
 }
}
# Solo se reproduce la salida visual, nunca la acción que la generó.
function Redibujar {
 $ui.Tamano=Medidas
 $ui.Col=0
 Clear-Host
 $ui.Repetir=$true
 try{
  if($ui.Filas){Espacio-Superior $ui.Filas}
  foreach($parte in $ui.Lineas){
   $panel=$parte.Panel
   $cadena=$parte.Texto
   if($cadena -match '^─+$'){$cadena='─'*[math]::Max(0,((Ancho)-$ui.Col))}
   Escribir $cadena -ForegroundColor $parte.Color -BackgroundColor $parte.Fondo -NoNewline:$parte.Continuar
  }
 }finally{$ui.Repetir=$false}
}
function Leer-Menu($etiqueta){
 if($etiqueta){Tramo ($etiqueta+': ') White}
 $entrada=''
 while($true){
  if((Medidas) -ne $ui.Tamano){
   Start-Sleep -Milliseconds 60
   Redibujar
   Write-Host $entrada -NoNewline
  }
  if(![Console]::KeyAvailable){Start-Sleep -Milliseconds 65;continue}
  $tecla=[Console]::ReadKey($true)
  if($tecla.Key -eq 'Enter'){
   Registrar-Tramo $entrada White $null $false
   Write-Host ''
   return $entrada
  }
  if($tecla.Key -eq 'Backspace' -and $entrada.Length){
   $entrada=$entrada.Substring(0,$entrada.Length-1)
   Write-Host "`b `b" -NoNewline
  }
  if($tecla.KeyChar -match '^[0-9]$' -and $entrada.Length -lt 2){
   $entrada+=$tecla.KeyChar
   Write-Host $tecla.KeyChar -NoNewline
  }
 }
}
function Texto($es,$ingles){if($en){$ingles}else{$es}}
function Columnas {
 $w=try{$Host.UI.RawUI.WindowSize.Width}catch{0}
 if($w -lt 1){return 80}
 return $w
}
function Ancho {[math]::Min($panel,[math]::Max(1,(Columnas)-2))}
# Compartir el margen entre fragmentos de color y recalcularlo en cada línea.
function Escribir($mensaje,$ForegroundColor='Gray',$BackgroundColor,[switch]$NoNewline){
 Registrar-Tramo $mensaje $ForegroundColor $BackgroundColor $NoNewline
 $estilo=@{ForegroundColor=$ForegroundColor}
 if($BackgroundColor){$estilo.BackgroundColor=$BackgroundColor}
 $resto=[string]$mensaje
 while($resto.Length){
  if(!$ui.Col){
   $ui.Ancho=Ancho
   $margen=[int][math]::Max(0,[math]::Floor(((Columnas)-$ui.Ancho)/2))
   Write-Host (' '*$margen) -NoNewline
  }
  $libre=$ui.Ancho-$ui.Col
  if($libre -lt 1){Write-Host '';$ui.Col=0;continue}
  $n=[math]::Min($libre,$resto.Length)
  if($n -lt $resto.Length -and $n -gt 10){
   $corte=$resto.LastIndexOf(' ',$n-1)
   if($corte -gt ($n/2)){$n=$corte+1}
  }
  Write-Host $resto.Substring(0,$n) @estilo -NoNewline
  $ui.Col+=$n
  $resto=$resto.Substring($n)
  if($resto.Length){Write-Host '';$ui.Col=0}
 }
 if(!$NoNewline){Write-Host '';$ui.Col=0}
}
function Mostrar-Tabla {
 $input | Out-String -Stream -Width ([math]::Max(20,(Ancho))) | ForEach-Object {Escribir $_}
}
function Espacio-Superior($filas){
 $ui.Filas=$filas
 $alto=try{$Host.UI.RawUI.WindowSize.Height}catch{0}
 $libres=[math]::Max(0,[math]::Floor(($alto-$filas)/2))
 if($libres -gt 0){Write-Host ("`n"*[int]$libres) -NoNewline}
}
function Elegir-Idioma {
 $panel=32
 Limpiar-Pantalla
 Espacio-Superior 12
 Escribir ''
 Tramo '      ╭╮' Cyan;Escribir ''
 Tramo '  ────╯╰╮╭──  ' Cyan
 Tramo 'PULSO' White;Escribir 'RED' -ForegroundColor Cyan
 Titulo '      ╰╯'
 Escribir ''
 Linea 'IDIOMA / LANGUAGE'
 Atajo 1 'Español'
 Atajo 2 'English'
 Escribir ''
 Atajo 0 'Salir / Exit' Yellow
 do{$id=Preguntar 'Opción / Choice' -Menu}until($id -in '0','1','2')
 return $id
}
function Tramo($texto,$color='Gray'){Escribir $texto -ForegroundColor $color -NoNewline}
function Titulo($s){Escribir "  $s" -ForegroundColor Cyan}
function Aviso($s){Tramo '  !  ' Yellow; Escribir $s -ForegroundColor Yellow}
function Preguntar($s,[switch]$Menu){
 if($s.Length+8 -gt (Ancho)){Escribir $s;Tramo '  ›  ' Cyan;$s=''}else{Tramo '  ›  ' Cyan}
 if($Menu -and $interactivo){$valor=Leer-Menu $s}
 else{
  $valor=(Read-Host $s).Trim()
  Registrar-Tramo ("$s  "+$valor) White $null $false
 }
 $ui.Col=0
 if($valor -eq '0' -and !$Menu){throw [OperationCanceledException]::new()}
 return $valor
}
function Linea($nombre,$color='Cyan'){
 Tramo "  $nombre  " $color
 Escribir ('─'*[math]::Max(0,((Ancho)-4-$nombre.Length))) -ForegroundColor DarkGray
}
function Cabecera($vista){
 Escribir ''
 if((Ancho) -ge [math]::Max(36,25+$vista.Length)){
  Tramo '      ╭╮      ' Cyan
  Tramo 'PULSO' White; Tramo 'RED' Cyan
  Escribir ('  /  '+$vista) -ForegroundColor Gray
  Tramo '  ────╯╰╮╭──  ' Cyan
  Escribir (Texto 'Red y ancho de banda' 'Network and bandwidth') -ForegroundColor DarkGray
  Titulo '      ╰╯'
 }else{Titulo "PULSORED  /  $vista"}
}
function Atajo($id,$texto,$color='Cyan'){
 Tramo '  '
 Escribir " $id " -ForegroundColor Black -BackgroundColor $color -NoNewline
 Escribir "  $texto" -ForegroundColor White
}
if(!$Prueba){
 $idioma=Elegir-Idioma
 if($idioma -eq '0'){return}
 $en=$idioma -eq '2'
}
$si=Texto 's' 'y'
$camposRegla=if($en){@(@{n='Filter';e={$_.Filtro}},@{n='Rule';e={$_.Regla}},@{n='Active';e={$_.Activa}})}else{@('Filtro','Regla','Activa')}
# Perfiles IPv4. El número del menú es estable aunque cambie el ranking.
$perfiles=@(
 [pscustomobject]@{Id='1';Nombre='Cloudflare';IPs=@('1.1.1.1','1.0.0.1');Nota='General'}
 [pscustomobject]@{Id='2';Nombre='Google';IPs=@('8.8.8.8','8.8.4.4');Nota='General'}
 [pscustomobject]@{Id='3';Nombre='Quad9';IPs=@('9.9.9.9','149.112.112.112');Nota=(Texto 'Bloqueo de amenazas' 'Threat protection')}
 [pscustomobject]@{Id='10';Nombre='OpenDNS';IPs=@('208.67.222.222','208.67.220.220');Nota='OpenDNS Home'}
 [pscustomobject]@{Id='11';Nombre='Control D';IPs=@('76.76.2.0','76.76.10.0');Nota=(Texto 'Sin filtros' 'Unfiltered')}
 [pscustomobject]@{Id='12';Nombre='AdGuard';IPs=@('94.140.14.14','94.140.15.15');Nota=(Texto 'Anuncios y rastreo' 'Ads and trackers')}
 [pscustomobject]@{Id='13';Nombre='CleanBrowsing';IPs=@('185.228.168.9','185.228.169.9');Nota=(Texto 'Bloqueo de amenazas' 'Security filter')}
)
function Estado-Dns($nic){
 $idx=$nic.GetIPProperties().GetIPv4Properties().Index
 $obj=Get-DnsClientServerAddress -InterfaceIndex $idx -AddressFamily IPv4
 if(!$obj -or $obj.InterfaceAlias -ne $nic.Name){throw (Texto 'La interfaz cambió. Volvé a abrir DNS.' 'The adapter changed. Reopen DNS.')}
 $guid=([guid]$nic.Id).ToString('B')
 $reg=Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$guid"
 $auto=[string]::IsNullOrWhiteSpace($reg.NameServer)
 [pscustomobject]@{Id=$guid;Indice=$idx;Wifi=($nic.NetworkInterfaceType -eq 'Wireless80211');Nombre=$nic.Name;Auto=$auto;IPs=@($obj.ServerAddresses|Where-Object {$_});Objeto=$obj}
}
function Describir-Dns($cfg){
 $modo=if($cfg.Auto){(Texto 'Automático' 'Automatic')}else{'Manual'}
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
function Comparar-Dns($cfg,[switch]$Auto){
 $opciones=@($perfiles)
 if($cfg.IPs.Count){$opciones=@([pscustomobject]@{Id='—';Nombre=(Texto 'Actual' 'Current');IPs=$cfg.IPs;Nota=(Texto 'Configuración actual' 'Current settings')})+$opciones}
 $dominios='example.com.','www.microsoft.com.','github.com.','www.wikipedia.org.','www.mozilla.org.'
 $tiempos=@{}
 $lista=@($opciones | ForEach-Object {$_.IPs} | Select-Object -Unique)
 $tipo=if($cfg.Wifi){'Wi-Fi'}else{'IPv4'}
 Linea (Texto "PRUEBA DNS  /  $tipo  ·  $($cfg.Nombre)" "DNS TEST  /  $tipo  ·  $($cfg.Nombre)")
 Escribir (Texto '  Cinco dominios por servidor. No se cambia la configuración.' '  Five domains per server. No settings will change.')
 foreach($ip in $lista){
  $tiempos[$ip]=@()
  if(!(Ruta-Dns $ip $cfg)){
   Aviso (Texto "Windows no enruta $ip por $($cfg.Nombre). Elegí la placa activa en 9." "Windows does not route $ip through $($cfg.Nombre). Select the active adapter with 9.")
   return
  }
 }
 $null=Consultar-Dns $lista[0] 'example.com.'
 $paso=0
 foreach($d in $dominios){
  $paso++
  Tramo "  $paso/5  " Cyan;Escribir $d
  foreach($ip in ($lista|Get-Random -Count $lista.Count)){
   if(!(Ruta-Dns $ip $cfg)){Aviso (Texto 'Cambió la ruta durante la prueba. Repetí la comparación.' 'The route changed during the test. Run the comparison again.');return}
   $tiempos[$ip]+=(Consultar-Dns $ip $d)
  }
 }
 $orden=@(Puntuar-Dns $opciones $tiempos $dominios.Count|Sort-Object @{Expression='Exito';Descending=$true},Costo)
 if($Auto){return $orden}
 Linea (Texto 'DNS  /  TIEMPO EN MS' 'DNS  /  TIME IN MS')
 Escribir (Texto '   #  Proveedor        OK   Mediana     P90' '   #  Provider         OK    Median     P90')
 foreach($r in $orden){
  $val=if($r.OK){'{0,9:N1}{1,8:N1}' -f $r.Mediana,$r.P90}else{(Texto '   Sin respuesta' '   No response')}
  $color=if($r.Exito -eq 1){'Green'}else{'Yellow'}
  Escribir ('  {0,2}  {1,-14}{2,5}{3}' -f $r.Id,$r.Nombre,"$($r.OK)/$($r.Total)",$val) -ForegroundColor $color
 }
 $mejor=Elegir-Dns $orden
 if(!$mejor){Aviso (Texto 'Ningún perfil respondió a todo. Repetí antes de cambiar.' 'No provider answered every query. Test again before switching.')}
 elseif($mejor.Id -eq '—'){Titulo (Texto "Recomendación para $($cfg.Nombre): mantené tu DNS actual." "Recommendation for $($cfg.Nombre): keep your current DNS.")}
 else{
  Titulo (Texto "Recomendado para $($cfg.Nombre): $($mejor.Nombre)  ·  opción $($mejor.Id)" "Best for $($cfg.Nombre): $($mejor.Nombre)  ·  option $($mejor.Id)")
  Escribir (Texto "  $($mejor.Nota). Para aplicarlo, elegí su número en el menú DNS." "  $($mejor.Nota). Select its number in the DNS menu to apply it.")
 }
 Escribir (Texto '  Se priorizan respuestas completas y luego mediana y P90.' '  Ranked by response rate, then median and P90.')
 Escribir (Texto '  La caché influye. El DNS no mide la señal ni el ping de un juego.' '  Caching affects results. DNS does not measure signal strength or game ping.')
}
function Validar-IPs($valores){
 if(!$valores.Count){throw (Texto 'Falta una dirección IPv4.' 'An IPv4 address is required.')}
 foreach($v in $valores){
  $ip=$null
  if($v -notmatch '^\d{1,3}(\.\d{1,3}){3}$' -or ![ipaddress]::TryParse($v,[ref]$ip) -or $ip.ToString() -ne $v -or $ip.GetAddressBytes()[0] -eq 0 -or $ip.GetAddressBytes()[0] -ge 224){throw (Texto "IPv4 inválida: $v" "Invalid IPv4 address: $v")}
 }
 if(@($valores|Select-Object -Unique).Count -ne $valores.Count){throw (Texto 'Los servidores deben ser distintos.' 'The servers must be different.')}
}
function Aplicar-Dns($nic,$destino){
 $actual=Estado-Dns $nic
 if($destino.Id -ne $actual.Id){throw (Texto 'El respaldo pertenece a otra placa.' 'This backup belongs to another adapter.')}
 if($destino.Auto){Set-DnsClientServerAddress -InputObject $actual.Objeto -ResetServerAddresses -ErrorAction Stop}
 else{
  Validar-IPs $destino.IPs
  Set-DnsClientServerAddress -InputObject $actual.Objeto -ServerAddresses ([string[]]$destino.IPs) -ErrorAction Stop
 }
 $nuevo=Estado-Dns $nic
 if($nuevo.Auto -ne $destino.Auto -or (!$destino.Auto -and ($nuevo.IPs -join ',') -ne ($destino.IPs -join ','))){throw (Texto 'Windows no confirmó el ajuste solicitado.' 'Windows did not confirm the requested settings.')}
}
function Cambiar-Dns($nic,$cfg,$op,[switch]$Confirmado){
 if(!$admin){throw (Texto 'Para cambiar DNS, ejecutá PowerShell como administrador.' 'Run PowerShell as administrator to change DNS.')}
 $archivo=Join-Path $env:LOCALAPPDATA ("PulsoRed\dns-"+$cfg.Id+'.json')
 $destino=[pscustomobject]@{Id=$cfg.Id;Auto=($op -eq '5');IPs=@()}
 switch($op){
  '4'{
   $dos=Campo (Texto 'DNS IPv4 principal y opcional secundario, separados por coma' 'Primary and optional secondary IPv4 DNS, separated by a comma')
   $destino.IPs=@($dos -split '\s*,\s*')
   if($destino.IPs.Count -gt 2){throw (Texto 'Elegí hasta dos servidores.' 'Choose up to two servers.')}
  }
  '6'{
   if(!(Test-Path -LiteralPath $archivo)){throw (Texto 'Todavía no hay un respaldo de esta placa.' 'No backup exists for this adapter yet.')}
   $destino=Get-Content -LiteralPath $archivo -Raw -Encoding UTF8|ConvertFrom-Json
   if($destino.Id -ne $cfg.Id -or $destino.Auto -isnot [bool]){throw (Texto 'Respaldo inválido.' 'Invalid backup.')}
  }
  '5'{}
  default{
   $perfil=$perfiles|Where-Object Id -eq $op
   if(!$perfil){throw (Texto 'Perfil inexistente.' 'Profile not found.')}
   $destino.IPs=$perfil.IPs
  }
 }
 if(!$destino.Auto){Validar-IPs $destino.IPs}
 Titulo "$($cfg.Nombre)  /  DNS IPv4"
 Escribir (Texto "  Antes    $(Describir-Dns $cfg)" "  Before   $(Describir-Dns $cfg)")
 Escribir (Texto "  Después  $(Describir-Dns $destino)" "  After    $(Describir-Dns $destino)")
 Aviso (Texto 'El proveedor elegido podrá recibir consultas DNS. Puede afectar nombres internos y VPN.' 'The provider may receive DNS queries. Internal names and VPNs may be affected.')
 Escribir (Texto '  Se conserva IPv6. El cambio de Windows persiste al salir.' '  IPv6 stays unchanged. Windows keeps these settings after exit.')
 if(!$Confirmado -and (Preguntar (Texto '¿Aplicar y verificar? [s/N]' 'Apply and verify? [y/N]')) -ne $si){return}
 if($op -notin '5','6'){
  foreach($ip in $destino.IPs){
   if((Consultar-Dns $ip 'example.com.') -lt 0 -and (Consultar-Dns $ip 'www.microsoft.com.') -lt 0){throw (Texto "$ip no respondió. Se conserva la configuración." "$ip did not respond. Settings unchanged.")}
  }
 }
 $antes=Estado-Dns $nic
 if((Describir-Dns $antes) -ne (Describir-Dns $cfg)){throw (Texto 'La configuración cambió. Revisala de nuevo.' 'Settings changed. Check again.')}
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
   if(!$ok){throw (Texto 'No hubo resolución de prueba.' 'The test lookup failed.')}
  }
 }catch{
  $motivo=$_.Exception.Message
  try{Aplicar-Dns $nic $antes}catch{throw (Texto "Falló la recuperación. Revisá DNS en Windows. Respaldo: $archivo" "Recovery failed. Check Windows DNS settings. Backup: $archivo")}
  throw (Texto "$motivo Se restauró el estado anterior." "$motivo Previous settings restored.")
 }
 Titulo (Texto "Configuración verificada · $(Describir-Dns $final)" "Settings verified · $(Describir-Dns $final)")
}
function Panel-Dns {
 try{$nic=(Ruta).nic}catch{
  $nic=[Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()|Where-Object {$_.NetworkInterfaceType -in 'Ethernet','Wireless80211' -and $_.Supports([Net.NetworkInformation.NetworkInterfaceComponent]::IPv4)}|Select-Object -First 1
  if(!$nic){throw (Texto 'No se encontró una interfaz IPv4.' 'No IPv4 adapter found.')}
 }
 while($true){
  Limpiar-Pantalla
  Cabecera 'DNS'
  $cfg=Estado-Dns $nic
  Titulo "$($nic.Name)  ·  IPv4  ·  $(Describir-Dns $cfg)"
  $v6=(Get-DnsClientServerAddress -InterfaceIndex $cfg.Indice -AddressFamily IPv6).ServerAddresses
  if($v6){Escribir (Texto "  IPv6 sin cambios  ·  $($v6 -join ' / ')" "  IPv6 unchanged  ·  $($v6 -join ' / ')")}
  Escribir ''
  Linea (Texto 'ELEGÍ UN PROVEEDOR' 'CHOOSE A PROVIDER')
  foreach($p in $perfiles){
   $label=if((Ancho) -ge 74){'{0,-14} {1,-32} {2}' -f $p.Nombre,($p.IPs -join ' / '),$p.Nota}else{"$($p.Nombre) · $($p.Nota)"}
   Atajo $p.Id.PadLeft(2) $label
  }
  Atajo 4 (Texto 'Ingresar servidores IPv4 propios' 'Enter custom IPv4 servers')
  Atajo 5 (Texto 'Volver a DNS automático (DHCP)' 'Use automatic DNS (DHCP)')
  Atajo 6 (Texto 'Restaurar el primer respaldo de esta placa' 'Restore the first backup for this adapter') Yellow
  Escribir ''
  Linea (Texto 'HERRAMIENTAS' 'TOOLS') Magenta
  Atajo 7 (Texto 'Recomendar DNS para esta conexión' 'Find the best DNS for this connection') Magenta
  Atajo 8 (Texto 'Vaciar la caché DNS de Windows' 'Clear the Windows DNS cache') Magenta
  Atajo 9 (Texto 'Elegir otra placa de red' 'Choose another network adapter') Magenta
  if(!$admin){Aviso (Texto 'Para editar, abrí PowerShell como administrador.' 'Run PowerShell as administrator to edit settings.')}
  $op=Elegir-Opcion ([string[]](1..13))
  try{
   switch($op){
    '0'{return}
    '7'{Comparar-Dns $cfg}
    '8'{if((Preguntar (Texto '¿Vaciar la caché DNS de esta PC? [s/N]' 'Clear the DNS cache on this PC? [y/N]')) -eq $si){Clear-DnsClientCache;Titulo (Texto 'Caché vaciada.' 'Cache cleared.')}}
    '9'{
     $placas=@([Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()|Where-Object {$_.NetworkInterfaceType -ne 'Loopback' -and $_.Supports([Net.NetworkInformation.NetworkInterfaceComponent]::IPv4)})
     for($j=0;$j -lt $placas.Count;$j++){Escribir "  $($j+1)  $($placas[$j].Name)  $($placas[$j].OperationalStatus)"}
     $k=Campo (Texto 'Placa' 'Adapter')
     if($k -match '^[1-9]\d{0,3}$' -and [int]$k -le $placas.Count){$otra=$placas[([int]$k-1)];$null=Estado-Dns $otra;$nic=$otra}
    }
    default{if($op -in $perfiles.Id -or $op -in '4','5','6'){Cambiar-Dns $nic $cfg $op}else{Aviso (Texto 'Opción inválida.' 'Invalid option.')}}
   }
  }catch [OperationCanceledException]{continue}
  catch{Aviso $_.Exception.GetBaseException().Message}
  Esperar-Volver
 }
}
function Estado-Tcp {
 $tcp=Get-NetTCPSetting -SettingName Internet -ErrorAction Stop
 if($tcp.AutoTuningLevelEffective.ToString() -ne 'Local' -or $tcp.AutoTuningLevelGroupPolicy.ToString() -ne 'NotConfigured'){return 'Policy'}
 return $tcp.AutoTuningLevelLocal.ToString()
}
function Ajustar-Tcp([ValidateSet('Normal','Disabled')]$nivel){
 $null=& "$env:windir\System32\netsh.exe" interface tcp set global "autotuninglevel=$nivel"
 if($LASTEXITCODE -ne 0 -or (Estado-Tcp) -ne $nivel){throw (Texto 'Windows no confirmó el ajuste TCP.' 'Windows did not confirm the TCP setting.')}
}
function Optimizar-Red {
 Cabecera (Texto 'Optimización automática' 'Automatic optimization')
 $nic=(Ruta -Silencio).nic
 $cfg=Estado-Dns $nic
 Titulo "$($nic.Name) · $(Describir-Dns $cfg)"
 $tcp=try{Estado-Tcp}catch{'—'}
 $cambiarTcp=$tcp -eq 'Disabled'
 if($cambiarTcp){Titulo (Texto 'TCP global · activar ajuste automático de recepción (Normal)' 'Global TCP · enable receive auto-tuning (Normal)')}
 else{Escribir (Texto "  Ajuste TCP · $tcp · sin cambios" "  TCP tuning · $tcp · unchanged")}
 $orden=@(Comparar-Dns $cfg -Auto)
 if(!$orden.Count){return}
 # Evitar activar filtros de contenido o sustituir un DNS manual en modo automático.
 $actual=$orden|Where-Object Id -eq '—'
 $elegibles=@($orden|Where-Object Id -in '—','1','2','11')
 $mejor=Elegir-Dns $elegibles
 $cambiarDns=$cfg.Auto -and $mejor -and $mejor.Id -ne '—'
 if($actual){Escribir (Texto "  DNS actual · $($actual.OK)/$($actual.Total)" "  Current DNS · $($actual.OK)/$($actual.Total)")}
 if(!$cfg.Auto){Titulo (Texto 'DNS manual protegido. Podés compararlo en 4 → 6 → 7.' 'Manual DNS preserved. Compare it in 4 → 6 → 7.')}
 elseif(!$mejor){Aviso (Texto 'Ningún DNS compatible completó la prueba.' 'No eligible DNS completed the test.')}
 elseif(!$cambiarDns){Titulo (Texto 'Conservá tu DNS actual.' 'Keep your current DNS.')}
 else{
  Titulo (Texto "DNS IPv4 recomendado · $($mejor.Nombre)" "Recommended IPv4 DNS · $($mejor.Nombre)")
  Aviso (Texto 'El nuevo proveedor recibirá consultas. Puede afectar VPN y nombres internos.' 'The provider will receive queries. VPNs and internal names may be affected.')
 }
 if($mejor -and $cfg.Auto){Escribir ('  {0} · {1:N1} ms · P90 {2:N1} ms' -f $mejor.Nombre,$mejor.Mediana,$mejor.P90)}
 if($cambiarDns -and $actual.OK){Escribir ('  {0} · {1:N1} ms · P90 {2:N1} ms' -f $actual.Nombre,$actual.Mediana,$actual.P90)}
 if(!$cambiarDns -and !$cambiarTcp){Titulo (Texto 'Sin cambios recomendados.' 'No changes recommended.');return}
 if(!$admin){Aviso (Texto 'Para aplicar, abrí como administrador y elegí 5.' 'Run as administrator and select 5 to apply.');return}
 Escribir (Texto '  Cambios persistentes. Recuperación en 3 → 7.' '  Persistent changes. Recovery in 3 → 7.')
 if((Preguntar (Texto '¿Aplicar el plan y verificar? [s/N]' 'Apply and verify this plan? [y/N]')) -ne $si){return}
 if((Ruta -Silencio).nic.Id -ne $nic.Id){throw (Texto 'Cambió la conexión.' 'Connection changed.')}
 $marca=Join-Path $env:LOCALAPPDATA 'PulsoRed\tcp-disabled.txt'
 $tocado=$false
 try{
  if($cambiarTcp){
   if((Estado-Tcp) -ne 'Disabled'){throw (Texto 'Cambió el ajuste TCP.' 'TCP settings changed.')}
   $null=New-Item -ItemType Directory -Path (Split-Path $marca) -Force
   'Disabled'|Set-Content -LiteralPath $marca
   $tocado=$true
   Ajustar-Tcp Normal
  }
  if($cambiarDns){
   foreach($ip in ($perfiles|Where-Object Id -eq $mejor.Id).IPs){
    if(!(Ruta-Dns $ip $cfg)){throw (Texto 'Cambió la ruta DNS.' 'DNS route changed.')}
   }
   Cambiar-Dns $nic $cfg $mejor.Id -Confirmado
  }
 }catch{
  if($tocado){
   if((Estado-Tcp) -eq 'Normal'){Ajustar-Tcp Disabled}
   if((Estado-Tcp) -eq 'Disabled'){Remove-Item -LiteralPath $marca}
  }
  throw
 }
 Titulo (Texto 'Plan aplicado y verificado.' 'Plan applied and verified.')
}
function Referencia-Ping {
 $ips='1.1.1.1','8.8.8.8','9.9.9.9'
 $pings=foreach($ip in $ips){[Net.NetworkInformation.Ping]::new()}
 $valores=@{}
 foreach($ip in $ips){$valores[$ip]=@()}
 try{
  foreach($i in 1..6){
   $tareas=foreach($j in 0..2){$pings[$j].SendPingAsync($ips[$j],800)}
   foreach($j in 0..2){
    try{
     $r=$tareas[$j].GetAwaiter().GetResult()
     if($r.Status -eq 'Success'){$valores[$ips[$j]]+=$r.RoundtripTime}
    }catch{continue}
   }
   Start-Sleep -Milliseconds 180
  }
 }finally{foreach($p in $pings){$p.Dispose()}}
 $candidatos=foreach($ip in $ips){
  $v=@($valores[$ip]|Sort-Object)
  if($v.Count -ge 5){
   [pscustomobject]@{IP=$ip;OK=$v.Count;Mediana=($v[2]+$v[-3])/2;Umbral=$v[1]+30}
  }
 }
 $ref=$candidatos|Sort-Object @{Expression='OK';Descending=$true},Mediana|Select-Object -First 1
 if(!$ref){throw (Texto 'No hay una referencia estable de ping. Repetí la prueba.' 'No reliable ping target. Try again.')}
 Titulo (Texto "Ping de referencia · $($ref.IP) · $($ref.Mediana) ms · $($ref.OK)/6" "Ping target · $($ref.IP) · $($ref.Mediana) ms · $($ref.OK)/6")
 return $ref
}
function Prueba-Carga {
 Limpiar-Pantalla
 Cabecera (Texto 'Latencia bajo carga' 'Latency under load')
 $red=Ruta
 Aviso (Texto 'Puede causar tirones. Evitá hacerla en partidas o llamadas.' 'This may cause lag. Avoid running during games or calls.')
 Escribir (Texto '  Cloudflare · 40 MB de descarga y 12 MB de subida de ceros, más cabeceras.' '  Cloudflare · 40 MB download and 12 MB upload of zeros, plus headers.')
 Escribir (Texto '  El tráfico cuenta para tu plan. La prueba no cambia las reglas.' '  Counts toward your data plan. No rules will change.')
 if((Preguntar (Texto '¿Empezar la prueba? [s/N]' 'Start the test? [y/N]')) -ne $si){return}
 $ref=Referencia-Ping
 $fiable=$true
 $avisar=$false
 Add-Type -AssemblyName System.Net.Http
 $handler=[Net.Http.HttpClientHandler]::new()
 $handler.AllowAutoRedirect=$false
 $cliente=[Net.Http.HttpClient]::new($handler)
 $cliente.Timeout=[timespan]::FromSeconds(25)
 $p=[Net.NetworkInformation.Ping]::new()
 $base=$null
 try{
  foreach($fase in 'Reposo','Descarga','Subida'){
   $etapa=if($en){@{Reposo='Idle';Descarga='Download';Subida='Upload'}[$fase]}else{$fase}
   Tramo ('  '+$etapa.PadRight(11)) Cyan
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
    try{
     $sonda=$p.SendPingAsync($ref.IP,900)
     while(!$sonda.IsCompleted){
      if($tareas -and !($tareas|Where-Object {!$_.IsCompleted})){$reloj.Stop()}
      Start-Sleep -Milliseconds 10
     }
     $r=$sonda.GetAwaiter().GetResult()
     if($r.Status -eq 'Success'){$datos+=$r.RoundtripTime}else{$fallos++}
    }catch{$fallos++}
    if(!$tareas -or ($tareas|Where-Object {!$_.IsCompleted})){Start-Sleep -Milliseconds 100}
    $seguir=if($fase -eq 'Reposo'){$reloj.ElapsedMilliseconds -lt 2200}else{@($tareas|Where-Object {!$_.IsCompleted}).Count -gt 0}
   }while($seguir -and $reloj.Elapsed.TotalSeconds -lt 27)
   $reloj.Stop()
   foreach($t in $tareas){
    if($t.Status -ne 'RanToCompletion' -or !$t.Result.IsSuccessStatusCode){throw (Texto 'Cloudflare no completó la transferencia. Reintentá más tarde.' 'Cloudflare did not finish the transfer. Try again later.')}
    try{
     if($fase -eq 'Descarga'){$total+=$t.Result.Content.ReadAsByteArrayAsync().Result.Length}else{$total+=6000000}
    }finally{$t.Result.Dispose()}
   }
   if($fase -eq 'Descarga' -and $total -ne 40000000){throw (Texto 'Descarga incompleta.' 'Incomplete download.')}
   if($total){$vel=$total*8/1e6/$reloj.Elapsed.TotalSeconds;Tramo ('{0,7:N1} Mbps   ' -f $vel) White}
   if(!$datos.Count){Aviso (Texto 'Sin respuestas ICMP. No se puede estimar la latencia.' 'No ICMP replies. Cannot estimate latency.');if(!$total){return};continue}
   $media=($datos|Measure-Object -Average).Average
   if(!$total){$base=$media;$fiable=(!$fallos -and $datos.Count -ge 5)}
   $delta=$media-$base
   $color=if($delta -gt 30 -or $fallos){'Yellow'}else{'Green'}
   Escribir ((Texto 'Media {0:N0} ms  ({1:+0;-0;0} ms)  Fallos {2}/{3}' 'Average {0:N0} ms  ({1:+0;-0;0} ms)  Missed {2}/{3}') -f $media,$delta,$fallos,($datos.Count+$fallos)) -ForegroundColor $color
   if($datos.Count -lt 5 -or $fallos -or !$fiable){$avisar=$true}
   elseif($delta -gt 30 -and $total){
    $sugerido=[math]::Round($vel*0.9,1)
    Aviso (Texto "Como prueba, usá $sugerido Mbps de $($fase.ToLower()) para las apps de fondo (90 % de esta muestra)." "Try a $sugerido Mbps $($etapa.ToLower()) cap for background apps (90% of this sample).")
   }
   Start-Sleep -Milliseconds 800
  }
  if($avisar){Aviso (Texto 'Pocas respuestas o pings perdidos. No confirman cortes. Repetí antes de ajustar límites.' 'Too few replies or missed pings. This does not confirm outages. Retest before setting limits.')}
  Escribir (Texto '  Velocidad estimada hacia Cloudflare. El ping usa la misma ruta de referencia en las tres fases.' '  Estimated speed to Cloudflare. All three phases use the same ping target.')
 }finally{$p.Dispose();$cliente.Dispose()}
}
function Salud {
 Limpiar-Pantalla
 Cabecera (Texto 'Estado de la red' 'Network status')
 $red=Ruta
 $nic=$red.nic
 $cfg=Estado-Dns $nic
 $ip=Get-NetIPInterface -InterfaceIndex $cfg.Indice -AddressFamily IPv4
 $stats=$nic.GetIPv4Statistics()
 $errores=$stats.IncomingPacketsWithErrors+$stats.OutgoingPacketsWithErrors
 $descartes=$stats.IncomingPacketsDiscarded+$stats.OutgoingPacketsDiscarded
 Escribir "  $($nic.Description)"
 Escribir (Texto "  MTU $($ip.NlMtu)  ·  DHCP $($ip.Dhcp)  ·  Métrica $($ip.InterfaceMetric)" "  MTU $($ip.NlMtu)  ·  DHCP $($ip.Dhcp)  ·  Metric $($ip.InterfaceMetric)")
 Escribir "  DNS IPv4  $(Describir-Dns $cfg)"
 Escribir (Texto "  Contadores acumulados  ·  Errores $errores  ·  Descartes $descartes" "  Totals  ·  Errors $errores  ·  Discards $descartes")
 if($errores -or $descartes){Aviso (Texto 'Repetí la revisión. Si aumentan los errores, revisá el cable o la señal.' 'Test again. If errors increase, check the cable or signal.')}
 Linea (Texto 'CONECTIVIDAD' 'CONNECTIVITY')
 foreach($h in @($red.gw,'1.1.1.1','8.8.8.8')){
  $p=[Net.NetworkInformation.Ping]::new()
  try{$r=$p.Send($h,1000);if($r.Status -eq 'Success'){Titulo "$h   $($r.RoundtripTime) ms"}else{Aviso "$h  $($r.Status)"}}catch{Aviso (Texto "$h sin respuesta" "$h did not respond")}finally{$p.Dispose()}
 }
 foreach($servidor in $cfg.IPs){
  $ms=Consultar-Dns $servidor 'example.com.'
  if($ms -lt 0){Aviso (Texto "DNS $servidor sin respuesta. Probá DNS → 7." "DNS $servidor did not respond. Try DNS → 7.")}else{Titulo "DNS $servidor   $ms ms"}
 }
 if($nic.NetworkInterfaceType -eq 'Wireless80211'){
  Escribir (Texto '  Si la señal fluctúa, compará las mediciones cerca del router.' '  If the signal varies, compare readings closer to the router.')
 }else{Escribir (Texto '  La velocidad de enlace local no mide la velocidad de Internet.' '  Local link speed does not measure internet speed.')}
 Linea (Texto 'HERRAMIENTAS DE WINDOWS' 'WINDOWS TOOLS')
 Atajo 1 (Texto 'Abrir conexiones de red' 'Open Network Connections')
 Atajo 2 (Texto 'Ver ruta hasta Cloudflare (máximo 10 saltos)' 'Trace the route to Cloudflare (up to 10 hops)')
 switch(Elegir-Opcion @('1','2')){
  '1'{Start-Process -FilePath "$env:windir\System32\control.exe" -ArgumentList 'ncpa.cpl' -WindowStyle Normal}
  '2'{tracert.exe -d -h 10 -w 600 1.1.1.1 | ForEach-Object {Escribir $_};Aviso (Texto 'Un salto sin respuesta puede filtrar ICMP. Revisá el destino final.' 'A hop may filter ICMP. Check the final destination.');Esperar-Volver}
 }
}
$sesion=[Collections.ArrayList]::new()
function Registrar-Medicion($m,$nombre){
 $ref=Referencia-Muestra $m
 $destino=if($ref){$ref.Destino}else{'—'}
 $val=@($m|ForEach-Object {$_.$destino}|Where-Object {$_ -ge 0}|Sort-Object)
 $dif=0.0;$pares=0
 for($i=1;$i -lt $m.Count;$i++){
  if($ref -and $m[$i].$destino -ge 0 -and $m[$i-1].$destino -ge 0){
   $dif+=[math]::Abs($m[$i].$destino-$m[$i-1].$destino);$pares++
  }
 }
 $null=$sesion.Add([pscustomobject]@{
  Fecha=Get-Date -Format 'yyyy-MM-dd HH:mm:ss';Red=$nombre;Destino=$destino;Muestras=$m.Count
  Mediana=if($val.Count){$val[[math]::Floor($val.Count/2)]}else{'—'}
  P95=if($val.Count){$val[([math]::Ceiling($val.Count*.95)-1)]}else{'—'}
  Variacion=if($pares){[math]::Round($dif/$pares,1)}else{'—'}
  FallosPct=[math]::Round(100*($m.Count-$val.Count)/$m.Count,1)
 })
}
function Historial {
 Cabecera (Texto 'Historial' 'History')
 $file=Join-Path $env:LOCALAPPDATA 'PulsoRed\historial.csv'
 $pasado=@()
 if(Test-Path -LiteralPath $file){$pasado=@(Import-Csv -LiteralPath $file -Encoding UTF8)}
 foreach($fila in $pasado){if(!$fila.Destino){$fila|Add-Member -NotePropertyName Destino -NotePropertyValue 'Cloudflare' -Force}}
 $todo=@($pasado+$sesion|Sort-Object Fecha -Unique)
 if(!$todo.Count){Aviso (Texto 'Primero medí el ping con la opción 1 de este menú.' 'Measure ping first using option 1 in this menu.');return}
 Titulo (Texto 'Tiempos en ms  ·  fallos ICMP en %' 'Time in ms  ·  missed ICMP replies in %')
 $ultimos=$todo|Select-Object -Last 16
 if($en){$ultimos=$ultimos|Select-Object @{n='Date';e={$_.Fecha}},@{n='Network';e={$_.Red}},@{n='Target';e={$_.Destino}},@{n='Samples';e={$_.Muestras}},@{n='Median';e={$_.Mediana}},P95,@{n='Jitter';e={$_.Variacion}},@{n='Miss %';e={$_.FallosPct}}}
 $ultimos|Format-Table -AutoSize|Mostrar-Tabla
 if($todo.Count -gt 1){
  $a=$todo[-2];$b=$todo[-1]
  if($a.Red -eq $b.Red -and $a.Destino -eq $b.Destino -and $a.P95 -ne '—' -and $b.P95 -ne '—'){
   Titulo ((Texto 'Cambio de P95 frente a la anterior: {0:+0;-0;0} ms' 'P95 change since last test: {0:+0;-0;0} ms') -f ([int]$b.P95-[int]$a.P95))
  }
 }
 if($sesion.Count -and (Preguntar (Texto '¿Guardar los resúmenes de esta sesión localmente? [s/N]' 'Save summaries from this session locally? [y/N]')) -eq $si){
  $null=New-Item -ItemType Directory -Force -Path (Split-Path $file)
  $todo|Export-Csv -LiteralPath $file -Encoding UTF8 -NoTypeInformation
  Titulo $file
 }
}
function Canal-Sugerido($canales){
 $vecinos=@($canales | Where-Object {$_ -ge 1 -and $_ -le 13})
 if(!$vecinos.Count){return}
 $puntos=foreach($c in 1,6,11){
  $peso=0
  foreach($otro in $vecinos){$peso+=[math]::Max(0,5-[math]::Abs($otro-$c))}
  [pscustomobject]@{Canal=$c;Peso=$peso}
 }
 $min=($puntos|Measure-Object Peso -Minimum).Minimum
 $puntos|Where-Object Peso -eq $min|ForEach-Object Canal
}
function Analizar-Wifi {
 Cabecera (Texto 'Wi-Fi  /  canales' 'Wi-Fi  /  channels')
 $placas=@([Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()|Where-Object NetworkInterfaceType -eq 'Wireless80211')
 if(!$placas.Count){Aviso (Texto 'Windows no detecta una placa Wi-Fi.' 'Windows could not find a Wi-Fi adapter.');return}
 foreach($nic in $placas){
  Titulo "$($nic.Name)  ·  $($nic.OperationalStatus)"
  $canales=@()
  $banda=''
  foreach($fila in (netsh.exe wlan show networks mode=bssid "interface=$($nic.Name)")){
   if($fila -match '^\s*BSSID\s+\d+'){$banda=''}
   if($fila -match '^\s*(?:Band|Banda)\s*:\s*(.+)'){$banda=$Matches[1]}
   if($fila -match '^\s*(?:Canal|Channel)\s*:\s*(\d+)' -and $banda -notmatch '^\s*6'){$canales+=[int]$Matches[1]}
  }
  if(!$canales.Count){Aviso (Texto 'No hay canales visibles o Windows restringe la lectura.' 'No channels visible or Windows restricted access.');continue}
  foreach($grupo in ($canales|Group-Object|Sort-Object {[int]$_.Name})){
   Tramo ((Texto '  Canal {0,3}   ' '  Channel {0,3}   ') -f $grupo.Name) Gray
   Tramo ('■'*[math]::Min(25,$grupo.Count)) Cyan;Escribir "  $($grupo.Count)"
  }
  $opciones=@(Canal-Sugerido $canales)
  if($opciones.Count){Titulo (Texto "2,4 GHz / 20 MHz · canales para probar: $($opciones -join ', ')" "2.4 GHz / 20 MHz · channels to try: $($opciones -join ', ')")}
  Escribir (Texto '  Estima solapamiento por cantidad de radios visibles. No mide ocupación real.' '  Estimates overlap from visible radios. Does not measure actual usage.')
 }
}
function Medir-Mtu {
 Cabecera (Texto 'MTU IPv4  /  sin fragmentación' 'IPv4 MTU  /  no fragmentation')
 $net=Ruta
 $tope=[math]::Min(1500,$net.nic.GetIPProperties().GetIPv4Properties().Mtu)
 $p=[Net.NetworkInformation.Ping]::new()
 $opts=[Net.NetworkInformation.PingOptions]::new(64,$true)
 try{
  foreach($ip in '1.1.1.1','8.8.8.8'){
   $bajo=576;$alto=$tope;$mejor=0;$incierto=$false
   while($bajo -le $alto){
    $n=if($alto -eq $tope -and !$mejor){$alto}else{[int][math]::Floor(($bajo+$alto)/2)}
    $r=$p.Send($ip,900,[byte[]]::new(($n-28)),$opts)
    if($r.Status -eq 'Success'){$mejor=$n;$bajo=$n+1}
    elseif($r.Status -eq 'PacketTooBig'){$alto=$n-1}
    else{$incierto=$true;break}
   }
   if($incierto -or !$mejor){Aviso (Texto "$ip  ·  resultado inconcluso, ICMP sin confirmar." "$ip  ·  inconclusive result, ICMP unconfirmed.")}
   else{Titulo (Texto "$ip  ·  $mejor bytes verificados sin fragmentar (tope probado $tope)." "$ip  ·  $mejor bytes verified without fragmentation (tested up to $tope).")}
  }
 }finally{$p.Dispose()}
 Escribir (Texto '  El resultado depende de la ruta. No se modifica la MTU.' '  Results depend on the route. MTU stays unchanged.')
}
function Siguiente-Porcentaje($actual,$malas,$buenas){
 if($malas -ge 2){return [math]::Max(50,[int]$actual-10)}
 if($buenas -ge 4){return [math]::Min(100,[int]$actual+5)}
 return $actual
}
function Nuevo-Temporal($paths,$tipo,$down,$up){
 $f=[NetLimiter.Service.Filter]::new('PulsoRed-Temporal-'+[guid]::NewGuid().ToString('N'))
 $ff=[NetLimiter.Service.FFPathEqual]::new($paths[0])
 foreach($p in ($paths|Select-Object -Skip 1)){$ff.Values.Add([NetLimiter.Service.AppPathFilterValue]::new($p))}
 $f.Functions.Add($ff)
 $reglas=@([NetLimiter.Service.PriorityRule]::new([NetLimiter.Service.FlowPriority]$tipo))
 if($down){$reglas+=[NetLimiter.Service.LimitRule]::new([NetLimiter.Service.RuleDir]::In,[uint32]($down*125000))}
 if($up){$reglas+=[NetLimiter.Service.LimitRule]::new([NetLimiter.Service.RuleDir]::Out,[uint32]($up*125000))}
 $grupo=$svc.AddFilter($f)
 try{
  foreach($r in $reglas){$r.IsEnabled=$true;$null=$svc.AddRule($grupo.Id,$r)}
  Start-Sleep -Milliseconds 400
  if(@($svc.Rules|Where-Object {$_.FilterId -eq $grupo.Id -and $_.IsActive}).Count -ne $reglas.Count){throw (Texto 'No se activaron todas las reglas.' 'Some rules did not activate.')}
  return $grupo
 }catch{$svc.RemoveFilterDeep($grupo);throw}
}
function Seleccion-Apps($apps,$texto){
 $sel=Campo $texto
 if(!$sel){return}
 foreach($i in ($sel -split '\s*,\s*'|Select-Object -Unique)){
  if($i -notmatch '^[1-9]\d{0,3}$' -or [int]$i -gt $apps.Count){throw (Texto 'Selección inválida.' 'Invalid selection.')}
  $apps[([int]$i-1)].Ruta
 }
}
function Paso-Adaptativo($estado,$ms,$umbral,$carga){
 if($ms -lt 0){$estado.Malas=0;$estado.Buenas=0}
 elseif($ms -gt $umbral){
  $estado.Buenas=0
  if($carga){$estado.Malas++}else{$estado.Malas=0}
 }else{$estado.Malas=0;$estado.Buenas++}
 $nuevo=Siguiente-Porcentaje $estado.Pct $estado.Malas $estado.Buenas
 if($nuevo -ne $estado.Pct){$estado.Pct=$nuevo;$estado.Malas=0;$estado.Buenas=0}
 return $nuevo
}
function Perfil{
 Permiso
 if(!$svc.IsPriorityEnabled){throw (Texto 'Las prioridades de NetLimiter están apagadas.' 'NetLimiter priorities are disabled.')}
 $perfilesApp=@(
  @{Nombre='Gaming';Patron='valorant-win64-shipping|cs2|fortniteclient-win64-shipping|rocketleague|overwatch|r5apex|league of legends|dota2'}
  @{Nombre='Streaming';Patron='obs64|streamlabs|vlc'}
  @{Nombre=(Texto 'Trabajo' 'Work');Patron='ms-teams|teams|zoom|slack|discord'}
  @{Nombre=(Texto 'Descargas' 'Downloads');Patron='steam|steamwebhelper|epicgameslauncher|onedrive|qbittorrent'}
  @{Nombre=(Texto 'Equilibrado' 'Balanced');Patron=''}
  @{Nombre=(Texto 'Competitivo adaptativo' 'Adaptive gaming');Patron='valorant-win64-shipping|cs2|fortniteclient-win64-shipping|rocketleague|overwatch|r5apex|league of legends|dota2'}
 )
 $panel=46
 Espacio-Superior 14
 Cabecera (Texto 'Perfiles temporales' 'Temporary profiles')
 for($j=0;$j -lt $perfilesApp.Count;$j++){Atajo ($j+1) $perfilesApp[$j].Nombre}
 $op=Elegir-Opcion ([string[]](1..$perfilesApp.Count))
 if($op -eq '0'){throw [OperationCanceledException]::new()}
 $panel=84
 $modo=$perfilesApp[([int]$op-1)]
 $apps=@(Aplicaciones)
 if(!$apps.Count){throw (Texto 'No hay aplicaciones disponibles.' 'No applications available.')}
 Tabla $apps
 $patron=$modo.Patron
 $sugeridas=@()
 if($patron){
  $activos=@(Get-Process|ForEach-Object Name)
  $sugeridas=@($apps|Where-Object {$base=[IO.Path]::GetFileNameWithoutExtension($_.App);$base -in $activos -and $base -match "^($patron)$"}|ForEach-Object Ruta)
 }
 $principal=@()
 if($sugeridas.Count){
  Titulo (Texto "Detectadas: $(($sugeridas|ForEach-Object {[IO.Path]::GetFileName($_)}) -join ', ')" "Detected: $(($sugeridas|ForEach-Object {[IO.Path]::GetFileName($_)}) -join ', ')")
  if((Preguntar (Texto '¿Usar estas aplicaciones? [s/N]' 'Use these apps? [y/N]')) -eq $si){$principal=$sugeridas}
 }
 if(!$principal.Count){$principal=@(Seleccion-Apps $apps (Texto 'Apps principales por número, separadas por coma' 'Main app numbers, separated by commas'))}
 if(!$principal.Count){return}
 $adaptar=$op -eq '6'
 $prioridad=if($op -eq '5'){'Normal'}elseif($adaptar){'Critical'}else{'High'}
 $fondo=@();$down=0;$up=0
 if($adaptar){
  if(!$svc.IsLimiterEnabled){throw (Texto 'Los límites de NetLimiter están apagados.' 'NetLimiter limits are disabled.')}
  $fondo=@(Seleccion-Apps $apps (Texto 'Apps de fondo a limitar por número' 'Background app numbers to limit'))
  if(!$fondo.Count){return}
  if($fondo|Where-Object {$_ -in $principal}){throw (Texto 'Una app no puede estar en ambos grupos.' 'An app cannot be in both groups.')}
  $down=Limite (Texto 'Tope inicial de bajada compartido' 'Initial shared download limit')
  $up=Limite (Texto 'Tope inicial de subida compartido' 'Initial shared upload limit')
  if(!$down -and !$up){return}
 }
 $mins=Campo (Texto 'Duración de 1 a 180 minutos (Enter para 30)' 'Duration in minutes, 1 to 180 (Enter for 30)')
 if(!$mins){$mins=30}
 if($mins -notmatch '^\d{1,3}$' -or [int]$mins -notin (1..180)){throw (Texto 'Duración inválida.' 'Invalid duration.')}
 Titulo (Texto "$($modo.Nombre) · $mins min · prioridad $prioridad" "$($modo.Nombre) · $mins min · priority $prioridad")
 $principal|ForEach-Object {Escribir "  + $_"}
 if($adaptar){
  $fondo|ForEach-Object {Escribir "  - $_"}
  Aviso (Texto "Fondo en prioridad baja. Topes de 50 a 100 % de $down / $up Mbps (0 omite)." "Low background priority. Caps range from 50 to 100% of $down / $up Mbps (0 skips).")
 }
 Aviso (Texto 'Las reglas anteriores siguen vigentes. Si cerrás la ventana, revisá Inicio → 3 → 6.' 'Existing rules still apply. If you close the window, check Home → 3 → 6.')
 if((Preguntar (Texto '¿Activar este perfil temporal? [s/N]' 'Activate this temporary profile? [y/N]')) -ne $si){return}
 if($adaptar){$ref=Referencia-Ping}
 $detenido=$false
 $grupos=@();$pct=100;$estado=@{Pct=100;Malas=0;Buenas=0}
 $ping=[Net.NetworkInformation.Ping]::new()
 try{
  $grupos+=Nuevo-Temporal $principal $prioridad 0 0
  if($adaptar){
   $bg=Nuevo-Temporal $fondo Low $down $up
   $grupos+=$bg
   $umbral=$ref.Umbral
   Titulo (Texto "Umbral de ajuste: $umbral ms" "Adjustment threshold: $umbral ms")
  }
  $fin=(Get-Date).AddMinutes([int]$mins)
  Titulo (Texto "Activo hasta $($fin.ToString('HH:mm:ss')) · 0 para terminar" "Active until $($fin.ToString('HH:mm:ss')) · 0 to stop")
  while((Get-Date) -lt $fin){
   if(Tecla-Volver){$detenido=$true;break}
   if($adaptar){
    $r=$ping.Send($ref.IP,800)
    $uso=@(Aplicaciones|Where-Object Ruta -in $fondo)
    $rx=($uso|Measure-Object Baja -Sum).Sum
    $tx=($uso|Measure-Object Sube -Sum).Sum
    $carga=($up -and $tx -ge $up*$pct/200) -or ($down -and $rx -ge $down*$pct/200)
    $ms=if($r.Status -eq 'Success'){$r.RoundtripTime}else{-1}
    if($ms -lt 0){Aviso (Texto 'Sonda sin respuesta. Topes sin cambios.' 'No probe reply. Limits unchanged.')}
    $next=Paso-Adaptativo $estado $ms $umbral $carga
    if($next -ne $pct){
     foreach($regla in @($svc.Rules|Where-Object {$_.FilterId -eq $bg.Id -and $_.GetType().Name -eq 'LimitRule'})){
      $tope=if($regla.Dir -eq 'In'){$down}else{$up}
      $regla.LimitSize=[uint32]($tope*125000*$next/100)
      $null=$svc.UpdateRule($regla)
     }
     $pct=$next
     Titulo (Texto "Topes al $pct % · latencia $($r.RoundtripTime) ms" "Caps at $pct% · latency $($r.RoundtripTime) ms")
    }
   }
   for($k=0;$k -lt 10 -and ![Console]::KeyAvailable;$k++){Start-Sleep -Milliseconds 250}
  }
 }finally{
  $ping.Dispose()
  foreach($f in $grupos){
   try{$svc.RemoveFilterDeep($f);Titulo (Texto "Retirado $($f.Name)" "Removed $($f.Name)")}catch{$detenido=$false;Aviso (Texto "Revisá $($f.Name) en Inicio → 3 → 6." "Check $($f.Name) in Home → 3 → 6.")}
  }
 }
 if($detenido){throw [OperationCanceledException]::new()}
}
function Restaurar-Red {
 Cabecera (Texto 'Recuperación' 'Recovery')
 if(!$admin){throw (Texto 'Abrí como administrador para restaurar.' 'Run as administrator to restore settings.')}
 $win=@(Get-NetQosPolicy|Where-Object Name -match '^PulsoRed-[a-f0-9]{32}$')
 $nl=@()
 if($svc){$nl=@($svc.Filters|Where-Object Name -match '^PulsoRed-(Temporal-[a-f0-9]{32}|.+-\d{6})$')}
 else{Aviso (Texto 'No se revisarán reglas de NetLimiter. El servicio no está disponible.' 'NetLimiter rules will be skipped. Service unavailable.')}
 Titulo (Texto "Windows: $($win.Count) reglas  ·  NetLimiter: $($nl.Count) grupos" "Windows: $($win.Count) rules  ·  NetLimiter: $($nl.Count) groups")
 foreach($q in $win){Escribir "  $($q.AppPathName)  $($q.Name)"}
 foreach($f in $nl){Escribir "  $($f.Name)"}
 if(($win.Count+$nl.Count) -and (Preguntar (Texto '¿Retirar las reglas y grupos listados de PulsoRed? Escribí RETIRAR' 'Remove the listed PulsoRed rules and groups? Type REMOVE')) -eq (Texto 'RETIRAR' 'REMOVE')){
  foreach($q in $win){Remove-NetQosPolicy -Name $q.Name -Confirm:$false}
  foreach($f in $nl){$svc.RemoveFilterDeep($f)}
  Titulo (Texto 'Reglas retiradas. Revisá el detalle en 4.' 'Rules removed. Check option 4 for details.')
 }
 foreach($nic in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()){
  $archivo=Join-Path $env:LOCALAPPDATA ("PulsoRed\dns-"+([guid]$nic.Id).ToString('B')+'.json')
  if(Test-Path -LiteralPath $archivo){Cambiar-Dns $nic (Estado-Dns $nic) '6'}
 }
 $marca=Join-Path $env:LOCALAPPDATA 'PulsoRed\tcp-disabled.txt'
 if((Test-Path -LiteralPath $marca) -and (Estado-Tcp) -eq 'Normal'){
  if((Preguntar (Texto '¿Volver a desactivar el ajuste TCP global? [s/N]' 'Disable global TCP auto-tuning again? [y/N]')) -eq $si){
   Ajustar-Tcp Disabled
   Remove-Item -LiteralPath $marca
  }
 }
}
function Elegir-Opcion($validas,[switch]$Inicio){
 if($Inicio){Atajo 0 (Texto 'Salir' 'Exit') Yellow}else{Atajo 0 (Texto 'Volver' 'Back') Yellow}
 while($true){
  $id=Preguntar (Texto 'Opción' 'Option') -Menu
  if($id -eq '0' -or $id -in $validas){return $id}
  Aviso (Texto 'Elegí un número del menú.' 'Choose a number from the menu.')
 }
}
function Esperar-Volver {
 $null=Elegir-Opcion @()
}
function Campo($texto){
 Preguntar (Texto "$texto · 0 para volver" "$texto · 0 to go back")
}
function Menu($vista,$wifi=$false){
 $vistaLocal=if($en){@{Inicio='Home';'Opciones avanzadas'='Advanced options';'Prioridades y reglas'='Priorities and rules'}[$vista]}else{$vista}
 $panel=if($vista -eq 'Inicio'){36}elseif($vista -eq 'Opciones avanzadas'){48}else{58}
 $filas=if($vista -eq 'Inicio'){14}else{16}
 Espacio-Superior $filas
 Cabecera $vistaLocal
 Escribir ''
 # La misma lista define los números visibles y las acciones permitidas.
 $items=switch($vista){
  'Inicio'{
   (Texto 'Probar mi conexión' 'Test my connection')
   (Texto 'Ver consumo por programa' 'View usage by app')
   (Texto 'Prioridades y reglas' 'Priorities and rules')
   (Texto 'Opciones avanzadas' 'Advanced options')
   (Texto 'Optimizar automáticamente' 'Optimize automatically')
  }
  'Prioridades y reglas'{
   (Texto 'Priorizar una app o limitar su subida (Windows)' 'Prioritize an app or cap its upload (Windows)')
   (Texto 'Activar un perfil temporal (NetLimiter)' 'Start a temporary profile (NetLimiter)')
   (Texto 'Crear un grupo con límites o prioridad (NetLimiter)' 'Set group limits or priority (NetLimiter)')
   (Texto 'Ver reglas' 'View rules')
   (Texto 'Quitar una regla de Windows' 'Remove a Windows rule')
   (Texto 'Quitar un grupo de NetLimiter' 'Remove a NetLimiter group')
   (Texto 'Recuperación de reglas, DNS y TCP' 'Recover rules, DNS and TCP settings')
  }
  'Opciones avanzadas'{
   (Texto 'Medir ping y detectar cortes' 'Measure ping and detect interruptions')
   (Texto 'Probar el ping con descargas y subidas' 'Test ping during downloads and uploads')
   (Texto 'Revisar el router y la ruta a Internet' 'Check the router and internet route')
   (Texto 'Probar el tamaño de los paquetes (MTU)' 'Test packet size (MTU)')
   (Texto 'Comparar pruebas anteriores' 'Compare previous tests')
   (Texto 'Comparar o cambiar DNS' 'Compare or change DNS')
   if($wifi){(Texto 'Buscar un canal Wi-Fi menos ocupado' 'Find a less crowded Wi-Fi channel')}
  }
 }
 for($i=0;$i -lt $items.Count;$i++){
  $color=if($vista -eq 'Inicio'){@('Green','Cyan','Magenta','Gray','Green')[$i]}
   elseif($vista -eq 'Prioridades y reglas' -and $i -ge 4){'Yellow'}else{'Cyan'}
  Atajo ($i+1) $items[$i] $color
 }
 Escribir ''
 Elegir-Opcion ([string[]](1..$items.Count)) -Inicio:($vista -eq 'Inicio')
}
function Referencia-Muestra($m){
 $datos=foreach($nombre in 'Google','Cloudflare'){
  $v=@($m|ForEach-Object {$_.$nombre}|Where-Object {$_ -ge 0}|Sort-Object)
  if($v.Count){
   [pscustomobject]@{Destino=$nombre;Respuestas=$v.Count;Ping=$v[[math]::Floor($v.Count/2)];Maximo=$v[-1]}
  }
 }
 $datos|Sort-Object @{Expression='Respuestas';Descending=$true},Ping|Select-Object -First 1
}
function Resumen-Rapido($m){
 $total=$m.Count
 $local=@($m|Where-Object {$_.Router -lt 0 -or $_.Router -gt 10}).Count
 $sinRed=@($m|Where-Object {$_.Google -lt 0 -and $_.Cloudflare -lt 0}).Count
 $parcial=@($m|Where-Object {($_.Google -lt 0) -xor ($_.Cloudflare -lt 0)}).Count
 # Comparar tiempos del mismo destino para no confundir rutas distintas con picos.
 $ref=Referencia-Muestra $m
 if(!$ref){Aviso (Texto 'Sin respuesta de Internet. Probá abrir una página.' 'No internet replies. Try opening a web page.')}
 elseif($sinRed){Aviso (Texto "Internet sin respuesta en $sinRed de $total intentos. Repetí la prueba." "No internet reply in $sinRed of $total attempts. Test again.")}
 elseif($ref.Maximo -gt ($ref.Ping+30)){Aviso (Texto 'Hubo un salto de ping. Podrías notar tirones.' 'Ping spiked. You may notice stuttering.')}
 elseif($ref.Ping -gt 50){Aviso (Texto 'Ping elevado en la ruta medida. Podrías notar retrasos.' 'High ping on the tested route. You may notice delays.')}
 elseif($parcial){Titulo (Texto 'Internet respondió en cada intento, con fallos parciales.' 'Internet responded every time, with some missing replies.')}
 elseif($local){Titulo (Texto 'Internet respondió en cada intento.' 'Internet responded every time.')}
 else{Escribir (Texto '  Conexión estable durante la prueba.' '  Stable connection during the test.') -ForegroundColor Green}
 if($ref){Escribir (Texto "  Ruta de referencia  ·  Ping habitual $($ref.Ping) ms  ·  Máximo $($ref.Maximo) ms" "  Reference route  ·  Typical ping $($ref.Ping) ms  ·  Peak $($ref.Maximo) ms")}
 if($local){Aviso (Texto "Router lento o sin respuesta en $local de $total intentos." "Router slow or unresponsive in $local of $total attempts.")}
 else{Escribir (Texto '  Conexión al router estable.' '  Stable connection to the router.') -ForegroundColor Green}
 if($parcial){Escribir (Texto "  En $parcial de $total intentos respondió solo uno de los dos servidores." "  Only one of the two servers replied in $parcial of $total attempts.") -ForegroundColor Gray}
}
function Rapida {
 $panel=70
 Limpiar-Pantalla
 $net=Ruta -Silencio
 Titulo (Texto "Probando $($net.nic.Name) durante unos 8 segundos…" "Testing $($net.nic.Name) for about 8 seconds…")
 $dest=@($net.gw,'1.1.1.1','8.8.8.8')
 $ping=foreach($h in $dest){New-Object Net.NetworkInformation.Ping}
 try{
  Tramo '  '
  $m=foreach($i in 1..8){
   $sw=[Diagnostics.Stopwatch]::StartNew()
   $ts=foreach($j in 0..2){$ping[$j].SendPingAsync($dest[$j],900)}
   $ms=foreach($t in $ts){try{if($t.Result.Status -eq 'Success'){$t.Result.RoundtripTime}else{-1}}catch{-1}}
   [pscustomobject]@{Router=$ms[0];Cloudflare=$ms[1];Google=$ms[2]}
   Start-Sleep -Milliseconds ([int][math]::Max(1,1000-$sw.ElapsedMilliseconds))
   Tramo '■■' Cyan
  }
 }finally{foreach($p in $ping){$p.Dispose()}}
 Escribir ''
 Registrar-Medicion $m $net.nic.Name
 Resumen-Rapido $m
}
function Ruta([switch]$Silencio){
 $ruta=Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' | Where-Object {$_.NextHop -ne '0.0.0.0' -and $_.State -ne 'Dead'} | Sort-Object {$_.RouteMetric+$_.InterfaceMetric} | Select-Object -First 1
 if(!$ruta){throw (Texto 'No hay puerta de enlace IPv4. Revisá la conexión.' 'No IPv4 gateway. Check your connection.')}
 $nic=[Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()|Where-Object Name -eq $ruta.InterfaceAlias|Select-Object -First 1
 if(!$nic){throw (Texto 'No se encontró la placa activa.' 'Active adapter not found.')}
 if(!$Silencio){
 if((Ancho) -lt 61){Titulo ("{0}  ·  {1:N0} Mbps" -f $nic.Name,($nic.Speed/1e6))}else{Titulo ((Texto "{0}   /   enlace {1:N0} Mbps   /   router {2}" "{0}   /   link {1:N0} Mbps   /   router {2}") -f $nic.Name,($nic.Speed/1e6),$ruta.NextHop)}
 if($nic.NetworkInterfaceType -eq 'Wireless80211'){
 netsh.exe wlan show interfaces | Select-String 'Se.al\s+:|Signal\s+:|Canal\s+:|Channel\s+:'|ForEach-Object {Escribir $_.Line}
 }
 }
 @{nic=$nic;gw=$ruta.NextHop}
}
function Aplicaciones {
 if(!$svc){throw (Texto 'NetLimiter no está disponible.' 'NetLimiter is unavailable.')}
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
 Linea (Texto 'TRÁFICO  /  Mbps' 'TRAFFIC  /  Mbps')
 Tramo ('   #  '+(Texto 'Programa' 'App').PadRight($col)) Gray
 Tramo ((Texto '↓ Baja' '↓ Down').PadLeft(10)) Cyan
 Tramo ((Texto '↑ Sube' '↑ Up').PadLeft(10)) Magenta
 if($bar){Tramo (Texto '   Actividad' '   Activity') Gray}
 Escribir ''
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
  Escribir ''
 }
 if(!$apps.Count){Aviso (Texto 'Todavía no hay aplicaciones con tráfico visible.' 'No apps with visible traffic yet.')}
 if($bar){Escribir (Texto '  Barras relativas al programa con más tráfico.' '  Bars are relative to the busiest app.') -ForegroundColor Gray}
}
function Tecla-Volver {
 if([Console]::KeyAvailable){return [Console]::ReadKey($true).KeyChar -eq '0'}
 return $false
}
function Monitor {
 $anterior=''
 do{
  $limite=[math]::Max(1,[math]::Min(15,($Host.UI.RawUI.WindowSize.Height-13)))
  $apps=@(Aplicaciones|Select-Object -First $limite)
  $layout="$($apps.Count)-$(Medidas)-$limite"
  if($layout -ne $anterior){Limpiar-Pantalla;$anterior=$layout}
  else{$ui.Lineas.Clear();try{[Console]::SetCursorPosition(0,0)}catch{Limpiar-Pantalla}}
  Cabecera (Texto 'En vivo' 'Live usage')
  Tabla $apps
  Escribir ''
  Titulo (Texto '0  Volver' '0  Back')
  Start-Sleep -Milliseconds 1000
 }until(Tecla-Volver)
}
function Medir([int]$n,[int]$alerta=50){
 Limpiar-Pantalla
 Cabecera (Texto 'Diagnóstico' 'Diagnostics')
 $net=Ruta
 $dest=@($net.gw,'1.1.1.1','8.8.8.8')
 $ping=foreach($h in $dest){New-Object Net.NetworkInformation.Ping}
 $old=$net.nic.GetIPv4Statistics()
 $timer=[Diagnostics.Stopwatch]::StartNew()
 $m=New-Object Collections.ArrayList
 $tot=@{};$siguienteAviso=0;$picos=@{}
 Escribir ''
 Linea (Texto 'EN VIVO  /  ms y Mbps' 'LIVE  /  ms and Mbps')
 $compacto=(Ancho) -lt 63
 if($compacto){Tramo ('{0,4}{1,6}{2,6}{3,6}{4,9}' -f 'N°','LAN','CF','G',(Texto '↓ Baja' '↓ Down')) Cyan}else{
  Tramo (' {0,-7}{1,9}{2,13}{3,10}' -f (Texto 'Muestra' 'Sample'),'Router','Cloudflare','Google') Gray
  Tramo ('{0,11}' -f (Texto '↓ Baja' '↓ Down')) Cyan
 }
 Escribir ('{0,9}' -f (Texto '↑ Sube' '↑ Up')) -ForegroundColor Magenta
 try{
 for($i=1;$i -le $n;$i++){
 $tasks=foreach($j in 0..2){$ping[$j].SendPingAsync($dest[$j],900)}
 $ms=foreach($t in $tasks){try{if($t.Result.Status -eq 'Success'){$t.Result.RoundtripTime}else{-1}}catch{-1}}
 $pico=$ms[0] -notin (0..10) -or (($ms[1] -lt 0 -or $ms[1] -gt $alerta) -and ($ms[2] -lt 0 -or $ms[2] -gt $alerta))
 if($svc -and ($i%3 -eq 1 -or $pico)){
 try{
  $uso=@(Aplicaciones)
  foreach($a in $uso){
   if(!$tot.ContainsKey($a.App)){$tot[$a.App]=0.0}
   $tot[$a.App]+=$a.Sube
  }
  if($pico -and $uso.Count -and ($uso[0].Baja+$uso[0].Sube) -gt 0){
   $nombreApp=$uso[0].App
   $picos[$nombreApp]++
  }
 }catch{Aviso (Texto 'Consumo por app temporalmente no disponible.' 'App usage temporarily unavailable.')}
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
  $val=$ms[$j];$tope=if($j){$alerta}else{10}
  $color=if($val -lt 0){'Red'}elseif($val -gt $tope){'Yellow'}else{'Green'}
  $label=if($val -lt 0){'—'}else{[string]$val}
  if($compacto){Tramo $label.PadLeft(6) $color}else{Tramo $label.PadLeft(@(9,13,10)[$j]) $color}
 }
 if($compacto){Tramo ('{0,9:N2}' -f $down) Cyan}else{Tramo ('{0,11:N2}' -f $down) Cyan}
 Escribir ('{0,9:N2}' -f $up) -ForegroundColor Magenta
 if($i -ge $siguienteAviso -and $pico){
  Aviso (Texto "Muestra $i · demora o fallo en el router o en ambos destinos." "Sample $i · router or both targets slow or unresponsive.")
  $siguienteAviso=$i+5
 }
 }
 }finally{foreach($p in $ping){$p.Dispose()}}
 Escribir ''
 Linea (Texto 'RESUMEN  /  ms' 'SUMMARY  /  ms')
 if($compacto){Titulo (Texto 'Destino     Med   P95   Máx  Fallos' 'Target      Med   P95  Peak  Missed')}else{Titulo (Texto 'Destino      Mediana     P95      Máx   Variación  Fallos' 'Target        Median     P95     Peak      Jitter  Missed')}
 foreach($key in 'Router','Cloudflare','Google'){
 $v=@($m | ForEach-Object {$_.$key} | Where-Object {$_ -ge 0}|Sort-Object)
 if(!$v.Count){Aviso (Texto "$key sin respuestas" "$key did not respond");continue}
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
 Escribir ($format -f ($n-$v.Count),$n) -ForegroundColor $color
 }
 Escribir ''
 Linea (Texto 'LECTURA DE LA RED' 'NETWORK ANALYSIS') Magenta
 if(!$compacto){Escribir (Texto '  Variación = cambio medio entre respuestas consecutivas.' '  Jitter = average change between consecutive replies.') -ForegroundColor Gray}
 $local=@($m|Where-Object {$_.Router -lt 0 -or $_.Router -gt 10}).Count
 $ext=@($m|Where-Object {($_.Cloudflare -gt $alerta -or $_.Cloudflare -lt 0) -and ($_.Google -gt $alerta -or $_.Google -lt 0) -and $_.Router -in (0..10)})
 $busy=@($ext|Where-Object {$_.SubeMbps -ge 20 -or $_.BajaMbps -ge 300}).Count
 if($local){Aviso (Texto "$local muestras con demora local o sin respuesta. Revisá señal, cable y carga del router." "$local slow or missing local replies. Check signal, cable and router load.")}
 if($ext.Count){Aviso (Texto "$($ext.Count) picos o fallos simultáneos fuera de la red local. $busy coincidieron con tráfico alto de la PC." "$($ext.Count) simultaneous spikes or failures beyond the local network. $busy coincided with high PC traffic.")
 if($busy){Aviso (Texto 'Probá prioridad alta para tu aplicación principal y baja para las descargas.' 'Try high priority for your main app and low priority for downloads.')}else{Aviso (Texto 'Antes de bajar los límites, revisá otros dispositivos y la conexión de tu proveedor.' 'Check other devices and your ISP connection before lowering limits.')}}
 $aislados=@($m|Where-Object {$_.Cloudflare -lt 0 -or $_.Google -lt 0 -or $_.Cloudflare -gt $alerta -or $_.Google -gt $alerta}).Count
 if(!$local -and !$ext.Count -and $aislados){Titulo (Texto "En $aislados muestras falló o tardó un solo destino. Sin fallos simultáneos." "One target was slow or missing in $aislados samples. No simultaneous failures.")}
 if(!$local -and !$aislados){Titulo (Texto 'Sin picos simultáneos. Mantené los ajustes actuales.' 'No simultaneous spikes. Keep your current settings.')}
 if($picos.Count){
  $primero=$picos.GetEnumerator()|Sort-Object Value -Descending|Select-Object -First 1
  Titulo (Texto "Mayor tráfico durante $($primero.Value) alertas: $($primero.Key)" "Most traffic during $($primero.Value) alerts: $($primero.Key)")
  Escribir (Texto '  Una coincidencia de tiempo no demuestra que esa app causó el pico.' '  Timing alone does not prove the app caused the spike.')
 }
 Registrar-Medicion $m $net.nic.Name
 $top=$tot.GetEnumerator()|Sort-Object Value -Descending|Select-Object -First 1
 if($top.Value -gt 0){Titulo (Texto "Mayor subida acumulada: $($top.Key)" "Highest total upload: $($top.Key)")}
 if($Prueba -or (Preguntar (Texto '¿Guardar CSV en tu carpeta de usuario? [s/N]' 'Save a CSV in your user folder? [y/N]')) -ne $si){return}
 $out=Join-Path $HOME ('Informe-'+(Get-Date -Format yyyyMMdd-HHmmss)+'.csv')
 $m|Export-Csv $out -NoTypeInformation -UseCulture -Encoding UTF8
 Escribir (Texto "  Guardado en $out" "  Saved to $out")
}
function Reglas {
 foreach($f in $svc.Filters){
 foreach($r in $svc.Rules | Where-Object {$_.FilterId -eq $f.Id -and ($_.GetType().Name -in 'PriorityRule','LimitRule')}){
 $detalle=if($r.GetType().Name -eq 'PriorityRule'){(Texto "Prioridad $($r.Priority)" "Priority $($r.Priority)")}else{"$($r.Dir) $($r.LimitSize/125000) Mbps"}
 [pscustomobject]@{Filtro=$f.Name;Regla=$detalle;Activa=$r.IsActive;Id=$r.Id}
 }
 }
}
function Permiso {
 if(!$svc){throw (Texto 'Usá las opciones 1 y 5 de Windows.' 'Use Windows options 1 and 5.')}
 if(!$admin){throw (Texto 'Ejecutá el mismo comando en Windows PowerShell como administrador.' 'Run the same command in Windows PowerShell as administrator.')}
 if($svc.License.IsExpired){throw (Texto 'La licencia venció. Usá las opciones 1 y 5.' 'License expired. Use options 1 and 5.')}
}
function Limite($texto){
 $v=(Campo (Texto "$texto en Mbps (Enter para omitir)" "$texto in Mbps (Enter to skip)")).Replace(',','.')
 if(!$v){return 0}
 if($v -notmatch '^\d{1,5}(\.\d{1,3})?$' -or [double]$v -gt 10000){throw (Texto 'Ingresá de 0 a 10000 Mbps.' 'Enter a value from 0 to 10000 Mbps.')}
 return [double]$v
}
function Crear-Regla {
 Permiso
 $apps=@(Aplicaciones)
 Tabla $apps
 $paths=@(Seleccion-Apps $apps (Texto 'Apps por número, separadas por coma' 'App numbers, separated by commas'))
 if(!$paths.Count){return}
 $own=@($svc.Filters|Where-Object Name -like 'PulsoRed-*')
 foreach($f in $own){foreach($fun in $f.Functions){foreach($v in $fun.Values){if($v.Path -in $paths){throw (Texto "Ya pertenece a $($f.Name). Retirá ese grupo antes de cambiarlo." "Already in $($f.Name). Remove that group before changing it.")}}}}
 Atajo 1 (Texto 'Alta' 'High');Atajo 2 'Normal';Atajo 3 (Texto 'Baja' 'Low');Atajo 4 (Texto 'Solo límites' 'Limits only')
 $op=Elegir-Opcion @('1','2','3','4')
 if($op -eq '0'){throw [OperationCanceledException]::new()}
 $prioridad=@{'1'='High';'2'='Normal';'3'='Low';'4'='None'}[$op]
 if($op -ne '4' -and !$svc.IsPriorityEnabled){throw (Texto 'Prioridades desactivadas en NetLimiter.' 'NetLimiter priorities are disabled.')}
 $down=0;$up=0
 if($op -eq '4' -or (Preguntar (Texto '¿Agregar topes compartidos? [s/N]' 'Add shared limits? [y/N]')) -eq $si){
 if(!$svc.IsLimiterEnabled){throw (Texto 'Limitador apagado en NetLimiter.' 'NetLimiter limits are disabled.')}
 $down=Limite (Texto 'Bajada' 'Download');$up=Limite (Texto 'Subida' 'Upload')
 }
 if($op -eq '4' -and !$down -and !$up){return}
 $nombre='PulsoRed-'+[IO.Path]::GetFileNameWithoutExtension($paths[0])+'-'+(Get-Date -Format HHmmss)
 Titulo (Texto "$nombre   $prioridad   |   Baja $down   Sube $up Mbps   |   0 omite el tope" "$nombre   $prioridad   |   Down $down   Up $up Mbps   |   0 means unlimited")
 $paths|ForEach-Object {Escribir "  $_"}
 Aviso (Texto 'Persistente en esta PC. Las reglas existentes de Windows y NetLimiter siguen vigentes.' 'Persists on this PC. Existing Windows and NetLimiter rules still apply.')
 Reglas | Where-Object Activa | Format-Table $camposRegla[0..1] | Mostrar-Tabla
 if((Preguntar (Texto '¿Aplicar este grupo? [s/N]' 'Apply this group? [y/N]')) -ne $si){return}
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
 if($ok.Count -ne $rules.Count){throw (Texto 'NetLimiter no confirmó todas las reglas.' 'NetLimiter did not confirm every rule.')}
 Titulo (Texto 'Grupo activo. Podés retirarlo desde Inicio → 3 → 6.' 'Group active. Remove it from Home → 3 → 6.')
 }catch{$svc.RemoveFilterDeep($created);throw}
}
function Retirar {
 Permiso
 $list=@($svc.Filters|Where-Object Name -like 'PulsoRed-*')
 if(!$list.Count){Titulo (Texto 'Todavía no hay grupos creados por PulsoRed.' 'No groups created by PulsoRed yet.');return}
 for($i=0;$i -lt $list.Count;$i++){Escribir "  $($i+1)  $($list[$i].Name)"}
 $num=Campo (Texto 'Grupo a retirar' 'Group to remove')
 if($num -notmatch '^[1-9]\d{0,3}$' -or [int]$num -gt $list.Count){return}
 $f=$list[([int]$num-1)]
 Reglas | Where-Object Filtro -eq $f.Name | Format-Table $camposRegla | Mostrar-Tabla
 if((Preguntar (Texto "¿Eliminar $($f.Name) y sus reglas? [s/N]" "Delete $($f.Name) and its rules? [y/N]")) -eq $si){
 $svc.RemoveFilterDeep($f)
 Titulo (Texto 'Grupo retirado.' 'Group removed.')
 }
}
function Politica-Windows([switch]$Quitar){
 if(!$admin){throw (Texto 'Abrí Windows PowerShell como administrador y ejecutá el mismo comando.' 'Run the same command in Windows PowerShell as administrator.')}
 $actual=@(Get-NetQosPolicy)
 if($Quitar){
  $propias=@($actual|Where-Object Name -match '^PulsoRed-[a-f0-9]{32}$')
  if(!$propias.Count){Titulo (Texto 'Sin reglas de Windows creadas por PulsoRed.' 'No Windows rules created by PulsoRed.');return}
  for($i=0;$i -lt $propias.Count;$i++){Escribir "  $($i+1)  $($propias[$i].AppPathName)"}
  $i=Campo (Texto 'Número a retirar' 'Number to remove')
  if($i -notmatch '^[1-9]\d{0,4}$' -or [int]$i -gt $propias.Count){return}
  $q=$propias[([int]$i-1)]
  if((Preguntar (Texto "¿Retirar la regla de $($q.AppPathName)? [s/N]" "Remove the rule for $($q.AppPathName)? [y/N]")) -eq $si){
   Remove-NetQosPolicy -Name $q.Name -Confirm:$false
   if((Get-NetQosPolicy).Name -contains $q.Name){throw (Texto 'Windows aún muestra la regla.' 'Windows still shows the rule.')}
   Titulo (Texto 'Regla retirada.' 'Rule removed.')
  }
  return
 }
 $nombres=@(Get-Process|Where-Object {$_.Name -notin 'System','Idle','Registry','svchost' -and $_.Name -match '^[\p{L}\d ._()-]+$'}|Select-Object -ExpandProperty Name -Unique|Sort-Object)
 $busca=Campo (Texto 'Parte del nombre del programa (Enter muestra todos)' 'Part of the app name (Enter to show all)')
 $lista=@($nombres|Where-Object {$_.IndexOf($busca,[StringComparison]::OrdinalIgnoreCase) -ge 0})
 if(!$lista.Count){Aviso (Texto 'No hay coincidencias.' 'No matches.');return}
 for($i=0;$i -lt $lista.Count;$i++){Escribir "  $($i+1)  $($lista[$i]).exe"}
 $i=Campo (Texto 'Número de programa' 'App number')
 if($i -notmatch '^[1-9]\d{0,4}$' -or [int]$i -gt $lista.Count){return}
 $exe=$lista[([int]$i-1)]+'.exe'
 if($actual.AppPathName -contains $exe){throw (Texto "Ya existe una política para $exe. Revisá la opción 4." "A policy already exists for $exe. Check option 4.")}
 Aviso (Texto 'DSCP marca tráfico saliente. Depende de que la red respete esas marcas.' 'DSCP marks outgoing traffic. Your network must honor these markings.')
 Atajo 1 (Texto 'Alta (46)' 'High (46)');Atajo 2 (Texto 'Baja (8)' 'Low (8)');Atajo 3 (Texto 'Solo tope de subida' 'Upload cap only')
 $op=Elegir-Opcion @('1','2','3')
 if($op -eq '0'){throw [OperationCanceledException]::new()}
 $params=@{Name='PulsoRed-'+[guid]::NewGuid().ToString('N');AppPathNameMatchCondition=$exe}
 if($op -eq '3'){
  $mb=Limite (Texto 'Subida' 'Upload')
  if(!$mb){return}
  $params.ThrottleRateActionBitsPerSecond=[uint64]($mb*1000000)
  $accion=(Texto "tope de subida de $mb Mbps" "upload cap of $mb Mbps")
 }else{
  $params.DSCPAction=if($op -eq '1'){46}else{8}
  $accion="DSCP $($params.DSCPAction)"
 }
 if((Preguntar (Texto "¿Aplicar $accion a todos los procesos $exe de esta PC de forma persistente? [s/N]" "Permanently apply $accion to every $exe process on this PC? [y/N]")) -ne $si){return}
 $null=New-NetQosPolicy @params
 Get-NetQosPolicy -Name $params.Name | Format-List Name,AppPathName,ThrottleRate,DSCPValue | Mostrar-Tabla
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

 }catch{$svc=$null;Aviso (Texto "Modo diagnóstico. $($_.Exception.GetBaseException().Message)" "Diagnostic mode. $($_.Exception.GetBaseException().Message)")}
}
if($Prueba){
 if($svc){$apps=@(Aplicaciones);Tabla ($apps|Select-Object -First 4);Reglas|Format-Table $camposRegla}
 Medir 3
 return
}
$vista='Inicio'
:panelPrincipal while($true){
 try{
  Limpiar-Pantalla
  $wifi=$false
  if($vista -eq 'Opciones avanzadas'){
   $wifi=try{(Ruta -Silencio).nic.NetworkInterfaceType -eq 'Wireless80211'}catch{$false}
  }
  $opcion=Menu $vista $wifi
  if($opcion -eq '0'){
   if($vista -eq 'Inicio'){return}
   $vista='Inicio'
   continue panelPrincipal
  }
  Limpiar-Pantalla
  switch("$vista/$opcion"){
   'Inicio/1'{Rapida}
   'Inicio/2'{
    if($svc){Monitor;continue panelPrincipal}
    Start-Process -FilePath "$env:windir\System32\resmon.exe" -WindowStyle Normal
    Titulo (Texto 'En la ventana que se abrió, elegí la pestaña Red.' 'Select the Network tab in the new window.')
   }
   'Inicio/3'{$vista='Prioridades y reglas';continue panelPrincipal}
   'Inicio/4'{$vista='Opciones avanzadas';continue panelPrincipal}
   'Inicio/5'{Optimizar-Red}
   'Prioridades y reglas/1'{Cabecera (Texto 'Prioridad de Windows' 'Windows priority');Politica-Windows}
   'Prioridades y reglas/2'{Perfil}
   'Prioridades y reglas/3'{Cabecera (Texto 'Nuevo grupo' 'New group');Crear-Regla}
   'Prioridades y reglas/4'{Limpiar-Pantalla;Cabecera (Texto 'Reglas' 'Rules');if($svc){Reglas|Format-Table $camposRegla|Mostrar-Tabla};Get-NetQosPolicy | Select-Object Name,AppPathName,@{n=(Texto 'Tope subida Mbps (0 sin límite)' 'Upload Mbps (0 unlimited)');e={$_.ThrottleRate/1e6}}|Format-Table|Mostrar-Tabla}
   'Prioridades y reglas/5'{Cabecera (Texto 'Retirar regla' 'Remove rule');Politica-Windows -Quitar}
   'Prioridades y reglas/6'{Cabecera (Texto 'Retirar grupo' 'Remove group');Retirar}
   'Prioridades y reglas/7'{Restaurar-Red}
   'Opciones avanzadas/1'{
    $n=Campo (Texto 'Segundos de análisis (5 a 900, Enter para 30)' 'Test duration in seconds, 5 to 900 (Enter for 30)')
    if(!$n){$n=30}
    if($n -notmatch '^\d{1,3}$' -or [int]$n -lt 5 -or [int]$n -gt 900){throw (Texto 'Duración inválida.' 'Invalid duration.')}
    $lim=Campo (Texto 'Alerta de latencia en ms (1 a 999, Enter para 50)' 'Ping alert in ms, 1 to 999 (Enter for 50)')
    if(!$lim){$lim=50}
    if($lim -notmatch '^\d{1,3}$' -or [int]$lim -lt 1){throw (Texto 'Umbral inválido.' 'Invalid threshold.')}
    Medir -n ([int]$n) -alerta ([int]$lim)
   }
   'Opciones avanzadas/2'{Prueba-Carga}
   'Opciones avanzadas/3'{Salud;continue panelPrincipal}
   'Opciones avanzadas/4'{Medir-Mtu}
   'Opciones avanzadas/5'{Historial}
   'Opciones avanzadas/6'{Panel-Dns;continue panelPrincipal}
   'Opciones avanzadas/7'{Analizar-Wifi}
  }
 }catch [OperationCanceledException]{continue panelPrincipal}
 catch{Aviso $_.Exception.GetBaseException().Message}
 Esperar-Volver
}
