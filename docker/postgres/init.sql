-- Splitkin postgres bootstrap.
-- Drizzle owns schema migrations; this file only enables required extensions.
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "citext";
