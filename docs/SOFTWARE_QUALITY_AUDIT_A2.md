# Auditoría de Calidad de Software — Fase A2 (`SOFTWARE_QUALITY_AUDIT_A2.md`)

> **Alcance del documento:** Evaluación técnica progresiva correspondiente a los módulos implementados hasta la fase **A2 (Login, cambio obligatorio de contraseña, inicio, perfil, protección de rutas y estado de conexión)** en la rama `feature/mobile-auth`.  
> **Aviso importante:** El proyecto continúa en desarrollo activo (restan catálogos, sincronización offline completa y pantallas de Persona B). Este informe **no constituye una certificación ni declaración de conformidad oficial** con ninguna norma ISO ni OWASP; documenta evidencia real, brechas y riesgos para guiar las siguientes iteraciones.

---

## 1. Objetivo y alcance

Evaluar el estado técnico, arquitectónico, de seguridad y de experiencia de usuario de los componentes construidos hasta la fase **A2** del Sistema de Revisión Vehicular de **EP-EMAPA Ambato**, distinguiendo explícitamente entre:

- **Implementado y verificado:** funcionalidad construida con evidencia de pruebas automatizadas o comprobación directa.
- **Implementado parcialmente / sin evidencia suficiente:** existe base estructural pero requiere ampliación o validación en entorno real.
- **Pendiente (fases posteriores):** funcionalidades planificadas para A3, A4, B2 o despliegue productivo (no se contabilizan como defectos de A2).
- **No aplicable:** criterios fuera de la naturaleza actual del proyecto.

---

## 2. Versiones de estándares y referencias utilizadas

| Estándar / Guía | Edición utilizada como criterio | Referencia oficial |
|---|---|---|
| **ISO/IEC/IEEE 12207** (Procesos del ciclo de vida del software) | ISO/IEC/IEEE 12207:2017 (en revisión continua; referenciado por el equipo como marco de ciclo de vida 2026) | https://www.iso.org/standard/63712.html |
| **ISO/IEC 25010:2023** (Modelo de calidad del producto de software) | Edición 2023 (9 características, incorporando *Capacidad de interacción*, *Flexibilidad* y *Seguridad operacional*) | https://www.iso.org/standard/78176.html |
| **ISO 9241-210:2019** (Diseño centrado en las personas) | Edición 2019 | https://www.iso.org/standard/77520.html |
| **ISO/IEC 27001:2022** e **ISO/IEC 27002:2022** (Controles de seguridad de la información) | Edición 2022 (usados como lista de criterios técnicos, no auditoría de SGSI) | https://www.iso.org/standard/27001 y https://www.iso.org/standard/75652.html |
| **OWASP MASVS** (Mobile Application Security Verification Standard) | v2.x (Storage, Crypto, Auth, Network, Platform, Code) | https://mas.owasp.org/MASVS/ |

---

## 3. Arquitectura evaluada

```text
Flutter (Android / iOS / Web dev)
 ├── presentation/  (Splash, Login, ChangePassword, Home, Profile, GlobalStatusBar, AuthProvider, SyncConnectionProvider)
 ├── app/           (AppRoutes + AuthGuard, AppTheme EMAPA, Lucide icons)
 ├── domain/        (InspectorProfile, AuthSession, AuthRepository)
 ├── data/          (AuthRemoteDataSource, InMemoryAuthLocalDataSource, AuthRepositoryImpl, Models)
 ├── core/          (ApiClient/Dio, MemoryTokenStorage, EcuadorianIdValidator, ContactValidator, PendingSyncCounter)
 └── database/      (SQLite local: 11 tablas operativas + sync_queue; sin contraseñas ni JWT)
          │
          │  HTTPS / HTTP (dev) + Authorization: Bearer <JWT 12h>
          ▼
Spring Boot 4.1.4 (Java 17, arquitectura por capas)
 ├── controller/    (AuthController; InspectionController de B1 intacto)
 ├── service/       (AuthService; InspectionService de B1 intacto)
 ├── security/      (SecurityConfig, JwtTokenService, JwtAuthenticationFilter, CorsProperties)
 ├── validation/    (EcuadorianIdValidator, ContactPhoneValidator)
 ├── exception/     (GlobalExceptionHandler con formato único ApiErrorResponse)
 └── db/migration/  (Flyway V1–V4; devdata separado solo en perfil dev)
          │
          ▼
PostgreSQL 17 (Docker local con volumen persistente)
```

---

## 4. Metodología de auditoría

1. Inspección directa de código fuente en `backend/vehicle-inspection-api` y `mobile/vehicle_inspection_app`.
2. Revisión de configuración (`application.yml`, `SecurityConfig.java`, `AndroidManifest.xml`, `pubspec.yaml`, migraciones Flyway V1–V4 y esquema SQLite).
3. Ejecución real de las suites de verificación: `.\mvnw.cmd test`, `flutter analyze` y `flutter test`.
4. Inspección visual de capturas renderizadas de las pantallas reales de producción.

---

## 5. Matriz de evaluación por estándar

### 5.1 ISO/IEC/IEEE 12207 — Procesos del ciclo de vida

| Proceso | Estado | Evidencia real en el repositorio | Brecha / Siguiente paso |
|---|---|---|---|
| Gestión de requisitos | Verificado (parcial) | `docs/api-contract.md`, `README.md`, `docs/database/inspector-provisioning.md`, issues A1/A2/B1 | Mantener trazabilidad de requisitos de A3/A4/B2 al cerrarse cada PR |
| Análisis y diseño | Verificado | Arquitectura por capas en backend y Flutter, contrato JSON unificado, esquema relacional normalizado | Documentar diagrama de flujo de sincronización offline en `docs/diagrams/` |
| Implementación | Verificado (A1, A2, B1) | Código limpio en inglés, textos de UI en español, migraciones Flyway inmutables (`V1`–`V4`) | Módulos A3/A4 y pantallas B2 pendientes de su fase |
| Integración | Verificado (A1+A2) | `POST /auth/login`, `GET /auth/me`, `PATCH /auth/me`, `POST /auth/change-password` probados contra PostgreSQL 17 | Integración end-to-end de catálogos y `POST /sync/inspections` pendiente (A3/A4) |
| Verificación y validación | Verificado | 74 pruebas JUnit/Spring Boot + 79 pruebas Flutter + `flutter analyze` | Falta CI automatizado (GitHub Actions) para ejecutar pruebas en cada PR |
| Gestión de configuración | Verificado | Flujo de ramas desde `develop`, `.gitignore` protegiendo `.env` y artefactos | Incorporar protección de ramas y revisión obligatoria en remoto |
| Gestión de riesgos | Parcial | Riesgos de sesión, CORS, enumeración de cuentas y migraciones controlados | Consolidar registro formal de riesgos de despliegue productivo |
| Documentación | Verificado (parcial) | `README.md`, `docs/api-contract.md`, `docs/database/inspector-provisioning.md`, este informe | Actualizar `docs/api-contract.md` con reglas E.164/Ecuador de `PATCH /auth/me` |
| Operación y mantenimiento | Pendiente | Docker Compose local para PostgreSQL 17 | Definir despliegue productivo, TLS, backups de PostgreSQL y monitoreo |

### 5.2 ISO/IEC 25010:2023 — Calidad del producto (9 características)

| # | Característica | Estado en A2 | Implementado | Pendiente / Riesgo | Verificación |
|---|---|---|---|---|---|
| 1 | **Adecuación funcional** | Verificado (alcance A2) | Login con cédula ecuatoriana (Módulo 10), rol exclusivo `INSPECTOR`, cambio obligatorio de contraseña (`mcp_usr`), edición de correo/teléfono (`PATCH /auth/me`), Home, Perfil y cierre de sesión global | Pantallas de catálogos, sincronización y revisiones (fases A3/A4/B2) | 74 tests backend + 79 tests Flutter |
| 2 | **Eficiencia del desempeño** | Verificado (parcial) | Consultas JPA simples con índices en FK, `open-in-view: false`, sondeo de conexión ligero (5 s) pausado en segundo plano | Pruebas de carga y volumen de sincronización masiva en A4 | Revisión de código + pruebas de widgets |
| 3 | **Compatibilidad** | Verificado (A2) | Contrato REST JSON versionado (`/api/v1`), CORS explícito para Flutter Web `localhost:5000`, multiplataforma Android/iOS/Web | Validar build release en iOS (requiere macOS/Xcode) | `flutter test` + pruebas CORS |
| 4 | **Capacidad de interacción** | Verificado | Diseño basado en `refero-design`, iconografía única Lucide, jerarquía clara, respeto de `MediaQuery.disableAnimations`, sin ayudas invasivas en Perfil | Validar usabilidad en campo con revisores reales de EMAPA | Inspección visual de capturas + tests responsive |
| 5 | **Fiabilidad** | Verificado (A2) | Política de sesión en memoria sin cierres falsos por `inactive`/minimizado/red; conservación de SQLite ante logout y errores de red; `GlobalStatusBar` condicional con detección de caída y «Conexión restablecida» | Estrategia completa de reintentos y conflictos `409` en `sync_queue` (A4) | `auth_guard_test.dart`, `home_and_profile_screen_test.dart` |
| 6 | **Seguridad** | Verificado (A2) con pendientes de despliegue | BCrypt, JWT 12 h solo en RAM, `AuthGuard` en todas las rutas privadas, `401` uniforme anti-enumeración, `403 PASSWORD_CHANGE_REQUIRED`, `android:allowBackup="false"`, sin logs de contraseñas/tokens | Deshabilitar Swagger en producción, TLS/HTTPS en despliegue, rate limiting en `/auth/login` | `AuthControllerTest`, `JwtTokenServiceTest`, `auth_guard_test.dart` |
| 7 | **Mantenibilidad** | Verificado (parcial) | Separación clara por capas (Controller/Service/Repository; Presentation/Domain/Data/Core), validadores reutilizables (`EcuadorianIdValidator`, `ContactValidator`, `ContactPhoneValidator`) | `home_screen.dart` y `profile_screen.dart` son extensos (~500 líneas); `flutter_secure_storage` y `shared_preferences` siguen declarados por tests heredados | `flutter analyze` (0 issues), compilación Maven |
| 8 | **Flexibilidad** | Verificado | URL de API configurable por `--dart-define`, variables de entorno en `.env`, perfiles Spring (`dev`/`test`), migraciones Flyway incrementales | Parametrizar CORS y Swagger por perfil de producción | `ApiConstants`, `application.yml` |
| 9 | **Seguridad operacional (Safety)** | Parcial (A2) | Confirmación explícita antes de cerrar sesión advirtiendo operaciones pendientes; sin borrado destructivo de SQLite; validación estricta de cédula y teléfono | En fases B2/A4: evitar pérdida de checklists diarios ante fallo de red o cierre inesperado del sistema | `home_and_profile_screen_test.dart` |

### 5.3 ISO 9241-210:2019 — Diseño centrado en las personas

- **Facilidad de aprendizaje y claridad:** acciones evidentes (*Iniciar sesión*, *Nueva revisión*, *Editar*, *Guardar cambios*, *Cerrar sesión* en posición fija superior derecha en las 3 pestañas).
- **Prevención y recuperación de errores:** validación en vivo en cambio de contraseña, validación local y remota de cédula, correo y teléfono; opción *Cancelar* al editar perfil y al cerrar sesión; conservación de sesión ante errores de red.
- **Reducción de carga cognitiva:** se eliminó el texto de ayuda permanente del campo Teléfono en Perfil, se removieron datos técnicos (`INSPECTOR`, IDs de BD) y la barra superior `GlobalStatusBar` permanece oculta cuando no hay incidencias.
- **Accesibilidad:** objetivos táctiles de `48×48 dp`, contraste WCAG AA en paleta EMAPA, regiones vivas (`Semantics(liveRegion: true)`) para mensajes de error/éxito y soporte de movimiento reducido.

### 5.4 Seguridad — ISO/IEC 27001/27002 y OWASP MASVS

| Control | Estado | Evidencia |
|---|---|---|
| Credenciales y hash (MASVS-AUTH / 27002 §8.5) | Verificado | Contraseñas hasheadas con BCrypt en PostgreSQL; nunca guardadas en Flutter/SQLite; sin registro público |
| Almacenamiento de JWT (MASVS-STORAGE) | Verificado | Exclusivamente en RAM (`MemoryTokenStorage`); nuevo proceso siempre inicia en Login |
| Protección de rutas privadas (MASVS-AUTH) | Verificado | `AuthGuard` en todas las rutas privadas + `onGenerateInitialRoutes` en `main.dart` + `SecurityConfig` con `hasRole("INSPECTOR")` |
| Respaldo local Android (MASVS-STORAGE) | Corregido en A2 | Se agregó `android:allowBackup="false"` en `AndroidManifest.xml` |
| Validación de entrada (MASVS-CODE / 27002 §8.26) | Verificado | Reglas simétricas en Flutter y Spring Boot para cédula (Módulo 10), correo (`<=120`, sin espacios) y teléfono (`09XXXXXXXX`, `+5939XXXXXXXX`, E.164); rechazo de campos no permitidos vía `@JsonAnySetter` |
| Manejo de errores y logs | Verificado | `GlobalExceptionHandler` oculta trazas y detalles SQL (`ApiErrorResponse` único); `405 METHOD_NOT_ALLOWED` manejado explícitamente; sin tokens ni contraseñas en logs |
| Transporte y exposición pública (MASVS-NETWORK) | Pendiente (despliegue) | HTTPS/TLS, restricción de Swagger en producción y rate limiting en login deben configurarse al desplegar |

---

## 6. Hallazgos clasificados

| ID | Estándar | Módulo / Archivo | Evidencia observada | Consecuencia | Recomendación | Prioridad | Estado |
|---|---|---|---|---|---|---|---|
| **AUD-01** | ISO 9241-210 | `profile_screen.dart` | Existía `helperText` introductorio permanente en el campo teléfono y etiqueta larga «Número telefónico» | Ruido visual innecesario en un campo autoexplicativo | Eliminar `helperText`, dejar etiqueta «Teléfono» y mostrar error solo al validar | MEDIO | **Corregido** |
| **AUD-02** | OWASP MASVS-STORAGE | `android/app/src/main/AndroidManifest.xml` | Faltaba `android:allowBackup="false"` en `<application>` | Android podía respaldar SQLite operativo en copias automáticas del dispositivo | Declarar `android:allowBackup="false"` explícitamente | MEDIO | **Corregido** |
| **AUD-03** | ISO 27002 / MASVS-NETWORK | `SecurityConfig.java`, `application.yml` | Swagger/OpenAPI estaba público en todos los perfiles; TLS/HTTPS depende de la infraestructura productiva | Exposición accidental de documentación API en producción y tráfico sin cifrar | Swagger/OpenAPI deshabilitado por defecto y restringido al perfil `dev` (verificado con `SwaggerProfileSecurityTest` y `VehicleInspectionApplicationTests`); **TLS/HTTPS sigue pendiente de infraestructura de EMAPA** | ALTO | **Parcial (Swagger corregido; TLS pendiente)** |
| **AUD-04** | OWASP MASVS-AUTH / ISO 27002 | `AuthController.java` | No existe limitación de intentos (rate limiting) en `POST /api/v1/auth/login` | Riesgo de fuerza bruta en entorno expuesto a internet | Configurar rate limiting en reverse proxy o filtro dedicado según política de EMAPA | MEDIO | **Pendiente (decisión EMAPA)** |
| **AUD-05** | ISO/IEC 12207 | Repositorio raíz | No existe workflow de CI (GitHub Actions) | Riesgo de regresiones si un PR no ejecuta tests localmente | Agregar workflow CI que ejecute `mvnw test`, `flutter analyze` y `flutter test` | MEDIO | **Pendiente (DevOps)** |
| **AUD-06** | ISO/IEC 25010 (Mantenibilidad) | `pubspec.yaml`, `secure_token_storage.dart`, `auth_local_datasource.dart` | Auditoría de referencias: `flutter_secure_storage` solo aparece en `SecureTokenStorage` y `secure_token_storage_test.dart`; `shared_preferences` solo en `AuthLocalDataSourceImpl` y `auth_repository_test.dart`. Ninguna de las dos clases se instancia en producción (`main.dart` usa exclusivamente `MemoryTokenStorage` + `InMemoryAuthLocalDataSource`). Ni JWT ni contraseñas se persisten en disco | Dependencias sin uso en el flujo principal de producción, pero sin exposición de secretos | Mantener hasta decisión del equipo (retirarlas junto con tests heredados o reservar `shared_preferences` para preferencias no sensibles en A3/A4) | BAJO | **Verificado / Pendiente (decisión equipo)** |
| **AUD-07** | ISO/IEC 12207 (Documentación) | `docs/api-contract.md` | `PATCH /api/v1/auth/me` aún no detalla las reglas exactas de normalización telefónica E.164/`+593`/`09` | Posible desalineación documental con clientes futuros | Actualizar sección `PATCH /auth/me` en `docs/api-contract.md` | BAJO | **Pendiente** |
| **AUD-08** | ISO 9241-210 | `android/app/src/main/AndroidManifest.xml` | `android:label="vehicle_inspection_app"` muestra nombre técnico | Menor claridad en el lanzador de aplicaciones Android | Cambiar a un nombre institucional corto (ej. `Revisión EMAPA`) antes del empaquetado | BAJO | **Pendiente** |

---

## 7. Mejoras implementadas en esta auditoría

1. **Perfil limpio sin ayuda introductoria ([profile_screen.dart](file:///f:/RepositoriosGit/RepositoriosGit/Revision_Checklist_Vehiculos/mobile/vehicle_inspection_app/lib/presentation/screens/profile_screen.dart)):** se eliminó `helperText` y `helperMaxLines` del campo teléfono, se simplificó la etiqueta a **«Teléfono»** en lectura y edición, y se mantuvieron intactas las validaciones (`ContactValidator`), normalización y mensajes de error/éxito.
2. **Endurecimiento de respaldo local Android ([AndroidManifest.xml](file:///f:/RepositoriosGit/RepositoriosGit/Revision_Checklist_Vehiculos/mobile/vehicle_inspection_app/android/app/src/main/AndroidManifest.xml)):** se añadió `android:allowBackup="false"` para evitar copias automáticas no controladas de la base SQLite.
3. **Swagger/OpenAPI seguro por perfil ([application.yml](file:///f:/RepositoriosGit/RepositoriosGit/Revision_Checklist_Vehiculos/backend/vehicle-inspection-api/src/main/resources/application.yml), [SecurityConfig.java](file:///f:/RepositoriosGit/RepositoriosGit/Revision_Checklist_Vehiculos/backend/vehicle-inspection-api/src/main/java/com/empresa/vehicleinspection/security/SecurityConfig.java)):** `springdoc.api-docs.enabled` y `springdoc.swagger-ui.enabled` quedan en `false` por defecto y en `true` solo bajo el perfil `dev`; `SecurityConfig` solo permite acceso público a `/v3/api-docs/**` y `/swagger-ui/**` cuando `springdoc.api-docs.enabled=true`. Verificado con [SwaggerProfileSecurityTest.java](file:///f:/RepositoriosGit/RepositoriosGit/Revision_Checklist_Vehiculos/backend/vehicle-inspection-api/src/test/java/com/empresa/vehicleinspection/security/SwaggerProfileSecurityTest.java) (`401` en perfil `prod`) y [VehicleInspectionApplicationTests.java](file:///f:/RepositoriosGit/RepositoriosGit/Revision_Checklist_Vehiculos/backend/vehicle-inspection-api/src/test/java/com/empresa/vehicleinspection/VehicleInspectionApplicationTests.java) (`200` en perfil `dev`).

---

## 8. Pendientes y riesgos para las siguientes fases

- **Infraestructura y despliegue (EMAPA):** TLS/HTTPS obligatorio, restricción de Swagger en producción, gestión segura de `JWT_SECRET` en producción y política de rate limiting en login.
- **Sincronización offline (A3/A4):** pruebas integrales de descarga de catálogos, envío por lotes (`POST /api/v1/sync/inspections`), resolución de conflictos `409` y reintentos idempotentes por UUID.
- **Módulos de Persona B (B2):** integración de pantallas de revisiones, checklist diario y novedades sobre las rutas ya protegidas por `AuthGuard`.
- **Calidad continua:** configuración de CI automatizado y prueba en dispositivo físico Android e iOS.

---

## 9. Pruebas ejecutadas y resultados

| Suite | Comando ejecutado | Resultado | Cobertura verificada en A2 |
|---|---|---|---|
| Backend Spring Boot | `.\mvnw.cmd test` | **76/76 aprobadas** (`BUILD SUCCESS`) | Login cédula Módulo 10, rol `INSPECTOR`, usuario inactivo `401`, JWT 12 h, `change-password`, `403 PASSWORD_CHANGE_REQUIRED`, `PATCH /auth/me`, `ContactPhoneValidator`, Swagger habilitado en `dev` y bloqueado (`401`) en `prod`, B1 sin regresiones |
| Análisis estático Flutter | `flutter analyze` | **0 problemas** (`No issues found!`) | Tipos, lints y consistencia de imports en todo el módulo Flutter |
| Pruebas unitarias y widgets Flutter | `flutter test` | **79/79 aprobadas** (`All tests passed!`) | Arranque sin sesión, bloqueo de `/home`/`/inspections`/`/profile` sin login, login, cambio de contraseña, conservación de sesión en segundo plano y ante red caída, `401` → Login, Perfil lectura/edición/cancelación, validación correo y teléfonos (Ecuador/E.164), cierre de sesión global y preservación de SQLite |

---

## 10. Recomendaciones para la siguiente fase

1. Deshabilitar Swagger en producción (`springdoc.api-docs.enabled=false`, `springdoc.swagger-ui.enabled=false`) y configurar HTTPS antes de pruebas con usuarios finales.
2. Agregar un workflow de GitHub Actions que ejecute `mvnw test`, `flutter analyze` y `flutter test` en cada Pull Request hacia `develop`.
3. En A3/A4, añadir pruebas automatizadas de `SyncQueueDao` + `POST /api/v1/sync/inspections` cubriendo reintentos, duplicados por UUID y conflictos `409`.
4. Realizar una sesión corta de prueba de campo con 2–3 revisores de EMAPA cuando B2 y A3/A4 estén integrados, para validar usabilidad bajo condiciones reales (ISO 9241-210).

---

## 11. Limitaciones de esta auditoría

- No se realizaron pruebas de penetración (pentesting) ni escaneo automatizado de CVEs (OWASP Dependency-Check / Trivy) en este entorno.
- No se compiló ni ejecutó en iOS físico/simulador por tratarse de un entorno Windows.
- Los módulos de catálogos, sincronización completa (A3/A4) y pantallas de Persona B (B2) aún no están implementados y quedan fuera de la evaluación de defectos de A2.
- Este documento corresponde a una auditoría intermedia de la fase **A2**; la auditoría integral de calidad final deberá realizarse una vez integrados todos los módulos del sistema.
