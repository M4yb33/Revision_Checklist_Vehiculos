# Vehicle Inspection API (Spring Boot)

API REST por capas con Spring Boot 4.1.4, Java 17, PostgreSQL 17, Flyway y springdoc OpenAPI 3.x.

## Requisitos previos

- Java 17
- Docker (solo para levantar PostgreSQL 17 en local)

## Configuración local

1. Copia `.env.example` a `.env` dentro de `backend/vehicle-inspection-api/` y define `DB_PASSWORD` y `JWT_SECRET` (mínimo 32 caracteres; el archivo `.env` está ignorado por Git):

   ```powershell
   Copy-Item .env.example .env
   ```

2. Levanta PostgreSQL 17 con Docker:

   ```powershell
   docker compose up -d
   ```

3. Ejecuta la aplicación con Maven Wrapper:

   ```powershell
   .\mvnw.cmd spring-boot:run
   ```

4. Documentación OpenAPI / Swagger UI:
   - Swagger UI: `http://localhost:8080/swagger-ui.html`
   - OpenAPI JSON: `http://localhost:8080/v3/api-docs`

## Migraciones Flyway

- `src/main/resources/db/migration/`: esquema base (`V1`), carga de 19 ítems + V1 (`V2`), ajuste de identificación (`V3`), snapshots inmutables de checklist/auditoría (`V4`) y cambio obligatorio de contraseña de A2 (`V5`, `mcp_usr`). Se ejecuta en todos los perfiles. V4 detiene Flyway ante versiones históricas que el modelo anterior no puede reconstruir sin inventar datos.
- `src/main/resources/db/devdata/`: datos ficticios repetibles (`R__dev_seed_data.sql`). Se ejecuta **únicamente** cuando el perfil `dev` está activo (`SPRING_PROFILES_ACTIVE=dev`).

La estructura vigente e historial del checklist se consultan mediante `GET /api/v1/checklist/items` y `GET /api/v1/checklist/versions[/{versionNumber}]`. No hay rutas de escritura hasta que se incorpore el rol administrador. Los resultados diarios y las novedades generan auditoría/versiones de inspección, pero no cambian la versión del checklist; cada inspección conserva su snapshot asignado.

## Credenciales de prueba (solo perfil `dev`)

Estos usuarios ficticios se insertan exclusivamente con el perfil `dev` (cédulas ecuatorianas ficticias válidas y claves almacenadas con hash BCrypt). Para aprovisionar nuevas cuentas directamente en PostgreSQL, consulta `docs/database/inspector-provisioning.md`.

| Identification (`nid_usr`) | Clave (solo `dev`) | Role | Status |
| --- | --- | --- | --- |
| `0100000017` | `Revisor123*` | `INSPECTOR` | `ACTIVE` |
| `0100000025` | `Revisor456*` | `INSPECTOR` | `ACTIVE` |

> No utilizar estas credenciales fuera del entorno local de desarrollo.
