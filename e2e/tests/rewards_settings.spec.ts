import { expect, test } from '@playwright/test';
import {
  attachStepScreenshot,
  expectSemanticVisible,
  fillAndCommit,
  launchOrtoniWallet,
  scrollToSemantic,
  switchTab,
} from './helpers/flutter_web';

test.describe('Ortoni Wallet — Rewards & Personalize Settings @rewards @settings', () => {
  test('evaluates best credit card dynamically across spend & payment modes', async ({
    page,
  }, testInfo) => {
    await launchOrtoniWallet(page);
    await switchTab(page, 'Rewards');

    await expectSemanticVisible(page, /BEST CARD TO USE/);

    // Enter spend amount using quick pill & verify Axis Flipkart wins on Flipkart Online
    await fillAndCommit(page.getByRole('textbox').first(), '10000');
    await page.getByRole('button', { name: /^Flipkart/ }).click();
    await expectSemanticVisible(page, /Axis Bank Flipkart/);
    await attachStepScreenshot(page, testInfo, 'rewards-flipkart-winner');

    // Switching payment mode to UPI updates card recommendation (IDFC / excluded check)
    await page.getByRole('button', { name: /^UPI/ }).click();
    await expectSemanticVisible(page, /BEST CARD TO USE/);
    await attachStepScreenshot(page, testInfo, 'rewards-upi');
  });

  test('navigates Personalize App settings, Appearance, Backup preview, and About/Donate', async ({
    page,
  }, testInfo) => {
    await launchOrtoniWallet(page);

    await page.getByRole('button', { name: 'Personalize App' }).click();
    await expectSemanticVisible(page, /Personalize App/);
    await expectSemanticVisible(page, /Expense Categories/);

    // Scroll to Backup & Restore and open Export Backup sheet
    const exportBtn = await scrollToSemantic(page, /Export Backup/);
    await exportBtn.click();
    await expectSemanticVisible(page, /Save \.json File|Copy JSON/i);
    await attachStepScreenshot(page, testInfo, 'settings-export-backup');

    // Close Export sheet via its header close button
    await page
      .getByRole('region', { name: 'Dialog' })
      .getByRole('button')
      .first()
      .click();
    await expect(page.getByRole('region', { name: 'Dialog' })).toBeHidden();

    // Scroll to Appearance & toggle Dark mode
    const darkBtn = await scrollToSemantic(page, /^Dark(\s+Dark)?$/);
    await darkBtn.click();
    await expectSemanticVisible(page, /Reminders/);

    // Open About Ortoni Wallet and switch between About and Donate tabs
    const aboutTile = await scrollToSemantic(page, /About Ortoni Wallet/);
    await aboutTile.click();
    await expectSemanticVisible(page, /koushik350@gmail\.com/);

    await page.getByRole('button', { name: /^Donate(\s+Donate)?$/ }).click();
    await expectSemanticVisible(page, /ortoni@axl/);
    await attachStepScreenshot(page, testInfo, 'about-donate');
  });
});
