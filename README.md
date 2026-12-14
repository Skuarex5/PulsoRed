# PulsoRed

Terminal en español para analizar la conexión de una PC Windows y repartir el ancho de banda entre sus aplicaciones. Funciona por Ethernet y Wi-Fi. Cada equipo de la red se administra por separado.

## Inicio sin instalación

En Windows PowerShell 5.1, reemplazá USUARIO por el propietario del repositorio público. Revisá el [código](PulsoRed.ps1) antes de ejecutarlo. El comando obtiene una versión fija en memoria sin guardar el script.

```powershell
$url = 'https://raw.githubusercontent.com/USUARIO/PulsoRed/4c56ddcf63fd7dca58b033279e1c0b5e479bb067/PulsoRed.ps1'
$codigo = Invoke-RestMethod -Uri $url
& ([scriptblock]::Create($codigo))
```

Iniciá en modo normal para medir. Para guardar o quitar reglas, ejecutá el mismo comando en una consola de administrador. Las reglas persisten al salir y se confirman antes de aplicarse.

## Uso

1. Medí entre 5 y 900 segundos. Probá un minuto en reposo y otro con tu actividad habitual. Las sondas consultan al router, Cloudflare y Google. El p95 indica la latencia que no superó el 95 % de las respuestas válidas. Un fallo de ICMP no demuestra pérdida en una aplicación. El CSV solo se guarda si lo pedís.
2. Revisá el consumo. Sin NetLimiter se abre el Monitor de recursos de Windows. Elegí la pestaña Red.
3. Con NetLimiter 5 instalado y habilitado, seleccioná programas por número y elegí prioridad o topes compartidos en Mbps.
4. Retirá un grupo creado por PulsoRed.
5. Consultá las reglas existentes. Un límite anterior puede seguir afectando a una app priorizada.
6. Usá las políticas QoS de Windows para marcar tráfico saliente con DSCP o limitar la subida de un ejecutable. El marcado depende de la red y no reserva velocidad. Requiere el módulo NetQoS de Windows.
7. Quitá una política de Windows creada por PulsoRed.

Para usar exclusivamente Windows, agregá `-SinMotor` al final de la última línea de inicio. Los umbrales de diagnóstico son orientativos. La app no modifica el router ni descarga controladores.
