CREATE TABLE IF NOT EXISTS licensing_entitlements (
  id text PRIMARY KEY,
  email_hash text NOT NULL,
  display_name text NOT NULL,
  kind text NOT NULL CHECK (kind IN ('personal', 'organization', 'legacy')),
  status text NOT NULL CHECK (status IN ('active', 'refunded', 'blocked')),
  stripe_session_id text UNIQUE,
  stripe_customer_id text,
  stripe_payment_intent_id text UNIQUE,
  created_at timestamptz NOT NULL,
  updated_at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS licensing_entitlements_email_hash_idx
  ON licensing_entitlements (email_hash, updated_at DESC);

CREATE TABLE IF NOT EXISTS licensing_organizations (
  slug text PRIMARY KEY,
  name text NOT NULL,
  domain text NOT NULL UNIQUE,
  admin_email_hash text NOT NULL,
  seat_limit integer NOT NULL CHECK (seat_limit > 0),
  status text NOT NULL CHECK (status IN ('pending', 'active', 'refunded', 'blocked')),
  stripe_session_id text UNIQUE,
  stripe_payment_intent_id text UNIQUE,
  created_at timestamptz NOT NULL,
  updated_at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS licensing_organizations_admin_hash_idx
  ON licensing_organizations (admin_email_hash);

CREATE TABLE IF NOT EXISTS licensing_organization_members (
  organization_slug text NOT NULL REFERENCES licensing_organizations(slug) ON DELETE CASCADE,
  email_hash text NOT NULL,
  email_ciphertext text NOT NULL,
  claimed_at timestamptz NOT NULL,
  PRIMARY KEY (organization_slug, email_hash)
);

CREATE TABLE IF NOT EXISTS licensing_pending_organization_claims (
  subject text PRIMARY KEY,
  organization_slug text NOT NULL REFERENCES licensing_organizations(slug) ON DELETE CASCADE,
  email_hash text NOT NULL,
  email_ciphertext text NOT NULL,
  licensed_to text NOT NULL,
  expires_at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS licensing_pending_claims_expiry_idx
  ON licensing_pending_organization_claims (expires_at);

CREATE TABLE IF NOT EXISTS licensing_rate_limits (
  scope text NOT NULL,
  identifier_hash text NOT NULL,
  request_count integer NOT NULL CHECK (request_count > 0),
  expires_at timestamptz NOT NULL,
  PRIMARY KEY (scope, identifier_hash)
);

CREATE INDEX IF NOT EXISTS licensing_rate_limits_expiry_idx
  ON licensing_rate_limits (expires_at);

CREATE TABLE IF NOT EXISTS licensing_webhook_events (
  event_id text PRIMARY KEY,
  state text NOT NULL CHECK (state IN ('working', 'done')),
  expires_at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS licensing_webhook_events_expiry_idx
  ON licensing_webhook_events (expires_at);

CREATE OR REPLACE FUNCTION claim_licensing_organization_seat(
  requested_slug text,
  requested_email_hash text,
  requested_email_ciphertext text,
  requested_claimed_at timestamptz
)
RETURNS TABLE (
  result_status text,
  member_email_ciphertext text,
  member_claimed_at timestamptz
)
LANGUAGE plpgsql
AS $$
DECLARE
  current_status text;
  current_seat_limit integer;
  current_member licensing_organization_members%ROWTYPE;
  current_count integer;
BEGIN
  SELECT status, seat_limit
    INTO current_status, current_seat_limit
  FROM licensing_organizations
  WHERE slug = requested_slug
  FOR UPDATE;

  IF NOT FOUND OR current_status <> 'active' THEN
    RETURN QUERY SELECT 'inactive'::text, NULL::text, NULL::timestamptz;
    RETURN;
  END IF;

  SELECT * INTO current_member
  FROM licensing_organization_members
  WHERE organization_slug = requested_slug
    AND email_hash = requested_email_hash;

  IF FOUND THEN
    RETURN QUERY SELECT
      'existing'::text,
      current_member.email_ciphertext,
      current_member.claimed_at;
    RETURN;
  END IF;

  SELECT COUNT(*) INTO current_count
  FROM licensing_organization_members
  WHERE organization_slug = requested_slug;

  IF current_count >= current_seat_limit THEN
    RETURN QUERY SELECT 'full'::text, NULL::text, NULL::timestamptz;
    RETURN;
  END IF;

  INSERT INTO licensing_organization_members (
    organization_slug, email_hash, email_ciphertext, claimed_at
  ) VALUES (
    requested_slug, requested_email_hash, requested_email_ciphertext, requested_claimed_at
  )
  RETURNING * INTO current_member;

  RETURN QUERY SELECT
    'created'::text,
    current_member.email_ciphertext,
    current_member.claimed_at;
END;
$$;
