import { defineConfig, devices } from '@playwright/test';

const baseURL = process.env.WEBSITE_URL ?? 'http://127.0.0.1:5000';

export default defineConfig({
  testDir: './tests',
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  // A retry hides an unstable test.
  retries: 0,
  // One page at a time on CI: the runner has few cores and a Flutter page is
  // heavy, so parallel pages starve each other past the 20s content deadline.
  workers: process.env.CI ? 1 : undefined,
  timeout: 180_000,
  expect: { timeout: 20_000 },
  reporter: process.env.CI
    ? [['list'], ['html', { outputFolder: 'playwright-report', open: 'never' }]]
    : [['list']],
  outputDir: 'test-results',
  use: {
    baseURL,
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
    video: 'off',
  },
  projects: [
    {
      name: 'desktop',
      use: {
        ...devices['Desktop Chrome'],
        viewport: { width: 1280, height: 800 },
      },
    },
    {
      name: 'phone',
      use: {
        ...devices['Desktop Chrome'],
        viewport: { width: 390, height: 844 },
        hasTouch: true,
      },
    },
  ],
});
