# Contrato JSON de la API REST (`/api/v1`)

Documento de referencia para la implementación en paralelo de **Persona A** y **Persona B** sobre el backend Spring Boot (`vehicle-inspection-api`) y la aplicación móvil Flutter (`vehicle_inspection_app`).

---

## 1. Convenciones generales

- **Prefijo base:** `/api/v1`
- **Formato:** `application/json` (UTF-8), con rutas, campos JSON y valores enum en **inglés**.
- **Fechas y horas:**
  - `DATE`: ISO-8601 `YYYY-MM-DD` (ej. `2026-12-21`).
  - `TIMESTAMP`: ISO-8601 UTC `YYYY-MM-DDTHH:mm:ssZ` (ej. `2026-12-24T14:30:00Z`).
- **Autenticación y roles:**
  - **Público:** únicamente `POST /api/v1/auth/login`.
  - **Privados (endpoints 2 al 20):** requieren cabecera `Authorization: Bearer <token>`.
  - **Política JWT:** vigencia de **12 horas** (`expiresIn: 43200`), **sin refresh token**. Si el token expira mientras el dispositivo está sin conexión, los datos locales en SQLite y la cola `sync_queue` se conservan intactos y la aplicación solicita iniciar sesión nuevamente al intentar sincronizar.
  - **Rol único actual:** `INSPECTOR`.
- **Catálogos:** todos los endpoints de catálogos (`3` al `8` y `17`) devuelven colecciones completas **sin paginación**.

### Formato único de error (`ApiErrorResponse`)

Todos los errores `400`, `401`, `403`, `404`, `409` y `500` devuelven esta estructura (sin trazas ni detalles internos):

```json
{
  "timestamp": "2026-12-24T14:30:00Z",
  "status": 400,
  "code": "VALIDATION_ERROR",
  "message": "Los datos enviados contienen errores de validacion.",
  "path": "/api/v1/inspections",
  "fieldErrors": [
    {
      "field": "weekStartDate",
      "message": "Debe corresponder al lunes de la semana"
    }
  ]
}
```

| HTTP | Código típico | Uso |
| --- | --- | --- |
| `400` | `VALIDATION_ERROR`, `BAD_REQUEST`, `MALFORMED_REQUEST`, `INVALID_PARAMETER`, `MISSING_PARAMETER` | Datos faltantes, formato inválido o incumplimiento de reglas de entrada |
| `401` | `UNAUTHORIZED` | Sin token, token inválido/expirado o credenciales incorrectas |
| `403` | `FORBIDDEN`, `PASSWORD_CHANGE_REQUIRED` | Usuario autenticado sin permisos o con cambio obligatorio de contraseña temporal pendiente |
| `404` | `NOT_FOUND` | Recurso no encontrado |
| `409` | `CONFLICT`, `DATA_CONFLICT` | Duplicidad de vehículo+semana, `baseVersion` desactualizada, intento de modificar una revisión cerrada (`COMPLETED` o `NOT_PERFORMED`) o un cambio del checklist que dejaría cero ítems activos |
| `500` | `INTERNAL_ERROR` | Error interno inesperado (mensaje genérico seguro) |

---

## 2. Reglas de negocio transversales

1. **Revisión semanal (lunes a domingo):** `weekStartDate` debe ser **lunes** (`ISODOW = 1`). Cada detalle (`inspectionDate`) debe caer dentro del rango `weekStartDate` a `weekStartDate + 6 días` (lunes a domingo).
2. **Colaboración entre revisores:** todos los usuarios con rol `INSPECTOR` activos pueden ver todas las hojas y editar las que estén en estado `DRAFT`.
3. **Unicidad vehículo + semana:** si ya existe una hoja para `(vehicleId, weekStartDate)` con otro `uuid`, responder `409 CONFLICT`.
4. **Control de concurrencia optimista (`baseVersion`):** al guardar cambios (detalles, novedades o cierre), el cliente envía `baseVersion` (último `versionNumber` conocido). Si la versión en servidor es mayor, responder `409 CONFLICT`.
5. **Idempotencia por UUID:** al crear recursos con `uuid`, la creación devuelve `201 Created`; si se reenvía el mismo `uuid` y payload, no se duplica y se devuelve `200 OK` con el recurso existente. Reutilizar el `uuid` con otro payload devuelve `409 CONFLICT`.
6. **Estados de revisión (`DRAFT`, `COMPLETED`, `NOT_PERFORMED`):**
   - `COMPLETED` y `NOT_PERFORMED` son estados cerrados y **no se editan ni se reabren en esta fase** (`409 CONFLICT`).
   - Para finalizar como `COMPLETED` se exige **al menos un día registrado con todos los ítems del checklist marcados** (`GOOD` o `BAD`), y **ningún día registrado incompleto** (`result == null` o ítems faltantes).
   - Si el vehículo falta un día dentro de una semana en curso, se registra una novedad (`POST /inspections/{id}/incidents`).
   - `NOT_PERFORMED` aplica solo cuando no se revisó el vehículo en toda la semana: se crea directamente en `POST /inspections` incluyendo la novedad obligatoria en la misma petición y transacción.
7. **Novedades y auditoría:**
   - Cada creación de revisión, guardado de detalles, registro de novedad nueva o cierre genera una nueva versión en `inspection_versions` con quién (`changedByUserId`) y cuándo (`createdAt`).
   - Las novedades **no se editan ni se eliminan**.
8. **Versiones del checklist:** una versión identifica un snapshot de ítems. Las inspecciones conservan la versión asignada al crearse; sus detalles solo aceptan ítems activos que pertenecen a ese snapshot. Resultados y novedades no generan versiones de checklist.
9. **Administración del checklist:** los cambios de definición se publican como una nueva versión secuencial en una transacción y guardan el actor JWT, la fecha y una descripción. No se exponen operaciones de escritura mientras no exista el rol administrador acordado; el servicio interno de versionado queda preparado para esa integración futura.

---

## 3. Resumen de los 18 endpoints

| # | Método | Ruta (`/api/v1/...`) | Responsable | Auth |
| --- | --- | --- | --- | --- |
| 1 | `POST` | `/auth/login` | Persona A | Público |
| 2 | `GET` | `/auth/me` | Persona A | `INSPECTOR` |
| 3 | `GET` | `/branches` | Persona A | `INSPECTOR` |
| 4 | `GET` | `/departments` | Persona A | `INSPECTOR` |
| 5 | `GET` | `/vehicles` | Persona A | `INSPECTOR` |
| 6 | `GET` | `/vehicles/{id}` | Persona A | `INSPECTOR` |
| 7 | `GET` | `/drivers` | Persona A | `INSPECTOR` |
| 8 | `GET` | `/checklist/items` | Persona A | `INSPECTOR` |
| 9 | `POST` | `/inspections` | Persona B | `INSPECTOR` |
| 10 | `GET` | `/inspections` | Persona B | `INSPECTOR` |
| 11 | `GET` | `/inspections/{id}` | Persona B | `INSPECTOR` |
| 12 | `PUT` | `/inspections/{id}/details/{date}` | Persona B | `INSPECTOR` |
| 13 | `POST` | `/inspections/{id}/complete` | Persona B | `INSPECTOR` |
| 14 | `GET` | `/inspections/{id}/versions` | Persona B | `INSPECTOR` |
| 15 | `GET` | `/inspections/{id}/incidents` | Persona B | `INSPECTOR` |
| 16 | `POST` | `/inspections/{id}/incidents` | Persona B | `INSPECTOR` |
| 17 | `GET` | `/sync/catalogs` | Persona A | `INSPECTOR` |
| 18 | `POST` | `/sync/inspections` | Persona A | `INSPECTOR` |
| 19 | `GET` | `/checklist/versions` | Persona A | `INSPECTOR` |
| 20 | `GET` | `/checklist/versions/{versionNumber}` | Persona A | `INSPECTOR` |

---

## 4. Detalle de endpoints — Persona A

### 1. `POST /api/v1/auth/login` — Iniciar sesión con cédula ecuatoriana
- **Responsable:** Persona A | **Auth:** Público

**Entrada:**
```json
{
  "identification": "0100000017",
  "password": "CONTRASENA_DE_PRUEBA"
}
```

**Salida (`200 OK`):**
```json
{
  "accessToken": "<jwt>",
  "tokenType": "Bearer",
  "expiresIn": 43200,
  "user": {
    "id": 1,
    "identification": "0100000017",
    "firstName": "Carlos Andres",
    "lastName": "Mendoza Paredes",
    "email": "inspector1@empresa.local",
    "phone": "0991112233",
    "role": "INSPECTOR",
    "active": true,
    "mustChangePassword": false
  }
}
```

- **Validaciones:** `identification` (cédula ecuatoriana matemáticamente válida de 10 dígitos con verificación oficial de provincia `01..24`/`30`, tercer dígito `0..5` y dígito verificador Módulo 10) y `password` obligatorios. El usuario debe existir en `users` (`nid_usr`), tener rol **`INSPECTOR`** (acceso exclusivo para inspectores), estar `ACTIVE` y coincidir con `pwd_usr` (BCrypt). Emite JWT HS256 con vigencia de **12 horas** (`43200` segundos) sin refresh token y sin datos personales innecesarios en el payload. Si `mustChangePassword` es `true`, el backend restringe el acceso a `/auth/me` y `/auth/change-password` hasta completar el cambio de contraseña temporal (`403 PASSWORD_CHANGE_REQUIRED` en el resto de rutas protegidas). Nunca devolver `passwordHash`.
- **Errores:** `400` (`La cédula ingresada no es válida.` / `Completa los campos obligatorios.`), `401` (`Credenciales inválidas.` para cédula no registrada, contraseña incorrecta o cuenta inactiva, evitando enumeración de cuentas), `403` (`No se puede acceder con estas credenciales.` para rol diferente de `INSPECTOR`), `500` (`Ocurrió un error interno. Intenta nuevamente.`).

---

### 2. `GET /api/v1/auth/me` — Perfil del inspector autenticado
- **Responsable:** Persona A | **Auth:** `INSPECTOR`

**Salida (`200 OK`):**
```json
{
  "id": 1,
  "identification": "0100000017",
  "firstName": "Carlos Andres",
  "lastName": "Mendoza Paredes",
  "email": "inspector1@empresa.local",
  "phone": "0991112233",
  "role": "INSPECTOR",
  "active": true,
  "mustChangePassword": false
}
```

- **Validaciones:** consulta los datos vigentes del inspector directamente en PostgreSQL usando el usuario autenticado del contexto de seguridad (nunca se limita a claims del JWT). Si la cuenta fue eliminada o desactivada (`401`) o dejó de tener rol `INSPECTOR` (`403`) después de emitir el token, bloquea el acceso.
- **Errores:** `401`, `403`, `500`.

---

### 2a. `PATCH /api/v1/auth/me` — Actualizar correo y teléfono del revisor autenticado
- **Responsable:** Persona A | **Auth:** `INSPECTOR`

**Entrada:**
```json
{
  "email": "nuevo@ejemplo.com",
  "phone": "0991234567"
}
```

**Salida (`200 OK`):** devuelve `UserProfileResponse` actualizado.

- **Validaciones:**
  - Actualiza **exclusivamente** `email` (obligatorio, formato válido, máximo 120 caracteres) y `phone` (opcional, 7–20 caracteres numéricos/`+`/`-`/`()`/espacios).
  - Rechaza con `400` cualquier campo no permitido (`id`, `identification`, `role`, `status`, `active`, `mustChangePassword`).
  - Rechaza con `409 CONFLICT` si el correo electrónico ya pertenece a otra cuenta.
  - Bloqueado con `403 PASSWORD_CHANGE_REQUIRED` mientras `mustChangePassword == true`.
- **Errores:** `400`, `401`, `403`, `409`, `500`.

---

### 2b. `POST /api/v1/auth/change-password` — Cambiar contraseña del inspector autenticado
- **Responsable:** Persona A | **Auth:** `INSPECTOR`

**Entrada:**
```json
{
  "currentPassword": "CONTRASENA_ACTUAL_O_TEMPORAL",
  "newPassword": "NUEVA_CONTRASENA_SEGURA"
}
```

**Salida (`200 OK`):** devuelve un `LoginResponse` con un nuevo JWT de 12 horas y el perfil actualizado (`"mustChangePassword": false`).

- **Validaciones:**
  - `currentPassword` debe coincidir con el hash BCrypt almacenado (`400 INVALID_CURRENT_PASSWORD` si no coincide).
  - `newPassword` debe tener entre 8 y 72 caracteres, sin espacios, e incluir al menos una mayúscula, una minúscula y un dígito (`400 VALIDATION_ERROR`).
  - `newPassword` debe ser distinta a `currentPassword` (`400 VALIDATION_ERROR`).
  - Guarda únicamente el hash BCrypt, marca `mcp_usr = FALSE` y desbloquea inmediatamente las demás rutas protegidas.
- **Errores:** `400`, `401`, `403`, `500`.

---

### 3. `GET /api/v1/branches` — Listar sucursales
- **Responsable:** Persona A | **Auth:** `INSPECTOR` | **Paginación:** No

**Salida (`200 OK`):**
```json
[
  {
    "id": 1,
    "name": "Sucursal Matriz Quito",
    "address": "Av. Amazonas N34-120 y Naciones Unidas"
  }
]
```

- **Errores:** `401`, `500`.

---

### 4. `GET /api/v1/departments` — Listar departamentos
- **Responsable:** Persona A | **Auth:** `INSPECTOR` | **Paginación:** No
- **Query params:** `branchId` (opcional, `Long`)

**Salida (`200 OK`):**
```json
[
  {
    "id": 1,
    "name": "Logistica y Transporte",
    "managerName": "Ing. Roberto Cevallos",
    "branchId": 1
  }
]
```

- **Validaciones:** si se envía `branchId`, debe ser numérico positivo.
- **Errores:** `400` (`INVALID_PARAMETER`), `401`, `500`.

---

### 5. `GET /api/v1/vehicles` — Listar vehículos
- **Responsable:** Persona A | **Auth:** `INSPECTOR` | **Paginación:** No

**Salida (`200 OK`):**
```json
[
  {
    "id": 1,
    "vehicleNumber": "VEH-001",
    "licensePlate": "PBA-1234",
    "model": "Toyota Hilux 4x4",
    "chassisNumber": "CHS-THX-20230001",
    "color": "Blanco",
    "year": 2023,
    "status": "ACTIVE",
    "registrationDate": "2024-01-15",
    "engineNumber": "MOT-2GD-900101",
    "passengerCapacity": 5
  }
]
```

- **Errores:** `401`, `500`.

---

### 6. `GET /api/v1/vehicles/{id}` — Ver un vehículo
- **Responsable:** Persona A | **Auth:** `INSPECTOR`
- **Path param:** `id` (`Long`)

**Salida (`200 OK`):** objeto vehículo con la misma estructura del endpoint 5.

- **Validaciones:** `id` numérico positivo y existente.
- **Errores:** `400`, `401`, `404` (vehículo no encontrado), `500`.

---

### 7. `GET /api/v1/drivers` — Listar conductores
- **Responsable:** Persona A | **Auth:** `INSPECTOR` | **Paginación:** No

**Salida (`200 OK`):**
```json
[
  {
    "id": 1,
    "nationalId": "1711223344",
    "firstName": "Jorge",
    "middleName": "Luis",
    "lastName": "Paredes",
    "secondLastName": "Gomez",
    "licenseNumber": "LIC-C-171122"
  }
]
```

- **Errores:** `401`, `500`.

---

### 8. `GET /api/v1/checklist/items` — Ítems activos y versión vigente
- **Responsable:** Persona A | **Auth:** `INSPECTOR` | **Paginación:** No

**Salida (`200 OK`):**
```json
{
  "id": 1,
  "versionNumber": 1,
  "createdAt": "2026-12-24T14:00:00Z",
  "createdByUserId": null,
  "changeDescription": "Carga inicial del checklist",
  "items": [
    {
      "id": 1,
      "itemNumber": 1,
      "description": "Limpieza y lavado de la unidad",
      "status": "ACTIVE"
    }
  ]
}
```

- **Validaciones:** devuelve la versión vigente de `checklist_versions` y los ítems `ACTIVE` ordenados por `itemNumber`.
- **Errores:** `401`, `404` (si no existiera versión de checklist), `500`.

---

### Versionado e historial del checklist

Las versiones se generan exclusivamente ante cambios reales de definición: agregar, retirar o modificar un ítem (incluyendo número, descripción o estado). No hay número de versión ingresado por el cliente. Cada versión mantiene su snapshot, descripción del cambio, instante UTC y usuario responsable. Una modificación crea una nueva definición del ítem; no actualiza la fila utilizada por versiones anteriores. Una operación sin diferencias no publica versión.

El backend serializa los cambios con un bloqueo pesimista de la fila estable V1. Cada operación de escritura ejecuta el bloqueo, la lectura de la versión vigente y el cálculo de la siguiente versión dentro de la misma transacción; la restricción de unicidad en `versionNumber` actúa como protección adicional. La versión base debe coincidir con la vigente al publicar; los conflictos se responden `409 CONFLICT`. Dejar el checklist sin ítems activos también responde `409 CONFLICT`: la solicitud está bien formada, pero el estado resultante viola una invariante del recurso y no puede publicarse. No es un error de formato o de entrada que corresponda a `400`. Los endpoints de escritura no se publican hasta que exista el rol administrador.

#### `GET /api/v1/checklist/versions` — Listar historial
- **Auth:** `INSPECTOR`.
- **Salida (`200 OK`):** colección de metadatos de versión y sus ítems snapshot, ordenada por `versionNumber` ascendente.
- **Errores:** `401`, `500`.

#### `GET /api/v1/checklist/versions/{versionNumber}` — Consultar snapshot
- **Auth:** `INSPECTOR`.
- **Validaciones:** `versionNumber` debe ser un entero positivo. Los valores cero, negativos o no numéricos responden `400 INVALID_PARAMETER`; una versión positiva inexistente responde `404`. Devuelve la estructura histórica completa, incluidos ítems inactivos de esa versión.
- **Errores:** `400` (`INVALID_PARAMETER`), `401`, `404`, `500`.

**Migración V4:** materializa la membresía inicial del V1 actual en `checklist_version_items` y añade la descripción por versión. Si encuentra más versiones o cambios distintos de las altas iniciales que no permiten reconstruir fielmente los snapshots, Flyway aborta y exige reconciliación manual; no inventa definiciones históricas. La migración V5 de A2 agrega `mcp_usr` para el cambio obligatorio de contraseña. Las filas previas de detalles/novedades pueden carecer de timestamp/actor de registro porque el esquema anterior no los almacenaba; las nuevas escrituras deben incluir ambos.

---

### 17. `GET /api/v1/sync/catalogs` — Descargar catálogos para SQLite
- **Responsable:** Persona A | **Auth:** `INSPECTOR` | **Paginación:** No

**Salida (`200 OK`):**
```json
{
  "generatedAt": "2026-12-24T14:35:00Z",
  "branches": [
    { "id": 1, "name": "Sucursal Matriz Quito", "address": "Av. Amazonas N34-120 y Naciones Unidas" }
  ],
  "departments": [
    { "id": 1, "name": "Logistica y Transporte", "managerName": "Ing. Roberto Cevallos", "branchId": 1 }
  ],
  "vehicles": [
    {
      "id": 1, "vehicleNumber": "VEH-001", "licensePlate": "PBA-1234", "model": "Toyota Hilux 4x4",
      "chassisNumber": "CHS-THX-20230001", "color": "Blanco", "year": 2023,
      "status": "ACTIVE", "registrationDate": "2024-01-15", "engineNumber": "MOT-2GD-900101", "passengerCapacity": 5
    }
  ],
  "drivers": [
    {
      "id": 1, "nationalId": "1711223344", "firstName": "Jorge", "middleName": "Luis",
      "lastName": "Paredes", "secondLastName": "Gomez", "licenseNumber": "LIC-C-171122"
    }
  ],
  "checklist": {
    "id": 1,
    "versionNumber": 1,
    "createdAt": "2026-12-24T14:00:00Z",
    "items": [
      { "id": 1, "itemNumber": 1, "description": "Limpieza y lavado de la unidad", "status": "ACTIVE" }
    ]
  }
}
```

- **Validaciones:** nunca incluye usuarios ni contraseñas.
- **Errores:** `401`, `500`.

---

### 18. `POST /api/v1/sync/inspections` — Subir pendientes desde SQLite (`sync_queue`)
- **Responsable:** Persona A | **Auth:** `INSPECTOR`

**Entrada:**
```json
{
  "inspections": [
    {
      "uuid": "11111111-1111-1111-1111-111111111111",
      "id": null,
      "baseVersion": 0,
      "weekStartDate": "2026-12-21",
      "status": "DRAFT",
      "departmentId": 1,
      "vehicleId": 1,
      "driverId": 1,
      "checklistVersionId": 1,
      "details": [
        {
          "checklistItemId": 1,
          "inspectionDate": "2026-12-21",
          "result": "GOOD",
          "comment": null
        }
      ],
      "incidents": [
        {
          "uuid": "22222222-2222-2222-2222-222222222222",
          "occurredAt": "2026-12-21T08:30:00Z",
          "description": "Vehiculo en taller durante la tarde"
        }
      ]
    }
  ]
}
```

**Salida (`200 OK`):**
```json
{
  "results": [
    {
      "uuid": "11111111-1111-1111-1111-111111111111",
      "id": 10,
      "versionNumber": 1,
      "syncStatus": "SENT",
      "errorCode": null,
      "message": null
    },
    {
      "uuid": "33333333-3333-3333-3333-333333333333",
      "id": 11,
      "versionNumber": 3,
      "syncStatus": "CONFLICT",
      "errorCode": "CONFLICT",
      "message": "La revision fue modificada por otro revisor (baseVersion desactualizada)."
    }
  ]
}
```

- **Validaciones y transaccionalidad:**
  - Cada elemento de `inspections` se procesa en una **transacción independiente**, devolviendo resultado individual (`SENT`, `CONFLICT` o `ERROR`) sin revertir las demás revisiones del lote.
  - Aplica todas las reglas de negocio: `weekStartDate` lunes, `inspectionDate` entre lunes y domingo (`weekStartDate` a `weekStartDate + 6`), unicidad `(vehicleId, weekStartDate)`, control de `baseVersion`, idempotencia por `uuid`, obligatoriedad de novedad si `status == NOT_PERFORMED`, e inmutabilidad de revisiones `COMPLETED` o `NOT_PERFORMED`.
  - Si el token expiró sin conexión, el cliente móvil recibe `401`, conserva los datos en SQLite/`sync_queue` y solicita nuevo login antes de reintentar.
- **Errores a nivel de petición:** `400` (payload vacío o malformado), `401`, `500`.

---

## 5. Detalle de endpoints — Persona B

### 9. `POST /api/v1/inspections` — Crear hoja de revisión semanal (`DRAFT` o `NOT_PERFORMED`)
- **Responsable:** Persona B | **Auth:** `INSPECTOR`

**Entrada (caso `DRAFT`, valor por defecto de `status`):**
```json
{
  "uuid": "11111111-1111-1111-1111-111111111111",
  "weekStartDate": "2026-12-21",
  "status": "DRAFT",
  "departmentId": 1,
  "vehicleId": 1,
  "driverId": 1
}
```

**Entrada (caso `NOT_PERFORMED`, con novedad obligatoria en la misma petición y transacción):**
```json
{
  "uuid": "44444444-4444-4444-4444-444444444444",
  "weekStartDate": "2026-12-21",
  "status": "NOT_PERFORMED",
  "departmentId": 1,
  "vehicleId": 1,
  "driverId": 1,
  "incident": {
    "uuid": "55555555-5555-5555-5555-555555555555",
    "occurredAt": "2026-12-21T09:00:00Z",
    "description": "Vehiculo en reparacion toda la semana"
  }
}
```

**Salida (`201 Created` al crear; `200 OK` si se reenvía un `uuid` ya existente):**
```json
{
  "id": 10,
  "uuid": "11111111-1111-1111-1111-111111111111",
  "weekStartDate": "2026-12-21",
  "status": "DRAFT",
  "departmentId": 1,
  "vehicleId": 1,
  "licensePlate": "PBA-1234",
  "driverId": 1,
  "driverName": "Jorge Luis Paredes Gomez",
  "inspectorId": 1,
  "inspectorName": "Carlos Andres Mendoza Paredes",
  "departmentName": "Logistica y Transporte",
  "vehicleNumber": "VEH-001",
  "checklistVersionId": 1,
  "versionNumber": 1
}
```

- **Validaciones:**
  - `uuid` obligatorio (UUID válido). Si se reenvía con un payload que coincide con los datos actuales de la revisión, no duplica y responde **`200 OK`** con la revisión existente; si el mismo `uuid` se reutiliza con datos distintos, responde **`409 CONFLICT`**.
  - `weekStartDate` obligatorio y debe ser **lunes** (`ISODOW = 1`).
  - `status` opcional (`DRAFT` por defecto); solo se admite `DRAFT` o `NOT_PERFORMED` al crear (no `COMPLETED`).
  - Si `status == NOT_PERFORMED`: el objeto `incident` (`uuid`, `occurredAt`, `description`) es **obligatorio** y se guarda junto con la revisión y su versión inicial en una **misma transacción**. Una revisión `NOT_PERFORMED` queda cerrada y no se reabre en esta fase.
  - Si `status == DRAFT`, `incident` es opcional; si se envía, se registra con la revisión en la transacción inicial. También se pueden registrar novedades después mediante `POST /api/v1/inspections/{id}/incidents`.
  - `departmentId`, `vehicleId` (vehículo `ACTIVE`), `driverId` deben existir.
  - Si ya existe otra hoja para `(vehicleId, weekStartDate)` con distinto `uuid`: **`409 CONFLICT`**.
  - Asigna `inspectorId` del usuario actual, `checklistVersionId` de la versión vigente del checklist y crea la versión `versionNumber = 1` en `inspection_versions`.
- **Errores:** `400`, `401`, `404` (FK inexistente), `409`, `500`.

---

### 10. `GET /api/v1/inspections` — Listar revisiones con filtros
- **Responsable:** Persona B | **Auth:** `INSPECTOR`
- **Query params (todos opcionales):**
  - `vehicleId` (`Long`)
  - `inspectorId` (`Long`)
  - `status` (`DRAFT` | `COMPLETED` | `NOT_PERFORMED`)
  - `from` (`DATE` `YYYY-MM-DD`, filtra `weekStartDate >= from`)
  - `to` (`DATE` `YYYY-MM-DD`, filtra `weekStartDate <= to`)

**Salida (`200 OK`):**
```json
[
  {
    "id": 10,
    "uuid": "11111111-1111-1111-1111-111111111111",
    "weekStartDate": "2026-12-21",
    "status": "DRAFT",
    "departmentId": 1,
    "departmentName": "Logistica y Transporte",
    "vehicleId": 1,
    "vehicleNumber": "VEH-001",
    "licensePlate": "PBA-1234",
    "driverId": 1,
    "driverName": "Jorge Luis Paredes Gomez",
    "inspectorId": 1,
    "inspectorName": "Carlos Andres Mendoza Paredes",
    "checklistVersionId": 1,
    "versionNumber": 1
  }
]
```

- **Validaciones:** `from <= to` si ambos se envían; `status` debe pertenecer al enum `InspectionStatus`. Todos los revisores pueden consultar todas las hojas.
- **Errores:** `400`, `401`, `500`.

---

### 11. `GET /api/v1/inspections/{id}` — Ver revisión completa
- **Responsable:** Persona B | **Auth:** `INSPECTOR`
- **Path param:** `id` (`Long`)

**Salida (`200 OK`):**
```json
{
  "id": 10,
  "uuid": "11111111-1111-1111-1111-111111111111",
  "weekStartDate": "2026-12-21",
  "status": "COMPLETED",
  "departmentId": 1,
  "departmentName": "Logistica y Transporte",
  "vehicleId": 1,
  "vehicleNumber": "VEH-001",
  "licensePlate": "PBA-1234",
  "driverId": 1,
  "driverName": "Jorge Luis Paredes Gomez",
  "inspectorId": 1,
  "inspectorName": "Carlos Andres Mendoza Paredes",
  "checklistVersionId": 1,
  "versionNumber": 3,
  "closedAt": "2026-12-21T12:00:00Z",
  "closedByUserId": 1,
  "details": [
    {
      "id": 100,
      "checklistItemId": 1,
      "inspectionDate": "2026-12-21",
      "result": "GOOD",
      "comment": null,
      "recordedByUserId": 1,
      "recordedAt": "2026-12-21T08:30:00Z"
    }
  ],
  "incidents": [
    {
      "id": 5,
      "uuid": "22222222-2222-2222-2222-222222222222",
      "occurredAt": "2026-12-21T08:30:00Z",
      "description": "Vehiculo en taller durante la tarde",
      "recordedAt": "2026-12-21T08:31:00Z",
      "recordedByUserId": 1
    }
  ]
}
```

- **Errores:** `400`, `401`, `404`, `500`.

---

### 12. `PUT /api/v1/inspections/{id}/details/{date}` — Guardar detalles de un día
- **Responsable:** Persona B | **Auth:** `INSPECTOR`
- **Path params:** `id` (`Long`), `date` (`DATE` `YYYY-MM-DD` = `inspectionDate`)

**Entrada:**
```json
{
  "baseVersion": 1,
  "changeDescription": "Registro de checklist del lunes",
  "details": [
    {
      "checklistItemId": 1,
      "result": "GOOD",
      "comment": null
    },
    {
      "checklistItemId": 2,
      "result": "BAD",
      "comment": "Nivel bajo de refrigerante"
    }
  ]
}
```

**Salida (`200 OK`):**
```json
{
  "inspectionId": 10,
  "inspectionDate": "2026-12-21",
  "versionNumber": 2,
  "savedDetails": 2
}
```

- **Validaciones:**
  - La revisión debe existir y estar en `DRAFT` (si es `COMPLETED` o `NOT_PERFORMED`: **`409 CONFLICT`**).
  - `date` debe caer dentro de la semana **lunes a domingo** (`weekStartDate <= date <= weekStartDate + 6 días`).
  - `baseVersion` obligatorio; si no coincide con el último `versionNumber`: **`409 CONFLICT`**.
  - Cada `checklistItemId` debe pertenecer a los ítems de la versión de checklist de la revisión; sin ítems repetidos en el mismo día.
  - `result` admite `GOOD`, `BAD` o `null` (pendiente).
  - El request reemplaza los detalles de ese día. Guarda `recordedByUserId` y `recordedAt` del usuario actual en cada detalle, y registra nueva versión en `inspection_versions` (`versionNumber + 1`, usuario actual y fecha/hora actual), sin crear una versión de checklist.
- **Errores:** `400`, `401`, `404`, `409`, `500`.

---

### 13. `POST /api/v1/inspections/{id}/complete` — Cerrar revisión como `COMPLETED`
- **Responsable:** Persona B | **Auth:** `INSPECTOR`
- **Path param:** `id` (`Long`)

**Entrada:**
```json
{
  "baseVersion": 2,
  "changeDescription": "Cierre semanal de revision"
}
```

**Salida (`200 OK`):**
```json
{
  "inspectionId": 10,
  "status": "COMPLETED",
  "versionNumber": 3,
  "closedAt": "2026-12-21T12:00:00Z",
  "closedByUserId": 1
}
```

- **Validaciones:**
  - La revisión debe existir y estar en `DRAFT` (si ya es `COMPLETED` o `NOT_PERFORMED`: **`409 CONFLICT`**; no se reabren en esta fase).
  - `baseVersion` debe ser un entero positivo y `changeDescription` es obligatorio; si `baseVersion` está desactualizada: **`409 CONFLICT`**.
  - Debe existir **al menos un día registrado con todos los ítems de la versión de checklist marcados** (`GOOD` o `BAD`), y **ningún día registrado puede quedar incompleto** (sin ítems en `null` ni faltantes); si no cumple: **`400 BAD_REQUEST`**.
  - Cambia `status` a `COMPLETED` y registra la versión de cierre en `inspection_versions` con usuario y fecha/hora UTC actual. La respuesta y el detalle de la revisión exponen esos metadatos de cierre a partir de esa versión; no se duplican en `inspections`.
- **Errores:** `400`, `401`, `404`, `409`, `500`.

---

### 14. `GET /api/v1/inspections/{id}/versions` — Historial de versiones
- **Responsable:** Persona B | **Auth:** `INSPECTOR`
- **Path param:** `id` (`Long`)

**Salida (`200 OK`):**
```json
[
  {
    "id": 1,
    "inspectionId": 10,
    "versionNumber": 1,
    "createdAt": "2026-12-21T08:00:00Z",
    "changeDescription": "Creacion de hoja semanal",
    "changedByUserId": 1,
    "changedByUsername": "inspector1"
  }
]
```

- **Errores:** `400` (ID no numérico), `401`, `404`, `500`.
- **Alcance histórico:** `inspection_versions` conserva metadatos del cambio, no snapshots de los valores de detalles. Si se reemplazan detalles de un día, esta ruta no permite reconstruir esos valores anteriores.
- **Nombre del responsable:** `changedByUsername` devuelve el username cuando está configurado; si es nulo o vacío, devuelve el nombre completo. Si no hay nombre disponible, devuelve `null`. Nunca se usa la cédula como alternativa.

---

### 15. `GET /api/v1/inspections/{id}/incidents` — Listar novedades de una revisión
- **Responsable:** Persona B | **Auth:** `INSPECTOR`
- **Path param:** `id` (`Long`)

**Salida (`200 OK`):**
```json
[
  {
    "id": 5,
    "uuid": "22222222-2222-2222-2222-222222222222",
    "occurredAt": "2026-12-21T08:30:00Z",
    "description": "Vehiculo no disponible por mantenimiento preventivo",
    "recordedAt": "2026-12-21T08:35:00Z",
    "recordedByUserId": 1
  }
]
```

- **Errores:** `400`, `401`, `404`, `500`.

---

### 16. `POST /api/v1/inspections/{id}/incidents` — Registrar novedad
- **Responsable:** Persona B | **Auth:** `INSPECTOR`
- **Path param:** `id` (`Long`)

**Entrada:**
```json
{
  "baseVersion": 2,
  "uuid": "22222222-2222-2222-2222-222222222222",
  "occurredAt": "2026-12-21T08:30:00Z",
  "description": "Vehiculo no disponible por mantenimiento preventivo"
}
```

**Salida (`201 Created` al crear; `200 OK` si se reenvía un `uuid` ya existente):**
```json
{
  "id": 5,
  "uuid": "22222222-2222-2222-2222-222222222222",
  "inspectionId": 10,
  "occurredAt": "2026-12-21T08:30:00Z",
  "description": "Vehiculo no disponible por mantenimiento preventivo",
  "recordedAt": "2026-12-21T08:35:00Z",
  "recordedByUserId": 1,
  "versionNumber": 3
}
```

- **Validaciones:**
  - La revisión debe existir y estar en `DRAFT` (si es `COMPLETED` o `NOT_PERFORMED`: **`409 CONFLICT`**).
  - `uuid` obligatorio (UUID válido). Si ya existe en la revisión: no duplica, no genera nueva versión y responde **`200 OK`** con la novedad existente; si es nueva, crea y responde **`201 Created`**.
  - `baseVersion` obligatorio para novedades nuevas; si está desactualizada: **`409 CONFLICT`**.
  - `description` obligatorio y no puede contener solo espacios; se eliminan espacios al inicio y al final y el texto resultante no puede exceder 1000 caracteres. `occurredAt` también es obligatorio.
  - Cada novedad nueva guarda usuario y fecha/hora de registro y genera una nueva entrada en `inspection_versions` (`versionNumber + 1`), nunca una nueva versión de checklist.
  - Las novedades **no se editan ni se eliminan**.
- **Errores:** `400`, `401`, `404`, `409`, `500`.
