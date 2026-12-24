package com.empresa.vehicleinspection.security;

import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.entity.UserRole;
import com.empresa.vehicleinspection.exception.UnauthorizedException;
import org.junit.jupiter.api.Test;

import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Base64;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class JwtTokenServiceTest {

    private static final String TEST_SECRET = "test-only-jwt-secret-key-with-at-least-32-bytes-length";
    private static final String OTHER_SECRET = "another-test-only-jwt-secret-key-with-32-bytes-min";
    private static final String FICTITIOUS_CEDULA = "0100000017";

    @Test
    void generatesAndParsesValidTokenWithoutPersonalDataInPayload() {
        Clock fixedClock = Clock.fixed(Instant.parse("2026-12-24T15:00:00Z"), ZoneOffset.UTC);
        JwtTokenService service = new JwtTokenService(properties(TEST_SECRET, 43200L), fixedClock);

        User user = sampleUser();
        String token = service.generateToken(user);

        assertThat(token).isNotBlank();
        JwtTokenService.JwtClaims claims = service.parseToken(token);
        assertThat(claims.userId()).isEqualTo(1L);
        assertThat(claims.identification()).isEqualTo(FICTITIOUS_CEDULA);
        assertThat(claims.role()).isEqualTo(UserRole.INSPECTOR);
        assertThat(service.getExpirationSeconds()).isEqualTo(43200L);

        // Verify JWT payload does not embed personal fields like email, phone, or
        // password
        String payloadJson = new String(Base64.getUrlDecoder().decode(token.split("\\.")[1]), StandardCharsets.UTF_8);
        assertThat(payloadJson)
                .doesNotContain("email")
                .doesNotContain("phone")
                .doesNotContain("firstName")
                .doesNotContain("password");
    }

    @Test
    void rejectsExpiredToken() {
        Instant issuedAt = Instant.parse("2026-12-24T00:00:00Z");
        JwtTokenService issuer = new JwtTokenService(properties(TEST_SECRET, 60L),
                Clock.fixed(issuedAt, ZoneOffset.UTC));
        String token = issuer.generateToken(sampleUser());

        Instant afterExpiry = issuedAt.plusSeconds(120L);
        JwtTokenService verifier = new JwtTokenService(properties(TEST_SECRET, 60L),
                Clock.fixed(afterExpiry, ZoneOffset.UTC));

        assertThatThrownBy(() -> verifier.parseToken(token))
                .isInstanceOf(UnauthorizedException.class);
    }

    @Test
    void rejectsTokenSignedWithDifferentSecret() {
        JwtTokenService issuer = new JwtTokenService(properties(TEST_SECRET, 43200L));
        JwtTokenService verifier = new JwtTokenService(properties(OTHER_SECRET, 43200L));

        String token = issuer.generateToken(sampleUser());

        assertThatThrownBy(() -> verifier.parseToken(token))
                .isInstanceOf(UnauthorizedException.class);
    }

    @Test
    void rejectsShortOrBlankSecret() {
        assertThatThrownBy(() -> new JwtTokenService(properties("too-short", 43200L)))
                .isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> new JwtTokenService(properties("   ", 43200L)))
                .isInstanceOf(IllegalStateException.class);
    }

    private static JwtProperties properties(String secret, long expirationSeconds) {
        JwtProperties props = new JwtProperties();
        props.setSecret(secret);
        props.setExpirationSeconds(expirationSeconds);
        return props;
    }

    private static User sampleUser() {
        User user = new User();
        user.setId(1L);
        user.setNationalId(FICTITIOUS_CEDULA);
        user.setEmail("inspector1@empresa.local");
        user.setPhone("0991112233");
        user.setFirstName("Carlos");
        user.setRole(UserRole.INSPECTOR);
        return user;
    }
}
