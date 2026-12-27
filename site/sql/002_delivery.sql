-- Delivery-ceremony additions (idempotent). Enterprise seats become explicit
-- administrator-created invitations; the app never gates on any of this.

CREATE TABLE IF NOT EXISTS licensing_invitations (
  organization_slug text NOT NULL REFERENCES licensing_organizations(slug) ON DELETE CASCADE,
  email_hash text NOT NULL,
  email_ciphertext text NOT NULL,
  invited_at timestamptz NOT NULL,
  last_sent_at timestamptz,
  last_send_failed boolean NOT NULL DEFAULT false,
  PRIMARY KEY (organization_slug, email_hash)
);

-- Atomic per-address allocation: locks the organization row, counts existing
-- invitations, inserts only under the seat limit. Mirrors the proven
-- claim_licensing_organization_seat pattern. Returns 'invited', 'existing',
-- 'full', or 'inactive'.
CREATE OR REPLACE FUNCTION allocate_licensing_invitation(
  p_slug text,
  p_email_hash text,
  p_email_ciphertext text
) RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  v_limit integer;
  v_status text;
  v_count integer;
BEGIN
  SELECT seat_limit, status INTO v_limit, v_status
  FROM licensing_organizations
  WHERE slug = p_slug
  FOR UPDATE;
  IF NOT FOUND OR v_status <> 'active' THEN
    RETURN 'inactive';
  END IF;
  IF EXISTS (
    SELECT 1 FROM licensing_invitations
    WHERE organization_slug = p_slug AND email_hash = p_email_hash
  ) THEN
    RETURN 'existing';
  END IF;
  SELECT COUNT(*) INTO v_count
  FROM licensing_invitations
  WHERE organization_slug = p_slug;
  IF v_count >= v_limit THEN
    RETURN 'full';
  END IF;
  INSERT INTO licensing_invitations (
    organization_slug, email_hash, email_ciphertext, invited_at
  ) VALUES (p_slug, p_email_hash, p_email_ciphertext, CURRENT_TIMESTAMP);
  RETURN 'invited';
END;
$$;
