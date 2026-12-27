CREATE TABLE IF NOT EXISTS gift_drafts (
  id text PRIMARY KEY,
  name text NOT NULL,
  recipient_cipher text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS gift_drafts_created ON gift_drafts(created_at);

CREATE TABLE IF NOT EXISTS gift_orders (
  session_id text PRIMARY KEY,
  payment_intent text UNIQUE NOT NULL,
  token text UNIQUE NOT NULL,
  name text NOT NULL,
  recipient_cipher text,
  buyer_sent boolean NOT NULL DEFAULT false,
  recipient_sent boolean NOT NULL DEFAULT false
);

-- Also handles refunds delivered before their payment notification.
CREATE TABLE IF NOT EXISTS gift_refunds (
  payment_intent text PRIMARY KEY
);
