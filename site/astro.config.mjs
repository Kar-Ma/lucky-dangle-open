import { defineConfig } from 'astro/config';

export default defineConfig({
  site: 'https://luckydangle.app',
  // Honor a harness/CI-assigned port (e.g. Claude's preview autoPort);
  // defaults to Astro's usual 4321 when PORT is unset.
  server: { port: Number(process.env.PORT) || 4321 },
});
