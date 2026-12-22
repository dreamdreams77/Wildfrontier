import { defineConfig } from 'vite';
import offline from './tools/offline-plugin.js';

// GitHub Pages serves this project beneath /Wildfrontier/.
export default defineConfig({
  base: '/Wildfrontier/',
  plugins: [offline()],
  build: {
    assetsDir: 'assets',
    sourcemap: false,
  },
});
