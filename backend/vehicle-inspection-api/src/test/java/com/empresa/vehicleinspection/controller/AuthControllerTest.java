package com.empresa.vehicleinspection.controller;

import com.empresa.vehicleinspection.entity.RecordStatus;
import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.entity.UserRole;
import com.empresa.vehicleinspection.repository.UserRepository;
import com.empresa.vehicleinspection.security.CurrentUserProvider;
import com.empresa.vehicleinspection.security.SecurityContextCurrentUserProvider;
import com.empresa.vehicleinspection.service.InspectionService;
import com.empresa.vehicleinspection.service.ChecklistVersionService;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Date;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.notNullValue;
import static org.hamcrest.Matchers.nullValue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.options;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@Import(AuthControllerTest.ProtectedProbeConfig.class)
@ActiveProfiles("dev")
@TestPropertySource(properties = {
        "app.jwt.secret=test-only-jwt-secret-key-with-at-least-32-bytes-length",
        "app.jwt.expiration-seconds=43200",
        "spring.autoconfigure.exclude="
                + "org.springframework.boot.jdbc.autoconfigure.DataSourceAutoConfiguration,"
                + "org.springframework.boot.hibernate.autoconfigure.HibernateJpaAutoConfiguration,"
                + "org.springframework.boot.flyway.autoconfigure.FlywayAutoConfiguration"
})
class AuthControllerTest {

    private static final String TEST_SECRET = "test-only-jwt-secret-key-with-at-least-32-bytes-length";
    private static final String VALID_CEDULA_1 = "0100000017";
    private static final String VALID_CEDULA_2 = "0100000025";
    private static final String UNREGISTERED_CEDULA = "1700000019";

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private PasswordEncoder passwordEncoder;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private CurrentUserProvider currentUserProvider;

    @MockitoBean
    private UserRepository userRepository;

    @MockitoBean
    private InspectionService inspectionService;

    @MockitoBean
    private ChecklistVersionService checklistVersionService;

    @Test
    void loginIssuesRealJwtAndMeReturnsLiveProfileFromDatabase() throws Exception {
        assertThat(currentUserProvider).isInstanceOf(SecurityContextCurrentUserProvider.class);

        User activeInspector = buildUser(1L, VALID_CEDULA_1, "Revisor123*", RecordStatus.ACTIVE, "0991112233", "inspector1@empresa.local");
        when(userRepository.findByNationalId(VALID_CEDULA_1)).thenReturn(Optional.of(activeInspector));
        when(userRepository.findById(1L)).thenReturn(Optional.of(activeInspector));

        MvcResult loginResult = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"identification\":\"" + VALID_CEDULA_1 + "\",\"password\":\"Revisor123*\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.accessToken", notNullValue()))
                .andExpect(jsonPath("$.tokenType").value("Bearer"))
                .andExpect(jsonPath("$.expiresIn").value(43200))
                .andExpect(jsonPath("$.user.id").value(1))
                .andExpect(jsonPath("$.user.identification").value(VALID_CEDULA_1))
                .andExpect(jsonPath("$.user.firstName").value("Carlos Andres"))
                .andExpect(jsonPath("$.user.lastName").value("Mendoza Paredes"))
                .andExpect(jsonPath("$.user.email").value("inspector1@empresa.local"))
                .andExpect(jsonPath("$.user.phone").value("0991112233"))
                .andExpect(jsonPath("$.user.role").value("INSPECTOR"))
                .andExpect(jsonPath("$.user.active").value(true))
                .andExpect(jsonPath("$.user.mustChangePassword").value(false))
                .andExpect(content().string(not(containsString("passwordHash"))))
                .andReturn();

        JsonNode json = objectMapper.readTree(loginResult.getResponse().getContentAsString());
        String token = json.get("accessToken").asString();

        // Simulate a live DB update after token issuance (phone set to null, email updated)
        User updatedInDb = buildUser(1L, VALID_CEDULA_1, "Revisor123*", RecordStatus.ACTIVE, null, "nuevo.correo@empresa.local");
        when(userRepository.findByNationalId(VALID_CEDULA_1)).thenReturn(Optional.of(updatedInDb));
        when(userRepository.findById(1L)).thenReturn(Optional.of(updatedInDb));

        mockMvc.perform(get("/api/v1/auth/me")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(1))
                .andExpect(jsonPath("$.identification").value(VALID_CEDULA_1))
                .andExpect(jsonPath("$.firstName").value("Carlos Andres"))
                .andExpect(jsonPath("$.lastName").value("Mendoza Paredes"))
                .andExpect(jsonPath("$.email").value("nuevo.correo@empresa.local"))
                .andExpect(jsonPath("$.phone").value(nullValue()))
                .andExpect(jsonPath("$.role").value("INSPECTOR"))
                .andExpect(jsonPath("$.active").value(true))
                .andExpect(jsonPath("$.mustChangePassword").value(false))
                .andExpect(content().string(not(containsString("passwordHash"))))
                .andExpect(content().string(not(containsString(token))));
    }

    @Test
    void loginReturns400WhenRequiredFieldsAreMissing() throws Exception {
        mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"identification\":\"\",\"password\":\"\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.status").value(400))
                .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"))
                .andExpect(jsonPath("$.message").value("Completa los campos obligatorios."))
                .andExpect(jsonPath("$.fieldErrors", hasSize(2)))
                .andExpect(jsonPath("$.fieldErrors[*].field", hasItem("identification")))
                .andExpect(jsonPath("$.fieldErrors[*].field", hasItem("password")));
    }

    @Test
    void loginReturns400ForInvalidCedulaLengthLettersProvinceThirdDigitOrCheckDigit() throws Exception {
        String[] invalidCedulas = {
                "010000001",  // invalid length
                "010000001A", // contains letters
                "0000000010", // invalid province 00
                "2500000018", // invalid province 25
                "0160000014", // third digit out of range (0..5)
                "1790000010", // third digit out of range (0..5)
                "0100000018"  // wrong check digit
        };
        for (String invalidCedula : invalidCedulas) {
            mockMvc.perform(post("/api/v1/auth/login")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"identification\":\"" + invalidCedula + "\",\"password\":\"Revisor123*\"}"))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.status").value(400))
                    .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"))
                    .andExpect(jsonPath("$.message").value("La cédula ingresada no es válida."))
                    .andExpect(jsonPath("$.fieldErrors[*].field", hasItem("identification")));
        }
    }

    @Test
    void loginReturns403WithoutTokenWhenUserDoesNotHaveInspectorRole() throws Exception {
        User nonInspector = buildUserWithRole(3L, VALID_CEDULA_2, "Revisor456*", null, RecordStatus.ACTIVE, "0990001111", "other@empresa.local");
        when(userRepository.findByNationalId(VALID_CEDULA_2)).thenReturn(Optional.of(nonInspector));

        mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"identification\":\"" + VALID_CEDULA_2 + "\",\"password\":\"Revisor456*\"}"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.status").value(403))
                .andExpect(jsonPath("$.code").value("FORBIDDEN"))
                .andExpect(jsonPath("$.message").value("No se puede acceder con estas credenciales."))
                .andExpect(content().string(not(containsString("accessToken"))));
    }

    @Test
    void meRejectsTokenWithUnknownOrNonInspectorRole() throws Exception {
        String craftedToken = Jwts.builder()
                .subject(VALID_CEDULA_2)
                .claim("uid", 3L)
                .claim("role", "OTHER")
                .issuedAt(Date.from(Instant.now()))
                .expiration(Date.from(Instant.now().plusSeconds(3600)))
                .signWith(Keys.hmacShaKeyFor(TEST_SECRET.getBytes(StandardCharsets.UTF_8)), Jwts.SIG.HS256)
                .compact();

        mockMvc.perform(get("/api/v1/auth/me")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + craftedToken))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"))
                .andExpect(jsonPath("$.message").value("Sesión no válida o expirada."));

        User nonInspector = buildUserWithRole(3L, VALID_CEDULA_2, "Revisor456*", null, RecordStatus.ACTIVE, "0990001111", "other@empresa.local");
        when(userRepository.findByNationalId(VALID_CEDULA_2)).thenReturn(Optional.of(nonInspector));

        String inspectorClaimToken = Jwts.builder()
                .subject(VALID_CEDULA_2)
                .claim("uid", 3L)
                .claim("role", UserRole.INSPECTOR.name())
                .issuedAt(Date.from(Instant.now()))
                .expiration(Date.from(Instant.now().plusSeconds(3600)))
                .signWith(Keys.hmacShaKeyFor(TEST_SECRET.getBytes(StandardCharsets.UTF_8)), Jwts.SIG.HS256)
                .compact();

        mockMvc.perform(get("/api/v1/auth/me")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + inspectorClaimToken))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.status").value(403))
                .andExpect(jsonPath("$.code").value("FORBIDDEN"))
                .andExpect(jsonPath("$.message").value("No se puede acceder con estas credenciales."));
    }

    @Test
    void loginReturns401WithSameMessageForUnregisteredCedulaOrWrongPassword() throws Exception {
        when(userRepository.findByNationalId(UNREGISTERED_CEDULA)).thenReturn(Optional.empty());

        mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"identification\":\"" + UNREGISTERED_CEDULA + "\",\"password\":\"Revisor123*\"}"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"))
                .andExpect(jsonPath("$.message").value("Credenciales inválidas."));

        User activeInspector = buildUser(1L, VALID_CEDULA_1, "Revisor123*", RecordStatus.ACTIVE, "0991112233", "inspector1@empresa.local");
        when(userRepository.findByNationalId(VALID_CEDULA_1)).thenReturn(Optional.of(activeInspector));

        mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"identification\":\"" + VALID_CEDULA_1 + "\",\"password\":\"WrongPassword\"}"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"))
                .andExpect(jsonPath("$.message").value("Credenciales inválidas."));
    }

    @Test
    void loginReturns401ForInactiveAccountWithCorrectOrWrongPassword() throws Exception {
        User inactiveInspector = buildUser(2L, VALID_CEDULA_2, "Revisor456*", RecordStatus.INACTIVE, null, "inspector2@empresa.local");
        when(userRepository.findByNationalId(VALID_CEDULA_2)).thenReturn(Optional.of(inactiveInspector));

        // Both wrong and correct passwords on an inactive account return 401 with the same generic message
        for (String password : new String[]{"WrongPassword", "Revisor456*"}) {
            mockMvc.perform(post("/api/v1/auth/login")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"identification\":\"" + VALID_CEDULA_2 + "\",\"password\":\"" + password + "\"}"))
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.status").value(401))
                    .andExpect(jsonPath("$.code").value("UNAUTHORIZED"))
                    .andExpect(jsonPath("$.message").value("Credenciales inválidas."))
                    .andExpect(content().string(not(containsString("accessToken"))));
        }
    }

    @Test
    void meReturns401WithoutTokenInvalidTokenOrExpiredToken() throws Exception {
        // Without token (even in dev profile)
        mockMvc.perform(get("/api/v1/auth/me"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"))
                .andExpect(jsonPath("$.message").value("Sesión no válida o expirada."));

        // Invalid token
        mockMvc.perform(get("/api/v1/auth/me")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer invalid.jwt.token"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"))
                .andExpect(jsonPath("$.message").value("Sesión no válida o expirada."));

        // Expired token
        String expiredToken = Jwts.builder()
                .subject(VALID_CEDULA_1)
                .claim("uid", 1L)
                .claim("role", UserRole.INSPECTOR.name())
                .issuedAt(Date.from(Instant.now().minusSeconds(7200)))
                .expiration(Date.from(Instant.now().minusSeconds(3600)))
                .signWith(Keys.hmacShaKeyFor(TEST_SECRET.getBytes(StandardCharsets.UTF_8)), Jwts.SIG.HS256)
                .compact();

        mockMvc.perform(get("/api/v1/auth/me")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + expiredToken))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"))
                .andExpect(jsonPath("$.message").value("Sesión no válida o expirada."));
    }

    @Test
    void meReturns401WhenAccountIsDeactivatedAfterLogin() throws Exception {
        User activeInspector = buildUser(1L, VALID_CEDULA_1, "Revisor123*", RecordStatus.ACTIVE, "0991112233", "inspector1@empresa.local");
        when(userRepository.findByNationalId(VALID_CEDULA_1)).thenReturn(Optional.of(activeInspector));

        MvcResult loginResult = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"identification\":\"" + VALID_CEDULA_1 + "\",\"password\":\"Revisor123*\"}"))
                .andExpect(status().isOk())
                .andReturn();

        String token = objectMapper.readTree(loginResult.getResponse().getContentAsString())
                .get("accessToken")
                .asString();

        User deactivated = buildUser(1L, VALID_CEDULA_1, "Revisor123*", RecordStatus.INACTIVE, "0991112233", "inspector1@empresa.local");
        when(userRepository.findByNationalId(VALID_CEDULA_1)).thenReturn(Optional.of(deactivated));

        mockMvc.perform(get("/api/v1/auth/me")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"))
                .andExpect(jsonPath("$.message").value("Sesión no válida o expirada."));
    }

    @Test
    void firstLoginBlocksProtectedRoutesUntilPasswordIsChangedAndUnlocksAfterward() throws Exception {
        User tempUser = buildUser(4L, VALID_CEDULA_1, "TempPass123", RecordStatus.ACTIVE, "0991112233", "temp@empresa.local");
        tempUser.setMustChangePassword(true);
        when(userRepository.findByNationalId(VALID_CEDULA_1)).thenReturn(Optional.of(tempUser));
        when(userRepository.findById(4L)).thenReturn(Optional.of(tempUser));
        when(userRepository.save(any(User.class))).thenAnswer(invocation -> invocation.getArgument(0));

        // Login succeeds and flags mustChangePassword = true
        MvcResult loginResult = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"identification\":\"" + VALID_CEDULA_1 + "\",\"password\":\"TempPass123\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.accessToken", notNullValue()))
                .andExpect(jsonPath("$.user.mustChangePassword").value(true))
                .andReturn();

        String initialToken = objectMapper.readTree(loginResult.getResponse().getContentAsString())
                .get("accessToken")
                .asString();

        // /auth/me remains accessible while password change is pending
        mockMvc.perform(get("/api/v1/auth/me")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + initialToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.mustChangePassword").value(true));

        // Other protected routes are blocked with 403 PASSWORD_CHANGE_REQUIRED
        mockMvc.perform(get("/api/v1/test-protected")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + initialToken))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.status").value(403))
                .andExpect(jsonPath("$.code").value("PASSWORD_CHANGE_REQUIRED"))
                .andExpect(jsonPath("$.message").value("Debes cambiar tu contraseña temporal antes de continuar."));

        // Changing password clears mustChangePassword, stores BCrypt hash, and returns a fresh 12-hour JWT
        MvcResult changeResult = mockMvc.perform(post("/api/v1/auth/change-password")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + initialToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"currentPassword\":\"TempPass123\",\"newPassword\":\"NuevaClave2026\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.accessToken", notNullValue()))
                .andExpect(jsonPath("$.tokenType").value("Bearer"))
                .andExpect(jsonPath("$.expiresIn").value(43200))
                .andExpect(jsonPath("$.user.mustChangePassword").value(false))
                .andExpect(content().string(not(containsString("NuevaClave2026"))))
                .andExpect(content().string(not(containsString("passwordHash"))))
                .andReturn();

        assertThat(tempUser.isMustChangePassword()).isFalse();
        assertThat(tempUser.getPasswordHash()).isNotEqualTo("NuevaClave2026");
        assertThat(passwordEncoder.matches("NuevaClave2026", tempUser.getPasswordHash())).isTrue();

        String refreshedToken = objectMapper.readTree(changeResult.getResponse().getContentAsString())
                .get("accessToken")
                .asString();

        // Protected route is now unlocked
        mockMvc.perform(get("/api/v1/test-protected")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + refreshedToken))
                .andExpect(status().isOk())
                .andExpect(content().string("ok"));
    }

    @Test
    void changePasswordRejectsWrongCurrentPasswordInvalidPolicyAndSamePassword() throws Exception {
        User tempUser = buildUser(5L, VALID_CEDULA_1, "TempPass123", RecordStatus.ACTIVE, "0991112233", "temp@empresa.local");
        tempUser.setMustChangePassword(true);
        when(userRepository.findByNationalId(VALID_CEDULA_1)).thenReturn(Optional.of(tempUser));
        when(userRepository.findById(5L)).thenReturn(Optional.of(tempUser));

        MvcResult loginResult = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"identification\":\"" + VALID_CEDULA_1 + "\",\"password\":\"TempPass123\"}"))
                .andExpect(status().isOk())
                .andReturn();

        String token = objectMapper.readTree(loginResult.getResponse().getContentAsString())
                .get("accessToken")
                .asString();

        // Wrong current password
        mockMvc.perform(post("/api/v1/auth/change-password")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"currentPassword\":\"WrongCurrent1\",\"newPassword\":\"NuevaClave2026\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.status").value(400))
                .andExpect(jsonPath("$.code").value("INVALID_CURRENT_PASSWORD"))
                .andExpect(jsonPath("$.message").value("La contraseña actual es incorrecta."));

        // Invalid new password policy (too short, missing uppercase, missing digit, contains whitespace)
        String[] invalidPasswords = {"Short1A", "sinmayuscula1", "SinNumeroAa", "Con Espacio1"};
        for (String invalidPassword : invalidPasswords) {
            mockMvc.perform(post("/api/v1/auth/change-password")
                            .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"currentPassword\":\"TempPass123\",\"newPassword\":\"" + invalidPassword + "\"}"))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.status").value(400))
                    .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
        }

        // Same password as current
        mockMvc.perform(post("/api/v1/auth/change-password")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"currentPassword\":\"TempPass123\",\"newPassword\":\"TempPass123\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.status").value(400))
                .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"))
                .andExpect(jsonPath("$.message").value("La nueva contraseña debe ser diferente a la contraseña actual."));

        assertThat(tempUser.isMustChangePassword()).isTrue();
    }

    @Test
    void changePasswordRequiresAuthentication() throws Exception {
        mockMvc.perform(post("/api/v1/auth/change-password")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"currentPassword\":\"TempPass123\",\"newPassword\":\"NuevaClave2026\"}"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"));
    }

    @Test
    void corsPreflightAllowsConfiguredDevOriginAndBlocksUnknownOrigin() throws Exception {
        mockMvc.perform(options("/api/v1/auth/login")
                        .header(HttpHeaders.ORIGIN, "http://localhost:5000")
                        .header(HttpHeaders.ACCESS_CONTROL_REQUEST_METHOD, "POST")
                        .header(HttpHeaders.ACCESS_CONTROL_REQUEST_HEADERS, "Content-Type, Authorization"))
                .andExpect(status().isOk())
                .andExpect(header().string(HttpHeaders.ACCESS_CONTROL_ALLOW_ORIGIN, "http://localhost:5000"))
                .andExpect(header().string(HttpHeaders.ACCESS_CONTROL_ALLOW_METHODS, containsString("POST")))
                .andExpect(header().doesNotExist(HttpHeaders.ACCESS_CONTROL_ALLOW_CREDENTIALS));

        mockMvc.perform(options("/api/v1/auth/login")
                        .header(HttpHeaders.ORIGIN, "http://unauthorized.example")
                        .header(HttpHeaders.ACCESS_CONTROL_REQUEST_METHOD, "POST"))
                .andExpect(status().isForbidden())
                .andExpect(header().doesNotExist(HttpHeaders.ACCESS_CONTROL_ALLOW_ORIGIN));
    }

    @Test
    void patchMeUpdatesOnlyEmailAndPhoneAndRejectsDuplicateEmailOrDisallowedFields() throws Exception {
        User inspector = buildUser(1L, VALID_CEDULA_1, "Revisor123*", RecordStatus.ACTIVE, "0991112233", "inspector1@empresa.local");
        when(userRepository.findByNationalId(VALID_CEDULA_1)).thenReturn(Optional.of(inspector));
        when(userRepository.findById(1L)).thenReturn(Optional.of(inspector));
        when(userRepository.save(any(User.class))).thenAnswer(invocation -> invocation.getArgument(0));
        when(userRepository.existsByEmailIgnoreCaseAndIdNot("nuevo@emapa.gob.ec", 1L)).thenReturn(false);
        when(userRepository.existsByEmailIgnoreCaseAndIdNot("duplicado@emapa.gob.ec", 1L)).thenReturn(true);

        MvcResult loginResult = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"identification\":\"" + VALID_CEDULA_1 + "\",\"password\":\"Revisor123*\"}"))
                .andExpect(status().isOk())
                .andReturn();
        String token = objectMapper.readTree(loginResult.getResponse().getContentAsString())
                .get("accessToken")
                .asString();

        // Valid update of email and phone
        mockMvc.perform(patch("/api/v1/auth/me")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"NUEVO@emapa.gob.ec\",\"phone\":\"0991234567\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").value("nuevo@emapa.gob.ec"))
                .andExpect(jsonPath("$.phone").value("0991234567"))
                .andExpect(jsonPath("$.identification").value(VALID_CEDULA_1))
                .andExpect(jsonPath("$.role").value("INSPECTOR"))
                .andExpect(content().string(not(containsString("passwordHash"))));

        // Duplicate email returns 409 CONFLICT
        mockMvc.perform(patch("/api/v1/auth/me")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"duplicado@emapa.gob.ec\",\"phone\":\"0991234567\"}"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.status").value(409))
                .andExpect(jsonPath("$.code").value("CONFLICT"));

        // Invalid email/phone returns 400 VALIDATION_ERROR
        mockMvc.perform(patch("/api/v1/auth/me")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"correo-invalido\",\"phone\":\"abc\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.status").value(400))
                .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));

        // Attempt to modify disallowed fields (identification, role, status) is rejected with 400
        mockMvc.perform(patch("/api/v1/auth/me")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"nuevo@emapa.gob.ec\",\"phone\":\"0991234567\",\"identification\":\"1700000019\",\"role\":\"ADMIN\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.status").value(400));

        assertThat(inspector.getNationalId()).isEqualTo(VALID_CEDULA_1);
        assertThat(inspector.getRole()).isEqualTo(UserRole.INSPECTOR);
    }

    @TestConfiguration
    static class ProtectedProbeConfig {
        @Bean
        ProtectedProbeController protectedProbeController() {
            return new ProtectedProbeController();
        }
    }

    @RestController
    static class ProtectedProbeController {
        @GetMapping("/api/v1/test-protected")
        ResponseEntity<String> probe() {
            return ResponseEntity.ok("ok");
        }
    }

    private User buildUser(
            Long id,
            String nationalId,
            String rawPassword,
            RecordStatus status,
            String phone,
            String email
    ) {
        return buildUserWithRole(id, nationalId, rawPassword, UserRole.INSPECTOR, status, phone, email);
    }

    private User buildUserWithRole(
            Long id,
            String nationalId,
            String rawPassword,
            UserRole role,
            RecordStatus status,
            String phone,
            String email
    ) {
        User user = new User();
        user.setId(id);
        user.setNationalId(nationalId);
        user.setPasswordHash(passwordEncoder.encode(rawPassword));
        user.setFirstName("Carlos");
        user.setMiddleName("Andres");
        user.setLastName("Mendoza");
        user.setSecondLastName("Paredes");
        user.setPhone(phone);
        user.setEmail(email);
        user.setRole(role);
        user.setStatus(status);
        // Existing test fixture with permanent password; first-login tests set true explicitly.
        user.setMustChangePassword(false);
        return user;
    }
}
