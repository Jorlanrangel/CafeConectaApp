# Café Conecta

Café Conecta es una aplicación móvil para caficultores, familias productoras y administradores de fincas cafeteras. Reúne la gestión de la cosecha, las cuentas de los trabajadores, las ventas y la planeación de la finca en un solo lugar.

[Visitar la página de Café Conecta](https://cafeconecta-jorlan.web.app/) · [Explorar las pantallas reales](https://cafeconecta-jorlan.web.app/?v=2#demo) · [Descargar el APK v1.0](https://github.com/Jorlanrangel/CafeConectaApp/releases/tag/v1.0)

## Funciones principales

| Área | Qué puedes hacer |
| --- | --- |
| Fincas y lotes | Organizar varias fincas y registrar lotes, variedades y características de cada terreno. |
| Recolección | Registrar kilos por finca, lote y trabajador. Consultar el histórico de la finca y los kilos pendientes de liquidar por persona. |
| Liquidaciones y deudas | Revisar la cosecha semanal, calcular el pago, descontar adelantos o cargos y exportar comprobantes en PDF. |
| Ventas | Registrar ventas de café seco o verde, consultar el historial y ver los ingresos y compradores con mayor volumen. |
| Gastos y producción | Organizar gastos por categoría, comparar ingresos y costos y exportar informes mensuales o anuales. |
| Tareas y clima | Programar labores, revisar tareas próximas a vencer y consultar un pronóstico de siete días según la ubicación. |

Con una sesión guardada, puedes registrar cosechas, ventas y liquidaciones sin señal. Los registros pendientes se sincronizan al volver la conexión y la app puede avisarte cuando se confirman.

## Instalar o ejecutar

El [APK v1.0 publicado](https://github.com/Jorlanrangel/CafeConectaApp/releases/download/v1.0/cafe-conecta-v1.0.apk) se instala en Android 6.0 o posterior. Para ejecutar el código fuente, necesitas Flutter y el SDK de Android. El repositorio también incluye el proyecto de iOS, cuya compilación requiere macOS y Xcode.

```bash
git clone https://github.com/Jorlanrangel/CafeConectaApp.git
cd CafeConectaApp
flutter pub get
flutter run
```

La app usa **Flutter y Dart**, **Firebase Authentication** para las cuentas y **Cloud Firestore** para los datos. Las pantallas se organizan por función en [lib/features](lib/features) y la lógica compartida está en [lib/core](lib/core). El servicio de recuperación de contraseña por código tiene su propia [guía de activación](functions/README.md).

## Verificación antes del lanzamiento

```bash
flutter test
node --test functions/recuperacion.test.js
```

La auditoría incluyó pruebas funcionales, recuperación de la cola sin conexión, carga con cuentas ficticias en Firebase local y mediciones en un teléfono Android. El [informe de pruebas](docs/pruebas-previas-lanzamiento.md) reúne los resultados, los límites de las mediciones y las prioridades de rendimiento.
