CREATE TABLE users (
    id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    username              VARCHAR(100) NOT NULL,
    email                 VARCHAR(255) NOT NULL,
    phone                 VARCHAR(30)  NOT NULL,
    password_hash         VARCHAR(255) NOT NULL,
    role                  VARCHAR(20)  NOT NULL CHECK (role IN ('DRIVER', 'MANAGER', 'ADMIN')),
    driver_id             VARCHAR(100),
    vehicle_plate         VARCHAR(50),
    admin_pin_hash        VARCHAR(255),
    failed_login_attempts INTEGER      NOT NULL DEFAULT 0 CHECK (failed_login_attempts >= 0),
    locked_until          TIMESTAMPTZ,
    created_at            TIMESTAMPTZ  NOT NULL DEFAULT now(),
    updated_at            TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX uq_users_username_lower ON users (LOWER(username));
CREATE UNIQUE INDEX uq_users_email_lower ON users (LOWER(email));
CREATE INDEX idx_users_vehicle_plate_lower ON users (LOWER(vehicle_plate));

CREATE TABLE refresh_tokens (
    id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id        UUID        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    token_hash     VARCHAR(64) NOT NULL UNIQUE,
    token_family   UUID        NOT NULL,
    expires_at     TIMESTAMPTZ NOT NULL,
    revoked_at     TIMESTAMPTZ,
    replaced_by_id UUID        REFERENCES refresh_tokens (id) ON DELETE SET NULL,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_refresh_tokens_user_id ON refresh_tokens (user_id);
CREATE INDEX idx_refresh_tokens_token_family ON refresh_tokens (token_family);

CREATE TABLE vehicle_routes (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    vehicle_plate        VARCHAR(50)  NOT NULL,
    driver_number        VARCHAR(100) NOT NULL DEFAULT '',
    final_estimated_time TIME         NOT NULL,
    created_by           UUID         REFERENCES users (id) ON DELETE SET NULL,
    created_at           TIMESTAMPTZ  NOT NULL DEFAULT now(),
    updated_at           TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE INDEX idx_vehicle_routes_plate_lower ON vehicle_routes (LOWER(vehicle_plate));
CREATE INDEX idx_vehicle_routes_driver_number_lower ON vehicle_routes (LOWER(driver_number));

CREATE TABLE checkpoints (
    id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    route_id       UUID         NOT NULL REFERENCES vehicle_routes (id) ON DELETE CASCADE,
    sequence_order INTEGER      NOT NULL CHECK (sequence_order >= 0),
    place_name     VARCHAR(255) NOT NULL,
    estimated_time TIME,
    reached_time   TIME,
    is_reached     BOOLEAN      NOT NULL DEFAULT FALSE,
    is_delayed     BOOLEAN      NOT NULL DEFAULT FALSE,
    delay_reason   TEXT,
    created_at     TIMESTAMPTZ  NOT NULL DEFAULT now(),
    updated_at     TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT uq_checkpoints_route_sequence UNIQUE (route_id, sequence_order)
);

CREATE INDEX idx_checkpoints_route_id ON checkpoints (route_id);
