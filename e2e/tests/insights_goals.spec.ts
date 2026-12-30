import { expect, test } from '@playwright/test';
import {
  attachStepScreenshot,
  expectSemanticVisible,
  fillAndCommit,
  launchOrtoniWallet,
  semanticLocator,
  switchTab,
} from './helpers/flutter_web';

test.describe('Ortoni Wallet — Insights Trends & Savings Goals @insights', () => {
  test('aggregates saved months in Trends and tracks Emergency Fund Goal progress', async ({
    page,
  }, testInfo) => {
    await launchOrtoniWallet(page);

    // Populate Salary + Savings category so a saved monthly snapshot exists (en_IN: ₹1,00,000)
    await fillAndCommit(page.getByRole('textbox').first(), '100000');
    await page.getByRole('heading', { name: 'Ortoni Wallet' }).click();
    await expectSemanticVisible(page, /REMAINING BALANCE[\s\S]*₹1,00,000/);

    // Allocate ₹25,000 to Savings (category marked CategoryType.savings)
    await semanticLocator(page, /^Savings\b/).click();
    const savingsDialog = page.getByRole('region', { name: 'Dialog' });
    await expect(savingsDialog).toBeVisible({ timeout: 8_000 });
    await fillAndCommit(savingsDialog.getByRole('textbox').first(), '25000');
    await savingsDialog.getByRole('button', { name: /^Save/ }).click();
    await expect(savingsDialog).toBeHidden();
    await expectSemanticVisible(page, /Saved\s+₹25,000/);

    // Switch to Insights -> Trends
    await switchTab(page, 'Insights');
    await expectSemanticVisible(page, /NET SAVINGS RATE/);
    await expectSemanticVisible(page, /Category History/);
    await attachStepScreenshot(page, testInfo, 'insights-trends');

    // Toggle range selector (6M / All)
    await page.getByRole('button', { name: /^6M(\s+6M)?$/ }).click();
    await page.getByRole('button', { name: /^All(\s+All)?$/ }).click();
    await expectSemanticVisible(page, /NET SAVINGS RATE/);

    // Switch to Goals and create an Emergency Fund goal
    await page.getByRole('button', { name: /^Goals(\s+Goals)?$/ }).click();
    await page.getByRole('button', { name: /Start Emergency Fund/ }).click();

    const goalDialog = page.getByRole('region', { name: 'Dialog' });
    await expect(goalDialog).toBeVisible({ timeout: 8_000 });
    await fillAndCommit(
      goalDialog.getByRole('textbox', { name: 'Target Amount' }),
      '300000',
    );
    await goalDialog.getByRole('button', { name: 'Create Goal' }).click();
    await expect(goalDialog).toBeHidden();

    await expectSemanticVisible(page, /GOALS FUNDED • 1 GOAL/);
    await expectSemanticVisible(page, /Emergency Fund/);
    await attachStepScreenshot(page, testInfo, 'insights-goals-created');

    // Verify manual Top-up adjustment updates balance & Privacy Mode masks Goals
    await page.getByRole('button', { name: /Top-up \/ Withdraw/ }).click();
    const adjDialog = page.getByRole('region', { name: 'Dialog' });
    await expect(adjDialog).toBeVisible({ timeout: 8_000 });
    await fillAndCommit(
      adjDialog.getByRole('textbox', { name: 'Amount' }),
      '5000',
    );
    await adjDialog.getByRole('button', { name: 'Add Top-up' }).click();
    await expect(adjDialog).toBeHidden();
    await expectSemanticVisible(page, /₹5,000/);

    await page.getByRole('button', { name: 'Hide summary' }).click();
    await expectSemanticVisible(page, /₹ •••••/);
  });
});
