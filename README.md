# PulsoRed

**Diagnóstico de red y control de ancho de banda desde PowerShell.** Compará la respuesta de tu router con la de Internet, identificá las aplicaciones que más tráfico generan y elegí cuáles priorizar en tu PC.

[Inicio rápido](#inicio-rápido) · [Consumo en vivo](#consumo-en-vivo) · [Latencia](#latencia) · [Reglas](#reglas)

![Panel de PulsoRed con el enlace activo y los atajos de monitoreo y prioridades](docs/inicio.png)

## Inicio rápido

Abrí **Windows PowerShell 5.1** en Windows 10 u 11. Para consultar y medir alcanza una consola normal. Para editar reglas, abrila como administrador. PulsoRed pide confirmación antes de guardar o quitar una regla.

### Desde la carpeta del proyecto

Revisá el [código de PulsoRed](PulsoRed.ps1) y ejecutá este comando desde la carpeta donde está el archivo.

```powershell
& ([scriptblock]::Create((Get-Content -LiteralPath .\PulsoRed.ps1 -Raw)))
```

### Desde GitHub, sin instalador

Cuando el repositorio esté publicado, reemplazá `USUARIO` por el propietario del repo. Esta versión se carga en memoria desde un commit específico. Revisá el origen antes de ejecutarla.

```powershell
$url = 'https://raw.githubusercontent.com/USUARIO/PulsoRed/34c782797d81cb334d0f627a737b97799dd6c76d/PulsoRed.ps1'
$codigo = Invoke-RestMethod -Uri $url
& ([scriptblock]::Create($codigo))
```

Agregá `-SinMotor` al final de la línea de ejecución para usar solo las funciones de Windows. Para salir, elegí **0** en el panel.

## Consumo en vivo

Elegí **2** para ver qué programas están usando la conexión. Con NetLimiter 5, la tabla se actualiza cada segundo y ordena los programas por la suma de bajada y subida. Las barras verdes comparan cada programa con el de mayor tráfico. Una barra llena no implica que el enlace esté saturado.

![Monitor por aplicación con la descarga en cian, la subida en violeta y barras de actividad relativa](docs/consumo.png)

Sin NetLimiter, la misma opción abre el **Monitor de recursos** de Windows. Entrá en la pestaña **Red** para ver los procesos activos.

## Latencia

Elegí **1** y medí entre 5 y 900 segundos. Para investigar tirones, compará un minuto en reposo con otro durante tu actividad habitual. Al final podés guardar un CSV en tu carpeta de usuario.

![Diagnóstico con cinco muestras de latencia, tráfico en Mbps y resumen por destino](docs/diagnostico.png)

| Indicador | Cómo leerlo |
| --- | --- |
| Router, Cloudflare y Google | Tiempo de respuesta en milisegundos. En la vista compacta aparecen como LAN, CF y G. |
| Verde y amarillo | Se resaltan en amarillo las demoras superiores a 10 ms al router o 50 ms a Internet. Son referencias orientativas. |
| Guion rojo | La sonda no obtuvo una respuesta válida. El tiempo de espera es de 900 ms. Esto por sí solo no demuestra pérdida de datos de una aplicación. |
| Mediana y P95 | La mediana refleja la latencia habitual. El 95 % de las respuestas válidas quedó en el P95 o por debajo. |
| Baja y sube | Tráfico de la placa activa en Mbps. La velocidad de enlace del panel corresponde a la conexión local. |

Si sube la latencia al router, revisá primero el cable o la señal Wi-Fi. Si el router sigue estable y ambos destinos externos se demoran, compará esos momentos con el tráfico de la PC y de los otros dispositivos.

## Reglas

| Tecla | Acción | Requisito |
| --- | --- | --- |
| **3** | Crear un grupo de aplicaciones con prioridad alta, normal o baja y topes compartidos de bajada y subida. | NetLimiter 5 habilitado |
| **4** | Retirar un grupo de PulsoRed y sus reglas. | NetLimiter 5 |
| **5** | Consultar reglas existentes antes de cambiar prioridades. | Windows o NetLimiter |
| **6** | Marcar tráfico saliente con DSCP o limitar la subida de un ejecutable. | Windows con NetQoS |
| **7** | Retirar una política de Windows creada por PulsoRed. | Windows con NetQoS |

Las reglas persisten después de salir. El marcado DSCP depende de que la red lo respete y no reserva ancho de banda. Las políticas anteriores siguen vigentes. PulsoRed actúa sobre esta PC y no cambia la configuración del router.

---

Las imágenes se renderizaron a partir de la salida de PowerShell durante una ejecución real. Los tonos dependen del tema de la terminal. Para ver las barras y todos los encabezados, usá una ventana de al menos 80 columnas con una fuente monoespaciada como Consolas.
