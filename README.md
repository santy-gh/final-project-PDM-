# Tic Tac Toe — Multijugador en Tiempo Real

Aplicación móvil multiplataforma desarrollada en **Flutter** e integrada con **Firebase** (**Authentication** y **Cloud Firestore**) para partidas multijugador de **Tic Tac Toe** sincronizadas en tiempo real. Proyecto desarrollado para la asignatura **Programación de Dispositivos Móviles** siguiendo una arquitectura limpia, desarrollo incremental por fases y controles de seguridad alineados a **OWASP Mobile**.

---

## Características Principales

* **Autenticación de Usuarios:** Registro e inicio de sesión mediante correo electrónico y contraseña con Firebase Authentication, incluyendo validación de formularios y manejo de errores descriptivos.
* **Salas y Emparejamiento en Tiempo Real:** Creación de partidas con códigos únicos alfanuméricos de 6 caracteres, unión mediante código y listado dinámico de salas abiertas mediante `StreamBuilder`.
* **Tablero 3x3 Sincronizado:** Partidas en tiempo real respaldadas por transacciones atómicas (`runTransaction`) en Cloud Firestore para evitar condiciones de carrera, tiros fuera de turno o sobrescritura de casillas.
* **Gestión de Estados de Partida:** Detección automática de victorias (horizontal, vertical y diagonal), empates, revanchas validando la presencia de ambos jugadores y cierre limpio de sala ante abandono.
* **Interfaz UI/UX Moderna:** Diseño en tema oscuro (`#0B0F19` y `#151C2C`) con diferenciación visual por jugador (`X` en `#38BDF8` y `O` en `#818CF8`), transiciones animadas y retroalimentación clara de turnos.

---

## Arquitectura del Proyecto

El código fuente sigue una separación estricta de responsabilidades entre lógica de negocio, acceso a datos e interfaz gráfica:

```text
├── android/                  # Configuración nativa Android (endurecida según OWASP M8)
├── lib/
│   ├── models/
│   │   └── game_model.dart   # Modelo de partida, serialización Firestore y lógica pura de ganador
│   ├── services/
│   │   ├── auth_service.dart      # Gestión de sesiones y manejo de FirebaseAuthException
│   │   └── firestore_service.dart # Streams en tiempo real y transacciones atómicas
│   ├── screens/
│   │   ├── login_screen.dart      # Pantalla 1: Inicio de sesión
│   │   ├── register_screen.dart   # Pantalla 2: Registro de nuevo jugador
│   │   ├── lobby_screen.dart      # Pantalla 3: Creación, búsqueda y lista de salas en vivo
│   │   └── game_screen.dart       # Pantalla 4: Tablero interactivo 3x3 y marcador
│   ├── widgets/              # Componentes visuales reutilizables del tablero
│   ├── firebase_options.dart # Configuración generada por FlutterFire CLI
│   └── main.dart             # Inicialización de Firebase, tema global y Auth Gate
├── test/                     # Pruebas unitarias y de widgets
├── firestore.rules           # Reglas de seguridad de Cloud Firestore
└── OWASP_AUDIT.md            # Documentación de cumplimiento de seguridad OWASP Mobile

Metodología de Desarrollo por Fases
El sistema fue construido de manera incremental en cinco etapas delimitadas, sin uso de contenedores ni prototipos simulados:

Fase 1	Estructura limpia de carpetas, AuthService base y redirección reactiva en main.dart mediante authStateChanges. 
Fase 2	Flujo completo de autenticación con formularios validados en LoginScreen y RegisterScreen.
Fase 3	Modelo GameModel, servicio FirestoreService en tiempo real y gestión de salas en LobbyScreen.
Fase 4	Pantalla principal GameScreen con tablero 3x3 interactivo, control de turnos, revancha y manejo de abandono.
Fase 5	Endurecimiento de entradas, configuración segura de Android, reglas de Firestore y auditoría OWASP_AUDIT.md.

Seguridad y Cumplimiento OWASP Mobile
Autorización en Backend (firestore.rules): Acceso restringido exclusivamente a usuarios autenticados (request.auth != null). La creación, unión, actualización de movimientos y eliminación de salas validan la identidad (uid) de los participantes e impiden modificar campos inmutables (playerXId, roomCode, createdAt).

Validación y Sanitización de Entradas (OWASP M4): Normalización de textos (.trim()), validación estricta de formato para códigos de sala (^[A-Z0-9]{6}$) e índices de tablero (0..8), y verificación de turnos dentro de transacciones de Firestore.

Configuración Segura de Plataforma (OWASP M8): Deshabilitación de respaldos por ADB (android:allowBackup="false") en AndroidManifest.xml y ausencia de credenciales expuestas en el código fuente.

El detalle técnico completo de cada control se encuentra documentado en OWASP_AUDIT.md.

Instalación y Ejecución
Requisitos Previos
Flutter SDK instalado y configurado en el entorno.

Proyecto de Firebase con Authentication (proveedor Correo/Contraseña) y Cloud Firestore habilitados.

Pasos de Configuración
Instalar dependencias del proyecto:

Bash
flutter pub get
Vincular configuración de Firebase (si se utiliza un proyecto propio de Firebase):

Bash
flutterfire configure
(Asegúrate de publicar el contenido de firestore.rules en la pestaña Reglas de Firestore Database en la consola de Firebase).

Ejecutar análisis estático y pruebas automatizadas:

Bash
flutter analyze
flutter test
Ejecutar en dispositivo físico o emulador:

Bash
flutter run
Compilar APK independiente (Release):

Bash
flutter build apk --release
Autor
Santiago — Ingeniería en Sistemas Computacionales / Programación de Dispositivos Móviles.