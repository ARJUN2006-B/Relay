package com.relay.backend.auth;

import com.relay.backend.common.TooManyRequestsException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.time.Instant;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.concurrent.ConcurrentHashMap;

@Component
public class AuthRateLimiter {

    private static final long WINDOW_SECONDS = 60L;

    private final int maxRequestsPerMinute;
    private final ConcurrentHashMap<String, Deque<Instant>> requestWindows = new ConcurrentHashMap<>();

    public AuthRateLimiter(@Value("${app.auth.rate-limit-per-minute:30}") int maxRequestsPerMinute) {
        this.maxRequestsPerMinute = maxRequestsPerMinute;
    }

    public void checkLimit(String clientKey) {
        Instant now = Instant.now();
        Instant cutoff = now.minusSeconds(WINDOW_SECONDS);

        Deque<Instant> timestamps = requestWindows.computeIfAbsent(clientKey, k -> new ArrayDeque<>());
        synchronized (timestamps) {
            while (!timestamps.isEmpty() && timestamps.peekFirst().isBefore(cutoff)) {
                timestamps.pollFirst();
            }
            if (timestamps.size() >= maxRequestsPerMinute) {
                throw new TooManyRequestsException("Too many authentication requests. Please wait and try again.");
            }
            timestamps.addLast(now);
        }
    }
}
