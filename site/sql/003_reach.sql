-- Aggregate update-feed reach counters (idempotent). Day + feed + version
-- totals only: no identifiers, no addresses, nothing per-device.

CREATE TABLE IF NOT EXISTS reach_counters (
  day date NOT NULL,
  feed text NOT NULL,
  app_version text NOT NULL DEFAULT '',
  hits bigint NOT NULL DEFAULT 0,
  PRIMARY KEY (day, feed, app_version)
);
