# Pruebas previas al lanzamiento de Café Conecta

Se ejecutaron las pruebas con datos ficticios. La carga se dirigió a emuladores de Firebase en el equipo. La medición de interfaz usa una instalación QA separada, compilada en modo perfil.

## Resumen funcional

| Verificación | Resultado |
| --- | --- |
| Pruebas de Flutter | 58 aprobadas. Incluyen formularios, cosecha, liquidaciones, ventas, gastos, gráficos, calendario, sesión y adaptación de pantallas. |
| Recuperación de contraseña en Node.js | 4 aprobadas. Cubren vencimiento, código inválido, reenvío y uso único. |
| Cola offline de cosechas | 1 prueba adicional aprobada con 1.000 registros y siete confirmaciones perdidas que se reintentaron. |

La cola guardó los 1.000 registros en **7,92 s**, restauró los registros desde disco en **3,20 s** y vació la cola en **2,01 s** usando un servidor simulado sin latencia de red. Los 1.000 IDs se confirmaron una sola vez y la cola terminó vacía. Estos tiempos corresponden al equipo de pruebas.

## Carga de Firebase local

Cada usuario ficticio completó seis ciclos de escritura y consulta de ventas de su propia cuenta. Se midió la duración de las solicitudes correctas y se contrastó el número de ventas guardadas con el de escrituras confirmadas.

| Usuarios simultáneos | Operaciones correctas | Escrituras p95 | Consultas p95 | Operaciones/s | Errores |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 12 | 282 ms | 102 ms | 15,2 | 0 |
| 8 | 96 | 340 ms | 368 ms | 56,4 | 0 |
| 24 | 288 | 462 ms | 469 ms | 95,8 | 0 |
| 48 | 576 | 648 ms | 786 ms | 109,1 | 0 |

**972 operaciones correctas** en total. Todas las cuentas tuvieron el número esperado de ventas guardadas. Con 48 usuarios, el 95 % de las consultas finalizó en 786 ms o menos. Las cifras reflejan el emulador y la máquina de pruebas.

## Rendimiento en Android

Se probó en el teléfono Android 13 conectado, en modo perfil. La vista de recolección se cargó con 10.000 registros de 200 trabajadores y se desplazó cinco veces para medir el renderizado.

| Agrupación de cosechas | p50 en Android | p95 en Android | p95 en el equipo de desarrollo |
| ---: | ---: | ---: | ---: |
| 1.000 registros | 19,5 ms | 24,2 ms | 20,0 ms |
| 10.000 registros | 29,2 ms | 37,2 ms | 19,0 ms |
| 50.000 registros | 104,2 ms | 112,2 ms | 41,0 ms |

Se tomaron 12 muestras por tamaño. Durante el desplazamiento, se midieron **148 fotogramas**. El p95 de construcción fue **14,2 ms** y el de rasterizado **13,9 ms**. **5 fotogramas de 148 (3,4 %)** superaron los 16,7 ms en al menos una etapa. El máximo de construcción fue **69,5 ms**. La referencia de 16,7 ms corresponde a 60 Hz. [Flutter Performance Profiling](https://docs.flutter.dev/perf/ui-performance)

## Transacciones de recolección desde Android

Se invocó el servicio de la app desde el teléfono contra Firestore local. Cada alta registra la cosecha, conserva un recibo de sincronización y actualiza la revisión del trabajador en una transacción.

| Escenario | Altas confirmadas | Concurrencia | Latencia p95 | Máximo |
| --- | ---: | ---: | ---: | ---: |
| Control secuencial | 24 de 24 | 1 | 350 ms | 456 ms |
| Carga repartida entre trabajadores | 96 de 96 | 12 | 705 ms | 762 ms |
| Estrés sobre el mismo trabajador | 72 de 72 | 24 | 6,22 s | 8,51 s |

Se verificaron **192 cosechas, 2.016 kg y un recibo por cosecha**, sin pérdidas ni duplicados. La prueba sobre el mismo trabajador elevó la latencia. Varias transacciones intentaron actualizar la misma revisión al mismo tiempo.

## Prioridades de rendimiento

1. Reducir el trabajo de **Ver recolección** con historiales grandes. La pantalla agrupa los registros en el hilo de la interfaz y la operación sumó 112 ms en la muestra de 50.000 registros. Conviene reutilizar el agrupamiento entre cambios de búsqueda y medir cuánto reduce el trabajo visible.
2. Medir el caso de varias personas registrando cosecha para el mismo trabajador. La prueba detectó el mayor retraso en ese caso. Cualquier cambio debe conservar la revisión del trabajador y la confirmación única por cosecha.

## Alcance para el lanzamiento

- El límite de usuarios simultáneos de producción queda por medir en un entorno de preproducción con el plan, las reglas, los índices, la región y un volumen de datos similares a los del lanzamiento. Firebase describe sus emuladores como herramientas de desarrollo y validación. [Firebase Local Emulator Suite](https://firebase.google.com/docs/emulator-suite)
- Falta medir el arranque completo, el consumo de memoria y batería y el comportamiento en iOS y en otros modelos de Android. La recomendación de Flutter para medir fluidez es usar un dispositivo físico en modo perfil. [Flutter Performance Profiling](https://docs.flutter.dev/perf/ui-performance)

## Pruebas incorporadas

- [Carga de la cola offline](../test/carga_cola_cosechas_test.dart)
- [Carga de ventas con cuentas ficticias](../integration_test/carga_firebase_local.mjs)
- [Rendimiento de pantalla y recolección en Android](../integration_test/auditoria_rendimiento_test.dart)
- [Configuración de emuladores de QA](../integration_test/firebase.qa.json)
