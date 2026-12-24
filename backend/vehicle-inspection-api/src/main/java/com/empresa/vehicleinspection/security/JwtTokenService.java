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

    public String generateToken(User user) {
        Instant now = clock.instant();
        Instant expiresAt = now.plusSeconds(expirationSeconds);

        return Jwts.builder()
                .subject(user.getUsername())
                .claim(CLAIM_USER_ID, user.getId())
                .claim(CLAIM_ROLE, user.getRole().name())
                .issuedAt(Date.from(now))
                .expiration(Date.from(expiresAt))
                .signWith(signingKey, Jwts.SIG.HS256)
                .compact();
    }

    public JwtClaims parseToken(String token) {
        try {
            Claims claims = Jwts.parser()
                    .verifyWith(signingKey)
                    .clock(() -> Date.from(clock.instant()))
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();

            String username = claims.getSubject();
            Number uid = claims.get(CLAIM_USER_ID, Number.class);
            String roleName = claims.get(CLAIM_ROLE, String.class);

            if (username == null || username.isBlank() || uid == null || roleName == null) {
                throw new UnauthorizedException("Token invalido.");
            }

            return new JwtClaims(uid.longValue(), username, UserRole.valueOf(roleName));
        } catch (JwtException | IllegalArgumentException ex) {
            throw new UnauthorizedException("Token invalido o expirado.");
        }
    }

    public long getExpirationSeconds() {
        return expirationSeconds;
    }

    public record JwtClaims(Long userId, String username, UserRole role) {
    }
}
