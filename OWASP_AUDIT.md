# Auditoría de Seguridad — OWASP Mobile Top 10

Este documento resume los controles de seguridad implementados en la aplicación **Tic Tac Toe** (Flutter + Firebase Auth + Cloud Firestore) alineados con los riesgos relevantes del **OWASP Mobile Top 10**.

---

## M1: Uso Inadecuado de Credenciales (Improper Credential Usage)
- **Autenticación delegada a Firebase Auth:** No se almacenan contraseñas en texto plano ni en almacenamiento local (`SharedPreferences` o SQLite); el ciclo de sesión se gestiona mediante tokens firmados por Firebase Auth (`AuthService.authStateChanges` en `lib/services/auth_service.dart`).
- **Ausencia de secretos en logs:** Se verificó que no existan sentencias `print()` ni registros de consola que expongan tokens, credenciales o UIDs en `lib/`.

## M3: Autenticación y Autorización Inseguras (Insecure Authentication/Authorization)
- **Control de acceso en cliente (`AuthGate`):** `lib/main.dart` restringe el acceso al `LobbyScreen` y `GameScreen` únicamente cuando `FirebaseAuth.authStateChanges()` emite un `User` válido.
- **Reglas estrictas en Cloud Firestore (`firestore.rules`):**
  - `read`: requiere `request.auth != null`.
  - `create`: exige que `playerXId == request.auth.uid`, `playerOId == null`, `status == 'waiting'`, `currentTurn == 'X'`, tablero de 9 posiciones y `roomCode` válido (`^[A-Z0-9]{6}$`).
  - `update`: protege la inmutabilidad de `playerXId`, `roomCode` y `createdAt`; solo permite unirse como `playerOId == request.auth.uid` si la sala estaba en `'waiting'` con `playerOId == null`, o modificar la partida si `request.auth.uid` es `playerXId` o `playerOId`.
  - `delete`: restringido a `playerXId` o `playerOId` de la sala.
- **Integridad de turnos en transacciones:** `FirestoreService.makeMove` (`lib/services/firestore_service.dart`) ejecuta `runTransaction` verificando en cada jugada que el `uid` corresponda al símbolo del turno activo y que la casilla esté vacía.

## M4: Validación Insuficiente de Entradas / Salidas (Insufficient Input/Output Validation)
- **Formularios y servicio de autenticación:**
  - `AuthValidators` (`lib/widgets/auth_components.dart`) y `AuthService` (`lib/services/auth_service.dart`) aplican `.trim()` sobre correos y nombres de jugador, validan formato de correo, longitud mínima de contraseña (6 caracteres) y restringen `displayName` estrictamente entre **3 y 20 caracteres**.
- **Validación en operaciones de juego:**
  - `FirestoreService.joinGameByCode` normaliza y valida `roomCode` con la expresión regular `^[A-Z0-9]{6}$`.
  - `FirestoreService.makeMove` valida que el índice del tablero esté estrictamente en el rango `0..8`.
- **Prevención de fuga de información técnica:** Los errores de `FirebaseAuthException` y `FirebaseException` se traducen a mensajes controlados en español mediante `AuthException` y `GameException`, evitando exponer trazas o códigos internos en la interfaz de usuario (`LoginScreen`, `RegisterScreen`, `LobbyScreen`, `GameScreen`).

## M5: Comunicación Insegura (Insecure Communication)
- **Tráfico cifrado obligatorio:** Toda la comunicación con Firebase Authentication y Cloud Firestore se realiza sobre TLS/HTTPS administrado por los SDKs oficiales de Firebase.
- **Bloqueo de tráfico en texto plano en Android:** `android/app/src/main/AndroidManifest.xml` configura explícitamente `android:usesCleartextTraffic="false"`.

## M8: Configuración Incorrecta de Seguridad (Security Misconfiguration)
- **Deshabilitación de respaldos ADB en Android:** `android/app/src/main/AndroidManifest.xml` establece `android:allowBackup="false"`, evitando la extracción de datos locales de la aplicación mediante `adb backup`.
- **Principio de menor privilegio en permisos:** El manifiesto de Android no declara permisos innecesarios de hardware, ubicación ni almacenamiento.
- **Separación de entorno de prueba:** `firestore.rules` reemplaza el modo de prueba abierto por reglas de producción con validación de esquema e identidad.
