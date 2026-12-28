# Aprovisionamiento controlado de cuentas de inspectores (PostgreSQL)

El sistema **no** tiene registro público ni administración de usuarios por API. Las cuentas de inspectores se aprovisionan directamente en PostgreSQL en la tabla `users`, utilizando **exclusivamente la cédula ecuatoriana** (`nid_usr`, `VARCHAR(10) UNIQUE NOT NULL`) como identificador de acceso.

> **Seguridad:** nunca guardes contraseñas en texto plano ni subas cédulas o contraseñas reales al repositorio.

---

## 1. Generar un hash BCrypt con Spring

Desde `backend/vehicle-inspection-api/` (con las dependencias ya descargadas por Maven Wrapper), puedes generar un hash BCrypt usando `BCryptPasswordEncoder` de Spring Security sin subir claves a ningún archivo:

```powershell
# Reemplaza TEMPORAL_NO_REAL por la contrasena deseada solo en tu terminal local
$cryptoJar = Get-ChildItem "$env:USERPROFILE\.m2\repository\org\springframework\security\spring-security-crypto" -Recurse -Filter "spring-security-crypto-*.jar" | Where-Object { $_.Name -notmatch "sources|javadoc" } | Select-Object -First 1 -ExpandProperty FullName
$loggingJar = Get-ChildItem "$env:USERPROFILE\.m2\repository\commons-logging\commons-logging" -Recurse -Filter "commons-logging-*.jar" | Where-Object { $_.Name -notmatch "sources|javadoc" } | Select-Object -First 1 -ExpandProperty FullName

@"
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
public class HashGen {
    public static void main(String[] args) {
        System.out.println(new BCryptPasswordEncoder().encode(args[0]));
    }
}
"@ | Set-Content "$env:TEMP\HashGen.java"

java -cp "$cryptoJar;$loggingJar" "$env:TEMP\HashGen.java" "CONTRASENA_TEMPORAL"
Remove-Item "$env:TEMP\HashGen.java" -Force
```

El resultado tendrá el formato `$2a$10$...` (60 caracteres).

---

## 2. Insertar un inspector en PostgreSQL

Todos los datos personales y de cuenta del inspector residen en la tabla `users`:

| Columna | Tipo | Obligatorio | Descripción |
| --- | --- | --- | --- |
| `nid_usr` | `VARCHAR(10)` | Sí (`UNIQUE`) | Cédula ecuatoriana válida (10 dígitos, algoritmo Módulo 10) |
| `fnm_usr` | `VARCHAR(50)` | Sí | Primer nombre |
| `mnm_usr` | `VARCHAR(50)` | No | Segundo nombre |
| `lnm_usr` | `VARCHAR(50)` | Sí | Primer apellido |
| `slm_usr` | `VARCHAR(50)` | No | Segundo apellido |
| `phn_usr` | `VARCHAR(20)` | No | Teléfono celular |
| `eml_usr` | `VARCHAR(120)` | Sí | Correo electrónico |
| `unm_usr` | `VARCHAR(50)` | No (`NULL`) | Columna heredada opcional; dejar en `NULL` |
| `pwd_usr` | `VARCHAR(100)` | Sí | Hash BCrypt generado en el paso 1 |
| `rol_usr` | `VARCHAR(20)` | Sí | Rol asignado (`INSPECTOR`) |
| `sta_usr` | `VARCHAR(20)` | Sí | Estado de cuenta (`ACTIVE` o `INACTIVE`) |
| `mcp_usr` | `BOOLEAN` | Sí (`DEFAULT FALSE`) | Indica si el inspector debe cambiar su contraseña temporal en el primer ingreso (`TRUE` para cuentas nuevas con clave temporal) |

### Ejemplo ficticio para desarrollo local

```sql
INSERT INTO users (
    nid_usr,
    fnm_usr,
    mnm_usr,
    lnm_usr,
    slm_usr,
    phn_usr,
    eml_usr,
    unm_usr,
    pwd_usr,
    rol_usr,
    sta_usr,
    mcp_usr
) VALUES (
    '1700000019',
    'Juan',
    'Carlos',
    'Perez',
    'Lopez',
    '0990000000',
    'juan.perez@example.local',
    NULL,
    '$2a$10$<REEMPLAZAR_CON_HASH_BCRYPT_GENERADO>',
    'INSPECTOR',
    'ACTIVE',
    TRUE
);
```

> Cuando `mcp_usr = TRUE`, el backend permite al inspector consultar `GET /api/v1/auth/me` y ejecutar `POST /api/v1/auth/change-password`, y bloquea el resto de rutas protegidas con `HTTP 403` (`PASSWORD_CHANGE_REQUIRED`) hasta completar el cambio. Al cambiar la contraseña correctamente, `mcp_usr` pasa automáticamente a `FALSE`.

### Desactivar una cuenta existente

Al marcar `sta_usr = 'INACTIVE'`, cualquier token JWT previamente emitido para esa cuenta dejará de tener acceso de inmediato (`HTTP 401 UNAUTHORIZED`):

```sql
UPDATE users
SET sta_usr = 'INACTIVE'
WHERE nid_usr = '1700000019';
```
