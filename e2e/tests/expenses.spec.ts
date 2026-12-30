import { expect, test } from '@playwright/test';
import {
  attachStepScreenshot,
  expectSemanticVisible,
  fillAndCommit,
  launchOrtoniWallet,
  scrollToSemantic,
  semanticLocator,
} from './helpers/flutter_web';

test.describe('Ortoni Wallet — Monthly Expenses & Privacy @expenses', () => {
  test('supports inline salary math expressions, category splits, and persistence', async ({
    page,
  }, testInfo) => {
    await launchOrtoniWallet(page);

    // Enter inline math expression into Monthly Salary
    const salaryInput = page.getByRole('textbox').first();
    await fillAndCommit(salaryInput, '50000+5000');

    // Blur salary input via AppBar heading so balance settles immediately
    await page.getByRole('heading', { name: 'Ortoni Wallet' }).click();
    await expectSemanticVisible(page, /REMAINING BALANCE[\s\S]*₹55,000/);

    // Open EMI category sheet, enter House loan amount inside Dialog, and Save
    await semanticLocator(page, /^EMI\b/).click();
    const dialog = page.getByRole('region', { name: 'Dialog' });
    await expect(dialog).toBeVisible({ timeout: 8_000 });

    await fillAndCommit(dialog.getByRole('textbox').first(), '15000');
    await dialog.getByRole('button', { name: /^Save/ }).click();
    await expect(dialog).toBeHidden();

    await expectSemanticVisible(page, /Total Expenses\s+₹15,000/);
    await expectSemanticVisible(page, /₹40,000/);

    // Mark EMI as paid from checklist checkbox
    await page.getByRole('checkbox', { name: 'Mark EMI as paid' }).click();
    await expectSemanticVisible(page, /1 \/ 7 done/);
    await expectSemanticVisible(page, /Checked Paid:\s+₹15,000/);

    await attachStepScreenshot(page, testInfo, 'expenses-after-emi');

    // Reload and verify localStorage persistence
    await launchOrtoniWallet(page, { clearStorage: false });
    await expectSemanticVisible(page, /Total Expenses\s+₹15,000/);
    await expectSemanticVisible(page, /1 \/ 7 done/);
  });

  test('tracks Additional Income, checklist Pending filter, and Privacy Mode', async ({
    page,
  }, testInfo) => {
    await launchOrtoniWallet(page);

    const salaryInput = page.getByRole('textbox').first();
    await fillAndCommit(salaryInput, '80000');
    await page.getByRole('heading', { name: 'Ortoni Wallet' }).click();
    await expectSemanticVisible(page, /REMAINING BALANCE[\s\S]*₹80,000/);

    // Open Additional Income sheet and add Stock Profit inside Dialog
    await page.getByRole('button', { name: /Additional Income/ }).click();
    const dialog = page.getByRole('region', { name: 'Dialog' });
    await expect(dialog).toBeVisible({ timeout: 8_000 });

    await fillAndCommit(dialog.getByRole('textbox').first(), '10000');
    await dialog.getByRole('button', { name: /^Save/ }).click();
    await expect(dialog).toBeHidden();

    await expectSemanticVisible(page, /REMAINING BALANCE[\s\S]*₹90,000/);

    // Mark EMI paid and switch checklist filter from All -> Pending
    await page.getByRole('checkbox', { name: 'Mark EMI as paid' }).click();
    await expectSemanticVisible(page, /1 \/ 7 done/);

    await page.getByRole('button', { name: /^All\s+All$/ }).click();
    await expect(
      page.getByRole('button', { name: /^Pending\s+Pending$/ }),
    ).toBeVisible();

    // Toggle Hide summary (Privacy Mode) and verify masking persists across reload
    await page.getByRole('button', { name: 'Hide summary' }).click();
    await expect(
      page.getByRole('button', { name: 'Show summary' }),
    ).toBeVisible();
    await expectSemanticVisible(page, /••••/);
    await attachStepScreenshot(page, testInfo, 'expenses-privacy-masked');

    await launchOrtoniWallet(page, { clearStorage: false });
    await expect(
      page.getByRole('button', { name: 'Show summary' }),
    ).toBeVisible();

    // Checklist defaults back to All after reload; verify scrolling reaches remaining categories
    await scrollToSemantic(page, /Health & Insurance/);
  });
});
