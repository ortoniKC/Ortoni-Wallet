import { defineConfig, devices } from '@playwright/test';
import { OrtoniReportConfig } from 'ortoni-report';
import * as os from 'os';

const reportConfig: OrtoniReportConfig = {
  open: 'never',
  folderPath: 'ortoni-report',
  filename: 'index.html',
  title: 'Ortoni Wallet — Playwright UI Report',
  projectName: 'Ortoni Wallet',
  authorName: 'Koushik Chatterjee',
  testType: 'Web UI E2E',
  base64Image: false,
  stdIO: false,
  meta: {
    App: 'Ortoni Wallet',
    Target: 'Flutter Web',
    Platform: os.type(),
  },
};

export default defineConfig({
  testDir: './tests',
  timeout: 45_000,
  expect: {
    timeout: 10_000,
  },
  fullyParallel: false,
  workers: 1,
  retries: process.env.CI ? 1 : 0,
  reporter: [['list'], ['ortoni-report', reportConfig]],
  use: {
    baseURL: 'http://127.0.0.1:4173',
    headless: true,
    viewport: { width: 1280, height: 800 },
    screenshot: 'on',
    trace: 'retain-on-failure',
    actionTimeout: 10_000,
  },
  projects: [
    {
      name: 'chromium-desktop',
      use: {
        ...devices['Desktop Chrome'],
        channel: 'chrome',
      },
    },
  ],
  webServer: {
    command:
      'python3 -m http.server 4173 --bind 127.0.0.1 --directory ../build/web',
    url: 'http://127.0.0.1:4173',
    reuseExistingServer: !process.env.CI,
    timeout: 30_000,
  },
});
