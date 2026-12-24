package com.empresa.vehicleinspection.security;

import com.empresa.vehicleinspection.service.InspectionService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.notNullValue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("prod")
@Import(CurrentUserNonDevProfileTest.CurrentUserProbeController.class)
@TestPropertySource(properties = {
        "spring.autoconfigure.exclude="
                + "org.springframework.boot.jdbc.autoconfigure.DataSourceAutoConfiguration,"
                + "org.springframework.boot.hibernate.autoconfigure.HibernateJpaAutoConfiguration,"
                + "org.springframework.boot.flyway.autoconfigure.FlywayAutoConfiguration"
})
class CurrentUserNonDevProfileTest {

    @Autowired
    private CurrentUserProvider currentUserProvider;

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private InspectionService inspectionService;

    @Test
    void bootsWithoutDevProfileAndResponds401NeverUsingTestUser() throws Exception {
        assertThat(currentUserProvider).isInstanceOf(UnauthenticatedCurrentUserProvider.class);

        mockMvc.perform(get("/test-security/non-dev-me"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.timestamp", notNullValue()))
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"))
                .andExpect(jsonPath("$.message").value("Autenticacion requerida."))
                .andExpect(jsonPath("$.path").value("/test-security/non-dev-me"))
                .andExpect(jsonPath("$.fieldErrors", hasSize(0)));
    }

    @RestController
    static class CurrentUserProbeController {

        private final CurrentUserProvider currentUserProvider;

        CurrentUserProbeController(CurrentUserProvider currentUserProvider) {
            this.currentUserProvider = currentUserProvider;
        }

        @GetMapping("/test-security/non-dev-me")
        CurrentUser me() {
            return currentUserProvider.getCurrentUser();
        }
    }
}
