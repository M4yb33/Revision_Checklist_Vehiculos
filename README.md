# Sistema de Checklist de Revisión de Vehículos

Repositorio monorepo con arquitectura por capas:

```text
Flutter (SQLite + sync_queue) ──▶ API REST Spring Boot (por capas) ──▶ PostgreSQL 17
```

> Flutter **nunca** accede directamente a PostgreSQL; toda comunicación central pasa por la API REST `/api/v1`.

---

## 1. Estructura del repositorio

- `backend/vehicle-inspection-api/`: API REST en Spring Boot (Java 17, Maven Wrapper, Flyway, PostgreSQL, Swagger).
- `mobile/vehicle_inspection_app/`: aplicación móvil Flutter (Android/iOS, `sqflite`, `dio`, cola local `sync_queue`).
- `database/`: espacio para scripts auxiliares de PostgreSQL y SQLite.
- `docs/`: documentación técnica, diagramas y [contrato JSON de la API](docs/api-contract.md).

---

## 2. Requisitos y versiones

| Herramienta | Versión verificada | Notas |
| --- | --- | --- |
| **Java (JDK)** | `17` (`17.0.12 LTS`) | Obligatorio para compilar y ejecutar el backend |
| **Spring Boot** | `4.1.4` | Gestionado por Maven Wrapper (`mvnw` / `mvnw.cmd`) |
| **Maven Wrapper** | `3.3.4` (Apache Maven `3.9.16`) | Incluido en el repositorio; no requiere Maven global |
| **springdoc OpenAPI** | `3.3.1` | Swagger UI compatible con Spring Boot 4.x |
| **Docker / Docker Compose** | `29.4.2` (imagen `postgres:17`) | Solo para levantar PostgreSQL 17 en local |
| **Flutter / Dart** | Flutter `3.41.9` / Dart `3.11.5` (`sdk: ^3.11.0`) | Desarrollo móvil (en Windows se verifica Android) |
| **Android SDK / Emulador** | Android Studio + AVD | Necesario para ejecutar/compilar Android |

---

## 3. Puesta en marcha desde un clon limpio

### 3.1 Clonar y ubicarse en `develop`

```powershell
git clone <URL_DEL_REPOSITORIO>
cd Revision_Checklist_Vehiculos
git checkout develop
```

### 3.2 Configurar variables de entorno del backend (`.env`)

```powershell
cd backend/vehicle-inspection-api
Copy-Item .env.example .env
```

Edita `backend/vehicle-inspection-api/.env` y asigna una clave local en `DB_PASSWORD` (el archivo `.env` está ignorado por Git y **nunca** debe subirse):

```properties
SPRING_PROFILES_ACTIVE=dev
SERVER_PORT=8080

DB_HOST=localhost
DB_PORT=5432
DB_NAME=vehicle_inspection
DB_USERNAME=vehicle_user
DB_PASSWORD=tu_clave_local
```

### 3.3 Levantar PostgreSQL 17 con Docker

Desde `backend/vehicle-inspection-api/`:

```powershell
docker compose up -d
docker compose ps
```

Espera a que el contenedor `vehicle-inspection-postgres` aparezca en estado `healthy`.

### 3.4 Arrancar el backend con perfil `dev`

Spring Boot carga automáticamente el archivo `.env` en local (`spring.config.import: optional:file:.env[.properties]`). Desde `backend/vehicle-inspection-api/`:

```powershell
.\mvnw.cmd spring-boot:run
```

En macOS/Linux:

```bash
./mvnw spring-boot:run
```

Al iniciar con `SPRING_PROFILES_ACTIVE=dev`:
- Flyway aplica `db/migration` (`V1` esquema + `V2` los 19 ítems y versión 1 del checklist) y `db/devdata` (`R__dev_seed_data.sql` con datos ficticios).
- Se activa `DevCurrentUserProvider` (usuario de prueba `revisor1` mientras se implementa JWT).
- **Sin perfil `dev`:** solo se ejecutan `V1` y `V2`, y la API responde `401` ante solicitudes que requieran usuario actual.

Credenciales ficticias **solo para entorno `dev`** (guardadas con hash BCrypt):
- `revisor1` / `Revisor123*` (`REVISOR`)
- `revisor2` / `Revisor456*` (`REVISOR`)

### 3.5 Verificar Swagger / OpenAPI

Con el backend encendido:
- **Swagger UI:** `http://localhost:8080/swagger-ui.html`
- **OpenAPI JSON:** `http://localhost:8080/v3/api-docs`

### 3.6 Ejecutar Flutter en el emulador Android

Desde `mobile/vehicle_inspection_app/`:

```powershell
flutter pub get
flutter emulators
flutter emulators --launch <ID_DEL_EMULADOR>
flutter run
```

Por defecto, la app usa `API_BASE_URL=http://10.0.2.2:8080/api/v1` (`10.0.2.2` apunta al `localhost` del PC desde el emulador Android).

---

## 4. Uso con teléfono Android físico

En un teléfono físico `10.0.2.2` **no funciona**. Debes usar la IP local de tu PC en la misma red Wi-Fi:

1. Obtén la IPv4 de tu PC:
   ```powershell
   ipconfig
   ```
2. Asegúrate de que el firewall de Windows permita conexiones entrantes al puerto `8080` en red privada.
3. Conecta el teléfono por USB (con depuración USB habilitada) y ejecuta:
   ```powershell
   cd mobile/vehicle_inspection_app
   flutter run --dart-define=API_BASE_URL=http://<IP_DEL_PC>:8080/api/v1
   ```

> **Seguridad:** el tráfico HTTP sin cifrar (`usesCleartextTraffic="true"`) está habilitado **únicamente** en `android/app/src/debug/AndroidManifest.xml`. En compilaciones `release` se exige HTTPS.

---

## 5. Ejecución de pruebas

### Backend (`backend/vehicle-inspection-api/`)

```powershell
.\mvnw.cmd test
```

Ejecuta pruebas de arranque de contexto + OpenAPI, manejo global de errores (`400`, `401`, `403`, `404`, `409`, `500`) y comportamiento de usuario actual con perfil `dev` y sin perfil `dev`.

### Flutter (`mobile/vehicle_inspection_app/`)

```powershell
flutter analyze
flutter test
flutter build apk --debug
```

`flutter test` ejecuta pruebas unitarias y de widgets, incluyendo la base SQLite y `sync_queue` en memoria con `sqflite_common_ffi`.

---

## 6. Problemas comunes

| Problema | Causa habitual | Solución |
| --- | --- | --- |
| `port is already allocated` en `5432` | Hay otra instancia de PostgreSQL local usando el puerto `5432`. | Detén el servicio local de PostgreSQL o cambia `DB_PORT` en `.env` (por ejemplo `DB_PORT=5433`) y reinicia `docker compose up -d`. |
| `Web server failed to start. Port 8080 was already in use` | Otro proceso ocupa el puerto `8080`. | Cierra el proceso o cambia `SERVER_PORT` en `.env` (y ajusta `--dart-define=API_BASE_URL=...` en Flutter). |
| `error during connect` / Docker no responde | Docker Desktop está apagado. | Inicia Docker Desktop, espera a que el motor esté activo y vuelve a ejecutar `docker compose up -d`. |
| Error de Flyway `Detected applied migration not resolved locally: dev seed data` | Se arrancó el backend sin perfil `dev` contra una base que antes se migró con `dev`. | Usa una base limpia para perfiles distintos de `dev` (o en local recrea el volumen con `docker compose down -v && docker compose up -d`). |
| La app en teléfono físico no conecta al backend | Se dejó `10.0.2.2`, redes Wi-Fi distintas o firewall bloqueando `8080`. | Usa `--dart-define=API_BASE_URL=http://<IP_DEL_PC>:8080/api/v1`, verifica misma red Wi-Fi y abre el puerto `8080` en red privada. |

---

## 7. Flujo de trabajo en Git y base de datos

1. **Ramas:** crear siempre ramas nuevas desde `develop` actualizada (`git pull origin develop`), usando nombres descriptivos:
   - `feature/persona-a-auth-jwt`
   - `feature/persona-b-revisiones`
   - `fix/<descripcion-corta>`
2. **Pull Requests:** toda integración a `develop` se hace mediante Pull Request con revisión de la otra persona y con `.\mvnw.cmd test`, `flutter analyze` y `flutter test` en verde. No hacer push directo a `main` ni a `develop`.
3. **Cambios de base de datos:**
   - **Nunca editar** migraciones ya versionadas (`V1__create_schema.sql`, `V2__seed_checklist_v1.sql`).
   - Cualquier cambio futuro de esquema debe agregarse en un archivo nuevo (`V3__descripcion.sql`, `V4__...`) y reflejarse en las entidades JPA (`ddl-auto: validate`) y en `AppDatabase` (`onUpgrade`) si aplica a SQLite.
4. **Secretos:** nunca subir `.env`, contraseñas, llaves JWT ni archivos `.db`.

---

## 8. Reparto de módulos (Persona A y Persona B)

El detalle de entradas, salidas, validaciones y errores de los 18 endpoints está en [docs/api-contract.md](docs/api-contract.md).

### Persona A — Autenticación, catálogos, checklist y sincronización

- **Endpoints (10):**
  1. `POST /api/v1/auth/login`
  2. `GET /api/v1/auth/me`
  3. `GET /api/v1/sucursales`
  4. `GET /api/v1/departamentos` (`?sucursal=`)
  5. `GET /api/v1/vehiculos`
  6. `GET /api/v1/vehiculos/{id}`
  7. `GET /api/v1/conductores`
  8. `GET /api/v1/checklist/items`
  17. `GET /api/v1/sync/catalogos`
  18. `POST /api/v1/sync/revisiones`
- **Responsabilidades transversales:** autenticación JWT (reemplazando el proveedor no-`dev`) y descarga de catálogos a SQLite.
- **Pantallas Flutter:** Login, Inicio y Sincronización.

### Persona B — Revisiones, detalles, novedades e historial

- **Endpoints (8):**
  9. `POST /api/v1/revisiones`
  10. `GET /api/v1/revisiones` (`?vehiculo=&revisor=&estado=&desde=&hasta=`)
  11. `GET /api/v1/revisiones/{cod}`
  12. `PUT /api/v1/revisiones/{cod}/detalles/{fecha}`
  13. `POST /api/v1/revisiones/{cod}/finalizar`
  14. `GET /api/v1/revisiones/{cod}/versiones`
  15. `GET /api/v1/revisiones/{cod}/novedades`
  16. `POST /api/v1/revisiones/{cod}/novedades`
- **Pantallas Flutter:** Mis revisiones, Crear revisión, Checklist, Novedades e Historial.
