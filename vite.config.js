import { fileURLToPath, URL } from 'node:url'
import fs from 'node:fs'
import path from 'node:path'

import { defineConfig, loadEnv } from 'vite'
import vue from '@vitejs/plugin-vue'
import { VitePWA } from 'vite-plugin-pwa'
import vueDevTools from 'vite-plugin-vue-devtools'

// https://vite.dev/config/
export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd(), '')
  const certificateDirectory = path.resolve(process.cwd(), '.certs')
  const certificateKey = path.join(certificateDirectory, 'cav-key.pem')
  const certificateFile = path.join(certificateDirectory, 'cav.pem')
  const certificatesExist = fs.existsSync(certificateKey) && fs.existsSync(certificateFile)
  const https = env.CAV_DEV_HTTPS === 'true'
    || (env.CAV_DEV_HTTPS !== 'false' && certificatesExist)

  return {
    plugins: [
      vue(),
      vueDevTools(),
      VitePWA({
        registerType: 'autoUpdate',
        injectRegister: false,
        includeManifestIcons: false,
        manifest: {
          name: 'Control de Acceso Vehicular',
          short_name: 'CAV',
          description: 'Aplicación de control de acceso vehicular para operación y administración.',
          theme_color: '#ffffff',
          background_color: '#f4f7f9',
          display: 'standalone',
          start_url: '/',
          scope: '/',
          lang: 'es-MX',
          orientation: 'portrait',
          categories: ['business', 'productivity'],
          icons: [
            {
              src: '/assets/pwa/cav-icon-192.png',
              sizes: '192x192',
              type: 'image/png',
              purpose: 'any',
            },
            {
              src: '/assets/pwa/cav-icon-512.png',
              sizes: '512x512',
              type: 'image/png',
              purpose: 'any',
            },
            {
              src: '/assets/pwa/cav-icon-maskable-512.png',
              sizes: '512x512',
              type: 'image/png',
              purpose: 'maskable',
            },
          ],
          screenshots: [
            {
              src: '/assets/pwa/screenshots/cav-dashboard-wide.png',
              sizes: '1440x810',
              type: 'image/png',
              form_factor: 'wide',
              label: 'Dashboard administrativo de CAV',
            },
            {
              src: '/assets/pwa/screenshots/cav-login-mobile.png',
              sizes: '390x844',
              type: 'image/png',
              form_factor: 'narrow',
              label: 'Inicio de sesión de CAV',
            },
          ],
          shortcuts: [
            {
              name: 'Panel operativo',
              short_name: 'Panel',
              description: 'Abrir el panel del área operativa.',
              url: '/operativo/panel',
              icons: [
                {
                  src: '/assets/pwa/cav-icon-192.png',
                  sizes: '192x192',
                  type: 'image/png',
                },
              ],
            },
            {
              name: 'Registrar entrada',
              short_name: 'Entrada',
              description: 'Iniciar el registro de una entrada vehicular.',
              url: '/operativo/entrada?method=automatic',
              icons: [
                {
                  src: '/assets/pwa/cav-icon-192.png',
                  sizes: '192x192',
                  type: 'image/png',
                },
              ],
            },
          ],
        },
        workbox: {
          globPatterns: ['**/*.{html,js,css,png,svg,ico,jpg,jpeg,webp,avif,woff,woff2,ttf,otf}'],
          navigateFallback: null,
          cleanupOutdatedCaches: true,
          skipWaiting: true,
          clientsClaim: true,
        },
      }),
    ],
    resolve: {
      alias: {
        '@': fileURLToPath(new URL('./src', import.meta.url)),
      },
    },
    server: {
      host: true,
      https: https
        ? {
            key: fs.readFileSync(certificateKey),
            cert: fs.readFileSync(certificateFile),
          }
        : undefined,
      proxy: {
        '/api': {
          target: env.VITE_DEV_API_TARGET || 'http://localhost:8080',
          changeOrigin: true,
        },
      },
      watch: {
        usePolling: true,
        interval: 100,
      },
    },
  }
})
