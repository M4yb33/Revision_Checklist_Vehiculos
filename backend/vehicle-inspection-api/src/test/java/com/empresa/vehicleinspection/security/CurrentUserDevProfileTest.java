package com.empresa.vehicleinspection.security;

import com.empresa.vehicleinspection.entity.EstadoGeneral;
import com.empresa.vehicleinspection.entity.RolUsuario;
import com.empresa.vehicleinspection.entity.Usuario;
import com.empresa.vehicleinspection.repository.UsuarioRepository;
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
    private UsuarioRepository usuarioRepository;

    @Test
    void usesDevCurrentUserProviderLookingUpByLoginUsu() throws Exception {
        assertThat(currentUserProvider).isInstanceOf(DevCurrentUserProvider.class);

        Usuario revisor = new Usuario();
        revisor.setIdUsu(1L);
        revisor.setLoginUsu("revisor1");
        revisor.setNom1Usu("Carlos");
        revisor.setNom2Usu("Andres");
        revisor.setApe1Usu("Mendoza");
        revisor.setApe2Usu("Paredes");
        revisor.setRolUsu(RolUsuario.REVISOR);
        revisor.setEstUsu(EstadoGeneral.ACTIVO);

        when(usuarioRepository.findByLoginUsu("revisor1")).thenReturn(Optional.of(revisor));

        mockMvc.perform(get("/test-security/me"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.idUsu").value(1))
                .andExpect(jsonPath("$.loginUsu").value("revisor1"))
                .andExpect(jsonPath("$.nombreCompleto").value("Carlos Andres Mendoza Paredes"))
                .andExpect(jsonPath("$.rolUsu").value("REVISOR"));
    }

    @Test
    void returns401WhenDevUserDoesNotExistOrIsInactive() throws Exception {
        when(usuarioRepository.findByLoginUsu("revisor1")).thenReturn(Optional.empty());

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
