package com.empresa.vehicleinspection.security;

import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.entity.UserRole;
import com.empresa.vehicleinspection.exception.UnauthorizedException;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.JwtException;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import javax.crypto.SecretKey;
import java.time.Clock;
import java.time.Instant;
import java.util.Date;

/**
 * Signs and verifies HS256 JWT tokens for stateless sessions.
 *
 * <p>Stores only minimal identity and role claims ({@code sub}, {@code uid}, {@code role},
 * {@code iat}, {@code exp}) so personal data is never placed inside the token.
 */
@Service
public class JwtTokenService {

    private static final String CLAIM_USER_ID = "uid";
    private static final String CLAIM_ROLE = "role";

    private final SecretKey signingKey;
    private final long expirationSeconds;
    private final Clock clock;

    @Autowired
    public JwtTokenService(JwtProperties jwtProperties) {
        this(jwtProperties, Clock.systemUTC());
    }

    JwtTokenService(JwtProperties jwtProperties, Clock clock) {
        if (jwtProperties.getExpirationSeconds() <= 0) {
            throw new IllegalStateException("JWT expirationSeconds must be positive.");
        }
        this.signingKey = Keys.hmacShaKeyFor(jwtProperties.getValidatedSecretBytes());
        this.expirationSeconds = jwtProperties.getExpirationSeconds();
        this.clock = clock;
    }

    /**
     * Creates a signed HS256 JWT token for the authenticated user.
     *
     * @param user authenticated user
     * @return compact JWT string
     */
    public String generateToken(User user) {
        Instant now = clock.instant();
        Instant expiresAt = now.plusSeconds(expirationSeconds);

        return Jwts.builder()
                .subject(user.getNationalId())
                .claim(CLAIM_USER_ID, user.getId())
                .claim(CLAIM_ROLE, user.getRole().name())
                .issuedAt(Date.from(now))
                .expiration(Date.from(expiresAt))
                .signWith(signingKey, Jwts.SIG.HS256)
                .compact();
    }

    /**
     * Verifies the token signature, expiration, and required claims.
     *
     * @param token JWT string from the {@code Authorization} header
     * @return verified identity and role claims
     * @throws UnauthorizedException if the token is invalid, expired, or missing required claims
     */
    public JwtClaims parseToken(String token) {
        try {
            Claims claims = Jwts.parser()
                    .verifyWith(signingKey)
                    .clock(() -> Date.from(clock.instant()))
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();

            String identification = claims.getSubject();
            Number uid = claims.get(CLAIM_USER_ID, Number.class);
            String roleName = claims.get(CLAIM_ROLE, String.class);

            if (identification == null || identification.isBlank() || uid == null || roleName == null) {
                throw new UnauthorizedException("Sesión no válida o expirada.");
            }

            return new JwtClaims(uid.longValue(), identification, UserRole.valueOf(roleName));
        } catch (JwtException | IllegalArgumentException ex) {
            throw new UnauthorizedException("Sesión no válida o expirada.");
        }
    }

    public long getExpirationSeconds() {
        return expirationSeconds;
    }

    public record JwtClaims(Long userId, String identification, UserRole role) {
    }
}
