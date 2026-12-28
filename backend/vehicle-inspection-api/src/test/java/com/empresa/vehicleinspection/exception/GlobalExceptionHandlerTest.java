package com.empresa.vehicleinspection.exception;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Positive;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import com.empresa.vehicleinspection.repository.UserRepository;
import com.empresa.vehicleinspection.security.JwtTokenService;
import com.empresa.vehicleinspection.security.SecurityErrorResponseWriter;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.notNullValue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = GlobalExceptionHandlerTest.ErrorTestController.class)
@AutoConfigureMockMvc(addFilters = false)
@Import({GlobalExceptionHandler.class, GlobalExceptionHandlerTest.ErrorTestController.class})
@ActiveProfiles("test")
class GlobalExceptionHandlerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private JwtTokenService jwtTokenService;

    @MockitoBean
    private UserRepository userRepository;

    @MockitoBean
    private SecurityErrorResponseWriter securityErrorResponseWriter;

    @Test
    void returns400WithFieldErrorsOnValidationFailure() throws Exception {
        mockMvc.perform(post("/test-errors/validate")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"\",\"quantity\":0}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.timestamp", notNullValue()))
                .andExpect(jsonPath("$.status").value(400))
                .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"))
                .andExpect(jsonPath("$.message", notNullValue()))
                .andExpect(jsonPath("$.path").value("/test-errors/validate"))
                .andExpect(jsonPath("$.fieldErrors", hasSize(2)))
                .andExpect(jsonPath("$.fieldErrors[*].field", hasItem("name")))
                .andExpect(jsonPath("$.fieldErrors[*].field", hasItem("quantity")));
    }

    @Test
    void returns400OnMalformedJson() throws Exception {
        mockMvc.perform(post("/test-errors/validate")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{invalid-json"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.timestamp", notNullValue()))
                .andExpect(jsonPath("$.status").value(400))
                .andExpect(jsonPath("$.code").value("MALFORMED_REQUEST"))
                .andExpect(jsonPath("$.path").value("/test-errors/validate"))
                .andExpect(jsonPath("$.fieldErrors", hasSize(0)));
    }

    @Test
    void returns401OnUnauthorizedException() throws Exception {
        mockMvc.perform(get("/test-errors/401"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.timestamp", notNullValue()))
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"))
                .andExpect(jsonPath("$.message").value("Autenticacion requerida."))
                .andExpect(jsonPath("$.path").value("/test-errors/401"))
                .andExpect(jsonPath("$.fieldErrors", hasSize(0)));
    }

    @Test
    void returns403OnForbiddenException() throws Exception {
        mockMvc.perform(get("/test-errors/403"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.timestamp", notNullValue()))
                .andExpect(jsonPath("$.status").value(403))
                .andExpect(jsonPath("$.code").value("FORBIDDEN"))
                .andExpect(jsonPath("$.message").value("No tiene permisos para esta operacion."))
                .andExpect(jsonPath("$.path").value("/test-errors/403"))
                .andExpect(jsonPath("$.fieldErrors", hasSize(0)));
    }

    @Test
    void returns404OnResourceNotFoundException() throws Exception {
        mockMvc.perform(get("/test-errors/404"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.timestamp", notNullValue()))
                .andExpect(jsonPath("$.status").value(404))
                .andExpect(jsonPath("$.code").value("NOT_FOUND"))
                .andExpect(jsonPath("$.message").value("Vehiculo no encontrado."))
                .andExpect(jsonPath("$.path").value("/test-errors/404"))
                .andExpect(jsonPath("$.fieldErrors", hasSize(0)));
    }

    @Test
    void returns409OnConflictAndHidesSqlDetailsOnDataIntegrityViolation() throws Exception {
        mockMvc.perform(get("/test-errors/409"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.timestamp", notNullValue()))
                .andExpect(jsonPath("$.status").value(409))
                .andExpect(jsonPath("$.code").value("CONFLICT"))
                .andExpect(jsonPath("$.path").value("/test-errors/409"))
                .andExpect(jsonPath("$.fieldErrors", hasSize(0)));

        mockMvc.perform(get("/test-errors/409-db"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.status").value(409))
                .andExpect(jsonPath("$.code").value("DATA_CONFLICT"))
                .andExpect(content().string(not(containsString("uq_vehicles_plt_veh"))));
    }

    @Test
    void returns500WithoutLeakingInternalDetailsOrStackTrace() throws Exception {
        mockMvc.perform(get("/test-errors/500"))
                .andExpect(status().isInternalServerError())
                .andExpect(jsonPath("$.timestamp", notNullValue()))
                .andExpect(jsonPath("$.status").value(500))
                .andExpect(jsonPath("$.code").value("INTERNAL_ERROR"))
                .andExpect(jsonPath("$.message").value("Ocurrió un error interno. Intenta nuevamente."))
                .andExpect(jsonPath("$.path").value("/test-errors/500"))
                .andExpect(jsonPath("$.fieldErrors", hasSize(0)))
                .andExpect(content().string(not(containsString("SENSITIVE_DB_SECRET"))))
                .andExpect(content().string(not(containsString("RuntimeException"))));
    }

    record SamplePayload(
            @NotBlank(message = "El nombre es obligatorio") String name,
            @Positive(message = "La cantidad debe ser mayor a cero") int quantity
    ) {
    }

    @RestController
    @RequestMapping("/test-errors")
    static class ErrorTestController {

        @PostMapping("/validate")
        void validate(@Valid @RequestBody SamplePayload payload) {
        }

        @GetMapping("/401")
        void unauthorized() {
            throw new UnauthorizedException("Autenticacion requerida.");
        }

        @GetMapping("/403")
        void forbidden() {
            throw new ForbiddenException("No tiene permisos para esta operacion.");
        }

        @GetMapping("/404")
        void notFound() {
            throw new ResourceNotFoundException("Vehiculo no encontrado.");
        }

        @GetMapping("/409")
        void conflict() {
            throw new ConflictException("Ya existe una revision para esa semana.");
        }

        @GetMapping("/409-db")
        void dataIntegrity() {
            throw new DataIntegrityViolationException("duplicate key violates unique constraint uq_vehicles_plt_veh");
        }

        @GetMapping("/500")
        void unexpected() {
            throw new RuntimeException("SENSITIVE_DB_SECRET connection failure");
        }
    }
}
