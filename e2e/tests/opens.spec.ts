import { test, expect, guardPage, signInThroughPage } from '../helpers/app';
import { createReader, liveProjectId } from '../helpers/firebase';
import { SAMPLE, seedReaderWithPlanAndGroup } from '../helpers/seed';

test.describe('the website opens', () => {
  test('signed out, / shows the landing page', async ({ page }) => {
    await page.goto('/');
    await expect(
      page.getByRole('button', { name: 'Start Reading' }).first(),
    ).toBeVisible();
    await expect(page.getByRole('button', { name: 'Log in' })).toBeVisible();
    await expect(page.locator('#loading')).toHaveCount(0);
  });

  test('an unknown address opens the app, not a 404', async ({ page }) => {
    await page.goto('/not-a-real-address');
    await expect(
      page.getByRole('button', { name: 'Start Reading' }).first(),
    ).toBeVisible();
    await expect(page.locator('#loading')).toHaveCount(0);
  });

  test('a reader with a plan and a group sees seeded content on every tab', async ({
    page,
  }) => {
    const reader = await createReader();
    await seedReaderWithPlanAndGroup(reader);
    await signInThroughPage(page, reader);

    // Today, opened directly
    await page.goto('/');
    await expect(
      page.getByRole('heading', { name: 'Today’s reading' }),
    ).toBeVisible();
    await expect(page.getByText(SAMPLE.planTitle)).toBeVisible();

    // Circle, opened directly and reloaded
    await page.goto('/circle');
    await expect(
      page.getByRole('button', { name: SAMPLE.groupName }),
    ).toBeVisible();
    await page.reload();
    await expect(
      page.getByRole('button', { name: SAMPLE.groupName }),
    ).toBeVisible();

    // Path, opened directly and reloaded
    await page.goto('/path');
    await expect(
      page.getByRole('heading', { name: 'On your own' }),
    ).toBeVisible();
    await expect(
      page.getByRole('heading', { name: 'Together' }),
    ).toBeVisible();
    await page.reload();
    await expect(
      page.getByRole('heading', { name: 'On your own' }),
    ).toBeVisible();

    // Today, opened directly and reloaded
    await page.goto('/');
    await expect(page.getByText(SAMPLE.planTitle)).toBeVisible();
    await page.reload();
    await expect(page.getByText(SAMPLE.planTitle)).toBeVisible();
  });

  test('a new reader sees each tab’s empty state', async ({ page }) => {
    const reader = await createReader();
    await signInThroughPage(page, reader);

    await page.getByRole('button', { name: 'Not yet' }).click();
    await expect(page.getByText('Your first plan')).toBeVisible();

    await page.goto('/circle');
    await expect(page.getByText('No one here yet')).toBeVisible();

    await page.goto('/path');
    await expect(page.getByText('No active plans yet')).toBeVisible();

    await page.goto('/');
    await page.getByRole('button', { name: 'Not yet' }).click();
    await expect(page.getByText('Your first plan')).toBeVisible();
  });

  test('the guard stops a request to the live project', async ({ browser }) => {
    const page = await browser.newPage({
      baseURL: process.env.WEBSITE_URL ?? 'http://127.0.0.1:5000',
    });
    const problems: string[] = [];
    await guardPage(page, problems);

    await page.goto('/');
    const blocked = await page.evaluate(async (project) => {
      try {
        await fetch(`https://${project}.invalid/`);
        return false;
      } catch {
        return true;
      }
    }, liveProjectId());

    expect(blocked).toBe(true);
    expect(problems).toEqual([
      expect.stringContaining('The page tried to reach the live project'),
    ]);
    await page.close();
  });
});
