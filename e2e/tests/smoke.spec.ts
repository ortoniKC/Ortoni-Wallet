import { expect, test } from '@playwright/test';
import {
  attachStepScreenshot,
  expectSemanticVisible,
  launchOrtoniWallet,
  switchTab,
} from './helpers/flutter_web';

test.describe('Ortoni Wallet — Smoke & Navigation @smoke', () => {
  test('renders 3 tabs cleanly on desktop with zero console errors', async ({
    page,
  }, testInfo) => {
    const errors: string[] = [];
    page.on('pageerror', (err) => errors.push(err.message));
    page.on('console', (msg) => {
      if (msg.type() === 'error') errors.push(msg.text());
    });

    await launchOrtoniWallet(page);

    await expectSemanticVisible(page, /REMAINING BALANCE/);
    await expectSemanticVisible(page, /Monthly Checklist/);
    await attachStepScreenshot(page, testInfo, 'expenses-initial');

    await switchTab(page, 'Insights');
    await expectSemanticVisible(page, /No saved months yet/);

    await switchTab(page, 'Rewards');
    await expectSemanticVisible(page, /BEST CARD TO USE/);

    await switchTab(page, 'Expenses');
    await expectSemanticVisible(page, /REMAINING BALANCE/);

    expect(errors).toEqual([]);
  });

  test('adapts cleanly to mobile viewport without errors', async ({
    page,
  }, testInfo) => {
    const errors: string[] = [];
    page.on('pageerror', (err) => errors.push(err.message));
    page.on('console', (msg) => {
      if (msg.type() === 'error') errors.push(msg.text());
    });

    await page.setViewportSize({ width: 375, height: 812 });
    await launchOrtoniWallet(page);

    await expectSemanticVisible(page, /REMAINING BALANCE/);
    await expect(
      page.getByRole('button', { name: /^Rewards(\s+Rewards)?$/ }),
    ).toBeVisible();
    await attachStepScreenshot(page, testInfo, 'mobile-expenses');

    await switchTab(page, 'Rewards');
    await expectSemanticVisible(page, /BEST CARD TO USE/);

    expect(errors).toEqual([]);
  });
});
