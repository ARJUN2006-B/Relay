package com.relay.backend.auth;

import com.relay.backend.common.GlobalExceptionHandler;
import com.relay.backend.common.RequestCorrelationFilter;
import com.relay.backend.user.UserController;
import com.relay.backend.user.UserProfileResponse;
import com.relay.backend.user.UserRole;
import com.relay.backend.user.UserService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.util.UUID;

import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = {AuthController.class, UserController.class})
@Import({
        SecurityConfig.class,
        JwtService.class,
        JwtAuthenticationFilter.class,
        AuthRateLimiter.class,
        RequestCorrelationFilter.class,
        GlobalExceptionHandler.class
})
@ActiveProfiles("test")
@TestPropertySource(properties = {
        "app.jwt.secret=dGVzdC1qd3Qtc2VjcmV0LWtleS1mb3ItdW5pdC10ZXN0cy0yNTYtYml0cw==",
        "app.jwt.access-expiration-ms=900000",
        "app.jwt.refresh-expiration-ms=604800000",
        "app.cors.allowed-origins=http://localhost:5173",
        "app.auth.rate-limit-per-minute=30"
})
class AuthControllerSecurityTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private JwtService jwtService;

    @MockitoBean
    private AuthService authService;

    @MockitoBean
    private UserService userService;

    @Test
    void unauthenticatedRequestToProtectedEndpointReturns401WithSecurityHeaders() throws Exception {
        mockMvc.perform(get("/api/v1/users/me"))
                .andExpect(status().isUnauthorized())
                .andExpect(header().string("X-Content-Type-Options", "nosniff"))
                .andExpect(header().string("X-Frame-Options", "DENY"))
                .andExpect(header().exists("X-Request-Id"));
    }

    @Test
    void validJwtAllowsAccessToCurrentUserProfile() throws Exception {
        UUID userId = UUID.randomUUID();
        String token = jwtService.generateAccessToken(userId, "arjun", UserRole.DRIVER, "TN39AB1234");
        UserProfileResponse profile = new UserProfileResponse(
                userId, "arjun", "arjun@relay.dev", "9876543210",
                UserRole.DRIVER, "DRV-1", "TN39AB1234", Instant.now(), Instant.now()
        );
        when(userService.getProfile(userId)).thenReturn(profile);

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.username").value("arjun"))
                .andExpect(jsonPath("$.role").value("DRIVER"))
                .andExpect(jsonPath("$.vehiclePlate").value("TN39AB1234"));
    }

    @Test
    void invalidSignupPayloadReturns400ProblemDetailWithFieldErrors() throws Exception {
        mockMvc.perform(post("/api/v1/auth/signup")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "username": "",
                                  "email": "not-an-email",
                                  "phone": "",
                                  "password": "123",
                                  "role": "DRIVER"
                                }
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.title").value("Validation Failed"))
                .andExpect(jsonPath("$.errors.email").exists())
                .andExpect(jsonPath("$.errors.password").exists());
    }
}
