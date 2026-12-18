# PulsoRed

**Abrí `PulsoRed.cmd` y elegí 1 para español o 2 para inglés.** En Inicio, elegí **1** para probar la conexión en unos 8 segundos. La prueba no cambia nada.

![Selector de idioma al iniciar PulsoRed](docs/idioma.png)

<details>
<summary>English · Quick start</summary>

Open `PulsoRed.cmd` and choose **2** for English. Enter a number and press Enter. Use **0** to go back or exit from Home. In live views, press **0** without Enter. Confirm changes with **Y** or decline with **N**.

![PulsoRed home screen](docs/home.png)

Choose **5** to compare DNS and check Windows TCP receive auto-tuning. Review the plan before confirming. Changes require administrator privileges. Recovery is under **3 → 7**.

The language applies to this session. Windows tools and system messages may use your system language.

</details>

El ping habitual y el máximo corresponden al servidor con más respuestas. En caso de empate se usa el de menor mediana. Una respuesta perdida no confirma un corte.

![Las cinco opciones de Inicio](docs/inicio.png)

- **Número + Enter** para elegir. **0** vuelve un nivel y sale desde Inicio.
- **2** muestra el consumo. **3** abre prioridades y reglas. **4** abre diagnóstico y DNS.
- **5** compara DNS y revisa el ajuste automático de recepción TCP. Si hay una mejora disponible, confirmás el plan una sola vez.
- En el monitor en vivo y durante un perfil, pulsá **0** sin Enter. Las confirmaciones usan **s/N**. Para cambiar ajustes, abrí `PulsoRed.cmd` como administrador.

Dejá `PulsoRed.cmd` y `PulsoRed.ps1` juntos en la misma carpeta.

<details>
<summary>Qué cambia la optimización automática</summary>

PulsoRed consulta los mismos dominios públicos que la prueba DNS. Conserva el DNS manual. Si usás DNS automático, compara el actual con Cloudflare, Google y Control D sin filtros. Exige respuestas completas y, si el actual también respondió a todo, una ventaja mayor a 3 ms y al 10 % de su puntuación. Un cambio deja los DNS IPv4 en modo manual. Puede afectar nombres privados o una VPN. El tiempo de consulta DNS no indica el ping de una partida.

Si Windows tiene desactivado el ajuste automático de recepción TCP y no lo administra una directiva, propone el modo Normal para toda la PC. Deja los demás modos intactos. Para recuperar el primer respaldo DNS o volver a desactivar el ajuste TCP, usá **3 → 7**. Cada recuperación se confirma por separado.

</details>

<details>
<summary>Abrir desde PowerShell o GitHub</summary>

### Desde la carpeta del proyecto

Revisá el [código de PulsoRed](PulsoRed.ps1) y ejecutá este comando desde la carpeta donde está el archivo.

```powershell
& ([scriptblock]::Create((Get-Content -LiteralPath .\PulsoRed.ps1 -Raw)))
```

### Desde GitHub, sin instalador

Cuando el repositorio esté publicado, reemplazá `USUARIO` por el propietario del repo. Esta versión se carga en memoria desde un commit específico. Revisá el origen antes de ejecutarla.

```powershell
$url = 'https://raw.githubusercontent.com/USUARIO/PulsoRed/2af85487279d2d0f785719e5b812ee698578d902/PulsoRed.ps1'
$codigo = Invoke-RestMethod -Uri $url
& ([scriptblock]::Create($codigo))
```

Agregá `-SinMotor` al final de la línea de ejecución para usar solo las funciones de Windows. Para salir, elegí **0** en el panel.

</details>

<details>
<summary>Guía de opciones avanzadas</summary>

Elegí **4** en Inicio para ver las pruebas y los ajustes de red.

![Herramientas avanzadas](docs/avanzadas.png)

## Perfiles

En Inicio, elegí **3 → 2** para ver los seis perfiles temporales.

![Selector de los seis perfiles temporales](docs/perfiles.png)

Requieren NetLimiter 5 con las prioridades habilitadas y una terminal de administrador. Los modos Gaming, Streaming, Trabajo y Descargas sugieren aplicaciones abiertas y dan prioridad alta a las que elijas. Equilibrado usa prioridad normal. Podés seleccionar manualmente un programa aunque no esté entre los sugeridos.

**Competitivo adaptativo** asigna prioridad crítica a las aplicaciones principales y baja a las de fondo. Elegí ambos grupos y escribí los topes compartidos de fondo en Mbps. Dejá el campo vacío con Enter para omitir un tope. El perfil necesita el limitador de NetLimiter activo.

- El perfil adaptativo y la prueba bajo carga envían seis sondas a cada destino (1.1.1.1, 8.8.8.8 y 9.9.9.9). Eligen el que más responde y desempatan por menor mediana. Exigen cinco respuestas como mínimo. El umbral del perfil es la segunda respuesta más rápida del destino elegido más 30 ms.
- Dos demoras consecutivas con tráfico de fondo de al menos la mitad de un tope activo reducen los topes diez puntos porcentuales, hasta el 50 % del valor inicial. Cuatro respuestas estables recuperan cinco puntos, hasta el 100 %. Una respuesta ausente interrumpe la racha.
- Estas reglas afectan solo a las aplicaciones seleccionadas en esta PC. El tráfico de otros equipos y las reglas anteriores pueden influir. No se garantiza una reducción del ping.

**Para terminar**, pulsá **0** en la terminal o esperá el plazo elegido. PulsoRed intenta retirar sus grupos temporales. Si cerraste la ventana de golpe, revisá **3 → 4** y retiralos con **3 → 6**. Los perfiles duran entre 1 y 180 minutos.

## Diagnóstico desde Opciones avanzadas

| Opción | Para qué sirve |
| --- | --- |
| **1** | Configurar alertas visuales durante la medición. Con NetLimiter, indica qué programa tuvo más tráfico al aparecer las alertas. La coincidencia no demuestra causalidad. |
| **7** | Contar radios Wi-Fi visibles y estimar el solapamiento de los canales 1, 6 y 11 en 2,4 GHz con ancho de 20 MHz. Solo aparece si usás Wi-Fi como conexión principal. Requiere una placa Wi-Fi y acceso de Windows a la lista de redes. No mide ocupación real. |
| **4** | Probar paquetes IPv4 sin fragmentar hacia Cloudflare y Google, hasta la MTU de la placa o 1500 bytes. No modifica la red. |
| **5** | Ver resultados por fecha y destino. El cambio de P95 solo se calcula para la misma red y destino. Guardarlos en `%LOCALAPPDATA%\PulsoRed\historial.csv` es opcional. |
| **6** | Comparar o cambiar DNS. |

## DNS

Elegí **4 → 6 → 7** desde Inicio para comparar DNS. Dentro de DNS, **9** permite elegir otra placa.

Se consultan cinco dominios públicos por servidor IPv4, incluidos los secundarios. La prueba envía esos nombres a los proveedores y no utiliza tu historial. Solo se recomiendan perfiles con todas las respuestas válidas. PulsoRed calcula un tiempo ponderado con un 70 % de la mediana y un 30 % del percentil 90, que refleja las respuestas más lentas. Si el actual responde a todo y la mejora no supera el mayor valor entre 3 ms y el 10 % de su tiempo ponderado, sugiere conservarlo.

![Comparación del DNS actual y siete proveedores, con la mediana y el percentil 90](docs/comparativa.png)

Repetí la prueba en distintos momentos. La caché puede favorecer al DNS del router. La recomendación estima tiempos de resolución y no evalúa la calidad de la señal, la privacidad ni la conveniencia de los filtros. Elegir un proveedor requiere confirmación.

![Menú de servidores DNS, comparación y recuperación](docs/dns.png)

| Opción dentro de 8 | Función |
| --- | --- |
| **1** | [Cloudflare](https://developers.cloudflare.com/1.1.1.1/ip-addresses/) · 1.1.1.1 y 1.0.0.1 |
| **2** | [Google Public DNS](https://developers.google.com/speed/public-dns/docs/using/) · 8.8.8.8 y 8.8.4.4 |
| **3** | [Quad9](https://docs.quad9.net/services/) · 9.9.9.9 y 149.112.112.112, con bloqueo de amenazas |
| **10** | [OpenDNS](https://www.opendns.com/setupguide/?device=linksys) · 208.67.222.222 y 208.67.220.220 |
| **11** | [Control D](https://docs.controld.com/docs/free-dns) · 76.76.2.0 y 76.76.10.0, sin filtros |
| **12** | [AdGuard](https://adguard-dns.io/en/blog/adguard-dns-new-addresses.html) · 94.140.14.14 y 94.140.15.15, filtra publicidad y rastreadores |
| **13** | [CleanBrowsing](https://cleanbrowsing.org/filters) · 185.228.168.9 y 185.228.169.9, filtro de seguridad |
| **4** | Ingresar uno o dos servidores IPv4 propios |
| **5** | Obtener DNS automáticamente por DHCP |
| **6** | Restaurar la configuración inicial de la placa |
| **7** | Comparar servidores sin cambiar la configuración |
| **8** | Vaciar la caché DNS de Windows |
| **9** | Seleccionar otra interfaz, por ejemplo Wi-Fi o Ethernet |

Para aplicar un proveedor, iniciá como administrador, elegí **4 → 6**, revisá la placa, pulsá el número del proveedor y confirmá con **s**. El primer respaldo queda en `%LOCALAPPDATA%\PulsoRed`. Ante un fallo de verificación, la app intenta recuperar la configuración inmediatamente anterior. IPv6 se conserva. Una VPN, un navegador con DNS seguro o una política de empresa pueden usar otros servidores. Cambiar DNS puede afectar los nombres internos y no garantiza un ping más bajo.

## Salud de red

**4 → 3** muestra la placa, el enlace, la MTU, DHCP, los errores y descartes acumulados. Comprueba la respuesta del router, Internet y DNS. Desde allí podés abrir Conexiones de red o una traza de hasta diez saltos.

**4 → 2** compara la latencia en reposo con la de descarga y subida. Solo tras confirmar transfiere 40 MB de descarga y 12 MB de subida de ceros, más cabeceras, con [Cloudflare](https://github.com/cloudflare/speedtest). Evitá iniciarla durante llamadas, partidas o con datos medidos. Es una estimación breve. Si la demora media aumenta más de 30 ms con suficientes respuestas, propone probar un tope del 90 % de la velocidad observada. No lo aplica automáticamente.

## Consumo en vivo

Elegí **2** para ver qué programas están usando la conexión. Con NetLimiter 5, la tabla se actualiza cada segundo y ordena los programas por la suma de bajada y subida. Las barras verdes comparan cada programa con el de mayor tráfico. Una barra llena no implica que el enlace esté saturado.

![Monitor por aplicación con la descarga en cian, la subida en violeta y barras de actividad relativa](docs/consumo.png)

Sin NetLimiter, la misma opción abre el **Monitor de recursos** de Windows. Entrá en la pestaña **Red** para ver los procesos activos.

## Latencia

Elegí **4 → 1** y medí entre 5 y 900 segundos. Para investigar tirones, compará un minuto en reposo con otro durante tu actividad habitual. Al final podés guardar un CSV en tu carpeta de usuario.

![Diagnóstico con cinco muestras de latencia, tráfico en Mbps y resumen por destino](docs/diagnostico.png)

| Indicador | Cómo leerlo |
| --- | --- |
| Router, Cloudflare y Google | Tiempo de respuesta en milisegundos. En la vista compacta aparecen como LAN, CF y G. |
| Verde y amarillo | Se resaltan en amarillo las demoras superiores a 10 ms al router o 50 ms a Internet. Son referencias orientativas. |
| Guion rojo | La sonda no obtuvo una respuesta válida. El tiempo de espera es de 900 ms. Esto por sí solo no demuestra pérdida de datos de una aplicación. |
| Mediana y P95 | La mediana refleja la latencia habitual. El 95 % de las respuestas válidas quedó en el P95 o por debajo. |
| Variación | Promedio de las diferencias absolutas entre respuestas consecutivas válidas, visible en la vista amplia. |
| Baja y sube | Tráfico de la placa activa en Mbps. La velocidad de enlace del panel corresponde a la conexión local. |

Si sube la latencia al router, revisá primero el cable o la señal Wi-Fi. Si el router sigue estable y ambos destinos externos se demoran, compará esos momentos con el tráfico de la PC y de los otros dispositivos.

## Prioridades y reglas desde la opción 3

| Tecla | Acción | Requisito |
| --- | --- | --- |
| **1** | Marcar tráfico saliente con DSCP o limitar la subida de un ejecutable. | Windows con NetQoS |
| **2** | Activar un perfil temporal. | NetLimiter 5 |
| **3** | Crear un grupo de aplicaciones con prioridad alta, normal o baja y topes compartidos de bajada y subida. | NetLimiter 5 habilitado |
| **4** | Consultar reglas existentes antes de cambiar prioridades. | Windows o NetLimiter |
| **5** | Retirar una política de Windows creada por PulsoRed. | Windows con NetQoS |
| **6** | Retirar un grupo de PulsoRed y sus reglas. | NetLimiter 5 |
| **7** | Quitar reglas de PulsoRed con RETIRAR o REMOVE, restaurar DNS por placa o revertir el ajuste TCP de PulsoRed. | Administrador |

Las reglas persisten después de salir. El marcado DSCP depende de que la red lo respete y no reserva ancho de banda. Las políticas anteriores siguen vigentes. PulsoRed actúa sobre esta PC y no cambia la configuración del router.

---

Las capturas muestran la salida de PowerShell. El monitor y el menú DNS usan datos de ejemplo. Los tonos dependen del tema de la terminal. Para ver las barras y todos los encabezados, usá una ventana de al menos 80 columnas con una fuente monoespaciada como Consolas.

</details>
