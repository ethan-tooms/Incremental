import { defineConfig } from 'vite';

export default defineConfig({
  // Relative asset paths so the same build loads from file:// inside Electron (Bucket 8).
  base: './',
  server: { port: 5173, strictPort: true },
  build: { outDir: 'dist', chunkSizeWarningLimit: 2000 },
});
