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

- `src/main/resources/db/migration/`: esquema base en inglés (`V1__create_schema.sql`) y carga inicial de los 19 ítems en español + versión 1 del checklist (`V2__seed_checklist_v1.sql`). Se ejecuta en todos los perfiles.
- `src/main/resources/db/devdata/`: datos ficticios repetibles (`R__dev_seed_data.sql`). Se ejecuta **únicamente** cuando el perfil `dev` está activo (`SPRING_PROFILES_ACTIVE=dev`).

## Credenciales de prueba (solo perfil `dev`)

Estos usuarios ficticios se insertan exclusivamente con el perfil `dev` (cédulas ecuatorianas ficticias válidas y claves almacenadas con hash BCrypt). Para aprovisionar nuevas cuentas directamente en PostgreSQL, consulta `docs/database/inspector-provisioning.md`.

| Identification (`nid_usr`) | Clave (solo `dev`) | Role | Status |
| --- | --- | --- | --- |
| `0100000017` | `Revisor123*` | `INSPECTOR` | `ACTIVE` |
| `0100000025` | `Revisor456*` | `INSPECTOR` | `ACTIVE` |

> No utilizar estas credenciales fuera del entorno local de desarrollo.
