#!/usr/bin/env node
// Mint a "Make it yours" link for a verified buyer — the retro path for
// launch-era customers who predate the welcome email (no historical
// backfill by decision; this is the per-request courtesy instead).
//
//   LICENSE_PRIVATE_KEY_PEM=… node scripts/mint-stamp.mjs --name "Ada Lovelace"
//   … --name "ACME" --kind organization        (company stamps)
//
// Prints the https://luckydangle.app/yours link to email them. Verify the
// purchase yourself (Stripe search by their email) before minting — the
// link writes whatever name you put in.
import { mintOwnershipStamp } from '../site/server/purchase-delivery.mjs';
import { hashIdentifier } from '../site/server/identifiers.mjs';

const args = process.argv.slice(2);
const get = (flag) => {
  const index = args.indexOf(flag);
  return index >= 0 ? args[index + 1] : undefined;
};
const name = get('--name');
const kind = get('--kind') === 'organization' ? 'organization' : 'personal';
if (!name || !process.env.LICENSE_PRIVATE_KEY_PEM) {
  console.error('usage: LICENSE_PRIVATE_KEY_PEM=… node scripts/mint-stamp.mjs --name "Full Name" [--kind organization]');
  process.exit(1);
}

const token = mintOwnershipStamp(
  {
    entitlementId: `retro_${hashIdentifier(name + Date.now()).slice(0, 16)}`,
    licensedTo: name,
    kind,
  },
  process.env.LICENSE_PRIVATE_KEY_PEM.replaceAll('\\n', '\n'),
);
console.log(`Make it yours link for ${name}:`);
console.log(`https://luckydangle.app/yours?t=${encodeURIComponent(token)}`);
