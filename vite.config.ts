import { defineConfig } from 'vite';

export default defineConfig({
  build: {
    // Keep unpublished story/code out of publicly served production artifacts.
    sourcemap: false,
  },
});
