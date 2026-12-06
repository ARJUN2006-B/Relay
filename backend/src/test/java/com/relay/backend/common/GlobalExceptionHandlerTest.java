package com.relay.backend.common;

import org.junit.jupiter.api.Test;
import org.slf4j.MDC;
import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;

import static org.assertj.core.api.Assertions.assertThat;

class GlobalExceptionHandlerTest {

    private final GlobalExceptionHandler handler = new GlobalExceptionHandler();

    @Test
    void mapsDomainExceptionsToExpectedStatusesWithoutLeakingInternals() {
        MDC.put(RequestCorrelationFilter.MDC_KEY, "trace-001");
        try {
            ProblemDetail notFound = handler.handleNotFound(new ResourceNotFoundException("Route not found."));
            assertThat(notFound.getStatus()).isEqualTo(HttpStatus.NOT_FOUND.value());
            assertThat(notFound.getDetail()).isEqualTo("Route not found.");
            assertThat(notFound.getProperties()).containsEntry("correlationId", "trace-001");

            ProblemDetail forbidden = handler.handleForbidden(new ForbiddenException("Access denied."));
            assertThat(forbidden.getStatus()).isEqualTo(HttpStatus.FORBIDDEN.value());

            ProblemDetail rateLimited = handler.handleTooManyRequests(new TooManyRequestsException("Slow down."));
            assertThat(rateLimited.getStatus()).isEqualTo(HttpStatus.TOO_MANY_REQUESTS.value());

            ProblemDetail generic = handler.handleGeneric(new RuntimeException("jdbc:postgresql://secret-internal-host"));
            assertThat(generic.getStatus()).isEqualTo(HttpStatus.INTERNAL_SERVER_ERROR.value());
            assertThat(generic.getDetail()).isEqualTo("An unexpected error occurred.");
        } finally {
            MDC.clear();
        }
    }
}
