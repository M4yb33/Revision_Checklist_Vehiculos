package com.empresa.vehicleinspection.controller;

import com.empresa.vehicleinspection.config.OpenApiConfig;
import com.empresa.vehicleinspection.dto.ChangePasswordRequest;
import com.empresa.vehicleinspection.dto.LoginRequest;
import com.empresa.vehicleinspection.dto.LoginResponse;
import com.empresa.vehicleinspection.dto.UpdateProfileRequest;
import com.empresa.vehicleinspection.dto.UserProfileResponse;
import com.empresa.vehicleinspection.exception.ApiErrorResponse;
import com.empresa.vehicleinspection.service.AuthService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Content;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.responses.ApiResponses;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * REST controller for authentication ({@code /api/v1/auth}).
 *
 * <p>Provides public login with an Ecuadorian ID and returns the current inspector profile
 * using a Bearer JWT token.
 */
@RestController
@RequestMapping("/api/v1/auth")
@Tag(name = "Authentication", description = "Inicio de sesión con cédula ecuatoriana (JWT) y perfil del inspector")
public class AuthController {

        private final AuthService authService;

        public AuthController(AuthService authService) {
                this.authService = authService;
        }

        /**
         * Authenticates an inspector and returns a 12-hour JWT access token.
         */
        @PostMapping("/login")
        @Operation(summary = "Iniciar sesión con cédula ecuatoriana", description = "Endpoint público. Valida la cédula ecuatoriana (10 dígitos y dígito verificador), verifica la contraseña con BCrypt y emite un token JWT de 12 horas.")
        @ApiResponses({
                        @ApiResponse(responseCode = "200", description = "Inicio de sesión exitoso"),
                        @ApiResponse(responseCode = "400", description = "Datos obligatorios ausentes o cédula con formato inválido", content = @Content(schema = @Schema(implementation = ApiErrorResponse.class))),
                        @ApiResponse(responseCode = "401", description = "Cédula no registrada, contraseña incorrecta o cuenta inactiva", content = @Content(schema = @Schema(implementation = ApiErrorResponse.class))),
                        @ApiResponse(responseCode = "403", description = "Rol sin autorización para acceder a la aplicación", content = @Content(schema = @Schema(implementation = ApiErrorResponse.class)))
        })
        public ResponseEntity<LoginResponse> login(@Valid @RequestBody LoginRequest request) {
                return ResponseEntity.ok(authService.login(request));
        }

        /**
         * Returns the current profile of the logged-in inspector from PostgreSQL.
         */
        @GetMapping("/me")
        @Operation(summary = "Obtener perfil del inspector autenticado", description = "Consulta en PostgreSQL los datos actuales del inspector identificado por el token Bearer JWT.")
        @SecurityRequirement(name = OpenApiConfig.BEARER_AUTH_SCHEME)
        @ApiResponses({
                        @ApiResponse(responseCode = "200", description = "Perfil actual del inspector"),
                        @ApiResponse(responseCode = "401", description = "Token ausente, inválido, expirado o cuenta inactiva", content = @Content(schema = @Schema(implementation = ApiErrorResponse.class))),
                        @ApiResponse(responseCode = "403", description = "Rol sin autorización", content = @Content(schema = @Schema(implementation = ApiErrorResponse.class)))
        })
        public ResponseEntity<UserProfileResponse> me() {
                return ResponseEntity.ok(authService.getAuthenticatedProfile());
        }

        /**
         * Updates only the email and phone number of the authenticated inspector.
         */
        @PatchMapping("/me")
        @Operation(
                        summary = "Actualizar correo y teléfono del revisor autenticado",
                        description = "Actualiza exclusivamente el correo electrónico y el número telefónico del revisor autenticado. Rechaza cualquier otro campo no permitido."
        )
        @SecurityRequirement(name = OpenApiConfig.BEARER_AUTH_SCHEME)
        @ApiResponses({
                        @ApiResponse(responseCode = "200", description = "Perfil actualizado correctamente"),
                        @ApiResponse(responseCode = "400", description = "Datos inválidos o intento de modificar campos no permitidos", content = @Content(schema = @Schema(implementation = ApiErrorResponse.class))),
                        @ApiResponse(responseCode = "401", description = "Token ausente, inválido, expirado o cuenta inactiva", content = @Content(schema = @Schema(implementation = ApiErrorResponse.class))),
                        @ApiResponse(responseCode = "403", description = "Rol sin autorización o cambio de contraseña temporal pendiente", content = @Content(schema = @Schema(implementation = ApiErrorResponse.class))),
                        @ApiResponse(responseCode = "409", description = "El correo electrónico ya está registrado en otra cuenta", content = @Content(schema = @Schema(implementation = ApiErrorResponse.class)))
        })
        public ResponseEntity<UserProfileResponse> updateMe(@Valid @RequestBody UpdateProfileRequest request) {
                return ResponseEntity.ok(authService.updateAuthenticatedProfile(request));
        }

        /**
         * Updates the authenticated inspector's password, clears the temporary password flag,
         * and returns a new 12-hour JWT with the updated profile.
         */
        @PostMapping("/change-password")
        @Operation(
                        summary = "Cambiar contraseña del inspector autenticado",
                        description = "Valida la contraseña actual con BCrypt, aplica la política de seguridad a la nueva contraseña, desactiva la marca de cambio obligatorio y emite un nuevo JWT de 12 horas."
        )
        @SecurityRequirement(name = OpenApiConfig.BEARER_AUTH_SCHEME)
        @ApiResponses({
                        @ApiResponse(responseCode = "200", description = "Contraseña actualizada correctamente"),
                        @ApiResponse(responseCode = "400", description = "Contraseña actual incorrecta, nueva contraseña inválida o igual a la actual", content = @Content(schema = @Schema(implementation = ApiErrorResponse.class))),
                        @ApiResponse(responseCode = "401", description = "Token ausente, inválido, expirado o cuenta inactiva", content = @Content(schema = @Schema(implementation = ApiErrorResponse.class))),
                        @ApiResponse(responseCode = "403", description = "Rol sin autorización", content = @Content(schema = @Schema(implementation = ApiErrorResponse.class)))
        })
        public ResponseEntity<LoginResponse> changePassword(@Valid @RequestBody ChangePasswordRequest request) {
                return ResponseEntity.ok(authService.changePassword(request));
        }
}
