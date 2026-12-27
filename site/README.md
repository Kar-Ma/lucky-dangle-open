# Website, store and backend

Astro, deployed on Vercel. The hero is the real rope and the real charms.

```sh
npm install
npm run dev        # http://localhost:4321
npm test           # node --test, no services needed
npm run build
```

## Map

| Path | What it is | Take it alone? |
|---|---|---|
| `src/lib/rope.mjs` | The rope physics | Yes. No DOM, no npm. Inline one constant: see [docs/ARCHITECTURE.md](../docs/ARCHITECTURE.md#lifting-the-rope) |
| `src/lib/charms.mjs` | The charm catalog, cord and bead drawing as SVG | With `photo-charms.mjs` |
| `src/lib/currency.mjs` | Picking a currency without a server | Yes |
| `src/components/Dangle.astro` | The interactive hero | Needs the two libs above |
| `tests/` | Physics, catalog, delivery, webhook and company-order tests | Good documentation of each module |
| `api/` | Vercel functions: Stripe return, webhook, company admin, gifts | Thin; logic is in `server/` |
| `server/` | Ledger, tokens, email vault, company seats, gifts | Needs Postgres and the env vars in `.env.example` |
| `sql/` | Schema, as idempotent migrations | With `server/` |
| `public/charms`, `fonts`, `sounds` | Assets, shared with `windows/` by symlink | Artwork and sounds are not open. See `LICENSE-ART.md` |

The Windows app imports `src/lib` directly, so changes to `rope.mjs` or
`charms.mjs` change that app too. Run the tests after touching either.

The pages run without the backend. To run the backend you need a Postgres
database, a Stripe account and a Resend key; `.env.example` lists every
variable. How the pieces fit is in [docs/SELLING.md](../docs/SELLING.md).

Left out of this copy: the installers and DMGs, the wallpaper pack and
other people's reel thumbnails. Some pages link to files that are only on
the live site.

In the browser console, `window.__dangle.advance(seconds)` steps the
physics; `.select`, `.ritual`, `.toggle` and `.setEmoji` drive the rest.

Before you deploy a fork, replace the Stripe links in
`src/pages/index.astro` and `discount.astro`. They are mine.
