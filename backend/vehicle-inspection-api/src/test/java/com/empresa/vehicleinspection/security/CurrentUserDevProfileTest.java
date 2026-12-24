package com.empresa.vehicleinspection.security;

import com.empresa.vehicleinspection.entity.RecordStatus;
import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.entity.UserRole;
import com.empresa.vehicleinspection.repository.UserRepository;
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

import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("dev")
@Import(CurrentUserDevProfileTest.CurrentUserProbeController.class)
@TestPropertySource(properties = {
        "spring.autoconfigure.exclude="
                + "org.springframework.boot.jdbc.autoconfigure.DataSourceAutoConfiguration,"
                + "org.springframework.boot.hibernate.autoconfigure.HibernateJpaAutoConfiguration,"
                + "org.springframework.boot.flyway.autoconfigure.FlywayAutoConfiguration"
})
class CurrentUserDevProfileTest {

    @Autowired
    private CurrentUserProvider currentUserProvider;

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private UserRepository userRepository;

    @MockitoBean
    private InspectionService inspectionService;

    @Test
    void usesDevCurrentUserProviderLookingUpByUsername() throws Exception {
        assertThat(currentUserProvider).isInstanceOf(DevCurrentUserProvider.class);

        User inspector = new User();
        inspector.setId(1L);
        inspector.setUsername("inspector1");
        inspector.setFirstName("Carlos");
        inspector.setMiddleName("Andres");
        inspector.setLastName("Mendoza");
        inspector.setSecondLastName("Paredes");
        inspector.setRole(UserRole.INSPECTOR);
        inspector.setStatus(RecordStatus.ACTIVE);

        when(userRepository.findByUsername("inspector1")).thenReturn(Optional.of(inspector));

        mockMvc.perform(get("/test-security/me"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(1))
                .andExpect(jsonPath("$.username").value("inspector1"))
                .andExpect(jsonPath("$.fullName").value("Carlos Andres Mendoza Paredes"))
                .andExpect(jsonPath("$.role").value("INSPECTOR"));
    }

    @Test
    void returns401WhenDevUserDoesNotExistOrIsInactive() throws Exception {
        when(userRepository.findByUsername("inspector1")).thenReturn(Optional.empty());

        mockMvc.perform(get("/test-security/me"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"))
                .andExpect(jsonPath("$.path").value("/test-security/me"));
    }

    @RestController
    static class CurrentUserProbeController {

        private final CurrentUserProvider currentUserProvider;

        CurrentUserProbeController(CurrentUserProvider currentUserProvider) {
            this.currentUserProvider = currentUserProvider;
        }

        @GetMapping("/test-security/me")
        CurrentUser me() {
            return currentUserProvider.getCurrentUser();
        }
    }
}
