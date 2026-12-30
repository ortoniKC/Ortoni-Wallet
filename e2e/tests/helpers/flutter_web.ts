import { expect, Locator, Page, TestInfo } from '@playwright/test';

/**
 * Launches Ortoni Wallet (Flutter Web CanvasKit) and activates the Flutter
 * Web semantic accessibility tree so Playwright locators can inspect and
 * interact with widgets reliably.
 */
export async function launchOrtoniWallet(
  page: Page,
  options: { clearStorage?: boolean } = { clearStorage: true },
): Promise<void> {
  await page.goto('/');
  if (options.clearStorage ?? true) {
    await page.evaluate(() => {
      localStorage.clear();
      sessionStorage.clear();
    });
    await page.reload();
  }

  // Flutter Web renders an offscreen `<flt-semantics-placeholder>` button until
  // clicked/focused to turn on DOM semantics for automation & screen readers.
  const placeholder = page.locator('flt-semantics-placeholder');
  await placeholder.waitFor({ state: 'attached', timeout: 25_000 });
  await placeholder.dispatchEvent('click');

  await expect(
    page.getByRole('heading', { name: 'Ortoni Wallet' }),
  ).toBeVisible({ timeout: 15_000 });
}

/**
 * Returns a Playwright locator matching Flutter Web semantics nodes either by
 * visible text (`getByText`) or accessible label (`getByLabel`), because
 * Flutter CanvasKit emits leaf text as text nodes and merged containers as
 * `aria-label` attributes.
 */
export function semanticLocator(
  page: Page,
  pattern: string | RegExp,
): Locator {
  const regex =
    typeof pattern === 'string'
      ? new RegExp(escapeRegex(pattern))
      : pattern;
  return page.getByText(regex).or(page.getByLabel(regex)).first();
}

export async function expectSemanticVisible(
  page: Page,
  pattern: string | RegExp,
  timeout = 10_000,
): Promise<void> {
  await expect(semanticLocator(page, pattern)).toBeVisible({ timeout });
}

/**
 * Scrolls the page down incrementally via mouse wheel until `pattern` becomes
 * visible in Flutter's virtualized `ListView` semantics tree.
 */
export async function scrollToSemantic(
  page: Page,
  pattern: string | RegExp,
  maxScrolls = 8,
): Promise<Locator> {
  const locator = semanticLocator(page, pattern);
  const viewport = page.viewportSize() ?? { width: 1280, height: 800 };
  await page.mouse.move(viewport.width / 2, viewport.height / 2);

  for (let i = 0; i < maxScrolls; i++) {
    if (await locator.isVisible()) {
      return locator;
    }
    await page.mouse.wheel(0, 420);
    await page.waitForTimeout(200);
  }
  await expect(locator).toBeVisible({ timeout: 5_000 });
  return locator;
}

export async function switchTab(
  page: Page,
  tabName: 'Expenses' | 'Insights' | 'Rewards',
): Promise<void> {
  await page
    .getByRole('button', { name: new RegExp(`^${tabName}(\\s+${tabName})?$`) })
    .click();
}

export async function fillAndCommit(
  locator: Locator,
  value: string,
): Promise<void> {
  await locator.click();
  await locator.fill(value);
  await locator.press('Enter');
}

export async function attachStepScreenshot(
  page: Page,
  testInfo: TestInfo,
  name: string,
): Promise<void> {
  const buffer = await page.screenshot({ fullPage: false });
  await testInfo.attach(name, {
    body: buffer,
    contentType: 'image/png',
  });
}

function escapeRegex(value: string): string {
  return value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}
