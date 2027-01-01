import { test as base, expect, Page } from '@playwright/test';
import { PNG } from 'pngjs';
import { liveProjectId, Reader } from './firebase';

const ALLOWED_HOSTS = new Set([
  '127.0.0.1',
  'www.gstatic.com',
  'apis.google.com',
]);

export function isAllowedRequest(url: string): boolean {
  const parsed = new URL(url);
  return ALLOWED_HOSTS.has(parsed.hostname);
}

async function assertNotSingleColour(page: Page): Promise<void> {
  const buffer = await page.screenshot({ type: 'png' });
  const image = PNG.sync.read(buffer);
  const { width, height, data } = image;
  const first = (data[0] << 16) | (data[1] << 8) | data[2];
  for (let i = 4; i < width * height * 4; i += 4) {
    const pixel = (data[i] << 16) | (data[i + 1] << 8) | data[i + 2];
    if (pixel !== first) return;
  }
  throw new Error('The page is a single colour (a blank canvas)');
}

export const test = base.extend({
  page: async ({ page }, use) => {
    const problems: string[] = [];
    await guardPage(page, problems);

    // The Auth emulator's "Running in emulator mode" banner sits over the page.
    await page.addInitScript(() => {
      const hide = () => {
        const style = document.createElement('style');
        style.textContent =
          '.firebase-emulator-warning { display: none !important; }';
        (document.head ?? document.documentElement).appendChild(style);
      };
      if (document.documentElement) hide();
      else document.addEventListener('DOMContentLoaded', hide);
    });

    await use(page);

    await assertNotSingleColour(page);
    expect(problems, problems.join('\n')).toEqual([]);
  },
});

/**
 * Records uncaught page errors and requests outside the emulator, aborting
 * anything that tries to reach the live project.
 */
export async function guardPage(
  page: Page,
  problems: string[],
): Promise<void> {
  const liveProject = liveProjectId();

  page.on('pageerror', (error) => {
    problems.push(`Uncaught page error: ${error.message}`);
  });

  await page.route('**/*', (route) => {
    const url = route.request().url();
    if (url.includes(liveProject)) {
      problems.push(`The page tried to reach the live project: ${url}`);
      return route.abort();
    }
    if (isAllowedRequest(url)) return route.continue();
    return route.abort();
  });
}

export { expect };

/** Signs in on the login page, the way a reader does. */
export async function signInThroughPage(
  page: Page,
  reader: Reader,
): Promise<void> {
  await page.goto('/');
  await page.getByRole('button', { name: 'Log in' }).click();
  const email = page.getByRole('textbox', { name: 'Email' });
  await email.fill(reader.email);
  // Wait for the field's clear button, which appears once the email lands.
  await page.getByRole('button', { name: 'Clear' }).waitFor();
  const password = page.getByRole('textbox', { name: 'Password' });
  await password.click();
  await page.keyboard.type(reader.password);
  await page.getByRole('button', { name: 'Log in' }).click();
  // The login form closes once the reader is signed in.
  await page.getByRole('textbox', { name: 'Email' }).waitFor({
    state: 'detached',
  });
}
