package com.empresa.vehicleinspection.entity;

import com.empresa.vehicleinspection.dto.ChangePasswordRequest;
import com.empresa.vehicleinspection.dto.LoginRequest;
import com.empresa.vehicleinspection.dto.LoginResponse;
import com.empresa.vehicleinspection.dto.UpdateProfileRequest;
import com.empresa.vehicleinspection.dto.UserProfileResponse;
import com.empresa.vehicleinspection.repository.UserRepository;
import com.empresa.vehicleinspection.security.CurrentUser;
import com.empresa.vehicleinspection.security.CurrentUserProvider;
import com.empresa.vehicleinspection.security.JwtTokenService;
import com.empresa.vehicleinspection.service.AuthService;
import org.junit.jupiter.api.Test;
import org.springframework.core.io.ClassPathResource;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.nio.charset.StandardCharsets;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/**
 * Verifies the mandatory first-login password change defaults for new {@link User} instances,
 * password change persistence with BCrypt, preservation of existing accounts, and explicit
 * {@code mcp_usr} values in {@code R__dev_seed_data.sql}.
 */
class UserPasswordPolicyTest {

    private final PasswordEncoder passwordEncoder = new BCryptPasswordEncoder();

    @Test
    void newUserInstanceDefaultsToMustChangePasswordTrue() {
        User newUser = new User();

        assertThat(newUser.isMustChangePassword()).isTrue();
    }

    @Test
    void changePasswordStoresBCryptHashAndClearsMustChangePassword() {
        UserRepository userRepository = mock(UserRepository.class);
        JwtTokenService jwtTokenService = mock(JwtTokenService.class);
        CurrentUserProvider currentUserProvider = mock(CurrentUserProvider.class);

        User provisionedUser = buildInspector(10L, "0100000025", "TempPass123!");
        assertThat(provisionedUser.isMustChangePassword()).isTrue();

        when(currentUserProvider.getCurrentUser())
                .thenReturn(new CurrentUser(10L, "0100000025", "Maria Salazar", UserRole.INSPECTOR));
        when(userRepository.findById(10L)).thenReturn(Optional.of(provisionedUser));
        when(userRepository.save(any(User.class))).thenAnswer(inv -> inv.getArgument(0));
        when(jwtTokenService.generateToken(any(User.class))).thenReturn("refreshed-jwt");
        when(jwtTokenService.getExpirationSeconds()).thenReturn(43200L);

        AuthService authService = new AuthService(
                userRepository, passwordEncoder, jwtTokenService, currentUserProvider);

        LoginResponse response = authService.changePassword(
                new ChangePasswordRequest("TempPass123!", "NewSecurePass456!"));

        assertThat(provisionedUser.isMustChangePassword()).isFalse();
        assertThat(response.user().mustChangePassword()).isFalse();
        assertThat(provisionedUser.getPasswordHash()).isNotEqualTo("NewSecurePass456!");
        assertThat(provisionedUser.getPasswordHash()).startsWith("$2");
        assertThat(passwordEncoder.matches("NewSecurePass456!", provisionedUser.getPasswordHash())).isTrue();
    }

    @Test
    void existingUserWithPermanentPasswordPreservesMustChangePasswordFalse() {
        UserRepository userRepository = mock(UserRepository.class);
        JwtTokenService jwtTokenService = mock(JwtTokenService.class);
        CurrentUserProvider currentUserProvider = mock(CurrentUserProvider.class);

        User existingUser = buildInspector(1L, "0100000017", "PermanentPass123!");
        existingUser.setMustChangePassword(false);

        when(userRepository.findByNationalId("0100000017")).thenReturn(Optional.of(existingUser));
        when(userRepository.findById(1L)).thenReturn(Optional.of(existingUser));
        when(userRepository.existsByEmailIgnoreCaseAndIdNot("updated@emapa.gob.ec", 1L)).thenReturn(false);
        when(userRepository.save(any(User.class))).thenAnswer(inv -> inv.getArgument(0));
        when(jwtTokenService.generateToken(any(User.class))).thenReturn("valid-jwt");
        when(jwtTokenService.getExpirationSeconds()).thenReturn(43200L);
        when(currentUserProvider.getCurrentUser())
                .thenReturn(new CurrentUser(1L, "0100000017", "Carlos Mendoza", UserRole.INSPECTOR));

        AuthService authService = new AuthService(
                userRepository, passwordEncoder, jwtTokenService, currentUserProvider);

        LoginResponse loginResponse = authService.login(
                new LoginRequest("0100000017", "PermanentPass123!"));
        assertThat(loginResponse.user().mustChangePassword()).isFalse();

        UserProfileResponse updated = authService.updateAuthenticatedProfile(
                new UpdateProfileRequest("updated@emapa.gob.ec", "0991112233"));
        assertThat(updated.mustChangePassword()).isFalse();
        assertThat(existingUser.isMustChangePassword()).isFalse();
    }

    @Test
    void devSeedDataExplicitlyDeclaresMcpUsrValuesAndPreservesExistingRows() throws Exception {
        ClassPathResource seedResource = new ClassPathResource("db/devdata/R__dev_seed_data.sql");
        String sql = seedResource.getContentAsString(StandardCharsets.UTF_8);

        assertThat(sql).contains("rol_usr, sta_usr, mcp_usr");
        assertThat(sql).contains("'0100000017'");
        assertThat(sql).contains("'INSPECTOR', 'ACTIVE', FALSE");
        assertThat(sql).contains("'0100000025'");
        assertThat(sql).contains("'INSPECTOR', 'ACTIVE', TRUE");
        assertThat(sql).contains("ON CONFLICT (nid_usr) DO NOTHING");
    }

    private User buildInspector(Long id, String nationalId, String rawPassword) {
        User user = new User();
        user.setId(id);
        user.setNationalId(nationalId);
        user.setFirstName("Maria");
        user.setLastName("Salazar");
        user.setEmail("inspector@empresa.local");
        user.setPasswordHash(passwordEncoder.encode(rawPassword));
        user.setRole(UserRole.INSPECTOR);
        user.setStatus(RecordStatus.ACTIVE);
        return user;
    }
}
