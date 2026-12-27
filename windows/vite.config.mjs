import { defineConfig } from 'vite';
import { fileURLToPath } from 'node:url';

// The Windows app imports the site's lib/ directly — charms.mjs and rope.mjs
// are THE catalog and THE feel, not copies of them. `public/charms` is a
// symlink to site/public/charms for the same reason (and only that folder:
// site/public also holds 137 MB of release DMGs).
const shared = fileURLToPath(new URL('../site/src/lib', import.meta.url));

export default defineConfig({
  root: '.',
  // Tauri serves the built frontend from a file:// context.
  base: './',
  resolve: {
    alias: { '@shared': shared },
  },
  server: {
    port: 5173,
    strictPort: true,
    // The shared lib lives outside this root; Vite needs permission to read it.
    fs: { allow: ['..'] },
  },
  build: {
    outDir: 'dist',
    emptyOutDir: true,
    target: 'chrome105', // WebView2 evergreen — Tauri v2's Windows floor
    rollupOptions: {
      // Two windows, two pages: the overlay and the settings window.
      input: {
        index: fileURLToPath(new URL('./index.html', import.meta.url)),
        settings: fileURLToPath(new URL('./settings.html', import.meta.url)),
      },
    },
  },
});
