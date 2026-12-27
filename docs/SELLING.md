# Selling and delivery

Services: Stripe payment links (Stripe is merchant of record, so it
handles tax), Vercel functions, Neon Postgres, Resend for email.

## From payment to a hanging charm

Two paths run independently after a payment, so either can fail without
losing the sale.

**The browser returns** (`site/api/lucky-token.js`). Stripe redirects
with a session ID. The function fetches the session, confirms it is paid,
writes the ledger, mints an ownership stamp and redirects to a
personalised page with the download. On any failure the buyer lands on
the plain download page.

**The webhook arrives** (`site/api/stripe-webhook.js`,
`site/server/stripe-webhook.mjs`). It verifies the signature over the raw
body with a five-minute tolerance, deduplicates events in Postgres,
records the purchase and sends a welcome email with an idempotency key. A
full refund updates the ledger. Nothing ever reaches into an installed app.

**Privacy.** Buyer emails are stored as keyed hashes, enough to recognise
a returning address without keeping it. Employee emails for company
orders must be shown back to their admin, so they are encrypted
(AES-256-GCM, `site/server/email-vault.mjs`).

## No activation

The download is not gated. The update feed is public, so the installer
URL is too.

I did build activation: email magic links, offline Ed25519 licences,
seats and recovery. It passed its checklist and I parked it the next day.
A blocked copy is mostly a lost screen, not a sale, and a toy that asks
for a licence key has stopped being a toy.

The work became **"Make it yours"**: an Ed25519 token,
`ldl1.<payload>.<signature>`, with no expiry and no email in it. A
`luckydangle://yours?license=…` link opens the app, which verifies the
token offline against an embedded public key and writes the owner's name
inside. Issued in Node (`site/server/licensing.mjs`), verified in Swift
(`Sources/LicensingCore`) and Rust (`windows/src-tauri/src/stamp.rs`).

## Company orders

A company buys seats once and its admin hands them out.

1. Setup is by hand: a dedicated payment link, then
   `scripts/provision-enterprise.mjs` creates the organisation with its
   seat count, and the company gets a branded page.
2. The admin asks for a sign-in link. It is an HMAC magic link, valid 15
   minutes, rate limited per address and per network.
3. They paste a list of addresses. Each comes back as invited, already
   invited, invalid, or out of seats.
4. A Postgres function locks the organisation row and allocates seats, so
   two admins pasting at once cannot oversell.
5. Each employee gets a link to the branded page and a company stamp.
6. Admins can resend an invite or release a seat. A failed send keeps the seat.

The first company order was 101 seats. `site/src/pages/enterprise/kmbv/`
is the demo tenant, and the template for a new one.

## Gifting

A buyer pays, optionally names the recipient and their email, and gets a
shareable link. Opening it reveals the gift and the download.
`site/server/gifts.mjs`, `site/src/pages/gift/`.

## Pricing

| | Lucky | Extra Lucky |
|---|---|---|
| USD / EUR / GBP | 7.77 | 11.11 |
| JPY | ¥777 | ¥1,111 |
| INR | ₹201 | ₹501 |

Both tiers are the same app. The page picks a currency in the browser
from the time zone, then the language, then falls back to USD
(`site/src/lib/currency.mjs`). Time zone comes first because many Indian
machines use a British locale. India has its own INR links because UPI
needs INR-denominated prices.

## The video discount

Anyone who posts a video of their Lucky Dangle on Instagram, TikTok or X
gets 50% of the price back at 2,000 organic views and 100% at 20,000.
Claims arrive by a prefilled email and I refund them by hand to the
original payment method. It is the cheapest marketing I have done, and the
sales peaks follow the videos. Page: `site/src/pages/discount.astro`.

## A cost I did not expect

To count update checks without tracking anyone, a middleware incremented
a counter in Postgres. Every poll woke the serverless database, and it
used 80 of the 100 free compute hours in a month. The counter is now off
by default and switched on for a sampling week when I want a reading.

## Support

One inbox. A scheduled agent reviews it each morning, deduplicates
threads, checks claims against the docs and the current release, and
drafts replies. It cannot send and cannot refund. Each reply needs my
approval, and each refund a second one.
