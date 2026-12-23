# Contrato JSON de la API REST (`/api/v1`)

Documento de referencia para la implementación en paralelo de **Persona A** y **Persona B** sobre el backend Spring Boot (`vehicle-inspection-api`) y la aplicación móvil Flutter (`vehicle_inspection_app`).

---

## 1. Convenciones generales

- **Prefijo base:** `/api/v1`
- **Formato:** `application/json` (UTF-8).
- **Fechas y horas:**
  - `DATE`: ISO-8601 `YYYY-MM-DD` (ej. `2026-12-21`).
  - `TIMESTAMP`: ISO-8601 UTC `YYYY-MM-DDTHH:mm:ssZ` (ej. `2026-12-23T17:30:00Z`).
- **Autenticación y roles:**
  - **Público:** únicamente `POST /api/v1/auth/login`.
  - **Privados (endpoints 2 al 18):** requieren cabecera `Authorization: Bearer <token>` (en perfil `dev`, mientras no esté implementado JWT, se resuelve con `DevCurrentUserProvider`; sin perfil `dev`, responden `401`).
  - **Política JWT:** vigencia de **12 horas** (`expiresIn: 43200`), **sin refresh token**. Si el token expira mientras el dispositivo está sin conexión, los datos locales en SQLite y la cola `sync_queue` se conservan intactos y la aplicación solicita iniciar sesión nuevamente al intentar sincronizar.
  - **Rol único actual:** `REVISOR`.
- **Catálogos:** todos los endpoints de catálogos (`3` al `8` y `17`) devuelven colecciones completas **sin paginación**.

### Formato único de error (`ApiErrorResponse`)

Todos los errores `400`, `401`, `403`, `404`, `409` y `500` devuelven esta estructura (sin trazas ni detalles internos):

```json
{
  "timestamp": "2026-12-23T17:30:00Z",
  "status": 400,
  "code": "VALIDATION_ERROR",
  "message": "Los datos enviados contienen errores de validacion.",
  "path": "/api/v1/revisiones",
  "fieldErrors": [
    {
      "field": "fecIniRev",
      "message": "Debe corresponder al lunes de la semana"
    }
  ]
}
```

| HTTP | Código típico | Uso |
| --- | --- | --- |
| `400` | `VALIDATION_ERROR`, `BAD_REQUEST`, `MALFORMED_REQUEST`, `INVALID_PARAMETER`, `MISSING_PARAMETER` | Datos faltantes, formato inválido o incumplimiento de reglas de entrada |
| `401` | `UNAUTHORIZED` | Sin token, token inválido/expirado o credenciales incorrectas |
| `403` | `FORBIDDEN` | Usuario autenticado sin permisos o cuenta inactiva |
| `404` | `NOT_FOUND` | Recurso no encontrado |
| `409` | `CONFLICT`, `DATA_CONFLICT` | Duplicidad de vehículo+semana, `versionBase` desactualizada o intento de modificar una revisión cerrada (`FINALIZADA` o `NO_REALIZADA`) |
| `500` | `INTERNAL_ERROR` | Error interno inesperado (mensaje genérico seguro) |

---

## 2. Reglas de negocio transversales

1. **Revisión semanal (lunes a domingo):** `fecIniRev` debe ser **lunes** (`ISODOW = 1`). Cada detalle (`fecDetRev`) debe caer dentro del rango `fecIniRev` a `fecIniRev + 6 días` (lunes a domingo).
2. **Colaboración entre revisores:** todos los usuarios con rol `REVISOR` activos pueden ver todas las hojas y editar las que estén en estado `BORRADOR`.
3. **Unicidad vehículo + semana:** si ya existe una hoja para `(idVehPer, fecIniRev)` con otro `uuidRev`, responder `409 CONFLICT`.
4. **Control de concurrencia optimista (`versionBase`):** al guardar cambios (detalles, novedades o cierre), el cliente envía `versionBase` (último `numVrs` conocido). Si la versión en servidor es mayor, responder `409 CONFLICT`.
5. **Idempotencia por UUID:** al crear recursos con `uuidRev` o `uuidNov`, la creación devuelve `201 Created`; si se reenvía el mismo UUID, no se duplica y se devuelve `200 OK` con el recurso existente.
6. **Estados de revisión (`BORRADOR`, `FINALIZADA`, `NO_REALIZADA`):**
   - `FINALIZADA` y `NO_REALIZADA` son estados cerrados y **no se editan ni se reabren en esta fase** (`409 CONFLICT`).
   - Para finalizar como `FINALIZADA` se exige **al menos un día registrado con todos los ítems del checklist marcados** (`BIEN` o `MAL`), y **ningún día registrado incompleto** (`resDetRev == null` o ítems faltantes).
   - Si el vehículo falta un día dentro de una semana en curso, se registra una novedad (`POST /revisiones/{cod}/novedades`).
   - `NO_REALIZADA` aplica solo cuando no se revisó el vehículo en toda la semana: se crea directamente en `POST /revisiones` incluyendo la novedad obligatoria en la misma petición y transacción.
7. **Novedades y auditoría:**
   - Cada creación de revisión, guardado de detalles, registro de novedad nueva o cierre genera una nueva versión en `VERSION_REVISION` con quién (`idUsuPer`) y cuándo (`fecVrs`).
   - Las novedades **no se editan ni se eliminan**.

---

## 3. Resumen de los 18 endpoints

| # | Método | Ruta (`/api/v1/...`) | Responsable | Auth |
| --- | --- | --- | --- | --- |
| 1 | `POST` | `/auth/login` | Persona A | Público |
| 2 | `GET` | `/auth/me` | Persona A | `REVISOR` |
| 3 | `GET` | `/sucursales` | Persona A | `REVISOR` |
| 4 | `GET` | `/departamentos` | Persona A | `REVISOR` |
| 5 | `GET` | `/vehiculos` | Persona A | `REVISOR` |
| 6 | `GET` | `/vehiculos/{id}` | Persona A | `REVISOR` |
| 7 | `GET` | `/conductores` | Persona A | `REVISOR` |
| 8 | `GET` | `/checklist/items` | Persona A | `REVISOR` |
| 9 | `POST` | `/revisiones` | Persona B | `REVISOR` |
| 10 | `GET` | `/revisiones` | Persona B | `REVISOR` |
| 11 | `GET` | `/revisiones/{cod}` | Persona B | `REVISOR` |
| 12 | `PUT` | `/revisiones/{cod}/detalles/{fecha}` | Persona B | `REVISOR` |
| 13 | `POST` | `/revisiones/{cod}/finalizar` | Persona B | `REVISOR` |
| 14 | `GET` | `/revisiones/{cod}/versiones` | Persona B | `REVISOR` |
| 15 | `GET` | `/revisiones/{cod}/novedades` | Persona B | `REVISOR` |
| 16 | `POST` | `/revisiones/{cod}/novedades` | Persona B | `REVISOR` |
| 17 | `GET` | `/sync/catalogos` | Persona A | `REVISOR` |
| 18 | `POST` | `/sync/revisiones` | Persona A | `REVISOR` |

---

## 4. Detalle de endpoints — Persona A

### 1. `POST /api/v1/auth/login` — Iniciar sesión
- **Responsable:** Persona A | **Auth:** Público

**Entrada:**
```json
{
  "loginUsu": "revisor1",
  "clave": "Revisor123*"
}
```

**Salida (`200 OK`):**
```json
{
  "accessToken": "<jwt>",
  "tokenType": "Bearer",
  "expiresIn": 43200,
  "usuario": {
    "idUsu": 1,
    "loginUsu": "revisor1",
    "nombreCompleto": "Carlos Andres Mendoza Paredes",
    "rolUsu": "REVISOR"
  }
}
```

- **Validaciones:** `loginUsu` y `clave` obligatorios (no vacíos); el usuario debe existir, estar `ACTIVO` y coincidir con `claveHashUsu` (BCrypt). Emite JWT con vigencia de **12 horas** (`43200` segundos) sin refresh token. Nunca devolver `claveHashUsu`.
- **Errores:** `400` (campos vacíos), `401` (credenciales inválidas), `403` (usuario `INACTIVO`), `500`.

---

### 2. `GET /api/v1/auth/me` — Usuario actual
- **Responsable:** Persona A | **Auth:** `REVISOR`

**Salida (`200 OK`):**
```json
{
  "idUsu": 1,
  "loginUsu": "revisor1",
  "nombreCompleto": "Carlos Andres Mendoza Paredes",
  "rolUsu": "REVISOR"
}
```

- **Validaciones:** token vigente y usuario `ACTIVO`. Si el token expiró sin conexión, el cliente móvil conserva sus datos locales y solicita nuevo login antes de sincronizar.
- **Errores:** `401`, `403`, `500`.

---

### 3. `GET /api/v1/sucursales` — Listar sucursales
- **Responsable:** Persona A | **Auth:** `REVISOR` | **Paginación:** No

**Salida (`200 OK`):**
```json
[
  {
    "idSuc": 1,
    "nomSuc": "Sucursal Matriz Quito",
    "dirSuc": "Av. Amazonas N34-120 y Naciones Unidas"
  }
]
```

- **Errores:** `401`, `500`.

---

### 4. `GET /api/v1/departamentos` — Listar departamentos
- **Responsable:** Persona A | **Auth:** `REVISOR` | **Paginación:** No
- **Query params:** `sucursal` (opcional, `Long` = `idSuc`)

**Salida (`200 OK`):**
```json
[
  {
    "idDep": 1,
    "nomDep": "Logistica y Transporte",
    "jefDep": "Ing. Roberto Cevallos",
    "idSucPer": 1
  }
]
```

- **Validaciones:** si se envía `sucursal`, debe ser numérico positivo.
- **Errores:** `400` (`INVALID_PARAMETER`), `401`, `500`.

---

### 5. `GET /api/v1/vehiculos` — Listar vehículos
- **Responsable:** Persona A | **Auth:** `REVISOR` | **Paginación:** No

**Salida (`200 OK`):**
```json
[
  {
    "idVeh": 1,
    "numVeh": "VEH-001",
    "plaVeh": "PBA-1234",
    "modVeh": "Toyota Hilux 4x4",
    "chaVeh": "CHS-THX-20230001",
    "colVeh": "Blanco",
    "anioVeh": 2023,
    "estVeh": "ACTIVO",
    "fecRegVeh": "2024-01-15",
    "motVeh": "MOT-2GD-900101",
    "capPasVeh": 5
  }
]
```

- **Errores:** `401`, `500`.

---

### 6. `GET /api/v1/vehiculos/{id}` — Ver un vehículo
- **Responsable:** Persona A | **Auth:** `REVISOR`
- **Path param:** `id` (`Long` = `idVeh`)

**Salida (`200 OK`):** objeto vehículo con la misma estructura del endpoint 5.

- **Validaciones:** `id` numérico positivo y existente.
- **Errores:** `400`, `401`, `404` (vehículo no encontrado), `500`.

---

### 7. `GET /api/v1/conductores` — Listar conductores
- **Responsable:** Persona A | **Auth:** `REVISOR` | **Paginación:** No

**Salida (`200 OK`):**
```json
[
  {
    "idCon": 1,
    "cedCon": "1711223344",
    "nom1Con": "Jorge",
    "nom2Con": "Luis",
    "ape1Con": "Paredes",
    "ape2Con": "Gomez",
    "licCon": "LIC-C-171122"
  }
]
```

- **Errores:** `401`, `500`.

---

### 8. `GET /api/v1/checklist/items` — Ítems activos y versión vigente
- **Responsable:** Persona A | **Auth:** `REVISOR` | **Paginación:** No

**Salida (`200 OK`):**
```json
{
  "idVer": 1,
  "numVer": 1,
  "fecVer": "2026-12-23T17:00:00Z",
  "items": [
    {
      "idIteRev": 1,
      "numIteRev": 1,
      "detIteRev": "Limpieza y lavado de la unidad",
      "estIteRev": "ACTIVO"
    }
  ]
}
```

- **Validaciones:** devuelve la versión vigente de `VERSION_CHECKLIST` y los ítems `ACTIVO` ordenados por `numIteRev`.
- **Errores:** `401`, `404` (si no existiera versión de checklist), `500`.

---

### 17. `GET /api/v1/sync/catalogos` — Descargar catálogos para SQLite
- **Responsable:** Persona A | **Auth:** `REVISOR` | **Paginación:** No

**Salida (`200 OK`):**
```json
{
  "generadoEn": "2026-12-23T17:35:00Z",
  "sucursales": [
    { "idSuc": 1, "nomSuc": "Sucursal Matriz Quito", "dirSuc": "Av. Amazonas N34-120 y Naciones Unidas" }
  ],
  "departamentos": [
    { "idDep": 1, "nomDep": "Logistica y Transporte", "jefDep": "Ing. Roberto Cevallos", "idSucPer": 1 }
  ],
  "vehiculos": [
    {
      "idVeh": 1, "numVeh": "VEH-001", "plaVeh": "PBA-1234", "modVeh": "Toyota Hilux 4x4",
      "chaVeh": "CHS-THX-20230001", "colVeh": "Blanco", "anioVeh": 2023,
      "estVeh": "ACTIVO", "fecRegVeh": "2024-01-15", "motVeh": "MOT-2GD-900101", "capPasVeh": 5
    }
  ],
  "conductores": [
    {
      "idCon": 1, "cedCon": "1711223344", "nom1Con": "Jorge", "nom2Con": "Luis",
      "ape1Con": "Paredes", "ape2Con": "Gomez", "licCon": "LIC-C-171122"
    }
  ],
  "checklist": {
    "idVer": 1,
    "numVer": 1,
    "fecVer": "2026-12-23T17:00:00Z",
    "items": [
      { "idIteRev": 1, "numIteRev": 1, "detIteRev": "Limpieza y lavado de la unidad", "estIteRev": "ACTIVO" }
    ]
  }
}
```

- **Validaciones:** nunca incluye usuarios ni contraseñas.
- **Errores:** `401`, `500`.

---

### 18. `POST /api/v1/sync/revisiones` — Subir pendientes desde SQLite (`sync_queue`)
- **Responsable:** Persona A | **Auth:** `REVISOR`

**Entrada:**
```json
{
  "revisiones": [
    {
      "uuidRev": "11111111-1111-1111-1111-111111111111",
      "codRev": null,
      "versionBase": 0,
      "fecIniRev": "2026-12-21",
      "estRev": "BORRADOR",
      "idDepPer": 1,
      "idVehPer": 1,
      "idConPer": 1,
      "idVerPer": 1,
      "detalles": [
        {
          "idIteRevPer": 1,
          "fecDetRev": "2026-12-21",
          "resDetRev": "BIEN",
          "comDet": null
        }
      ],
      "novedades": [
        {
          "uuidNov": "22222222-2222-2222-2222-222222222222",
          "fecNov": "2026-12-21T08:30:00Z",
          "desNov": "Vehiculo en taller durante la tarde"
        }
      ]
    }
  ]
}
```

**Salida (`200 OK`):**
```json
{
  "resultados": [
    {
      "uuidRev": "11111111-1111-1111-1111-111111111111",
      "codRev": 10,
      "numVrs": 1,
      "estadoSync": "ENVIADO",
      "codigoError": null,
      "mensaje": null
    },
    {
      "uuidRev": "33333333-3333-3333-3333-333333333333",
      "codRev": 11,
      "numVrs": 3,
      "estadoSync": "CONFLICTO",
      "codigoError": "CONFLICT",
      "mensaje": "La revision fue modificada por otro revisor (versionBase desactualizada)."
    }
  ]
}
```

- **Validaciones y transaccionalidad:**
  - Cada elemento de `revisiones` se procesa en una **transacción independiente**, devolviendo resultado individual (`ENVIADO`, `CONFLICTO` o `ERROR`) sin revertir las demás revisiones del lote.
  - Aplica todas las reglas de negocio: `fecIniRev` lunes, `fecDetRev` entre lunes y domingo (`fecIniRev` a `fecIniRev + 6`), unicidad `(idVehPer, fecIniRev)`, control de `versionBase`, idempotencia por `uuidRev` y `uuidNov`, obligatoriedad de novedad si `estRev == NO_REALIZADA`, e inmutabilidad de revisiones `FINALIZADA` o `NO_REALIZADA`.
  - Si el token expiró sin conexión, el cliente móvil recibe `401`, conserva los datos en SQLite/`sync_queue` y solicita nuevo login antes de reintentar.
- **Errores a nivel de petición:** `400` (payload vacío o malformado), `401`, `500`.

---

## 5. Detalle de endpoints — Persona B

### 9. `POST /api/v1/revisiones` — Crear hoja de revisión semanal (`BORRADOR` o `NO_REALIZADA`)
- **Responsable:** Persona B | **Auth:** `REVISOR`

**Entrada (caso `BORRADOR`, valor por defecto de `estRev`):**
```json
{
  "uuidRev": "11111111-1111-1111-1111-111111111111",
  "fecIniRev": "2026-12-21",
  "estRev": "BORRADOR",
  "idDepPer": 1,
  "idVehPer": 1,
  "idConPer": 1
}
```

**Entrada (caso `NO_REALIZADA`, con novedad obligatoria en la misma petición y transacción):**
```json
{
  "uuidRev": "44444444-4444-4444-4444-444444444444",
  "fecIniRev": "2026-12-21",
  "estRev": "NO_REALIZADA",
  "idDepPer": 1,
  "idVehPer": 1,
  "idConPer": 1,
  "novedad": {
    "uuidNov": "55555555-5555-5555-5555-555555555555",
    "fecNov": "2026-12-21T09:00:00Z",
    "desNov": "Vehiculo en reparacion toda la semana"
  }
}
```

**Salida (`201 Created` al crear; `200 OK` si se reenvía un `uuidRev` ya existente):**
```json
{
  "codRev": 10,
  "uuidRev": "11111111-1111-1111-1111-111111111111",
  "fecIniRev": "2026-12-21",
  "estRev": "BORRADOR",
  "idDepPer": 1,
  "idVehPer": 1,
  "idConPer": 1,
  "idRevPer": 1,
  "idVerPer": 1,
  "numVrs": 1
}
```

- **Validaciones:**
  - `uuidRev` obligatorio (UUID válido). Si ya existe en BD: no duplica y responde **`200 OK`** con la revisión existente; si es nuevo, crea y responde **`201 Created`**.
  - `fecIniRev` obligatorio y debe ser **lunes** (`ISODOW = 1`).
  - `estRev` opcional (`BORRADOR` por defecto); solo se admite `BORRADOR` o `NO_REALIZADA` al crear (no `FINALIZADA`).
  - Si `estRev == NO_REALIZADA`: el objeto `novedad` (`uuidNov`, `fecNov`, `desNov`) es **obligatorio** y se guarda junto con la revisión y su versión inicial en una **misma transacción**. Una revisión `NO_REALIZADA` queda cerrada y no se reabre en esta fase.
  - `idDepPer`, `idVehPer` (vehículo `ACTIVO`), `idConPer` deben existir.
  - Si ya existe otra hoja para `(idVehPer, fecIniRev)` con distinto `uuidRev`: **`409 CONFLICT`**.
  - Asigna `idRevPer` del usuario actual, `idVerPer` de la versión vigente del checklist y crea la versión `numVrs = 1` en `VERSION_REVISION`.
- **Errores:** `400`, `401`, `404` (FK inexistente), `409`, `500`.

---

### 10. `GET /api/v1/revisiones` — Listar revisiones con filtros
- **Responsable:** Persona B | **Auth:** `REVISOR`
- **Query params (todos opcionales):**
  - `vehiculo` (`Long` = `idVehPer`)
  - `revisor` (`Long` = `idRevPer`)
  - `estado` (`BORRADOR` | `FINALIZADA` | `NO_REALIZADA`)
  - `desde` (`DATE` `YYYY-MM-DD`, filtra `fecIniRev >= desde`)
  - `hasta` (`DATE` `YYYY-MM-DD`, filtra `fecIniRev <= hasta`)

**Salida (`200 OK`):**
```json
[
  {
    "codRev": 10,
    "uuidRev": "11111111-1111-1111-1111-111111111111",
    "fecIniRev": "2026-12-21",
    "estRev": "BORRADOR",
    "idDepPer": 1,
    "idVehPer": 1,
    "plaVeh": "PBA-1234",
    "idConPer": 1,
    "idRevPer": 1,
    "idVerPer": 1,
    "numVrs": 1
  }
]
```

- **Validaciones:** `desde <= hasta` si ambos se envían; `estado` debe pertenecer al enum `EstadoRevision`. Todos los revisores pueden consultar todas las hojas.
- **Errores:** `400`, `401`, `500`.

---

### 11. `GET /api/v1/revisiones/{cod}` — Ver revisión completa
- **Responsable:** Persona B | **Auth:** `REVISOR`
- **Path param:** `cod` (`Long` = `codRev`)

**Salida (`200 OK`):**
```json
{
  "codRev": 10,
  "uuidRev": "11111111-1111-1111-1111-111111111111",
  "fecIniRev": "2026-12-21",
  "estRev": "BORRADOR",
  "idDepPer": 1,
  "idVehPer": 1,
  "idConPer": 1,
  "idRevPer": 1,
  "idVerPer": 1,
  "numVrs": 2,
  "detalles": [
    {
      "idDetRev": 100,
      "idIteRevPer": 1,
      "fecDetRev": "2026-12-21",
      "resDetRev": "BIEN",
      "comDet": null,
      "idUsuPer": 1
    }
  ],
  "novedades": [
    {
      "idNov": 5,
      "uuidNov": "22222222-2222-2222-2222-222222222222",
      "fecNov": "2026-12-21T08:30:00Z",
      "desNov": "Vehiculo en taller durante la tarde"
    }
  ]
}
```

- **Errores:** `400`, `401`, `404`, `500`.

---

### 12. `PUT /api/v1/revisiones/{cod}/detalles/{fecha}` — Guardar detalles de un día
- **Responsable:** Persona B | **Auth:** `REVISOR`
- **Path params:** `cod` (`Long` = `codRev`), `fecha` (`DATE` `YYYY-MM-DD` = `fecDetRev`)

**Entrada:**
```json
{
  "versionBase": 1,
  "descripcionCambio": "Registro de checklist del lunes",
  "detalles": [
    {
      "idIteRevPer": 1,
      "resDetRev": "BIEN",
      "comDet": null
    },
    {
      "idIteRevPer": 2,
      "resDetRev": "MAL",
      "comDet": "Nivel bajo de refrigerante"
    }
  ]
}
```

**Salida (`200 OK`):**
```json
{
  "codRev": 10,
  "fecDetRev": "2026-12-21",
  "numVrs": 2,
  "detallesGuardados": 2
}
```

- **Validaciones:**
  - La revisión debe existir y estar en `BORRADOR` (si es `FINALIZADA` o `NO_REALIZADA`: **`409 CONFLICT`**).
  - `fecha` debe caer dentro de la semana **lunes a domingo** (`fecIniRev <= fecha <= fecIniRev + 6 días`).
  - `versionBase` obligatorio; si no coincide con el último `numVrs`: **`409 CONFLICT`**.
  - Cada `idIteRevPer` debe pertenecer a los ítems de la versión de checklist de la revisión; sin ítems repetidos en el mismo día.
  - `resDetRev` admite `BIEN`, `MAL` o `null` (pendiente).
  - Guarda `idUsuPer` del usuario actual en cada detalle y registra nueva versión en `VERSION_REVISION` (`numVrs + 1`, usuario actual y fecha/hora actual).
- **Errores:** `400`, `401`, `404`, `409`, `500`.

---

### 13. `POST /api/v1/revisiones/{cod}/finalizar` — Cerrar revisión como `FINALIZADA`
- **Responsable:** Persona B | **Auth:** `REVISOR`
- **Path param:** `cod` (`Long` = `codRev`)

**Entrada:**
```json
{
  "versionBase": 2,
  "descripcionCambio": "Cierre semanal de revision"
}
```

**Salida (`200 OK`):**
```json
{
  "codRev": 10,
  "uuidRev": "11111111-1111-1111-1111-111111111111",
  "estRev": "FINALIZADA",
  "numVrs": 3
}
```

- **Validaciones:**
  - La revisión debe existir y estar en `BORRADOR` (si ya es `FINALIZADA` o `NO_REALIZADA`: **`409 CONFLICT`**; no se reabren en esta fase).
  - `versionBase` obligatorio; si está desactualizada: **`409 CONFLICT`**.
  - Debe existir **al menos un día registrado con todos los ítems de la versión de checklist marcados** (`BIEN` o `MAL`), y **ningún día registrado puede quedar incompleto** (sin ítems en `null` ni faltantes); si no cumple: **`400 BAD_REQUEST`**.
  - Cambia `estRev` a `FINALIZADA` y registra la versión de cierre en `VERSION_REVISION` con usuario y fecha/hora actual.
- **Errores:** `400`, `401`, `404`, `409`, `500`.

---

### 14. `GET /api/v1/revisiones/{cod}/versiones` — Historial de versiones
- **Responsable:** Persona B | **Auth:** `REVISOR`
- **Path param:** `cod` (`Long` = `codRev`)

**Salida (`200 OK`):**
```json
[
  {
    "idVrs": 1,
    "codRevPer": 10,
    "numVrs": 1,
    "fecVrs": "2026-12-21T08:00:00Z",
    "desCamVrs": "Creacion de hoja semanal",
    "idUsuPer": 1,
    "loginUsu": "revisor1"
  }
]
```

- **Errores:** `400`, `401`, `404`, `500`.

---

### 15. `GET /api/v1/revisiones/{cod}/novedades` — Listar novedades de una revisión
- **Responsable:** Persona B | **Auth:** `REVISOR`
- **Path param:** `cod` (`Long` = `codRev`)

**Salida (`200 OK`):**
```json
[
  {
    "idNov": 5,
    "uuidNov": "22222222-2222-2222-2222-222222222222",
    "codRevPer": 10,
    "fecNov": "2026-12-21T08:30:00Z",
    "desNov": "Vehiculo no disponible por mantenimiento preventivo"
  }
]
```

- **Errores:** `400`, `401`, `404`, `500`.

---

### 16. `POST /api/v1/revisiones/{cod}/novedades` — Registrar novedad
- **Responsable:** Persona B | **Auth:** `REVISOR`
- **Path param:** `cod` (`Long` = `codRev`)

**Entrada:**
```json
{
  "versionBase": 2,
  "uuidNov": "22222222-2222-2222-2222-222222222222",
  "fecNov": "2026-12-21T08:30:00Z",
  "desNov": "Vehiculo no disponible por mantenimiento preventivo"
}
```

**Salida (`201 Created` al crear; `200 OK` si se reenvía un `uuidNov` ya existente):**
```json
{
  "idNov": 5,
  "uuidNov": "22222222-2222-2222-2222-222222222222",
  "codRevPer": 10,
  "fecNov": "2026-12-21T08:30:00Z",
  "desNov": "Vehiculo no disponible por mantenimiento preventivo",
  "numVrs": 3
}
```

- **Validaciones:**
  - La revisión debe existir y estar en `BORRADOR` (si es `FINALIZADA` o `NO_REALIZADA`: **`409 CONFLICT`**).
  - `uuidNov` obligatorio (UUID válido). Si ya existe en la revisión: no duplica, no genera nueva versión y responde **`200 OK`** con la novedad existente; si es nueva, crea y responde **`201 Created`**.
  - `versionBase` obligatorio para novedades nuevas; si está desactualizada: **`409 CONFLICT`**.
  - `desNov` obligatorio (no vacío, máximo 1000 caracteres) y `fecNov` obligatorio.
  - Cada novedad nueva genera una nueva entrada en `VERSION_REVISION` (`numVrs + 1`, usuario actual y fecha/hora).
  - Las novedades **no se editan ni se eliminan**.
- **Errores:** `400`, `401`, `404`, `409`, `500`.
