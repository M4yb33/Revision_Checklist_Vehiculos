package com.empresa.vehicleinspection;

import com.empresa.vehicleinspection.repository.UserRepository;
import com.empresa.vehicleinspection.service.InspectionService;
import com.empresa.vehicleinspection.service.ChecklistVersionService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("dev")
@TestPropertySource(properties = {
        "app.jwt.secret=test-only-jwt-secret-key-with-at-least-32-bytes-length",
        "app.jwt.expiration-seconds=43200",
        "spring.autoconfigure.exclude="
                + "org.springframework.boot.jdbc.autoconfigure.DataSourceAutoConfiguration,"
                + "org.springframework.boot.hibernate.autoconfigure.HibernateJpaAutoConfiguration,"
                + "org.springframework.boot.flyway.autoconfigure.FlywayAutoConfiguration"
})
class VehicleInspectionApplicationTests {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private InspectionService inspectionService;

    @MockitoBean
    private ChecklistVersionService checklistVersionService;

    @MockitoBean
    private UserRepository userRepository;

    @Test
    void contextLoadsAndOpenApiDocsExposeAuthEndpointsAndBearerScheme() throws Exception {
        mockMvc.perform(get("/v3/api-docs"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.info.title").value("Vehicle Inspection API"))
                .andExpect(jsonPath("$.components.securitySchemes.bearerAuth.scheme").value("bearer"))
                .andExpect(jsonPath("$.paths['/api/v1/auth/login'].post").exists())
                .andExpect(jsonPath("$.paths['/api/v1/auth/me'].get").exists())
                .andExpect(jsonPath("$.paths['/api/v1/checklist/items'].get").exists())
                .andExpect(jsonPath("$.paths['/api/v1/checklist/items'].post").doesNotExist())
                .andExpect(jsonPath("$.paths['/api/v1/checklist/versions'].get").exists())
                .andExpect(jsonPath("$.paths['/api/v1/checklist/versions/{versionNumber}'].get.responses['400']")
                        .exists())
                .andExpect(jsonPath("$.paths['/api/v1/inspections/{id}/details/{date}'].put").exists())
                .andExpect(jsonPath("$.paths['/api/v1/inspections/{id}/complete'].post.responses['200']")
                        .exists())
                .andExpect(jsonPath("$.paths['/api/v1/inspections/{id}/versions'].get.responses['200']")
                        .exists())
                .andExpect(jsonPath("$.paths['/api/v1/inspections/{id}/versions'].get.responses['400']")
                        .exists())
                .andExpect(jsonPath("$.components.schemas.InspectionResponse.properties.driverNationalId")
                        .doesNotExist())
                .andExpect(jsonPath("$.components.schemas.InspectionResponse.properties.inspectorNationalId")
                        .doesNotExist())
                .andExpect(jsonPath("$.paths['/api/v1/inspections/{id}/incidents'].get").exists())
                .andExpect(jsonPath("$.paths['/api/v1/inspections/{id}/incidents'].post").exists())
                .andExpect(jsonPath("$.components.schemas.LoginRequest.properties.password.writeOnly").value(true))
                .andExpect(content().string(not(containsString("CONTRASENA_DE_PRUEBA"))));
    }
}